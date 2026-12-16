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
  static const String _reverseUrl = 'https://data.geopf.fr/geocodage/reverse';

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

  /// Retourne le nom de la commune / ville la plus proche des coordonnées données
  /// via l'API officielle de géocodage inverse IGN Géoplateforme.
  /// Retourne `null` hors-ligne, hors couverture France ou en cas de timeout.
  Future<String?> reverseNearestCity({
    required double lat,
    required double lng,
    bool offlineOnly = false,
    Duration timeout = const Duration(milliseconds: 1500),
  }) async {
    if (offlineOnly) return null;

    final first = await _queryReverseCity(
      lat: lat,
      lng: lng,
      type: 'municipality',
      timeout: timeout,
    );
    if (first.city != null || first.networkFailed) return first.city;

    final fallback = await _queryReverseCity(
      lat: lat,
      lng: lng,
      timeout: timeout,
    );
    return fallback.city;
  }

  Future<({String? city, bool networkFailed})> _queryReverseCity({
    required double lat,
    required double lng,
    String? type,
    required Duration timeout,
  }) async {
    try {
      final params = <String, String>{
        'lon': lng.toStringAsFixed(6),
        'lat': lat.toStringAsFixed(6),
        'limit': '1',
        'type': ?type,
      };
      final uri = Uri.parse(_reverseUrl).replace(queryParameters: params);
      final response = await _client
          .get(
            uri,
            headers: const <String, String>{'User-Agent': IgnConfig.userAgent},
          )
          .timeout(timeout);

      if (response.statusCode != 200) {
        return (city: null, networkFailed: response.statusCode >= 500);
      }
      final decoded = jsonDecode(response.body);
      if (decoded is! Map<Object?, Object?>) {
        return (city: null, networkFailed: false);
      }
      final features = decoded['features'];
      if (features is! List<Object?> || features.isEmpty) {
        return (city: null, networkFailed: false);
      }
      final first = features.first;
      if (first is! Map<Object?, Object?>) {
        return (city: null, networkFailed: false);
      }
      final props = first['properties'];
      if (props is! Map<Object?, Object?>) {
        return (city: null, networkFailed: false);
      }

      for (final key in const <String>['city', 'municipality', 'name']) {
        final raw = props[key];
        if (raw is String && raw.trim().isNotEmpty) {
          return (city: raw.trim(), networkFailed: false);
        }
      }
      return (city: null, networkFailed: false);
    } catch (_) {
      // Hors-ligne ou timeout : évite une seconde requête réseau bloquante.
      return (city: null, networkFailed: true);
    }
  }

  void dispose() => _client.close();
}
