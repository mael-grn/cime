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

/// Contrôleur de sélection par grille de tuiles sur la carte IGN.
final class OfflineGridController extends ChangeNotifier {
  OfflineGridController() {
    // Zone initiale pré-téléchargée autour de Chamonix (bloc contigu de 3 tuiles)
    final center = GridSector.fromLatLng(
      const LatLng(IgnConfig.defaultLat, IgnConfig.defaultLng),
    );
    _downloaded.addAll(<GridSector>[
      center,
      center.east,
      center.north,
    ]);
  }

  final Set<GridSector> _downloaded = <GridSector>{};
  final Set<GridSector> _pendingAdd = <GridSector>{};
  final Set<GridSector> _pendingRemove = <GridSector>{};
  final Map<GridSector, String> _regionIds = <GridSector, String>{};

  bool _isApplying = false;
  double _applyProgress = 0.0;

  Set<GridSector> get downloaded => Set<GridSector>.unmodifiable(_downloaded);
  Set<GridSector> get pendingAdd => Set<GridSector>.unmodifiable(_pendingAdd);
  Set<GridSector> get pendingRemove =>
      Set<GridSector>.unmodifiable(_pendingRemove);

  bool get hasPendingChanges =>
      _pendingAdd.isNotEmpty || _pendingRemove.isNotEmpty;
  bool get isApplying => _isApplying;
  double get applyProgress => _applyProgress;

  GridSectorState stateOf(GridSector sector) {
    if (_pendingAdd.contains(sector)) return GridSectorState.pendingAdd;
    if (_pendingRemove.contains(sector)) return GridSectorState.pendingRemove;
    if (_downloaded.contains(sector)) return GridSectorState.downloaded;
    return GridSectorState.unselected;
  }

  /// Indique si le secteur fait actuellement partie du bloc unifié (téléchargé
  /// ou nouvellement ajouté).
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

  /// Télécharge les nouveaux secteurs sélectionnés dans le cache SQLite et
  /// supprime les secteurs marqués en rouge.
  Future<void> applyChanges(OfflineController offlineController) async {
    if (_isApplying || !hasPendingChanges) return;
    _isApplying = true;
    _applyProgress = 0.0;
    notifyListeners();

    final toAdd = _pendingAdd.toList(growable: false);
    final toRemove = _pendingRemove.toList(growable: false);
    final totalOps = toAdd.length + toRemove.length;
    var done = 0;

    try {
      for (final sector in toRemove) {
        final regionId = _regionIds.remove(sector);
        if (regionId != null) {
          await offlineController.deleteRegion(regionId);
        }
        _downloaded.remove(sector);
        _pendingRemove.remove(sector);
        done++;
        _applyProgress = totalOps == 0 ? 1.0 : done / totalOps;
        notifyListeners();
      }

      for (final sector in toAdd) {
        final b = sector.bounds;
        final region = await offlineController.downloadRegion(
          name: 'Secteur ${sector.x}-${sector.y}',
          minLat: b.minLat,
          maxLat: b.maxLat,
          minLng: b.minLng,
          maxLng: b.maxLng,
          minZoom: 12,
          maxZoom: 15,
          layers: const <LayerType>[LayerType.planIgn],
        );
        _regionIds[sector] = region.id;
        _downloaded.add(sector);
        _pendingAdd.remove(sector);
        done++;
        _applyProgress = totalOps == 0 ? 1.0 : done / totalOps;
        notifyListeners();
      }
    } finally {
      _isApplying = false;
      notifyListeners();
    }
  }
}
