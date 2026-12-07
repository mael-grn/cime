import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/scheduler.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:material_ui/material_ui.dart';
import 'package:cime/controllers/offline_grid_controller.dart';
import 'package:cime/models/grid_sector.dart';
import 'package:cime/widgets/frosted_glass_surface.dart';
import 'package:cime/widgets/offline_tile_grid_painter.dart';

/// Couche interactive de quadrillage hors-ligne affichée sur `FlutterMap`.
/// Gère l'animation fluide de morphisme (fusion / détachement / couleur / bruit)
/// pour chaque tuile visible via un `Ticker` automatiquement mis en veille au repos.
final class OfflineTileGridOverlay extends StatefulWidget {
  const OfflineTileGridOverlay({
    super.key,
    required this.controller,
    required this.isVisible,
  });

  final OfflineGridController controller;
  final bool isVisible;

  @override
  State<OfflineTileGridOverlay> createState() => _OfflineTileGridOverlayState();
}

final class _OfflineTileGridOverlayState extends State<OfflineTileGridOverlay>
    with SingleTickerProviderStateMixin {
  // Couleurs semi-transparentes laissant clairement voir le fond IGN en dessous
  static const Color _unselectedColor = Color(0x4864748B);
  static const Color _downloadedColor = Color(0x7011326E);
  static const Color _pendingAddColor = Color(0x5C85C7FF);
  static const Color _pendingRemoveColor = Color(0x5EEF4444);

  final Map<GridSector, TileVisualState> _visuals =
      <GridSector, TileVisualState>{};
  late final Ticker _ticker;
  Duration _lastElapsed = Duration.zero;
  double _overlayOpacity = 0.0;
  ui.Image? _noiseImage;

  @override
  void initState() {
    super.initState();
    _overlayOpacity = widget.isVisible ? 1.0 : 0.0;
    _ticker = createTicker(_onTick);
    widget.controller.addListener(_ensureTicking);

    final cached = NoiseTextureCache.cached;
    if (cached != null) {
      _noiseImage = cached;
    } else {
      NoiseTextureCache.load().then((img) {
        if (mounted) setState(() => _noiseImage = img);
      });
    }
  }

  @override
  void didUpdateWidget(covariant OfflineTileGridOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_ensureTicking);
      widget.controller.addListener(_ensureTicking);
    }
    if (oldWidget.isVisible != widget.isVisible) {
      _ensureTicking();
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_ensureTicking);
    _ticker.dispose();
    super.dispose();
  }

  void _ensureTicking() {
    if (!_ticker.isActive && mounted) {
      _lastElapsed = Duration.zero;
      _ticker.start();
    }
  }

  TileVisualState _targetFor(GridSector sector) {
    final ctrl = widget.controller;
    final state = ctrl.stateOf(sector);
    final joined = ctrl.isJoined(sector);

    final color = switch (state) {
      GridSectorState.unselected => _unselectedColor,
      GridSectorState.downloaded => _downloadedColor,
      GridSectorState.pendingAdd => _pendingAddColor,
      GridSectorState.pendingRemove => _pendingRemoveColor,
    };
    final noise = switch (state) {
      GridSectorState.pendingAdd => 0.14,
      GridSectorState.downloaded => 0.0,
      GridSectorState.unselected => 0.0,
      GridSectorState.pendingRemove => 0.0,
    };

    final nJoined = joined && ctrl.isJoined(sector.north);
    final sJoined = joined && ctrl.isJoined(sector.south);
    final wJoined = joined && ctrl.isJoined(sector.west);
    final eJoined = joined && ctrl.isJoined(sector.east);

    return TileVisualState(
      join: joined ? 1.0 : 0.0,
      nJoin: nJoined ? 1.0 : 0.0,
      sJoin: sJoined ? 1.0 : 0.0,
      wJoin: wJoined ? 1.0 : 0.0,
      eJoin: eJoined ? 1.0 : 0.0,
      nwNotch: nJoined && wJoined && !ctrl.isJoined(sector.north.west)
          ? 1.0
          : 0.0,
      neNotch: nJoined && eJoined && !ctrl.isJoined(sector.north.east)
          ? 1.0
          : 0.0,
      seNotch: sJoined && eJoined && !ctrl.isJoined(sector.south.east)
          ? 1.0
          : 0.0,
      swNotch: sJoined && wJoined && !ctrl.isJoined(sector.south.west)
          ? 1.0
          : 0.0,
      color: color,
      noise: noise,
      fillProgress: ctrl.sectorDownloadProgress(sector),
    );
  }

  void _onTick(Duration elapsed) {
    final dt = _lastElapsed == Duration.zero
        ? 0.016
        : ((elapsed - _lastElapsed).inMicroseconds / 1000000.0)
            .clamp(0.001, 0.05);
    _lastElapsed = elapsed;

    // Facteur exponentiel fluide indépendant du taux de rafraîchissement
    final step = 1.0 - math.exp(-dt * 11.5);
    var anyMoving = false;

    final targetOpacity = widget.isVisible ? 1.0 : 0.0;
    final nextOpacity = ui.lerpDouble(_overlayOpacity, targetOpacity, step) ??
        targetOpacity;
    if ((nextOpacity - targetOpacity).abs() > 0.004) {
      _overlayOpacity = nextOpacity;
      anyMoving = true;
    } else {
      _overlayOpacity = targetOpacity;
    }

    for (final entry in _visuals.entries) {
      final curr = entry.value;
      final target = _targetFor(entry.key);
      if (_stepVisual(curr, target, step)) {
        anyMoving = true;
      }
    }

    setState(() {});
    if (!anyMoving) {
      _ticker.stop();
    }
  }

  bool _stepVisual(TileVisualState c, TileVisualState t, double step) {
    var moving = false;

    double move(double a, double b) {
      final next = ui.lerpDouble(a, b, step) ?? b;
      if ((next - b).abs() > 0.004) {
        moving = true;
        return next;
      }
      return b;
    }

    c.join = move(c.join, t.join);
    c.nJoin = move(c.nJoin, t.nJoin);
    c.sJoin = move(c.sJoin, t.sJoin);
    c.wJoin = move(c.wJoin, t.wJoin);
    c.eJoin = move(c.eJoin, t.eJoin);
    c.nwNotch = move(c.nwNotch, t.nwNotch);
    c.neNotch = move(c.neNotch, t.neNotch);
    c.seNotch = move(c.seNotch, t.seNotch);
    c.swNotch = move(c.swNotch, t.swNotch);
    c.noise = move(c.noise, t.noise);
    c.fillProgress = move(c.fillProgress, t.fillProgress);

    final nextColor = Color.lerp(c.color, t.color, step) ?? t.color;
    if (nextColor != t.color) {
      moving = true;
    }
    c.color = nextColor;
    return moving;
  }

  List<GridSector> _computeVisibleSectors(MapCamera camera) {
    final bounds = camera.visibleBounds;
    final nw = GridSector.fromLatLng(bounds.northWest);
    final se = GridSector.fromLatLng(bounds.southEast);
    final minX = math.min(nw.x, se.x) - 1;
    final maxX = math.max(nw.x, se.x) + 1;
    final minY = math.min(nw.y, se.y) - 1;
    final maxY = math.max(nw.y, se.y) + 1;

    // Limite de sécurité si l'utilisateur dézoome très loin (évite > 400 tuiles)
    if ((maxX - minX + 1) * (maxY - minY + 1) > 400) {
      return const <GridSector>[];
    }

    final sectors = <GridSector>[];
    for (var x = minX; x <= maxX; x++) {
      for (var y = minY; y <= maxY; y++) {
        final s = GridSector(x: x, y: y);
        sectors.add(s);
        _visuals.putIfAbsent(s, () => _targetFor(s));
      }
    }
    return sectors;
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.isVisible && _overlayOpacity <= 0.005) {
      return const SizedBox.shrink();
    }

    final camera = MapCamera.of(context);
    final sectors = _computeVisibleSectors(camera);

    return IgnorePointer(
      child: CustomPaint(
        size: Size.infinite,
        painter: OfflineTileGridPainter(
          camera: camera,
          visibleSectors: sectors,
          visuals: _visuals,
          controller: widget.controller,
          noiseImage: _noiseImage,
          overlayOpacity: _overlayOpacity,
        ),
      ),
    );
  }
}
