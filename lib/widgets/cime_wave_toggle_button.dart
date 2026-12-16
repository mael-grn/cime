import 'package:material_ui/material_ui.dart';
import 'package:cime/core/theme/app_animations.dart';
import 'package:cime/core/theme/app_colors.dart';
import 'package:cime/core/theme/app_dimensions.dart';
import 'package:cime/utils/cime_haptics.dart';
import 'package:cime/widgets/bottom_wave_fill.dart';
import 'package:cime/widgets/cime_press_darken.dart';

/// Bouton bascule unifié à remplissage progressif depuis le bas (`BottomWaveFill`) :
/// - Inactif : surface secondaire lisse à léger relief bombé
/// - Actif : remplissage progressif bleu nuit / acier alpin avec transition
///   fluide de la couleur du contenu en blanc.
/// Réutilisé par `MapControlButton`, `ThemePickerDialog` et `TrackCardActionsRow`.
final class CimeWaveToggleButton extends StatefulWidget {
  const CimeWaveToggleButton({
    super.key,
    required this.isActive,
    required this.onTap,
    required this.builder,
    this.width,
    this.height = AppDimensions.buttonHeight,
    this.ignoreTapWhenActive = false,
    this.pressedScale = 0.96,
  });

  final bool isActive;
  final VoidCallback onTap;
  final Widget Function(BuildContext context, Color foregroundColor) builder;
  final double? width;
  final double height;
  final bool ignoreTapWhenActive;
  final double pressedScale;

  @override
  State<CimeWaveToggleButton> createState() => _CimeWaveToggleButtonState();
}

final class _CimeWaveToggleButtonState extends State<CimeWaveToggleButton> {
  static const Duration _fillDuration = Duration(milliseconds: 520);
  static const Duration _contentDuration = Duration(milliseconds: 300);
  static const Curve _curve = AppAnimations.appleCurve;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isActive = widget.isActive;
    final disableTap = widget.ignoreTapWhenActive && isActive;
    final pillRadius = BorderRadius.circular(AppDimensions.pillRadius);
    final idleFg = AppColors.primaryText(isDark);

    return CimePressable(
      onTap: disableTap
          ? null
          : () {
              CimeHaptics.selection();
              widget.onTap();
            },
      child: AnimatedContainer(
          duration: _fillDuration,
          curve: _curve,
          width: widget.width,
          height: widget.height,
          decoration: BoxDecoration(
            borderRadius: pillRadius,
            boxShadow: isActive
                ? <BoxShadow>[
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
                  ]
                : <BoxShadow>[
                    BoxShadow(
                      color: isDark
                          ? Colors.black.withAlpha(0x45)
                          : AppColors.deepMidnightBlue.withAlpha(0x16),
                      blurRadius: 8,
                      offset: const Offset(0, 3),
                      spreadRadius: -2,
                    ),
                    BoxShadow(
                      color: isDark
                          ? Colors.black.withAlpha(0x24)
                          : AppColors.deepMidnightBlue.withAlpha(0x0C),
                      blurRadius: 2,
                      offset: const Offset(0, 1),
                    ),
                  ],
          ),
          child: ClipRRect(
            borderRadius: pillRadius,
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: pillRadius,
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
                border: Border.all(
                  color: isActive
                      ? AppColors.pureWhite.withAlpha(0x26)
                      : (isDark
                          ? AppColors.pureWhite.withAlpha(0x24)
                          : AppColors.deepMidnightBlue.withAlpha(0x22)),
                  width: 0.9,
                ),
              ),
              child: Stack(
                alignment: Alignment.center,
                children: <Widget>[
                  Positioned.fill(
                    child: BottomWaveFill(
                      isActive: isActive,
                      duration: _fillDuration,
                      curve: _curve,
                    ),
                  ),
                  TweenAnimationBuilder<Color?>(
                    tween: ColorTween(
                      end: isActive ? AppColors.pureWhite : idleFg,
                    ),
                    duration: _contentDuration,
                    curve: _curve,
                    builder: (context, fgColor, _) {
                      return widget.builder(context, fgColor ?? idleFg);
                    },
                  ),
                ],
              ),
            ),
          ),
        ),
    );
  }
}
