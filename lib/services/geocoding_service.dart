import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:cime/core/config/ign_config.dart';
import 'package:cime/core/config/ski_resorts_catalog.dart';
import 'package:cime/models/search_place.dart';
import 'package:cime/models/track.dart';

/// Service de recherche géographique combinant traces locales (offline)
/// et autocomplétion officielle IGN Géoplateforme (sommets, cols, stations).
final class GeocodingService {
  GeocodingService({http.Client? client}) : _client = client ?? http.Client();

  static const String _completionUrl =
      'https://data.geopf.fr/geocodage/completion';
  static const String _reverseUrl = 'https://data.geopf.fr/geocodage/reverse';

  static const int _maxRemoteResults = 6;
  static const int _poiFetchLimit = 15;

  /// Mots-clés IGN (`kind` / `poiType` / nom) correspondant à des éléments de montagne
  /// prioritaires (sommets, cols, stations, refuges, glaciers, lacs, massifs…).
  static const List<String> _mountainKindKeywords = <String>[
    'sommet',
    'col',
    'refuge',
    'cabane',
    'abri',
    'gîte',
    'gite',
    'bivouac',
    'glacier',
    'névé',
    'neve',
    'station',
    'ski',
    'sports d\'hiver',
    'domaine skiable',
    'massif',
    'montagne',
    'pic',
    'aiguille',
    'dôme',
    'dome',
    'pointe',
    'crête',
    'crete',
    'arête',
    'arete',
    'brèche',
    'breche',
    'cirque',
    'combe',
    'vallée',
    'vallee',
    'vallon',
    'lac',
    'cascade',
    'gorge',
    'plateau',
    'alpage',
    'chalet',
    'orographie',
    'relief',
    'belvédère',
    'belvedere',
    'table d\'orientation',
  ];

  static const List<String> _secondaryKindKeywords = <String>[
    'commune',
    'village',
    'hameau',
    'lieu-dit',
    'parc',
    'réserve',
    'reserve',
    'forêt',
    'foret',
  ];

  /// Éléments explicitement exclus des résultats (remontées mécaniques, pistes).
  static const List<String> _excludedKeywords = <String>[
    'remontée',
    'remontee',
    'téléphérique',
    'telepherique',
    'télésiège',
    'telesiege',
    'télécabine',
    'telecabine',
    'téléski',
    'teleski',
    'télébenne',
    'telebenne',
    'funiculaire',
    'piste de ski',
    'piste',
  ];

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

    final matchingResorts = _searchSkiResorts(trimmed);
    results.addAll(matchingResorts);

    if (offlineOnly) return results;

