import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:latlong2/latlong.dart';
import 'package:cime/controllers/offline_controller.dart';
import 'package:cime/core/config/ign_config.dart';
import 'package:cime/enums/layer_type.dart';
import 'package:cime/models/grid_sector.dart';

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

  /// Progression globale par Mo (`0.0` → `1.0`).
  double get byteProgress {
    if (_targetDownloadBytes <= 0) return _isApplying ? 1.0 : 0.0;
    return (_downloadedBytes / _targetDownloadBytes).clamp(0.0, 1.0);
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

  /// Applique suppressions et téléchargements avec suivi par Mo et par case.
  Future<void> applyChanges(OfflineController offlineController) async {
    if (_isApplying || !hasPendingChanges) return;

    final toRemove = _pendingRemove.toList(growable: false);
    final toAdd = _pendingAdd.toList(growable: false);

    _isApplying = true;
    _downloadedBytes = 0;
    _targetDownloadBytes = toAdd.length * estimatedSectorBytes;
    _sectorFillProgress.clear();
    for (final s in toAdd) {
      _sectorFillProgress[s] = 0.0;
    }
    notifyListeners();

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

      var completedSectorsBytes = 0;
      for (var i = 0; i < toAdd.length; i++) {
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
          layers: const <LayerType>[
            LayerType.planIgn,
            LayerType.slopes,
            LayerType.winterRoutes,
          ],
          onByteProgress: (completed, total, sectorBytesSoFar) {
            final ratio = total <= 0 ? 1.0 : (completed / total).clamp(0.0, 1.0);
            _sectorFillProgress[sector] = ratio;

            // Met à jour les octets téléchargés en temps réel par Mo
            final actualSoFar = completedSectorsBytes + sectorBytesSoFar;
            _downloadedBytes = actualSoFar;

            // Affine l'estimation du total si la taille réelle diffère
            final estimatedCurrentSectorTotal = ratio > 0.1
                ? (sectorBytesSoFar / ratio).round()
                : estimatedSectorBytes;
            _targetDownloadBytes = math.max(
              actualSoFar,
              completedSectorsBytes +
                  estimatedCurrentSectorTotal +
                  remainingSectorsAfter * estimatedSectorBytes,
            );
            notifyListeners();
          },
        );

        final finalSectorBytes =
            region.sizeBytes > 0 ? region.sizeBytes : estimatedSectorBytes;
        completedSectorsBytes += finalSectorBytes;
        _downloadedBytes = completedSectorsBytes;
        _targetDownloadBytes = math.max(
          _downloadedBytes,
          completedSectorsBytes + remainingSectorsAfter * estimatedSectorBytes,
        );

        _regionIds[sector] = region.id;
        _sectorBytes[sector] = finalSectorBytes;
        _sectorFillProgress.remove(sector);
        _downloaded.add(sector);
        _pendingAdd.remove(sector);
        notifyListeners();
      }

      if (_targetDownloadBytes > 0) {
        _downloadedBytes = _targetDownloadBytes;
        notifyListeners();
        // Courte pause pour laisser la barre atteindre 100 % proprement
        await Future<void>.delayed(const Duration(milliseconds: 320));
      }
    } finally {
      _sectorFillProgress.clear();
      _isApplying = false;
      notifyListeners();
    }
  }
}
