// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';
import 'package:cime/core/theme/app_colors.dart';
import 'package:cime/enums/snow_quality.dart';

/// Cache global du `FragmentProgram` pour les formes bruitées de la Boussole à puff.
abstract final class _PuffWavesShaderCache {
  static Future<ui.FragmentProgram?>? _loadFuture;
  static ui.FragmentProgram? _program;

  static ui.FragmentProgram? get program => _program;

  static Future<ui.FragmentProgram?> load() {
    return _loadFuture ??= ui.FragmentProgram.fromAsset(
      'shaders/puff_snow_waves.frag',
    ).then<ui.FragmentProgram?>((p) {
      _program = p;
      return p;
    }).catchError((Object _) => null);
  }
}

/// Paramètres visuels interpolés de la forme M3 Expressive.
final class _SnowBlobVisual {
  const _SnowBlobVisual({
    required this.baseColor,
    required this.midColor,
    required this.accentColor,
    required this.targetPos,
    required this.speed,
    required this.zoneSize,
    required this.turbulence,
    required this.presence,
    required this.grain,
  });

  final Color baseColor;
  final Color midColor;
  final Color accentColor;
  final Offset targetPos;
  final double speed;
  final double zoneSize;
  final double turbulence;
  final double presence;
  final double grain;

  static _SnowBlobVisual lerp(
    _SnowBlobVisual a,
    _SnowBlobVisual b,
    double t,
  ) {
    return _SnowBlobVisual(
      baseColor: Color.lerp(a.baseColor, b.baseColor, t) ?? b.baseColor,
      midColor: Color.lerp(a.midColor, b.midColor, t) ?? b.midColor,
      accentColor: Color.lerp(a.accentColor, b.accentColor, t) ?? b.accentColor,
      targetPos: Offset.lerp(a.targetPos, b.targetPos, t) ?? b.targetPos,
      speed: a.speed + (b.speed - a.speed) * t,
      zoneSize: a.zoneSize + (b.zoneSize - a.zoneSize) * t,
      turbulence: a.turbulence + (b.turbulence - a.turbulence) * t,
      presence: a.presence + (b.presence - a.presence) * t,
      grain: a.grain + (b.grain - a.grain) * t,
    );
  }

