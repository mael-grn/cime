import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:latlong2/latlong.dart';
import 'package:cime/controllers/offline_controller.dart';
import 'package:cime/core/config/ign_config.dart';
import 'package:cime/core/config/meteo_france_config.dart';
import 'package:cime/core/config/open_meteo_config.dart';
import 'package:cime/enums/layer_type.dart';
import 'package:cime/models/grid_sector.dart';
import 'package:cime/models/snow_algorithm_config.dart';
import 'package:cime/services/download_notification_service.dart';
import 'package:cime/services/meteo_france_service.dart';
import 'package:cime/services/open_meteo_service.dart';
import 'package:cime/services/snow_algorithm.dart';
import 'package:cime/services/snow_table_4d_store.dart';

/// État d'une tuile de la grille de téléchargement hors-ligne.
enum GridSectorState {
  /// Non téléchargée (tuile grise plus petite, séparée).
  unselected,

  /// Déjà téléchargée (bloc bleu unifié plus grand).
  downloaded,

  /// Nouvelle zone sélectionnée (rejoint le bloc en bleu clair bruité).
  pendingAdd,

  /// Zone téléchargée marquée pour suppression (détachée, plus petite, rouge).
  pendingRemove,
}

/// Contrôleur de sélection par grille de tuiles sur la carte IGN,
/// avec suivi par Mo et progression individuelle par case.
final class OfflineGridController extends ChangeNotifier {
  OfflineGridController() {
    // Zone initiale pré-téléchargée autour de Chamonix (bloc contigu en L de 3 tuiles)
    final center = GridSector.fromLatLng(
      const LatLng(IgnConfig.defaultLat, IgnConfig.defaultLng),
    );
    for (final s in <GridSector>[center, center.east, center.north]) {
      _downloaded.add(s);
      _sectorBytes[s] = estimatedSectorBytes;
    }
  }

  /// Poids moyen estimé d'un secteur z13 téléchargé aux zooms 12..16
  /// (Plan IGN + Pentes 30°–45° + Traces hivernales, ~5,5 Mo).
  static const int estimatedSectorBytes = 5767168;
  static const double _bytesPerMb = 1024.0 * 1024.0;

  final Set<GridSector> _downloaded = <GridSector>{};
  final Set<GridSector> _pendingAdd = <GridSector>{};
  final Set<GridSector> _pendingRemove = <GridSector>{};
  final Map<GridSector, String> _regionIds = <GridSector, String>{};
  final Map<GridSector, int> _sectorBytes = <GridSector, int>{};
  final Map<GridSector, double> _sectorFillProgress = <GridSector, double>{};

  bool _isApplying = false;
  bool _cancelRequested = false;
  double _monotonicProgress = 0.0;
  int _downloadedBytes = 0;
  int _targetDownloadBytes = 0;

  Set<GridSector> get downloaded => Set<GridSector>.unmodifiable(_downloaded);
  Set<GridSector> get pendingAdd => Set<GridSector>.unmodifiable(_pendingAdd);
  Set<GridSector> get pendingRemove =>
      Set<GridSector>.unmodifiable(_pendingRemove);

  bool get hasPendingChanges =>
      _pendingAdd.isNotEmpty || _pendingRemove.isNotEmpty;
  bool get isApplying => _isApplying;

  double get currentOccupiedMb => _sumBytes(_downloaded) / _bytesPerMb;

  double get projectedOccupiedMb {
    final current = _sumBytes(_downloaded);
    final toRemove = _sumBytes(_pendingRemove);
    final toAdd = _pendingAdd.length * estimatedSectorBytes;
    return math.max(0, current - toRemove + toAdd) / _bytesPerMb;
  }

  double get downloadedMb => _downloadedBytes / _bytesPerMb;
  double get totalDownloadMb => _targetDownloadBytes / _bytesPerMb;

