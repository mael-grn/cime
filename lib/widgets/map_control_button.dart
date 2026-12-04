import 'dart:ui';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:cime/core/theme/app_colors.dart';
import 'package:cime/core/theme/app_dimensions.dart';

/// Bouton carte circulaire (full rounded) en verre dépoli avec animation
/// de remplissage depuis la gauche identique à la barre de filtres.
final class MapControlButton extends StatefulWidget {
  const MapControlButton({
    super.key,
    required this.icon,
    required this.onTap,
    this.isActive = false,
  });

  final IconData icon;
  final VoidCallback onTap;
  final bool isActive;

  @override
  State<MapControlButton> createState() => _MapControlButtonState();
}

final class _MapControlButtonState extends State<MapControlButton> {
  static const Duration _duration = Duration(milliseconds: 300);
  static const Curve _curve = Cubic(0.22, 1.0, 0.36, 1.0);

  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => setState(() => _pressed = true),
      onTapUp: (_) {
        setState(() => _pressed = false);
        HapticFeedback.selectionClick();
        widget.onTap();
      },
      onTapCancel: () => setState(() => _pressed = false),
      child: AnimatedScale(
        scale: _pressed ? 0.91 : 1.0,
        duration: const Duration(milliseconds: 110),
        curve: Curves.easeOut,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(AppDimensions.pillRadius),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
            child: SizedBox(
              width: 48,
              height: 48,
              child: Stack(
                alignment: Alignment.center,
                children: <Widget>[
                  const Positioned.fill(
                    child: ColoredBox(color: Color(0x9EFFFFFF)),
                  ),
                  Positioned.fill(
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: AnimatedFractionallySizedBox(
                        duration: _duration,
                        curve: _curve,
                        widthFactor: widget.isActive ? 1.0 : 0.0,
                        heightFactor: 1.0,
                        child: const ColoredBox(color: AppColors.inkBlack),
                      ),
                    ),
                  ),
                  TweenAnimationBuilder<Color?>(
                    tween: ColorTween(
                      end: widget.isActive
                          ? AppColors.pureWhite
                          : AppColors.inkBlack,
                    ),
                    duration: _duration,
                    curve: _curve,
                    builder: (context, color, _) {
                      return Icon(
                        widget.icon,
                        color: color ?? AppColors.inkBlack,
                        size: 22,
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
