// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';
import 'package:cime/core/provider/base_tile_coverage_tracker.dart';
import 'package:cime/core/theme/app_colors.dart';
import 'package:cime/enums/layer_type.dart';

/// Cache global du `FragmentProgram` pour éviter toute recompilation GLSL.
abstract final class _MapWavesShaderCache {
  static Future<ui.FragmentProgram?>? _loadFuture;
  static ui.FragmentProgram? _program;

  static ui.FragmentProgram? get program => _program;

  static Future<ui.FragmentProgram?> load() {
    return _loadFuture ??= ui.FragmentProgram.fromAsset(
      'shaders/map_empty_waves.frag',
    ).then<ui.FragmentProgram?>((p) {
      _program = p;
      return p;
    }).catchError((Object _) => null);
  }
}

/// Fond organique « vagues bruitées Material 3 Expressive » qui se propagent
/// uniquement lorsqu'au moins une zone visible à l'écran n'est pas encore chargée.
///
/// Dès que la totalité de l'écran courant est couverte par des tuiles opaques,
/// l'animation s'arrête et le shader est complètement démonté (0 % CPU/GPU).
final class MapEmptyBackdrop extends StatefulWidget {
  const MapEmptyBackdrop({
    super.key,
    this.activeLayer = LayerType.planIgn,
    this.maxNativeZoom = 17,
  });

  final LayerType activeLayer;
  final int maxNativeZoom;

  @override
  State<MapEmptyBackdrop> createState() => _MapEmptyBackdropState();
}

final class _MapEmptyBackdropState extends State<MapEmptyBackdrop>
    with SingleTickerProviderStateMixin {
  static const Duration _fadeSettleGrace = Duration(milliseconds: 180);

  late final AnimationController _phaseCtrl;
  ui.FragmentShader? _shader;
  double _accumulatedPhase = 0.0;
  double _lastTickValue = 0.0;

  LatLng? _lastCameraCenter;
  Offset _parallaxOffset = Offset.zero;

  bool _visible = true;
  Timer? _hideTimer;

  @override
  void initState() {
    super.initState();
    _phaseCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2800),
    )..addListener(_onPhaseTick);

    final cached = _MapWavesShaderCache.program;
    if (cached != null) {
      _shader = cached.fragmentShader();
    } else {
      _MapWavesShaderCache.load().then((program) {
        if (!mounted || program == null) return;
        setState(() {
          _shader?.dispose();
          _shader = program.fragmentShader();
        });
      });
    }

    BaseTileCoverageTracker.instance.addListener(_onCoverageChanged);
  }

  void _onPhaseTick() {
    final current = _phaseCtrl.value;
    var delta = current - _lastTickValue;
    if (delta < 0) delta += 1.0;
    _lastTickValue = current;
    _accumulatedPhase = (_accumulatedPhase + delta * math.pi * 2.0) % 10000.0;
  }

  void _onCoverageChanged() {
    if (mounted) {
      setState(() {});
    }
  }

  void _syncVisibility(bool fullyCovered) {
    if (!fullyCovered) {
      _hideTimer?.cancel();
      _hideTimer = null;
      _visible = true;
      if (!_phaseCtrl.isAnimating) {
        _lastTickValue = _phaseCtrl.value;
        _phaseCtrl.repeat();
      }
      return;
    }

    if (_visible && _hideTimer == null) {
      _hideTimer = Timer(_fadeSettleGrace, () {
        _hideTimer = null;
        if (!mounted) return;
        _phaseCtrl.stop();
        setState(() => _visible = false);
      });
    } else if (!_visible && _phaseCtrl.isAnimating) {
      _phaseCtrl.stop();
    }
  }

  void _updateParallax(MapCamera? camera) {
    if (camera == null) return;
    final prevCenter = _lastCameraCenter;
    final currCenter = camera.center;
    _lastCameraCenter = currCenter;
    if (prevCenter == null || prevCenter == currCenter) return;

    final size = camera.nonRotatedSize;
    final minDim = math.min(size.width, size.height);
    if (minDim <= 1.0) return;

    final prevScreen = camera.latLngToScreenOffset(prevCenter);
    final centerScreen = Offset(size.width * 0.5, size.height * 0.5);
    final screenDelta = prevScreen - centerScreen;
    if (screenDelta.distance > minDim * 1.5) return;

    const parallaxFactor = 0.28;
    _parallaxOffset -= Offset(
      (screenDelta.dx / minDim) * parallaxFactor,
      (screenDelta.dy / minDim) * parallaxFactor,
    );
  }

  @override
  void dispose() {
    _hideTimer?.cancel();
    BaseTileCoverageTracker.instance.removeListener(_onCoverageChanged);
    _phaseCtrl.dispose();
    _shader?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final camera = MapCamera.maybeOf(context);
    final fullyCovered = camera != null &&
        BaseTileCoverageTracker.instance.isViewportFullyCovered(
          layer: widget.activeLayer,
          bounds: camera.visibleBounds,
          cameraZoom: camera.zoom,
          maxNativeZoom: widget.maxNativeZoom,
        );

    _syncVisibility(fullyCovered);
    if (!_visible) {
      return const SizedBox.shrink();
    }

    _updateParallax(camera);

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final colorBase = isDark
        ? AppColors.darkBackground
        : Color.lerp(AppColors.snowWhite, AppColors.iceMistBlue, 0.30) ??
            AppColors.iceMistBlue;
    final colorMid = isDark
        ? Color.lerp(AppColors.darkBackground, AppColors.darkSurface, 0.85) ??
            AppColors.darkSurface
        : AppColors.iceMistBlue;
    final colorAccent = isDark
        ? Color.lerp(AppColors.darkSurface, AppColors.darkAccentBlue, 0.54) ??
            AppColors.darkAccentBlue
        : Color.lerp(AppColors.iceMistBlue, AppColors.glacierBlue, 0.48) ??
            AppColors.glacierBlue;

    final shader = _shader;
    if (shader == null) {
      return SizedBox.expand(
        child: ColoredBox(color: colorBase),
      );
    }

    return SizedBox.expand(
      child: AnimatedBuilder(
        animation: _phaseCtrl,
        builder: (context, _) {
          return CustomPaint(
            painter: _MapWavesShaderPainter(
              shader: shader,
              offset: _parallaxOffset,
              phase: _accumulatedPhase,
              colorBase: colorBase,
              colorMid: colorMid,
              colorAccent: colorAccent,
              grainStrength: isDark ? 0.048 : 0.036,
            ),
          );
        },
      ),
    );
  }
}

