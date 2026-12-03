import 'dart:async';
import 'dart:io';
import 'dart:typed_data';
import 'package:cronet_http/cronet_http.dart';
import 'package:cupertino_http/cupertino_http.dart';
import 'package:http/http.dart' as http;
import 'package:cime/core/config/ign_config.dart';
import 'package:cime/exceptions/cime_exception.dart';

/// Client HTTP/2 & QUIC natif (Cronet sur Android, URLSession sur iOS).
/// Multiplexe les requêtes de tuiles IGN sur une seule connexion TLS.
final class HttpTileClient {
  HttpTileClient({http.Client? client}) : _client = client ?? _createNativeClient();

  final http.Client _client;
  final Map<String, Future<Uint8List>> _inFlight = <String, Future<Uint8List>>{};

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

  /// Télécharge les octets d'une tuile en dédupliquant les requêtes identiques en vol.
  Future<Uint8List> fetchTileBytes(String url) {
    final existing = _inFlight[url];
    if (existing != null) return existing;

    final future = _fetchInternal(url).whenComplete(() => _inFlight.remove(url));
    _inFlight[url] = future;
    return future;
  }

  Future<Uint8List> _fetchInternal(String url) async {
    try {
      final response = await _client
          .get(
            Uri.parse(url),
            headers: const <String, String>{
              'User-Agent': IgnConfig.userAgent,
            },
          )
          .timeout(IgnConfig.tileRequestTimeout);

      if (response.statusCode == 200) {
        return response.bodyBytes;
      }
      throw TileDownloadException(
        'HTTP ${response.statusCode} sur $url',
        statusCode: response.statusCode,
      );
    } on TileDownloadException {
      rethrow;
    } on TimeoutException catch (e) {
      throw TileDownloadException('Timeout tuile IGN', cause: e);
    } catch (e) {
      throw TileDownloadException('Erreur réseau tuile IGN', cause: e);
    }
  }

  void dispose() => _client.close();
}
