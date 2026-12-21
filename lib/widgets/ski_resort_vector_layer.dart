import 'package:flutter_map/flutter_map.dart';
import 'package:material_ui/material_ui.dart';
import 'package:cime/models/ski_feature.dart';
import 'package:cime/services/ski_resort_service.dart';
import 'package:cime/utils/ski_hit_test.dart';
import 'package:cime/widgets/ski_resort_canvas_painter.dart';

/// Couche vectorielle 120 FPS des pistes et remontées mécaniques :
/// - Met en cache la requête spatiale par cellules `0.1°` et la scène GPU
///   [CachedSkiScene] pour un pan/zoom/rotation sans aucun recalcul par frame.
/// - Anime l'apparition/disparition par onde de propagation.
/// - Surélève avec transition douce la piste ou remontée touchée/sélectionnée.
final class SkiResortVectorLayer extends StatefulWidget {
  const SkiResortVectorLayer({
    super.key,
    required this.visible,
    required this.opacity,
    required this.index,
    this.highlightedHit,
  });

  final bool visible;
  final double opacity;
  final SkiResortIndex index;
  final SkiHitResult? highlightedHit;

  @override
  State<SkiResortVectorLayer> createState() => _SkiResortVectorLayerState();
}

final class _SkiResortVectorLayerState extends State<SkiResortVectorLayer>
    with TickerProviderStateMixin {
  late final AnimationController _controller;
  late final AnimationController _highlightController;

  int? _lastCellSignature;
  SkiResortIndex? _lastIndex;
  SkiResortData _cachedQueryData = SkiResortData.empty;
  CachedSkiScene? _cachedScene;
  SkiHitResult? _renderedHighlight;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 950),
      reverseDuration: const Duration(milliseconds: 550),
      value: (widget.visible && !widget.index.isEmpty) ? 1.0 : 0.0,
    );
    _highlightController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 220),
      reverseDuration: const Duration(milliseconds: 190),
      value: widget.highlightedHit != null ? 1.0 : 0.0,
    );
    _renderedHighlight = widget.highlightedHit;
  }

  @override
  void didUpdateWidget(SkiResortVectorLayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.index != oldWidget.index) {
      _lastCellSignature = null;
      _cachedScene = null;
    }
    final shouldShow = widget.visible && !widget.index.isEmpty;
    final wasShowing = oldWidget.visible && !oldWidget.index.isEmpty;
    if (shouldShow && !wasShowing) {
      _controller.forward(from: _controller.value == 1.0 ? 0.0 : null);
    } else if (!shouldShow && wasShowing) {
      _controller.reverse();
    }

    final nextHit = widget.highlightedHit;
    if (nextHit != oldWidget.highlightedHit) {
      if (nextHit != null) {
        _renderedHighlight = nextHit;
        _highlightController.forward(from: 0.0);
      } else {
        _highlightController.reverse();
      }
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    _highlightController.dispose();
    super.dispose();
  }

  int _cellRangeSignature(LatLngBounds bounds) {
    const cell = SkiResortIndex.cellSizeDeg;
    final sIdx = (bounds.south / cell).floor();
    final wIdx = (bounds.west / cell).floor();
    final nIdx = (bounds.north / cell).floor();
    final eIdx = (bounds.east / cell).floor();
    return Object.hash(sIdx, wIdx, nIdx, eIdx);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final camera = MapCamera.of(context);
    final zoom = camera.zoom;
    final bounds = camera.visibleBounds;

    return AnimatedBuilder(
      animation: Listenable.merge(<Listenable>[_controller, _highlightController]),
      builder: (context, _) {
        final progress = _controller.value;
        if (progress <= 0.001 || widget.index.isEmpty || zoom < 10.5) {
          return const SizedBox.shrink();
        }

        final sig = _cellRangeSignature(bounds);
        if (_lastCellSignature != sig || _lastIndex != widget.index) {
          final latPad = (bounds.north - bounds.south) * 0.25 + 0.02;
          final lonPad = (bounds.east - bounds.west) * 0.25 + 0.02;
          _cachedQueryData = widget.index.queryBounds(
            south: bounds.south - latPad,
            west: bounds.west - lonPad,
            north: bounds.north + latPad,
            east: bounds.east + lonPad,
          );
          _lastCellSignature = sig;
          _lastIndex = widget.index;
          _cachedScene = null;
        }

        if (_cachedQueryData.pistes.isEmpty && _cachedQueryData.lifts.isEmpty) {
          return const SizedBox.shrink();
        }

        final activeHighlight =
            _highlightController.value > 0.001 ? _renderedHighlight : null;
        final int? excludedPisteId = switch (activeHighlight) {
          SkiPisteHit(:final piste) => piste.id,
          _ => null,
        };
        final int? excludedLiftId = switch (activeHighlight) {
          SkiLiftHit(:final lift) => lift.id,
          _ => null,
        };

        CachedSkiScene? scene = _cachedScene;
        if (progress >= 0.999 &&
            (scene == null ||
                !scene.isReusableFor(
                  cellSignature: sig,
                  currentZoom: zoom,
                  excludedPiste: excludedPisteId,
                  excludedLift: excludedLiftId,
                ))) {
          scene = buildCachedSkiScene(
            camera: camera,
            pistes: _cachedQueryData.pistes,
            lifts: _cachedQueryData.lifts,
            cellKeySignature: sig,
            excludedPisteId: excludedPisteId,
            excludedLiftId: excludedLiftId,
          );
          _cachedScene = scene;
        }

        return IgnorePointer(
          child: RepaintBoundary(
            child: CustomPaint(
              size: Size.infinite,
              painter: SkiResortCanvasPainter(
                camera: camera,
                pistes: _cachedQueryData.pistes,
                lifts: _cachedQueryData.lifts,
                cachedScene: scene,
                pisteOpacity: widget.opacity.clamp(0.0, 1.0),
                progress: progress,
                isDark: isDark,
                showLiftBadges: zoom >= 12.6,
                highlightedHit: _renderedHighlight,
                highlightProgress: _highlightController.value,
              ),
            ),
          ),
        );
      },
    );
  }
}
