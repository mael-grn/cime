import 'dart:ui' as ui;
import 'package:material_ui/material_ui.dart';
import 'package:cime/core/theme/app_colors.dart';
import 'package:cime/core/theme/app_dimensions.dart';
import 'package:cime/widgets/cime_press_darken.dart';
import 'package:cime/widgets/deep_blue_relief.dart';
import 'package:cime/widgets/frosted_glass_surface.dart';

/// Variantes visuelles du bouton pilule unifié de Cîme.
enum CimeButtonVariant {
  /// Action principale bleu nuit profond avec relief.
  primary,

  /// Action secondaire (ex. Annuler, actions secondaires) gris-glacier bruité avec relief.
  secondary,

  /// Action destructive (ex. Supprimer) rouge carmin alpin avec relief.
  danger,
}

/// Composant unique pour tous les boutons pilules de l'application (popups, formulaires).
/// Centralise le relief bombé, le grain bruité GPU partagé, le liseré et le retour tactile.
final class CimePillButton extends StatefulWidget {
  const CimePillButton({
    super.key,
    required this.onPressed,
    required this.child,
    this.variant = CimeButtonVariant.primary,
    this.height = AppDimensions.buttonHeight,
    this.showNoise = false,
  });

  final VoidCallback? onPressed;
  final Widget child;
  final CimeButtonVariant variant;
  final double height;
  final bool showNoise;

  @override
  State<CimePillButton> createState() => _CimePillButtonState();
}

final class _CimePillButtonState extends State<CimePillButton> {
  ui.ImageShader? _noiseShader;

  @override
  void initState() {
    super.initState();
    if (!widget.showNoise) return;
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

  _ButtonPalette _paletteFor(CimeButtonVariant variant, bool isDark) {
    return switch (variant) {
      CimeButtonVariant.primary => _ButtonPalette(
          gradient: DeepBlueRelief.gradientFor(isDark),
          borderColor: AppColors.pureWhite.withAlpha(isDark ? 0x36 : 0x26),
          foreground: AppColors.pureWhite,
          noiseColor: AppColors.pureWhite.withAlpha(0x0E),
          shadows: <BoxShadow>[
            BoxShadow(
              color: AppColors.obsidianBlack.withAlpha(0x28),
              blurRadius: 8,
              offset: const Offset(0, 3),
              spreadRadius: -2,
            ),
            BoxShadow(
              color: AppColors.obsidianBlack.withAlpha(0x14),
              blurRadius: 2,
              offset: const Offset(0, 1),
            ),
          ],
        ),
      CimeButtonVariant.secondary => _ButtonPalette(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            stops: const <double>[0.0, 0.5, 1.0],
            colors: isDark
                ? <Color>[
                    AppColors.darkSurfaceElevatedTop,
                    AppColors.darkSurfaceElevatedMid,
                    AppColors.darkSurfaceElevatedBottom,
                  ]
                : <Color>[
                    AppColors.surfaceElevatedLightTop,
                    AppColors.surfaceElevatedLightMid,
                    AppColors.surfaceElevatedLightBottom,
                  ],
          ),
          borderColor: isDark
              ? AppColors.pureWhite.withAlpha(0x24)
              : AppColors.deepMidnightBlue.withAlpha(0x22),
          foreground: AppColors.primaryText(isDark),
          noiseColor: isDark
              ? AppColors.pureWhite.withAlpha(0x12)
              : AppColors.deepMidnightBlue.withAlpha(0x0E),
          shadows: <BoxShadow>[
            BoxShadow(
              color: AppColors.deepMidnightBlue.withAlpha(0x14),
              blurRadius: 8,
              offset: const Offset(0, 3),
              spreadRadius: -2,
            ),
            BoxShadow(
              color: AppColors.deepMidnightBlue.withAlpha(0x0A),
              blurRadius: 2,
              offset: const Offset(0, 1),
            ),
          ],
        ),
      CimeButtonVariant.danger => _ButtonPalette(
          gradient: const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            stops: <double>[0.0, 0.48, 1.0],
            colors: <Color>[
              AppColors.dangerRedTop,
              AppColors.dangerRed,
              AppColors.dangerRedBottom,
            ],
          ),
          borderColor: AppColors.pureWhite.withAlpha(0x2A),
          foreground: AppColors.pureWhite,
          noiseColor: AppColors.pureWhite.withAlpha(0x10),
          shadows: <BoxShadow>[
            BoxShadow(
              color: AppColors.dangerShadow.withAlpha(0x2B),
              blurRadius: 8,
              offset: const Offset(0, 3),
              spreadRadius: -2,
            ),
            BoxShadow(
              color: AppColors.dangerShadow.withAlpha(0x16),
              blurRadius: 2,
              offset: const Offset(0, 1),
            ),
          ],
        ),
    };
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final palette = _paletteFor(widget.variant, isDark);
    final pillRadius = BorderRadius.circular(AppDimensions.pillRadius);
    final isEnabled = widget.onPressed != null;

    return CimePressable(
      onTap: widget.onPressed,
      child: AnimatedOpacity(
        opacity: isEnabled ? 1.0 : 0.42,
        duration: const Duration(milliseconds: 200),
        child: SizedBox(
            width: double.infinity,
            height: widget.height,
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: pillRadius,
                boxShadow: isEnabled ? palette.shadows : null,
              ),
              child: ClipRRect(
                borderRadius: pillRadius,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: pillRadius,
                    gradient: palette.gradient,
                    border: Border.all(color: palette.borderColor, width: 0.9),
                  ),
                  child: CustomPaint(
                    painter: widget.showNoise
                        ? _PillButtonNoisePainter(
                            shader: _noiseShader,
                            color: palette.noiseColor,
                          )
                        : null,
                    child: DefaultTextStyle.merge(
                      style: TextStyle(
                        color: palette.foreground,
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                      child: IconTheme.merge(
                        data: IconThemeData(color: palette.foreground, size: 20),
                        child: Center(child: widget.child),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ),
    );
  }
}

final class _ButtonPalette {
  const _ButtonPalette({
    required this.gradient,
    required this.borderColor,
    required this.foreground,
    required this.noiseColor,
    required this.shadows,
  });

  final LinearGradient gradient;
  final Color borderColor;
  final Color foreground;
  final Color noiseColor;
  final List<BoxShadow> shadows;
}

final class _PillButtonNoisePainter extends CustomPainter {
  const _PillButtonNoisePainter({
    required this.shader,
    required this.color,
  });

  final ui.ImageShader? shader;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final activeShader = shader;
    if (activeShader == null || size.isEmpty) return;
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = activeShader
        ..color = color
        ..blendMode = BlendMode.srcOver,
    );
  }

  @override
  bool shouldRepaint(covariant _PillButtonNoisePainter oldDelegate) {
    return oldDelegate.shader != shader || oldDelegate.color != color;
  }
}
