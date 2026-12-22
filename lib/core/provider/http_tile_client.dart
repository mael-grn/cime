import 'dart:async';
import 'dart:io';
import 'dart:typed_data';
import 'package:cronet_http/cronet_http.dart';
import 'package:cupertino_http/cupertino_http.dart';
import 'package:http/http.dart' as http;
import 'package:cime/core/config/ign_config.dart';
import 'package:cime/exceptions/cime_exception.dart';

final class _TileJob {
  _TileJob(this.url, this.cancelLoading);

  final String url;
  final Future<void>? cancelLoading;
  final Completer<Uint8List> completer = Completer<Uint8List>();
  bool isCancelled = false;
  bool slotReleased = false;
}

/// Client HTTP/2 & QUIC natif avec file de priorité LIFO, annulation hors écran
/// et retry automatique sur rate-limit IGN (HTTP 429/503).
final class HttpTileClient {
  HttpTileClient({http.Client? client})
      : _client = client ?? _createNativeClient();

  static const int _maxConcurrentRequests = 12;

  final http.Client _client;
  final List<_TileJob> _queue = <_TileJob>[];
  int _activeRequests = 0;

  static http.Client _createNativeClient() {
    if (Platform.isAndroid) {
      final engine = CronetEngine.build(
        cacheMode: CacheMode.disabled,
        enableHttp2: true,
        enableQuic: true,
        userAgent: IgnConfig.userAgent,
      );
      return CronetClient.fromCronetEngine(engine, closeEngine: true);
    }
    if (Platform.isIOS || Platform.isMacOS) {
      final config = URLSessionConfiguration.ephemeralSessionConfiguration();
      return CupertinoClient.fromSessionConfiguration(config);
    }
    return http.Client();
  }

  /// Télécharge une tuile en priorisant les requêtes les plus récentes (LIFO).
  /// Si [cancelLoading] se complète avant l'envoi, la requête est abandonnée immédiatement.
  Future<Uint8List> fetchTileBytes(
    String url, {
    Future<void>? cancelLoading,
  }) {
    final job = _TileJob(url, cancelLoading);

    cancelLoading?.then((_) {
      job.isCancelled = true;
      if (_queue.remove(job)) {
        if (!job.completer.isCompleted) {
          job.completer.completeError(const TileCancelledException());
        }
        return;
      }
      // Si la requête est déjà en vol, on libère immédiatement son slot pour ne pas
      // faire attendre les nouvelles tuiles visibles à l'écran.
      if (!job.slotReleased) {
        job.slotReleased = true;
        if (_activeRequests > 0) _activeRequests--;
        if (!job.completer.isCompleted) {
          job.completer.completeError(const TileCancelledException());
        }
        _pumpQueue();
      }
    });

    _queue.add(job);
    _pumpQueue();
    return job.completer.future;
  }

  void _pumpQueue() {
    while (_activeRequests < _maxConcurrentRequests && _queue.isNotEmpty) {
      // LIFO : les tuiles actuellement visibles à l'écran passent en premier.
      final job = _queue.removeLast();
      if (job.isCancelled) {
        if (!job.completer.isCompleted) {
          job.completer.completeError(const TileCancelledException());
        }
        continue;
      }

      _activeRequests++;
      _executeWithRetry(job).then(
        (bytes) {
          if (!job.completer.isCompleted) {
            job.completer.complete(bytes);
          }
        },
        onError: (Object err, StackTrace st) {
          if (!job.completer.isCompleted) {
            job.completer.completeError(err, st);
          }
        },
      ).whenComplete(() {
        if (!job.slotReleased) {
          job.slotReleased = true;
          if (_activeRequests > 0) _activeRequests--;
        }
        _pumpQueue();
      });
    }
  }

  Future<Uint8List> _executeWithRetry(_TileJob job) async {
    const backoffMs = <int>[250, 650];

    for (var attempt = 0; attempt <= backoffMs.length; attempt++) {
      if (job.isCancelled) {
        throw const TileCancelledException();
      }
      try {
        final response = await _client
            .get(
              Uri.parse(job.url),
              headers: const <String, String>{
                'User-Agent': IgnConfig.userAgent,
              },
            )
            .timeout(IgnConfig.tileRequestTimeout);

        if (response.statusCode == 200) {
          return response.bodyBytes;
        }
        if ((response.statusCode == 429 || response.statusCode == 503) &&
            attempt < backoffMs.length) {
          await Future<void>.delayed(Duration(milliseconds: backoffMs[attempt]));
          continue;
        }
        throw TileDownloadException(
          'HTTP ${response.statusCode} sur ${job.url}',
          statusCode: response.statusCode,
        );
      } on TileDownloadException {
        rethrow;
      } on TimeoutException catch (e) {
        if (attempt < backoffMs.length) {
          await Future<void>.delayed(Duration(milliseconds: backoffMs[attempt]));
          continue;
        }
        throw TileDownloadException('Timeout tuile IGN', cause: e);
      } catch (e) {
        throw TileDownloadException('Erreur réseau tuile IGN', cause: e);
      }
    }
    throw const TileDownloadException('Échec téléchargement tuile IGN');
  }

  void dispose() => _client.close();
}
