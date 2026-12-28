// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'dart:ui' as ui;
import 'package:material_ui/material_ui.dart';
import 'package:cime/core/theme/app_colors.dart';
import 'package:cime/widgets/generic/frosted_glass_surface.dart';

/// Repère cartographique personnalisé en forme d'étiquette-pilule pointée vers le bas :
/// - Contient directement le nom du point (ou une pastille compacte si [label] est vide)
/// - La pointe inférieure se pose exactement sur la coordonnée géographique (`Alignment.topCenter`)
/// - Bleu alpin de l'app avec léger relief bombé, grain bruité GPU partagé et halo discret.
final class SavedPointPin extends StatefulWidget {
  const SavedPointPin({
    super.key,
    this.label = '',
  });

  final String label;

  @override
  State<SavedPointPin> createState() => _SavedPointPinState();
}

final class _SavedPointPinState extends State<SavedPointPin> {
  static const double _pointerHeight = 8.0;
  static const double _pointerWidth = 14.0;

  ui.ImageShader? _noiseShader;

  @override
  void initState() {
    super.initState();
    final cached = NoiseTextureCache.shader;
    if (cached != null) {
      _noiseShader = cached;
    } else {
      NoiseTextureCache.load().then((_) {
        if (mounted) {
          setState(() => _noiseShader = NoiseTextureCache.shader);
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final hasLabel = widget.label.trim().isNotEmpty;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return CustomPaint(
      painter: _PointTagPinPainter(
        noiseShader: _noiseShader,
        pointerWidth: _pointerWidth,
        pointerHeight: _pointerHeight,
        isDark: isDark,
      ),
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          hasLabel ? 11 : 9,
          6,
          hasLabel ? 11 : 9,
          6 + _pointerHeight,
        ),
        child: hasLabel
            ? ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 118),
                child: Text(
                  widget.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    letterSpacing: -0.15,
                    height: 1.15,
                    color: AppColors.pureWhite,
                  ),
                ),
              )
            : Container(
                width: 8,
                height: 8,
                decoration: const BoxDecoration(
                  color: AppColors.pureWhite,
                  shape: BoxShape.circle,
                ),
              ),
      ),
    );
  }
}

final class _PointTagPinPainter extends CustomPainter {
  _PointTagPinPainter({
    required this.noiseShader,
    required this.pointerWidth,
    required this.pointerHeight,
    required this.isDark,
  }) : paletteVersion = AppColors.paletteVersion;

  final ui.ImageShader? noiseShader;
  final double pointerWidth;
  final double pointerHeight;
  final bool isDark;
  final int paletteVersion;

  Path _buildTagPath(Size size) {
    final bodyHeight = (size.height - pointerHeight).clamp(16.0, size.height);
    final r = (bodyHeight * 0.5).clamp(8.0, 18.0);
    final cx = size.width * 0.5;
    final halfBase = (pointerWidth * 0.5).clamp(4.0, (size.width * 0.5) - r + 2);
    final tipY = size.height;

    return Path()
      ..moveTo(r, 0)
      ..lineTo(size.width - r, 0)
      ..arcToPoint(
        Offset(size.width, r),
        radius: Radius.circular(r),
      )
      ..lineTo(size.width, bodyHeight - r)
      ..arcToPoint(
        Offset(size.width - r, bodyHeight),
        radius: Radius.circular(r),
      )
      ..lineTo(cx + halfBase, bodyHeight)
      ..quadraticBezierTo(
        cx + halfBase * 0.42,
        bodyHeight + pointerHeight * 0.15,
        cx + 1.2,
        tipY - 1.2,
      )
      ..quadraticBezierTo(
        cx,
        tipY,
        cx - 1.2,
        tipY - 1.2,
      )
      ..quadraticBezierTo(
        cx - halfBase * 0.42,
        bodyHeight + pointerHeight * 0.15,
        cx - halfBase,
        bodyHeight,
      )
      ..lineTo(r, bodyHeight)
      ..arcToPoint(
        Offset(0, bodyHeight - r),
        radius: Radius.circular(r),
      )
      ..lineTo(0, r)
      ..arcToPoint(
        Offset(r, 0),
        radius: Radius.circular(r),
      )
      ..close();
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final rect = Offset.zero & size;
    final tagPath = _buildTagPath(size);

    // 1. Ombre douce sous l'étiquette
    canvas.drawShadow(tagPath, AppColors.obsidianBlack.withAlpha(0x55), 4.0, false);

    // 2. Fin halo blanc discret pour détacher du fond IGN/Satellite
    canvas.drawPath(
      tagPath,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0
        ..color = AppColors.pureWhite.withAlpha(0xD8),
    );

    // 3. Fond bleu alpin avec dégradé de relief bombé
    canvas.drawPath(
      tagPath,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          stops: const <double>[0.0, 0.5, 1.0],
          colors: isDark
              ? <Color>[
                  AppColors.darkAccentBlueTop,
                  AppColors.darkAccentBlue,
                  AppColors.darkAccentBlueBottom,
                ]
              : <Color>[
                  AppColors.cobaltReliefTop,
                  AppColors.electricCobalt,
                  AppColors.cobaltReliefBottom,
                ],
        ).createShader(rect),
    );

    // 4. Grain bruité fin (shader GPU partagé)
    final shader = noiseShader;
    if (shader != null) {
      canvas.save();
      canvas.clipPath(tagPath);
      canvas.drawRect(
        rect,
        Paint()
          ..shader = shader
          ..color = AppColors.pureWhite.withAlpha(0x16)
          ..blendMode = BlendMode.srcOver,
      );
      canvas.restore();
    }

    // 5. Biseau lumineux intérieur pour le relief
    canvas.save();
    canvas.clipPath(tagPath);
    canvas.drawPath(
      tagPath,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          stops: const <double>[0.0, 0.45, 1.0],
          colors: <Color>[
            AppColors.pureWhite.withAlpha(0x88),
            AppColors.pureWhite.withAlpha(0x00),
            AppColors.deepBlueReliefBottom.withAlpha(0x36),
          ],
        ).createShader(rect),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _PointTagPinPainter oldDelegate) {
    return oldDelegate.noiseShader != noiseShader ||
        oldDelegate.isDark != isDark ||
        oldDelegate.paletteVersion != paletteVersion;
  }
}
