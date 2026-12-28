// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'package:flutter/painting.dart';
import 'package:flutter/foundation.dart';
import 'package:cime/core/config/ign_config.dart';
import 'package:cime/core/provider/base_tile_coverage_tracker.dart';
import 'package:cime/enums/layer_type.dart';
import 'package:cime/models/elevation_point.dart';
import 'package:cime/models/map_layer_config.dart';
import 'package:cime/models/track.dart';
import 'package:cime/utils/geo_utils.dart';

/// Contrôleur d'état de la carte : couches IGN, opacité pentes, traces affichées et GPS.
final class MapStateController extends ChangeNotifier {
  MapStateController({
    LayerType initialBaseLayer = LayerType.planIgn,
    bool initialNorthLocked = false,
  })  : _baseLayer =
            initialBaseLayer.isOverlay ? LayerType.planIgn : initialBaseLayer,
        _northLocked = initialNorthLocked;

  LayerType _baseLayer;
  MapLayerConfig _slopesLayer = const MapLayerConfig(
    type: LayerType.slopes,
    isVisible: false,
    opacity: 0.55,
  );
  MapLayerConfig _winterRoutesLayer = const MapLayerConfig(
    type: LayerType.winterRoutes,
    isVisible: false,
    opacity: 0.9,
  );
  MapLayerConfig _skiResortsLayer = const MapLayerConfig(
    type: LayerType.skiResorts,
    isVisible: false,
    opacity: 0.9,
  );

  bool _northLocked;
  double _cameraLat = IgnConfig.defaultLat;
  double _cameraLng = IgnConfig.defaultLng;
  ElevationPoint? _currentPosition;
  Track? _activeTrack;
  Track? _focusTrack;
  int _focusRequestSeq = 0;
  final Set<String> _visibleTrackIds = <String>{};

  LayerType get baseLayer => _baseLayer;
  MapLayerConfig get slopesLayer => _slopesLayer;
  MapLayerConfig get winterRoutesLayer => _winterRoutesLayer;
  MapLayerConfig get skiResortsLayer => _skiResortsLayer;
  bool get northLocked => _northLocked;
  double get cameraLat => _cameraLat;
  double get cameraLng => _cameraLng;
  ElevationPoint? get currentPosition => _currentPosition;
  Track? get activeTrack => _activeTrack;
  Track? get focusTrack => _focusTrack;
  int _tileRefreshSeq = 0;

  int get focusRequestSeq => _focusRequestSeq;
  int get tileRefreshSeq => _tileRefreshSeq;

  /// Vide le cache d'images Flutter et force le rechargement des `TileLayer`
  /// (ex. après suppression d'une sortie hors-ligne).
  void bumpTileRefresh() {
    PaintingBinding.instance.imageCache.clear();
    PaintingBinding.instance.imageCache.clearLiveImages();
    BaseTileCoverageTracker.instance.clear();
    _tileRefreshSeq++;
    notifyListeners();
  }
  Set<String> get visibleTrackIds => Set<String>.unmodifiable(_visibleTrackIds);

  bool isTrackVisible(String trackId) => _visibleTrackIds.contains(trackId);

  void toggleTrackVisibility(Track track) {
    if (_visibleTrackIds.contains(track.id)) {
      _visibleTrackIds.remove(track.id);
      if (_activeTrack?.id == track.id) {
        _activeTrack = null;
      }
    } else {
      _visibleTrackIds.add(track.id);
      _activeTrack = track;
    }
    notifyListeners();
  }

  void hideTrack(String trackId) {
    final removed = _visibleTrackIds.remove(trackId);
    if (_activeTrack?.id == trackId) {
      _activeTrack = null;
    }
    if (removed) notifyListeners();
  }

  void showTracks(Iterable<Track> tracks) {
    var changed = false;
    for (final track in tracks) {
      if (_visibleTrackIds.add(track.id)) {
        changed = true;
      }
      _activeTrack = track;
    }
    if (changed) notifyListeners();
  }

  void hideTracks(Iterable<String> trackIds) {
    var changed = false;
    for (final id in trackIds) {
      if (_visibleTrackIds.remove(id)) {
        changed = true;
      }
      if (_activeTrack?.id == id) {
        _activeTrack = null;
      }
    }
    if (changed) notifyListeners();
  }

  void setBaseLayer(LayerType layer) {
    if (layer.isOverlay || _baseLayer == layer) return;
    _baseLayer = layer;
    notifyListeners();
  }

  void toggleSlopes() {
    _slopesLayer = _slopesLayer.copyWith(isVisible: !_slopesLayer.isVisible);
    notifyListeners();
  }

  void setSlopesOpacity(double opacity) {
    _slopesLayer = _slopesLayer.copyWith(opacity: opacity);
    notifyListeners();
  }

  void toggleWinterRoutes() {
    _winterRoutesLayer = _winterRoutesLayer.copyWith(
      isVisible: !_winterRoutesLayer.isVisible,
    );
    notifyListeners();
  }

  void setWinterRoutesOpacity(double opacity) {
    _winterRoutesLayer = _winterRoutesLayer.copyWith(
      opacity: opacity.clamp(0.1, 1.0),
    );
    notifyListeners();
  }

  void toggleSkiResorts() {
    _skiResortsLayer = _skiResortsLayer.copyWith(
      isVisible: !_skiResortsLayer.isVisible,
    );
    notifyListeners();
  }

  void setSkiResortsOpacity(double opacity) {
    _skiResortsLayer = _skiResortsLayer.copyWith(
      opacity: opacity.clamp(0.15, 1.0),
    );
    notifyListeners();
  }

  void toggleNorthLock() {
    _northLocked = !_northLocked;
    notifyListeners();
  }

  void setNorthLocked(bool value) {
    if (_northLocked == value) return;
    _northLocked = value;
    notifyListeners();
  }

  /// Mémorise le centre courant de la caméra sans déclencher de rebuild UI.
  void updateCameraCenter(double lat, double lng) {
    _cameraLat = lat;
    _cameraLng = lng;
  }

  void selectTrack(Track? track) {
    _activeTrack = track;
    if (track != null) {
      _visibleTrackIds.add(track.id);
    }
    notifyListeners();
  }

  /// Affiche la trace sur la carte et demande un cadrage caméra optimal sur son emprise.
  void focusOnTrack(Track track) {
    _visibleTrackIds.add(track.id);
    _activeTrack = track;
    _focusTrack = track;
    _focusRequestSeq++;
    notifyListeners();
  }

  /// Évite les reconstructions UI si le déplacement est négligeable (< 2 m).
  void updatePosition(ElevationPoint next) {
    final prev = _currentPosition;
    if (prev != null) {
      final moved = GeoUtils.distanceMeters(
        prev.lat,
        prev.lng,
        next.lat,
        next.lng,
      );
      if (moved < 2.0) return;
    }
    _currentPosition = next;
    notifyListeners();
  }
}
