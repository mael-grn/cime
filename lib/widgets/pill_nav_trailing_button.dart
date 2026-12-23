import 'package:material_ui/material_ui.dart';
import 'package:cime/core/theme/app_animations.dart';
import 'package:cime/core/theme/app_colors.dart';
import 'package:cime/core/theme/app_dimensions.dart';
import 'package:cime/widgets/cime_press_darken.dart';
import 'package:cime/widgets/deep_blue_relief.dart';
import 'package:cime/widgets/frosted_glass_surface.dart';
import 'package:cime/utils/cime_haptics.dart';

/// Action optionnelle affichée sous forme de bouton totalement rond à droite de `PillNavBar`.
final class PillNavAction {
  const PillNavAction({
    required this.icon,
    required this.onTap,
    this.isActive = false,
    this.iconTurns = 0.0,
  });

  final IconData icon;
  final VoidCallback onTap;
  final bool isActive;

  /// Rotation fluide de l'icône en tours (ex. `0.125` = 1/8 de tour = 45° pour `+` → `×`).
  final double iconTurns;
}

/// Slot animé du bouton rond à droite de la barre pilule :
/// anime simultanément sa largeur (décalant la barre de nav), son échelle et son opacité.
final class PillNavTrailingSlot extends StatefulWidget {
  const PillNavTrailingSlot({
    super.key,
    required this.action,
    required this.isCompact,
    required this.duration,
    required this.curve,
  });

  final PillNavAction? action;
  final bool isCompact;
  final Duration duration;
  final Curve curve;

  @override
  State<PillNavTrailingSlot> createState() => _PillNavTrailingSlotState();
}

final class _PillNavTrailingSlotState extends State<PillNavTrailingSlot>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _anim;
  PillNavAction? _renderedAction;

  @override
  void initState() {
    super.initState();
    _renderedAction = widget.action;
    _controller = AnimationController(
      vsync: this,
      duration: widget.duration,
      value: widget.action != null ? 1.0 : 0.0,
    );
    _anim = CurvedAnimation(
      parent: _controller,
      curve: widget.curve,
      reverseCurve: AppAnimations.appleReverseCurve,
    );
  }

  @override
  void didUpdateWidget(covariant PillNavTrailingSlot oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.action != null) {
      _renderedAction = widget.action;
      if (_controller.status != AnimationStatus.forward &&
          _controller.value < 1.0) {
        _controller.forward();
      }
    } else if (oldWidget.action != null) {
      _controller.reverse();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final diameter = widget.isCompact ? 52.0 : 70.0;
    final gap = widget.isCompact ? 8.0 : 10.0;

    return AnimatedBuilder(
      animation: _anim,
      builder: (context, _) {
        final t = _anim.value.clamp(0.0, 1.0);
        final action = _renderedAction;
        if (t <= 0.001 || action == null) {
          return const SizedBox.shrink();
        }

        final isDark = Theme.of(context).brightness == Brightness.dark;
        final isInteractive = widget.action != null && t > 0.6;
        final fgColor = action.isActive
            ? AppColors.pureWhite
            : (isDark ? AppColors.snowWhite : AppColors.inkBlack);
        final scaledGap = gap * t;
        final scaledDiameter = diameter * t;

        return SizedBox(
          width: scaledGap + scaledDiameter,
          height: diameter,
          child: Padding(
            padding: EdgeInsets.only(left: scaledGap),
            child: Center(
              child: OverflowBox(
                minWidth: diameter,
                maxWidth: diameter,
                minHeight: diameter,
                maxHeight: diameter,
                child: Opacity(
                  opacity: t,
                  child: Transform.scale(
                    scale: t,
                    child: IgnorePointer(
                      ignoring: !isInteractive,
                      child: CimePressable(
                        onTap: () {
                          CimeHaptics.selection();
                          action.onTap();
                        },
                        child: FrostedGlassSurface(
                            borderRadius: BorderRadius.circular(
                              AppDimensions.pillRadius,
                            ),
                            blueSheen: true,
                            softSheen: !isDark,
                            child: AnimatedContainer(
                              duration: widget.duration,
                              curve: widget.curve,
                              width: diameter,
                              height: diameter,
                              alignment: Alignment.center,
                              decoration: action.isActive
                                  ? DeepBlueRelief.decoration(
                                      shape: BoxShape.circle,
                                      withShadow: false,
                                      isDark: isDark,
                                    )
                                  : null,
                              child: AnimatedSwitcher(
                                duration: const Duration(milliseconds: 220),
                                switchInCurve: widget.curve,
                                switchOutCurve: Curves.easeIn,
                                transitionBuilder: (child, anim) {
                                  return FadeTransition(
                                    opacity: anim,
                                    child: ScaleTransition(
                                      scale: Tween<double>(
                                        begin: 0.72,
                                        end: 1.0,
                                      ).animate(anim),
                                      child: child,
                                    ),
                                  );
                                },
                                child: AnimatedRotation(
                                  key: ValueKey<IconData>(action.icon),
                                  turns: action.iconTurns,
                                  duration: widget.duration,
                                  curve: widget.curve,
                                  child: Icon(
                                    action.icon,
                                    size: widget.isCompact ? 20 : 24,
                                    color: fgColor,
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