  /// Progression globale strictement monotone (`0.0` → `1.0`), basée sur
  /// les tuiles téléchargées + phases météo/BERA/table 4D (ne recule jamais).
  double get byteProgress {
    if (_isApplying) return _monotonicProgress.clamp(0.0, 1.0);
    if (_targetDownloadBytes <= 0) return 0.0;
    return (_downloadedBytes / _targetDownloadBytes).clamp(0.0, 1.0);
  }

  /// Annule immédiatement le téléchargement en cours et ferme la notification.
  void cancelDownload() {
    if (!_isApplying) return;
    _cancelRequested = true;
    _sectorFillProgress.clear();
    _isApplying = false;
    _monotonicProgress = 0.0;
    DownloadNotificationService.cancel();
    notifyListeners();
  }

  /// Progression individuelle de remplissage (`0.0` → `1.0`) d'une case en cours
  /// de téléchargement.
  double sectorDownloadProgress(GridSector sector) =>
      _sectorFillProgress[sector] ?? 0.0;

  int _sumBytes(Set<GridSector> sectors) {
    var sum = 0;
    for (final s in sectors) {
      sum += _sectorBytes[s] ?? estimatedSectorBytes;
    }
    return sum;
  }

  GridSectorState stateOf(GridSector sector) {
    if (_pendingAdd.contains(sector)) return GridSectorState.pendingAdd;
    if (_pendingRemove.contains(sector)) return GridSectorState.pendingRemove;
    if (_downloaded.contains(sector)) return GridSectorState.downloaded;
    return GridSectorState.unselected;
  }

  bool isJoined(GridSector sector) {
    final s = stateOf(sector);
    return s == GridSectorState.downloaded || s == GridSectorState.pendingAdd;
  }

  void toggleSector(GridSector sector) {
    if (_isApplying) return;
    switch (stateOf(sector)) {
      case GridSectorState.unselected:
        _pendingAdd.add(sector);
      case GridSectorState.pendingAdd:
        _pendingAdd.remove(sector);
      case GridSectorState.downloaded:
        _pendingRemove.add(sector);
      case GridSectorState.pendingRemove:
        _pendingRemove.remove(sector);
    }
    notifyListeners();
  }

  void clearPending() {
    if (_isApplying || !hasPendingChanges) return;
    _pendingAdd.clear();
    _pendingRemove.clear();
    notifyListeners();
  }