final class _MapWavesShaderPainter extends CustomPainter {
  const _MapWavesShaderPainter({
    required this.shader,
    required this.offset,
    required this.phase,
    required this.colorBase,
    required this.colorMid,
    required this.colorAccent,
    required this.grainStrength,
  });

  final ui.FragmentShader shader;
  final Offset offset;
  final double phase;
  final Color colorBase;
  final Color colorMid;
  final Color colorAccent;
  final double grainStrength;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;

    shader
      ..setFloat(0, size.width)
      ..setFloat(1, size.height)
      ..setFloat(2, offset.dx)
      ..setFloat(3, offset.dy)
      ..setFloat(4, phase)
      ..setFloat(5, colorBase.r)
      ..setFloat(6, colorBase.g)
      ..setFloat(7, colorBase.b)
      ..setFloat(8, colorMid.r)
      ..setFloat(9, colorMid.g)
      ..setFloat(10, colorMid.b)
      ..setFloat(11, colorAccent.r)
      ..setFloat(12, colorAccent.g)
      ..setFloat(13, colorAccent.b)
      ..setFloat(14, grainStrength);

    canvas.drawRect(
      Offset.zero & size,
      Paint()..shader = shader,
    );
  }

  @override
  bool shouldRepaint(covariant _MapWavesShaderPainter oldDelegate) {
    return oldDelegate.offset != offset ||
        oldDelegate.phase != phase ||
        oldDelegate.colorBase != colorBase ||
        oldDelegate.colorMid != colorMid ||
        oldDelegate.colorAccent != colorAccent ||
        oldDelegate.grainStrength != grainStrength;
  }
}
