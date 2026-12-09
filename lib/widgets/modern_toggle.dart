import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:cime/core/theme/app_animations.dart';
import 'package:cime/core/theme/app_colors.dart';
import 'package:cime/core/theme/app_dimensions.dart';

/// Toggle animé moderne 100 % flat (pilule bleu nuit / glacier + pouce blanc élastique).
final class ModernToggle extends StatefulWidget {
  const ModernToggle({
    super.key,
    required this.value,
    required this.onChanged,
  });

  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  State<ModernToggle> createState() => _ModernToggleState();
}

final class _ModernToggleState extends State<ModernToggle> {
  static const Duration _duration = Duration(milliseconds: 280);
  static const Curve _curve = AppAnimations.appleCurve;

  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => setState(() => _pressed = true),
      onTapUp: (_) {
        setState(() => _pressed = false);
        HapticFeedback.selectionClick();
        widget.onChanged(!widget.value);
      },
      onTapCancel: () => setState(() => _pressed = false),
      child: AnimatedContainer(
        duration: _duration,
        curve: _curve,
        width: 52,
        height: 30,
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(
          color: widget.value
              ? AppColors.deepMidnightBlue
              : const Color(0xFFCBD7E6),
          borderRadius: BorderRadius.circular(AppDimensions.pillRadius),
        ),
        child: AnimatedAlign(
          duration: _duration,
          curve: _curve,
          alignment:
              widget.value ? Alignment.centerRight : Alignment.centerLeft,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 140),
            curve: Curves.easeOut,
            width: _pressed ? 28 : 24,
            height: 24,
            decoration: BoxDecoration(
              color: AppColors.pureWhite,
              borderRadius: BorderRadius.circular(AppDimensions.pillRadius),
            ),
          ),
        ),
      ),
    );
  }
}