  /// Applique suppressions et téléchargements complets (IGN + satellite + tous les
  /// calques + relief DEM + météo Open-Meteo + BERA + Nivôse + table 4D 48 h)
  /// avec notification Android persistante et décompte exact des requêtes.
  Future<void> applyChanges(
    OfflineController offlineController, {
    OpenMeteoService? weatherService,
    MeteoFranceService? meteoFranceService,
    SnowTable4DStore? table4DStore,
    SnowAlgorithmConfig algorithmConfig = SnowAlgorithmConfig.defaults,
    bool includeTomorrow = false,
  }) async {
    if (_isApplying || !hasPendingChanges) return;

    final toRemove = _pendingRemove.toList(growable: false);
    final toAdd = _pendingAdd.toList(growable: false);
    final weather = weatherService ?? OpenMeteoService();
    final mf = meteoFranceService ?? MeteoFranceService();
    final store4D = table4DStore ?? SnowTable4DStore();

    _isApplying = true;
    _cancelRequested = false;
    _monotonicProgress = 0.0;
    _downloadedBytes = 0;
    _targetDownloadBytes = toAdd.length * estimatedSectorBytes;
    _sectorFillProgress.clear();
    for (final s in toAdd) {
      _sectorFillProgress[s] = 0.0;
    }
    notifyListeners();

    var tileNetworkRequests = 0;
    var tileCacheHits = 0;
    var meteoRequests = 0;
    var beraRequests = 0;
    var nivoseRequests = 0;
    var lastNotifPct = -1;

    final dayLabel = includeTomorrow ? "Aujourd'hui + Demain" : "Aujourd'hui";

    try {
      for (final sector in toRemove) {
        final regionId = _regionIds.remove(sector);
        if (regionId != null) {
          await offlineController.deleteRegion(regionId);
        }
        _downloaded.remove(sector);
        _pendingRemove.remove(sector);
        _sectorBytes.remove(sector);
        notifyListeners();
      }

      if (toAdd.isNotEmpty) {
        await DownloadNotificationService.showProgress(
          title: 'Téléchargement hors-ligne ($dayLabel)',
          subtitle: 'Préparation de ${toAdd.length} zone(s)…',
          progress: 0,
        );
      }

      const offlineLayers = <LayerType>[
        LayerType.planIgn,
        LayerType.ortho,
        LayerType.slopes,
        LayerType.winterRoutes,
        LayerType.skiResorts,
      ];

      var completedSectorsBytes = 0;
      for (var i = 0; i < toAdd.length; i++) {
        if (_cancelRequested) return;
        final sector = toAdd[i];
        final remainingSectorsAfter = toAdd.length - i - 1;
        final b = sector.bounds;

        final region = await offlineController.downloadRegion(
          name: 'Secteur ${sector.x}-${sector.y}',
          minLat: b.minLat,
          maxLat: b.maxLat,
          minLng: b.minLng,
          maxLng: b.maxLng,
          minZoom: 12,
          maxZoom: 16,
          layers: offlineLayers,
          includeDem: true,
          isCancelled: () => _cancelRequested,
          onRequestStats: (netReqs, hits) {
            tileNetworkRequests += netReqs;
            tileCacheHits += hits;
          },
          onByteProgress: (completed, total, sectorBytesSoFar) {
            if (_cancelRequested) return;
            final ratio = total <= 0 ? 1.0 : (completed / total).clamp(0.0, 1.0);
            _sectorFillProgress[sector] = ratio;

            final actualSoFar = completedSectorsBytes + sectorBytesSoFar;
            _downloadedBytes = actualSoFar;
            // Garde un total strictement croissant pour éviter tout saut visuel en arrière.
            _targetDownloadBytes = math.max(_targetDownloadBytes, actualSoFar);

            // Progression strictement monotone basée sur le nombre de tuiles (0..82 %).
            final tileProgress = (((i + ratio) / toAdd.length) * 0.82)
                .clamp(0.0, 0.82);
            if (tileProgress > _monotonicProgress) {
              _monotonicProgress = tileProgress;
            }
            notifyListeners();

            final overallPct = (_monotonicProgress * 100.0).round();
            if (overallPct >= lastNotifPct + 4) {
              lastNotifPct = overallPct;
              DownloadNotificationService.showProgress(
                title: 'Téléchargement hors-ligne ($dayLabel)',
                subtitle:
                    'Cartes & calques · zone ${i + 1}/${toAdd.length} ($overallPct %)',
                progress: overallPct,
              );
            }
          },
        );

        if (_cancelRequested) return;

        final finalSectorBytes =
            region.sizeBytes > 0 ? region.sizeBytes : estimatedSectorBytes;
        completedSectorsBytes += finalSectorBytes;
        _downloadedBytes = completedSectorsBytes;
        _targetDownloadBytes = math.max(
          _targetDownloadBytes,
          completedSectorsBytes + remainingSectorsAfter * estimatedSectorBytes,
        );

        _regionIds[sector] = region.id;
        _sectorBytes[sector] = finalSectorBytes;
        _sectorFillProgress.remove(sector);
        _downloaded.add(sector);
        _pendingAdd.remove(sector);
        notifyListeners();
      }

      if (toAdd.isNotEmpty && !_cancelRequested) {
        // Déduplication stricte des secteurs météo (25×25 km) et massifs BERA.
        final uniqueSectors =
            <String, ({String key, double lat, double lng})>{};
        final uniqueMassifs = <int, ({double lat, double lng})>{};
        final uniqueNivoseStations = <String>{};

        for (final s in toAdd) {
          final b = s.bounds;
          final cLat = (b.minLat + b.maxLat) * 0.5;
          final cLng = (b.minLng + b.maxLng) * 0.5;
          final sec = OpenMeteoConfig.sectorFor(cLat, cLng);
          uniqueSectors[sec.key] = sec;
          final massif = MeteoFranceConfig.nearestMassif(cLat, cLng);
          if (massif != null) {
            uniqueMassifs.putIfAbsent(massif.id, () => (lat: cLat, lng: cLng));
          }
          for (final st in MeteoFranceConfig.nearestNivoses(cLat, cLng)) {
            uniqueNivoseStations.add(st.id);
          }
        }

        // BERA (1 requête max par massif)
        if (MeteoFranceConfig.hasDpbraKey && uniqueMassifs.isNotEmpty) {
          if (_cancelRequested) return;
          _monotonicProgress = math.max(_monotonicProgress, 0.85);
          notifyListeners();
          await DownloadNotificationService.showProgress(
            title: 'Téléchargement hors-ligne ($dayLabel)',
            subtitle: 'Récupération du bulletin BERA…',
            progress: 85,
          );
          for (final entry in uniqueMassifs.values) {
            if (_cancelRequested) return;
            await mf.fetchBera(lat: entry.lat, lng: entry.lng);
            beraRequests++;
          }
        }

        // Météo + Nivôse + Table 4D compacte (1 fois par secteur 25×25 km)
        final totalSecs = uniqueSectors.length;
        var secDone = 0;
        for (final sec in uniqueSectors.values) {
          if (_cancelRequested) return;
          final pct = 86 + ((secDone / totalSecs) * 12).round();
          _monotonicProgress = math.max(_monotonicProgress, pct / 100.0);
          notifyListeners();
          await DownloadNotificationService.showProgress(
            title: 'Téléchargement hors-ligne ($dayLabel)',
            subtitle: 'Météo & table 4D (${secDone + 1}/$totalSecs)…',
            progress: pct,
          );

          final hours = await weather.fetchSeasonHours(
            lat: sec.lat,
            lng: sec.lng,
          );
          meteoRequests += 2; // max 1 archive + 1 forecast (skip auto si cache frais)
          await weather.fetchSnowAnchors(lat: sec.lat, lng: sec.lng);
          meteoRequests += 1;

          if (MeteoFranceConfig.hasDpobsKey &&
              uniqueNivoseStations.isNotEmpty) {
            await mf.fetchNivoseAnchors(lat: sec.lat, lng: sec.lng);
            nivoseRequests = uniqueNivoseStations.length;
          }

          if (_cancelRequested) return;
          final table4D = await compute(
            SnowAlgorithm.simulate4D,
            SnowTable4DInput(
              sectorKey: sec.key,
              centerLat: sec.lat,
              centerLng: sec.lng,
              hours: hours,
              includeTomorrow: includeTomorrow,
              config: algorithmConfig,
            ),
          );
          if (_cancelRequested) return;
          await store4D.save(table4D);
          secDone++;
        }

        if (_cancelRequested) return;
        _monotonicProgress = 1.0;

        final totalRequests =
            tileNetworkRequests + meteoRequests + beraRequests + nivoseRequests;
        debugPrint(
          'OfflinePack complete ($dayLabel) — '
          'zones=${toAdd.length}, sectors=${uniqueSectors.length}, '
          'tileNet=$tileNetworkRequests (cacheHits=$tileCacheHits), '
          'openMeteoMax=$meteoRequests, beraMax=$beraRequests, '
          'nivoseMax=$nivoseRequests, totalMax=$totalRequests',
        );

        await DownloadNotificationService.showComplete(
          title: 'Données hors-ligne prêtes',
          subtitle:
              '${toAdd.length} zone(s) · $tileNetworkRequests tuiles + météo/BERA ($totalRequests req. max)',
        );
      }

      if (_targetDownloadBytes > 0) {
        _downloadedBytes = _targetDownloadBytes;
        notifyListeners();
        await Future<void>.delayed(const Duration(milliseconds: 320));
      }
    } finally {
      _sectorFillProgress.clear();
      _isApplying = false;
      notifyListeners();
    }
  }
}
