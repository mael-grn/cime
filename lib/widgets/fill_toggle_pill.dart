import 'package:material_ui/material_ui.dart';
import 'package:cime/core/theme/app_colors.dart';
import 'package:cime/core/theme/app_dimensions.dart';

/// Bouton pilule avec remplissage depuis la gauche, rebond tactile
/// et gestes continus (appui long + glissement horizontal) pour le mode slider.
final class FillTogglePill extends StatefulWidget {
  const FillTogglePill({
    super.key,
    required this.icon,
    required this.label,
    required this.isActive,
    required this.onTap,
    this.onLongPressStart,
    this.onLongPressMoveUpdate,
    this.onLongPressEnd,
    this.onHorizontalDragStart,
    this.onHorizontalDragUpdate,
    this.onHorizontalDragEnd,
  });

  final IconData icon;
  final String label;
  final bool isActive;
  final VoidCallback onTap;
  final GestureLongPressStartCallback? onLongPressStart;
  final GestureLongPressMoveUpdateCallback? onLongPressMoveUpdate;
  final GestureLongPressEndCallback? onLongPressEnd;
  final GestureDragStartCallback? onHorizontalDragStart;
  final GestureDragUpdateCallback? onHorizontalDragUpdate;
  final GestureDragEndCallback? onHorizontalDragEnd;

  @override
  State<FillTogglePill> createState() => _FillTogglePillState();
}

final class _FillTogglePillState extends State<FillTogglePill> {
  static const Duration _duration = Duration(milliseconds: 300);
  static const Curve _curve = Cubic(0.22, 1.0, 0.36, 1.0);

  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => setState(() => _pressed = true),
      onTapUp: (_) => setState(() => _pressed = false),
      onTapCancel: () => setState(() => _pressed = false),
      onTap: widget.onTap,
      onLongPressStart: widget.onLongPressStart != null
          ? (details) {
              setState(() => _pressed = false);
              widget.onLongPressStart?.call(details);
            }
          : null,
      onLongPressMoveUpdate: widget.onLongPressMoveUpdate,
      onLongPressEnd: widget.onLongPressEnd,
      onHorizontalDragStart: widget.onHorizontalDragStart != null
          ? (details) {
              setState(() => _pressed = false);
              widget.onHorizontalDragStart?.call(details);
            }
          : null,
      onHorizontalDragUpdate: widget.onHorizontalDragUpdate,
      onHorizontalDragEnd: widget.onHorizontalDragEnd,
      onHorizontalDragCancel: widget.onHorizontalDragEnd != null
          ? () => widget.onHorizontalDragEnd?.call(DragEndDetails())
          : null,
      child: AnimatedScale(
        scale: _pressed ? 0.92 : 1.0,
        duration: const Duration(milliseconds: 110),
        curve: Curves.easeOut,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(AppDimensions.pillRadius),
          child: SizedBox(
            height: 44,
            child: Stack(
              alignment: Alignment.center,
              children: <Widget>[
                Positioned.fill(
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: AnimatedFractionallySizedBox(
                      duration: _duration,
                      curve: _curve,
                      widthFactor: widget.isActive ? 1.0 : 0.0,
                      heightFactor: 1.0,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: AppColors.inkBlack,
                          borderRadius: BorderRadius.circular(
                            AppDimensions.pillRadius,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: TweenAnimationBuilder<Color?>(
                    tween: ColorTween(
                      end: widget.isActive
                          ? AppColors.pureWhite
                          : AppColors.inkBlack,
                    ),
                    duration: _duration,
                    curve: _curve,
                    builder: (context, color, _) {
                      final fg = color ?? AppColors.inkBlack;
                      return Row(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          Icon(widget.icon, size: 17, color: fg),
                          const SizedBox(width: 5),
                          Text(
                            widget.label,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: fg,
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
