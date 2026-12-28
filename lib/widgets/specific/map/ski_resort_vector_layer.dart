// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'package:flutter_map/flutter_map.dart';
import 'package:material_ui/material_ui.dart';
import 'package:cime/models/ski_feature.dart';
import 'package:cime/services/ski_resort_service.dart';
import 'package:cime/utils/ski_hit_test.dart';
import 'package:cime/widgets/specific/map/ski_resort_canvas_painter.dart';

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

  /// En dessous de ce zoom, seules les bulles de nom de station sont affichées.
  static const double minDetailZoom = 11.8;

  /// À partir de ce zoom, affichage complet (toutes pistes + téléskis + lissage + chevrons).
  static const double fullDetailZoom = 13.0;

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

  SkiResortData _filterForLod(SkiResortData raw, int lodTier) {
    if (lodTier >= 2) return raw;

    // Palier intermédiaire (11.8 <= zoom < 13.0) : conserve les surfaces damées
    // et les pistes principales + remontées structurantes pour conserver 60/120 FPS.
    final majorPistes = <SkiPiste>[
      for (final p in raw.pistes)
        if ((p.isArea && p.lengthMeters >= 350.0) ||
            (!p.isArea && p.lengthMeters >= 450.0))
          p,
    ];
    if (majorPistes.length > 180) {
      majorPistes.sort((a, b) => b.lengthMeters.compareTo(a.lengthMeters));
      majorPistes.removeRange(180, majorPistes.length);
    }

    final majorLifts = <SkiLift>[
      for (final l in raw.lifts)
        if (l.type == SkiLiftType.cableCar ||
            l.type == SkiLiftType.gondola ||
            l.type == SkiLiftType.chairLift)
          l,
    ];
    if (majorLifts.length > 90) {
      majorLifts.removeRange(90, majorLifts.length);
    }

    return SkiResortData(pistes: majorPistes, lifts: majorLifts);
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
        if (progress <= 0.001 ||
            widget.index.isEmpty ||
            zoom < SkiResortVectorLayer.minDetailZoom) {
          return const SizedBox.shrink();
        }

        final lodTier = zoom >= SkiResortVectorLayer.fullDetailZoom ? 2 : 1;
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

        final lodData = _filterForLod(_cachedQueryData, lodTier);
        if (lodData.pistes.isEmpty && lodData.lifts.isEmpty) {
          return const SizedBox.shrink();
        }

        CachedSkiScene? scene = _cachedScene;
        if (progress >= 0.999 &&
            (scene == null ||
                !scene.isReusableFor(
                  cellSignature: sig,
                  currentZoom: zoom,
                  currentLodTier: lodTier,
                  excludedPiste: excludedPisteId,
                  excludedLift: excludedLiftId,
                ))) {
          scene = buildCachedSkiScene(
            camera: camera,
            pistes: lodData.pistes,
            lifts: lodData.lifts,
            cellKeySignature: sig,
            lodTier: lodTier,
            smoothCurves: lodTier >= 2,
            includeLiftChevrons: lodTier >= 2,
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
                pistes: lodData.pistes,
                lifts: lodData.lifts,
                cachedScene: scene,
                pisteOpacity: widget.opacity.clamp(0.0, 1.0),
                progress: progress,
                isDark: isDark,
                showLiftBadges: lodTier >= 2,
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