  static _SnowBlobVisual forState({
    required SnowQuality? quality,
    required bool hasChange,
    required bool isHighRisk,
    required bool isLoading,
    required double zoneSize,
    required double? guideRelativeAngleRad,
    required bool isDark,
  }) {
    final bg = AppColors.scaffoldBg(isDark);

    // Position cible :
    // - Si changement dans l'axe (< 5 km) ou risque 4/5 : se déplace en HAUT.
    // - Sinon, si une zone différente existe dans une autre direction : orbite
    //   dans cette direction exacte pour guider l'utilisateur.
    // - Sinon : reste calme au centre.
    final Offset targetPos;
    if ((hasChange || isHighRisk) && !isLoading) {
      targetPos = const Offset(0.0, -0.36);
    } else if (!isLoading && guideRelativeAngleRad != null) {
      targetPos = Offset(
        math.sin(guideRelativeAngleRad) * 0.34,
        -math.cos(guideRelativeAngleRad) * 0.40,
      );
    } else {
      targetPos = const Offset(0.0, 0.04);
    }

    if (isLoading || (!isHighRisk && quality == null)) {
      final mid = isDark
          ? Color.lerp(bg, AppColors.darkSurface, 0.85) ?? AppColors.darkSurface
          : Color.lerp(bg, AppColors.iceMistBlue, 0.60) ?? AppColors.iceMistBlue;
      final accent = isDark
          ? Color.lerp(bg, AppColors.darkAccentBlue, 0.45) ??
              AppColors.darkAccentBlue
          : Color.lerp(bg, AppColors.glacierBlue, 0.36) ??
              AppColors.glacierBlue;
      return _SnowBlobVisual(
        baseColor: bg,
        midColor: mid,
        accentColor: accent,
        targetPos: targetPos,
        speed: isLoading ? 1.25 : 0.48,
        zoneSize: 0.32,
        turbulence: 0.90,
        presence: isLoading ? 0.58 : 0.42,
        grain: isDark ? 0.052 : 0.040,
      );
    }

    final (Color baseTint, double speed, double turb, double grainBoost) =
        switch (quality) {
      SnowQuality.powder => (AppColors.snowQualityPowder, 1.55, 1.45, 0.010),
      SnowQuality.settled => (AppColors.snowQualitySettled, 1.05, 1.10, 0.004),
      SnowQuality.windPacked => (
          AppColors.snowQualityPacked,
          1.95,
          1.35,
          0.012,
        ),
      SnowQuality.hardFrozen => (
          AppColors.snowQualityHardFrozen,
          0.75,
          0.80,
          0.006,
        ),
      SnowQuality.crust => (AppColors.snowQualityCrust, 0.90, 1.05, 0.010),
      SnowQuality.springCorn => (
          AppColors.snowQualitySpring,
          1.20,
          1.28,
          0.005,
        ),
      SnowQuality.wet => (AppColors.snowQualityWet, 0.80, 1.35, 0.008),
      SnowQuality.bare || null => (const Color(0xFF9CA3AF), 0.75, 0.95, 0.006),
    };

    // En risque avalanche 4/5, la zone passe intégralement en rouge danger alpin.
    final tint = isHighRisk ? AppColors.dangerRed : baseTint;

    final baseColor = isDark
        ? Color.lerp(AppColors.obsidianBlack, tint, 0.10) ??
            AppColors.obsidianBlack
        : Color.lerp(AppColors.snowWhite, tint, 0.08) ?? AppColors.snowWhite;
    final midColor = isDark
        ? Color.lerp(AppColors.obsidianBlack, tint, 0.40) ?? tint
        : Color.lerp(AppColors.pureWhite, tint, 0.42) ?? tint;
    final accentColor = isDark
        ? Color.lerp(AppColors.obsidianBlack, tint, 0.66) ?? tint
        : Color.lerp(AppColors.pureWhite, tint, 0.68) ?? tint;

    return _SnowBlobVisual(
      baseColor: baseColor,
      midColor: midColor,
      accentColor: accentColor,
      targetPos: targetPos,
      speed: (hasChange || isHighRisk) ? speed : speed * 0.65,
      zoneSize: (isHighRisk ? math.max(zoneSize, 0.48) : zoneSize)
          .clamp(0.0, 1.0),
      turbulence: turb,
      presence: (hasChange || isHighRisk) ? 1.0 : 0.62,
      grain: (isDark ? 0.056 : 0.044) + grainBoost,
    );
  }
}

/// Fond shader Material 3 Expressive :
/// - Une forme organique bruitée qui se déplace vers le haut lorsqu'un changement
///   de neige est détecté à moins de 5 km, ou dans la direction de la zone la
///   plus proche sinon
/// - Sa taille reflète directement l'étendue de la zone de neige détectée.
final class PuffSnowWaveBackdrop extends StatefulWidget {
  const PuffSnowWaveBackdrop({
    super.key,
    required this.quality,
    required this.hasChange,
    required this.isLoading,
    required this.zoneSize,
    this.isHighRisk = false,
    this.guideRelativeAngleRad,
  });

  final SnowQuality? quality;
  final bool hasChange;
  final bool isLoading;
  final bool isHighRisk;

  /// Étendue normalisée de la zone de neige dans `[0.0 .. 1.0]`.
  final double zoneSize;

  /// Angle relatif (radians, 0 = devant/haut) vers la zone différente la plus
  /// proche lorsqu'il n'y a pas de changement dans l'axe courant.
  final double? guideRelativeAngleRad;

  @override
  State<PuffSnowWaveBackdrop> createState() => _PuffSnowWaveBackdropState();
}

