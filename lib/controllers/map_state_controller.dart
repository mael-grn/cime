import 'package:flutter/foundation.dart';
import 'package:cime/enums/layer_type.dart';
import 'package:cime/models/elevation_point.dart';
import 'package:cime/models/map_layer_config.dart';
import 'package:cime/models/track.dart';
import 'package:cime/utils/geo_utils.dart';

/// Contrôleur d'état de la carte : couches IGN, opacité pentes, traces affichées et GPS.
final class MapStateController extends ChangeNotifier {
  LayerType _baseLayer = LayerType.planIgn;
  MapLayerConfig _slopesLayer = const MapLayerConfig(
    type: LayerType.slopes,
    isVisible: true,
    opacity: 0.55,
  );
  MapLayerConfig _winterRoutesLayer = const MapLayerConfig(
    type: LayerType.winterRoutes,
    isVisible: true,
    opacity: 0.9,
  );

  bool _offlineOnly = false;
  bool _northLocked = false;
  ElevationPoint? _currentPosition;
  Track? _activeTrack;
  Track? _focusTrack;
  int _focusRequestSeq = 0;
  final Set<String> _visibleTrackIds = <String>{};

  LayerType get baseLayer => _baseLayer;
  MapLayerConfig get slopesLayer => _slopesLayer;
  MapLayerConfig get winterRoutesLayer => _winterRoutesLayer;
  bool get offlineOnly => _offlineOnly;
  bool get northLocked => _northLocked;
  ElevationPoint? get currentPosition => _currentPosition;
  Track? get activeTrack => _activeTrack;
  Track? get focusTrack => _focusTrack;
  int get focusRequestSeq => _focusRequestSeq;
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

  void setOfflineOnly(bool value) {
    if (_offlineOnly == value) return;
    _offlineOnly = value;
    notifyListeners();
  }

  void toggleNorthLock() {
    _northLocked = !_northLocked;
    notifyListeners();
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