    try {
      final poiPlaces = await _fetchCompletion(
        text: trimmed,
        type: 'PositionOfInterest',
        maxResponses: _poiFetchLimit,
      );

      final filtered = <SearchPlace>[
        for (final place in poiPlaces)
          if (!_isExcluded(place) &&
              !_isDuplicateOfResort(place, matchingResorts))
            place,
      ];

      final ranked = _rankMountainFirst(filtered, trimmed);
      final remainingSlots =
          (_maxRemoteResults - matchingResorts.length).clamp(0, _maxRemoteResults);
      final remote = ranked.take(remainingSlots).toList();

      // Repli adresses uniquement si très peu de POI/stations correspondent.
      if (matchingResorts.isEmpty && remote.length < 3) {
        final addresses = await _fetchCompletion(
          text: trimmed,
          type: 'StreetAddress',
          maxResponses: _maxRemoteResults - remote.length,
        );
        for (final addr in addresses) {
          if (remote.length >= _maxRemoteResults) break;
          if (!_isExcluded(addr)) remote.add(addr);
        }
      }

      results.addAll(remote);
    } catch (_) {
      // Hors-ligne ou timeout : renvoie proprement les résultats locaux uniquement.
    }
    return results;
  }

  List<SearchPlace> _searchSkiResorts(String query) {
    final tokens = _tokenize(query);
    if (tokens.isEmpty) return const <SearchPlace>[];

    final matches = <SearchPlace>[];
    for (final resort in SkiResortsCatalog.resorts) {
      final normName = _foldAccents(_normalize(resort.name));
      final allMatch = tokens.every((t) => normName.contains(t));
      if (allMatch) {
        matches.add(resort);
        if (matches.length >= 3) break;
      }
    }
    return matches;
  }

  bool _isExcluded(SearchPlace place) {
    final kind = _foldAccents((place.kind ?? '').toLowerCase());
    final name = _foldAccents(place.name.toLowerCase());
    for (final kw in _excludedKeywords) {
      final foldedKw = _foldAccents(kw);
      if (kind.contains(foldedKw)) return true;
      if (name.startsWith('$foldedKw ') || name.contains(' $foldedKw ')) {
        return true;
      }
    }
    return false;
  }

  bool _isDuplicateOfResort(
    SearchPlace place,
    List<SearchPlace> resorts,
  ) {
    for (final resort in resorts) {
      final dLat = (place.lat - resort.lat).abs();
      final dLng = (place.lng - resort.lng).abs();
      if (dLat < 0.02 && dLng < 0.02) {
        final placeName = _foldAccents(_normalize(place.name));
        final resortName = _foldAccents(_normalize(resort.name));
        if (placeName.contains(_stripLeadingArticle(resortName)) ||
            resortName.contains(_stripLeadingArticle(placeName))) {
          return true;
        }
      }
    }
    return false;
  }

  static List<String> _tokenize(String input) {
    final folded = _foldAccents(_normalize(input))
        .replaceAll('\'', ' ')
        .replaceAll('-', ' ');
    return folded
        .split(' ')
        .where((w) => w.isNotEmpty && w != 'l' && w != 'd' && w != 'de' && w != 'du')
        .toList(growable: false);
  }

  static String _foldAccents(String input) {
    return input
        .replaceAll(RegExp(r'[àâä]'), 'a')
        .replaceAll(RegExp(r'[éèêë]'), 'e')
        .replaceAll(RegExp(r'[îï]'), 'i')
        .replaceAll(RegExp(r'[ôö]'), 'o')
        .replaceAll(RegExp(r'[ùûü]'), 'u')
        .replaceAll('ç', 'c');
  }

  Future<List<SearchPlace>> _fetchCompletion({
    required String text,
    required String type,
    required int maxResponses,
  }) async {
    final uri = Uri.parse(_completionUrl).replace(
      queryParameters: <String, String>{
        'text': text,
        'type': type,
        'maximumResponses': '$maxResponses',
      },
    );
    final response = await _client
        .get(
          uri,
          headers: const <String, String>{'User-Agent': IgnConfig.userAgent},
        )
        .timeout(const Duration(seconds: 4));

    if (response.statusCode != 200) return const <SearchPlace>[];

    final decoded = jsonDecode(response.body);
    if (decoded is! Map<Object?, Object?>) return const <SearchPlace>[];
    final rawList = decoded['results'];
    if (rawList is! List<Object?>) return const <SearchPlace>[];

    return <SearchPlace>[
      for (final item in rawList) ?SearchPlace.tryFromIgnJson(item),
    ];
  }

  List<SearchPlace> _rankMountainFirst(List<SearchPlace> places, String query) {
    final normQuery = _normalize(query);
    final indexed = places.indexed.toList(growable: false);
    indexed.sort((a, b) {
      final scoreDiff = _mountainPriority(b.$2, normQuery).compareTo(
        _mountainPriority(a.$2, normQuery),
      );
      if (scoreDiff != 0) return scoreDiff;
      return a.$1.compareTo(b.$1);
    });
    return <SearchPlace>[for (final entry in indexed) entry.$2];
  }

  int _mountainPriority(SearchPlace place, String normQuery) {
    final kind = (place.kind ?? '').toLowerCase();
    final name = place.name.toLowerCase();

    var base = 10;
    for (final kw in _mountainKindKeywords) {
      if (kind.contains(kw)) {
        base = 30;
        break;
      }
    }
    if (base == 10) {
      for (final kw in _mountainKindKeywords) {
        if (name.startsWith('$kw ') || name.contains(' $kw ')) {
          base = 30;
          break;
        }
      }
    }
    if (base == 10) {
      for (final kw in _secondaryKindKeywords) {
        if (kind.contains(kw)) {
          base = 25;
          break;
        }
      }
    }

    final normName = _stripLeadingArticle(_normalize(place.name));
    final cleanQuery = _stripLeadingArticle(normQuery);
    var matchBonus = 0;
    if (cleanQuery.isNotEmpty) {
      if (normName == cleanQuery) {
        matchBonus = 20;
      } else if (normName.startsWith(cleanQuery)) {
        matchBonus = 12;
      } else if (normName.contains(cleanQuery)) {
        matchBonus = 5;
      }
    }

    return base + matchBonus;
  }

  static String _normalize(String input) {
    return input
        .toLowerCase()
        .replaceAll('’', '\'')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  static String _stripLeadingArticle(String input) {
    for (final prefix in const <String>['l\'', 'le ', 'la ', 'les ']) {
      if (input.startsWith(prefix)) {
        return input.substring(prefix.length).trim();
      }
    }
    return input;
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
