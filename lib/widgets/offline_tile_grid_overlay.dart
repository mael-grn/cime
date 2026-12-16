import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/scheduler.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:material_ui/material_ui.dart';
import 'package:cime/controllers/offline_grid_controller.dart';
import 'package:cime/core/theme/app_colors.dart';
import 'package:cime/models/grid_sector.dart';
import 'package:cime/widgets/frosted_glass_surface.dart';
import 'package:cime/widgets/offline_tile_grid_painter.dart';

/// Couche de quadrillage hors-ligne simple sur `FlutterMap` :
/// anime proprement les transitions de couleur et le remplissage par case.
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
  static const Color _unselectedColor = AppColors.offlineUnselected;
  static const Color _downloadedColor = AppColors.offlineDownloaded;
  static const Color _pendingAddColor = AppColors.offlinePendingAdd;
  static const Color _pendingRemoveColor = AppColors.offlinePendingRemove;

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

    final color = switch (state) {
      GridSectorState.unselected => _unselectedColor,
      GridSectorState.downloaded => _downloadedColor,
      GridSectorState.pendingAdd => _pendingAddColor,
      GridSectorState.pendingRemove => _pendingRemoveColor,
    };
    final noise = state == GridSectorState.pendingAdd ? 0.14 : 0.0;

    return TileVisualState(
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

    final step = 1.0 - math.exp(-dt * 12.0);
    var anyMoving = false;

    final targetOpacity = widget.isVisible ? 1.0 : 0.0;
    final nextOpacity =
        ui.lerpDouble(_overlayOpacity, targetOpacity, step) ?? targetOpacity;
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
          noiseImage: _noiseImage,
          overlayOpacity: _overlayOpacity,
        ),
      ),
    );
  }
}
