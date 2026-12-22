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
  final Completer<void> abortCompleter = Completer<void>();
  bool isCancelled = false;

  void abort() {
    if (!abortCompleter.isCompleted) {
      abortCompleter.complete();
    }
  }
}

/// Client HTTP/2 & QUIC natif avec file de priorité LIFO, véritable annulation
/// des requêtes hors écran (`AbortableRequest`) et retry sur rate-limit IGN (429/503).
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
  /// Si [cancelLoading] se complète avant ou pendant l'envoi, la requête HTTP
  /// est annulée réellement (plus de requêtes fantômes qui saturent le réseau).
  Future<Uint8List> fetchTileBytes(
    String url, {
    Future<void>? cancelLoading,
  }) {
    final job = _TileJob(url, cancelLoading);

    cancelLoading?.then((_) {
      job.isCancelled = true;
      job.abort();
      if (_queue.remove(job)) {
        if (!job.completer.isCompleted) {
          job.completer.completeError(const TileCancelledException());
        }
        return;
      }
      // Si la requête est déjà en vol, on complète immédiatement le Future appelant
      // mais le slot `_activeRequests` n'est libéré qu'à l'arrêt réel de la requête
      // afin de ne pas saturer Cronet ni déclencher de rate-limit IGN.
      if (!job.completer.isCompleted) {
        job.completer.completeError(const TileCancelledException());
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
        if (_activeRequests > 0) _activeRequests--;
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
        final request = http.AbortableRequest(
          'GET',
          Uri.parse(job.url),
          abortTrigger: job.abortCompleter.future,
        )..headers['User-Agent'] = IgnConfig.userAgent;

        final streamed =
            await _client.send(request).timeout(IgnConfig.tileRequestTimeout);
        if (job.isCancelled) {
          throw const TileCancelledException();
        }
        final response = await http.Response.fromStream(streamed)
            .timeout(IgnConfig.tileRequestTimeout);

        if (response.statusCode == 200) {
          return response.bodyBytes;
        }
        if ((response.statusCode == 429 || response.statusCode == 503) &&
            attempt < backoffMs.length) {
          await _delayUnlessCancelled(job, backoffMs[attempt]);
          continue;
        }
        throw TileDownloadException(
          'HTTP ${response.statusCode} sur ${job.url}',
          statusCode: response.statusCode,
        );
      } on TileCancelledException {
        rethrow;
      } on TileDownloadException {
        rethrow;
      } on http.RequestAbortedException {
        throw const TileCancelledException();
      } on TimeoutException catch (e) {
        if (job.isCancelled) {
          throw const TileCancelledException();
        }
        if (attempt < backoffMs.length) {
          await _delayUnlessCancelled(job, backoffMs[attempt]);
          continue;
        }
        throw TileDownloadException('Timeout tuile IGN', cause: e);
      } catch (e) {
        if (job.isCancelled) {
          throw const TileCancelledException();
        }
        throw TileDownloadException('Erreur réseau tuile IGN', cause: e);
      }
    }
    throw const TileDownloadException('Échec téléchargement tuile IGN');
  }

  Future<void> _delayUnlessCancelled(_TileJob job, int ms) {
    return Future.any<void>(<Future<void>>[
      Future<void>.delayed(Duration(milliseconds: ms)),
      job.abortCompleter.future,
    ]);
  }

  void dispose() => _client.close();
}
