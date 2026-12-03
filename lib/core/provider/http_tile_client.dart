import 'dart:async';
import 'dart:typed_data';
import 'package:http/http.dart' as http;
import 'package:cime/core/config/ign_config.dart';
import 'package:cime/exceptions/cime_exception.dart';

/// Client HTTP centralisé pour la récupération des tuiles IGN Géoplateforme.
final class HttpTileClient {
  HttpTileClient({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;

  Future<Uint8List> fetchTileBytes(String url) async {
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
