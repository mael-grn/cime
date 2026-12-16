import 'package:material_ui/material_ui.dart';
import 'package:cime/core/theme/app_animations.dart';
import 'package:cime/core/theme/app_colors.dart';
import 'package:cime/core/theme/app_dimensions.dart';
import 'package:cime/utils/cime_haptics.dart';
import 'package:cime/widgets/bottom_wave_fill.dart';

/// Toggle officiel Cîme :
/// - Remplissage organique depuis le bas (`BottomWaveFill`)
/// - Large pouce pilule liquide élastique au toucher (`66 × 36`)
/// - Glissement au doigt fluide avec activation dès l'arrivée en bout de course
/// - Repères techniques `|` / `○` gravés dans la piste.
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
  static const Duration _fillDuration = Duration(milliseconds: 460);
  static const Duration _slideDuration = Duration(milliseconds: 320);
  static const Curve _curve = AppAnimations.appleCurve;
  static const double _dragTravel = 22.0;
  static const double _edgeThreshold = 0.92;

  bool _pressed = false;
  bool _dragging = false;
  bool _committedValue = false;
  double _dragFraction = 0.0;

  void _emitChange(bool next) {
    if (next) {
      CimeHaptics.toggleOn();
    } else {
      CimeHaptics.toggleOff();
    }
    widget.onChanged(next);
  }

  void _onHorizontalDragStart(DragStartDetails details) {
    setState(() {
      _dragging = true;
      _pressed = true;
      _committedValue = widget.value;
      _dragFraction = widget.value ? 1.0 : 0.0;
    });
  }

  void _onHorizontalDragUpdate(DragUpdateDetails details) {
    final nextFraction =
        (_dragFraction + details.delta.dx / _dragTravel).clamp(0.0, 1.0);
    bool nextCommitted = _committedValue;
    bool changed = false;

    if (!_committedValue && nextFraction >= _edgeThreshold) {
      nextCommitted = true;
      changed = true;
    } else if (_committedValue && nextFraction <= 1.0 - _edgeThreshold) {
      nextCommitted = false;
      changed = true;
    }

    setState(() {
      _dragFraction = nextFraction;
      _committedValue = nextCommitted;
    });

    if (changed) {
      _emitChange(nextCommitted);
    }
  }

  void _onHorizontalDragEnd([DragEndDetails? _]) {
    if (!_dragging && !_pressed) return;
    setState(() {
      _dragging = false;
      _pressed = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final radius = BorderRadius.circular(AppDimensions.pillRadius);
    final value = _dragging ? _committedValue : widget.value;
    final thumbAlignment = _dragging
        ? Alignment(_dragFraction * 2.0 - 1.0, 0.0)
        : (value ? Alignment.centerRight : Alignment.centerLeft);

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => setState(() => _pressed = true),
      onTapCancel: () {
        if (!_dragging) setState(() => _pressed = false);
      },
      onTapUp: (_) {
        setState(() => _pressed = false);
        _emitChange(!widget.value);
      },
      onHorizontalDragStart: _onHorizontalDragStart,
      onHorizontalDragUpdate: _onHorizontalDragUpdate,
      onHorizontalDragEnd: _onHorizontalDragEnd,
      onHorizontalDragCancel: _onHorizontalDragEnd,
      child: SizedBox(
        width: 66,
        height: 36,
        child: ClipRRect(
          borderRadius: radius,
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: radius,
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: isDark
                    ? <Color>[
                        AppColors.darkSurfaceElevatedTop,
                        AppColors.darkSurfaceElevatedBottom,
                      ]
                    : <Color>[
                        AppColors.surfaceElevatedLightTop,
                        AppColors.surfaceElevatedLightBottom,
                      ],
              ),
              border: Border.all(
                color: value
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
                    isActive: value,
                    duration: _fillDuration,
                    curve: _curve,
                  ),
                ),
                // Repère « I » (ON) gravé à gauche
                Positioned(
                  left: 12,
                  child: AnimatedOpacity(
                    opacity: value ? 0.92 : 0.0,
                    duration: const Duration(milliseconds: 220),
                    child: Container(
                      width: 2.2,
                      height: 11,
                      decoration: BoxDecoration(
                        color: AppColors.pureWhite,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                ),
                // Repère « O » (OFF) gravé à droite
                Positioned(
                  right: 10,
                  child: AnimatedOpacity(
                    opacity: value ? 0.0 : 0.55,
                    duration: const Duration(milliseconds: 220),
                    child: Container(
                      width: 10,
                      height: 10,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: AppColors.primaryText(isDark),
                          width: 2.0,
                        ),
                      ),
                    ),
                  ),
                ),
                // Pouce pilule liquide élastique
                Padding(
                  padding: const EdgeInsets.all(3),
                  child: AnimatedAlign(
                    duration: _dragging ? Duration.zero : _slideDuration,
                    curve: _curve,
                    alignment: thumbAlignment,
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 160),
                      curve: Curves.easeOut,
                      width: _pressed ? 42 : 36,
                      height: _pressed ? 28 : 30,
                      decoration: BoxDecoration(
                        color: AppColors.pureWhite,
                        borderRadius: radius,
                        boxShadow: <BoxShadow>[
                          BoxShadow(
                            color: Colors.black.withAlpha(0x24),
                            blurRadius: 6,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                    ),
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