final class _PuffSnowWaveBackdropState extends State<PuffSnowWaveBackdrop>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  ui.FragmentShader? _shader;

  Duration _lastElapsed = Duration.zero;
  double _phase = 0.0;
  double _smoothDirRad = 0.0;
  _SnowBlobVisual? _currentVisual;
  _SnowBlobVisual? _targetVisual;

  @override
  void initState() {
    super.initState();
    _smoothDirRad = widget.hasChange ? 0.0 : (widget.guideRelativeAngleRad ?? 0.0);

    final cached = _PuffWavesShaderCache.program;
    if (cached != null) {
      _shader = cached.fragmentShader();
    } else {
      _PuffWavesShaderCache.load().then((program) {
        if (!mounted || program == null) return;
        setState(() {
          _shader?.dispose();
          _shader = program.fragmentShader();
        });
      });
    }

    _ticker = createTicker(_onTick)..start();
  }

  void _onTick(Duration elapsed) {
    final dt = ((elapsed - _lastElapsed).inMicroseconds / 1000000.0)
        .clamp(0.0, 0.05);
    _lastElapsed = elapsed;

    final target = _targetVisual;
    if (target != null) {
      final current = _currentVisual ?? target;
      final lerpFactor = (dt * 4.8).clamp(0.0, 1.0);
      _currentVisual = _SnowBlobVisual.lerp(current, target, lerpFactor);
      _phase = (_phase + dt * (_currentVisual?.speed ?? 1.0)) % 10000.0;
    }

    final targetDir =
        widget.hasChange ? 0.0 : (widget.guideRelativeAngleRad ?? 0.0);
    // Interpolation angulaire par le plus court chemin.
    final rawDiff = targetDir - _smoothDirRad;
    final shortestDiff =
        ((rawDiff + math.pi) % (math.pi * 2.0)) - math.pi;
    _smoothDirRad += shortestDiff * (dt * 6.5).clamp(0.0, 1.0);

    if (mounted) {
      setState(() {});
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    _shader?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final target = _SnowBlobVisual.forState(
      quality: widget.quality,
      hasChange: widget.hasChange,
      isHighRisk: widget.isHighRisk,
      isLoading: widget.isLoading,
      zoneSize: widget.zoneSize,
      guideRelativeAngleRad: widget.guideRelativeAngleRad,
      isDark: isDark,
    );
    _targetVisual = target;
    final visual = _currentVisual ?? target;
    _currentVisual ??= target;

    final shader = _shader;
    if (shader == null) {
      return SizedBox.expand(
        child: ColoredBox(color: visual.baseColor),
      );
    }

    return SizedBox.expand(
      child: CustomPaint(
        painter: _PuffSnowWavePainter(
          shader: shader,
          phase: _phase,
          dirRad: _smoothDirRad,
          visual: visual,
        ),
      ),
    );
  }
}

final class _PuffSnowWavePainter extends CustomPainter {
  const _PuffSnowWavePainter({
    required this.shader,
    required this.phase,
    required this.dirRad,
    required this.visual,
  });

  final ui.FragmentShader shader;
  final double phase;
  final double dirRad;
  final _SnowBlobVisual visual;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;

    shader
      ..setFloat(0, size.width)
      ..setFloat(1, size.height)
      ..setFloat(2, phase)
      ..setFloat(3, visual.targetPos.dx)
      ..setFloat(4, visual.targetPos.dy)
      ..setFloat(5, dirRad)
      ..setFloat(6, visual.zoneSize)
      ..setFloat(7, visual.turbulence)
      ..setFloat(8, visual.presence)
      ..setFloat(9, visual.grain)
      ..setFloat(10, visual.baseColor.r)
      ..setFloat(11, visual.baseColor.g)
      ..setFloat(12, visual.baseColor.b)
      ..setFloat(13, visual.midColor.r)
      ..setFloat(14, visual.midColor.g)
      ..setFloat(15, visual.midColor.b)
      ..setFloat(16, visual.accentColor.r)
      ..setFloat(17, visual.accentColor.g)
      ..setFloat(18, visual.accentColor.b);

    canvas.drawRect(
      Offset.zero & size,
      Paint()..shader = shader,
    );
  }

  @override
  bool shouldRepaint(covariant _PuffSnowWavePainter oldDelegate) => true;
}
