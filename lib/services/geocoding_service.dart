import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:cime/core/config/ign_config.dart';
import 'package:cime/models/search_place.dart';
import 'package:cime/models/track.dart';

/// Service de recherche géographique combinant traces locales (offline)
/// et autocomplétion officielle IGN Géoplateforme (sommets, cols, stations).
final class GeocodingService {
  GeocodingService({http.Client? client}) : _client = client ?? http.Client();

  static const String _completionUrl =
      'https://data.geopf.fr/geocodage/completion';

  final http.Client _client;

  Future<List<SearchPlace>> search(
    String query, {
    List<Track> localTracks = const <Track>[],
    bool offlineOnly = false,
  }) async {
    final trimmed = query.trim();
    if (trimmed.length < 2) return const <SearchPlace>[];

    final lower = trimmed.toLowerCase();
    final results = <SearchPlace>[
      for (final track in localTracks)
        if (track.points.isNotEmpty &&
            (track.name.toLowerCase().contains(lower) ||
                track.massif.toLowerCase().contains(lower)))
          SearchPlace(
            name: track.name,
            subtitle: track.massif,
            lat: track.points.first.lat,
            lng: track.points.first.lng,
            isLocalTrack: true,
          ),
    ];

    if (offlineOnly) return results;

    try {
      final uri = Uri.parse(_completionUrl).replace(
        queryParameters: <String, String>{
          'text': trimmed,
          'type': 'PositionOfInterest,StreetAddress',
          'maximumResponses': '5',
        },
      );
      final response = await _client
          .get(
            uri,
            headers: const <String, String>{'User-Agent': IgnConfig.userAgent},
          )
          .timeout(const Duration(seconds: 4));

      if (response.statusCode != 200) return results;

      final decoded = jsonDecode(response.body);
      if (decoded is! Map<Object?, Object?>) return results;
      final rawList = decoded['results'];
      if (rawList is! List<Object?>) return results;

      for (final item in rawList) {
        final place = SearchPlace.tryFromIgnJson(item);
        if (place != null) {
          results.add(place);
        }
      }
    } catch (_) {
      // Hors-ligne ou timeout : renvoie proprement les résultats locaux uniquement.
    }
    return results;
  }

  void dispose() => _client.close();
}
