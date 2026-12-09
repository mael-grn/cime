import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:cime/controllers/navigation_controller.dart';
import 'package:cime/core/theme/app_animations.dart';
import 'package:cime/core/theme/app_colors.dart';
import 'package:cime/core/theme/app_dimensions.dart';
import 'package:cime/widgets/frosted_fill_background.dart';
import 'package:cime/widgets/frosted_glass_surface.dart';
import 'package:cime/widgets/pill_nav_trailing_button.dart';

export 'package:cime/widgets/pill_nav_trailing_button.dart' show PillNavAction;

/// Barre de navigation flottante en forme de pilule (verre dépoli, 100 % flat).
/// Peut accueillir un bouton rond séparé à droite ([trailingAction]) en décalant
/// la barre avec une animation fluide, et se réduit pendant les déplacements carte ([isCompact]).
final class PillNavBar extends StatelessWidget {
  const PillNavBar({
    super.key,
    required this.currentTab,
    required this.onSelect,
    this.isCompact = false,
    this.trailingAction,
  });

  final AppTab currentTab;
  final ValueChanged<AppTab> onSelect;
  final bool isCompact;
  final PillNavAction? trailingAction;

  static const Curve _springCurve = AppAnimations.appleCurve;
  static const Duration _duration = Duration(milliseconds: 340);

  IconData _iconFor(AppTab tab) => switch (tab) {
        AppTab.map => Icons.map_rounded,
        AppTab.tracks => Icons.route_rounded,
        AppTab.settings => Icons.tune_rounded,
      };

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppDimensions.screenMargin,
          0,
          AppDimensions.screenMargin,
          4,
        ),
        child: Center(
          heightFactor: 1.0,
          child: AnimatedScale(
            scale: isCompact ? 0.80 : 1.0,
            alignment: Alignment.bottomCenter,
            duration: _duration,
            curve: _springCurve,
            child: AnimatedOpacity(
              opacity: isCompact ? 0.72 : 1.0,
              duration: _duration,
              curve: _springCurve,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: <Widget>[
                    FrostedGlassSurface(
                      borderRadius:
                          BorderRadius.circular(AppDimensions.pillRadius),
                      child: AnimatedContainer(
                        duration: _duration,
                        curve: _springCurve,
                        padding: EdgeInsets.all(isCompact ? 5 : 8),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            for (final tab in AppTab.values)
                              _PillNavItem(
                                icon: _iconFor(tab),
                                label: tab.label,
                                isSelected: tab == currentTab,
                                isCompact: isCompact,
                                duration: _duration,
                                curve: _springCurve,
                                onTap: () {
                                  HapticFeedback.selectionClick();
                                  onSelect(tab);
                                },
                              ),
                          ],
                        ),
                      ),
                    ),
                    PillNavTrailingSlot(
                      action: trailingAction,
                      isCompact: isCompact,
                      duration: _duration,
                      curve: _springCurve,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

final class _PillNavItem extends StatefulWidget {
  const _PillNavItem({
    required this.icon,
    required this.label,
    required this.isSelected,
    required this.isCompact,
    required this.duration,
    required this.curve,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool isSelected;
  final bool isCompact;
  final Duration duration;
  final Curve curve;
  final VoidCallback onTap;

  @override
  State<_PillNavItem> createState() => _PillNavItemState();
}

final class _PillNavItemState extends State<_PillNavItem> {
  bool _isPressed = false;

  @override
  Widget build(BuildContext context) {
    final showLabel = widget.isSelected && !widget.isCompact;
    final fgColor =
        widget.isSelected ? AppColors.pureWhite : const Color(0xB30A0D14);

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => setState(() => _isPressed = true),
      onTapUp: (_) {
        setState(() => _isPressed = false);
        widget.onTap();
      },
      onTapCancel: () => setState(() => _isPressed = false),
      child: AnimatedScale(
        scale: _isPressed ? 0.92 : 1.0,
        duration: const Duration(milliseconds: 120),
        curve: Curves.easeOut,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(AppDimensions.pillRadius),
          child: SizedBox(
            height: widget.isCompact ? 42 : 54,
            child: Stack(
              alignment: Alignment.center,
              children: <Widget>[
                Positioned.fill(
                  child: FrostedFillBackground(
                    isActive: widget.isSelected,
                    duration: widget.duration,
                    curve: widget.curve,
                  ),
                ),
                AnimatedPadding(
                  duration: widget.duration,
                  curve: widget.curve,
                  padding: EdgeInsets.symmetric(
                    horizontal: showLabel ? 22 : (widget.isCompact ? 14 : 18),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      AnimatedScale(
                        scale: widget.isSelected ? 1.05 : 0.95,
                        duration: widget.duration,
                        curve: widget.curve,
                        child: Icon(
                          widget.icon,
                          size: widget.isCompact ? 20 : 23,
                          color: fgColor,
                        ),
                      ),
                      AnimatedSize(
                        duration: widget.duration,
                        curve: widget.curve,
                        alignment: Alignment.centerLeft,
                        child: showLabel
                            ? Padding(
                                padding: const EdgeInsets.only(left: 10),
                                child: AnimatedOpacity(
                                  opacity: showLabel ? 1.0 : 0.0,
                                  duration: const Duration(milliseconds: 220),
                                  curve: Curves.easeOut,
                                  child: Text(
                                    widget.label,
                                    maxLines: 1,
                                    style: const TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w600,
                                      letterSpacing: -0.1,
                                      color: AppColors.pureWhite,
                                    ),
                                  ),
                                ),
                              )
                            : const SizedBox.shrink(),
                      ),
                    ],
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
