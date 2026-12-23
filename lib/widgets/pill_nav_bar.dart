import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import 'package:cime/controllers/navigation_controller.dart';
import 'package:cime/core/theme/app_animations.dart';
import 'package:cime/core/theme/app_colors.dart';
import 'package:cime/core/theme/app_dimensions.dart';
import 'package:cime/widgets/deep_blue_relief.dart';
import 'package:cime/widgets/frosted_glass_surface.dart';
import 'package:cime/widgets/pill_nav_trailing_button.dart';
import 'package:cime/utils/cime_haptics.dart';

export 'package:cime/widgets/pill_nav_trailing_button.dart' show PillNavAction;

/// Barre de navigation flottante en forme de pilule (verre dépoli, 100 % flat).
/// Peut accueillir un bouton rond séparé à droite ([trailingAction]) en décalant
/// la barre avec une animation fluide, se réduit pendant les déplacements carte ([isCompact])
/// et supporte le maintien + glissé horizontal pour changer rapidement d'onglet.
final class PillNavBar extends StatefulWidget {
  const PillNavBar({
    super.key,
    required this.currentTab,
    required this.onSelect,
    this.isCompact = false,
    this.hidePillOnly = false,
    this.trailingAction,
  });

  final AppTab currentTab;
  final ValueChanged<AppTab> onSelect;
  final bool isCompact;

  /// Masque uniquement la pilule de navigation (en laissant le bouton rond
  /// à droite visible et fixe, ex. pour le morphing `+` → `×` en sélection).
  final bool hidePillOnly;
  final PillNavAction? trailingAction;

  @override
  State<PillNavBar> createState() => _PillNavBarState();
}

final class _PillNavBarState extends State<PillNavBar> {
  static const Curve _springCurve = AppAnimations.expressiveSpringCurve;
  static const Duration _duration = AppAnimations.expressiveDefaultDuration;

  final GlobalKey _pillKey = GlobalKey();
  bool _isScrubbing = false;
  double? _scrubOriginX;
  double? _scrubWidth;
  double _scrubFingerDx = 0.0;

  IconData _iconFor(AppTab tab) => switch (tab) {
        AppTab.map => Icons.map_rounded,
        AppTab.tracks => Icons.folder_rounded,
        AppTab.settings => Icons.settings_rounded,
      };

  void _startScrub(Offset globalPosition, {required bool withHoldHaptic}) {
    final renderBox =
        _pillKey.currentContext?.findRenderObject() as RenderBox?;
    if (renderBox != null && renderBox.size.width > 0) {
      // Fige le repère horizontal de la pilule pour toute la durée du glissé :
      // évite toute oscillation quand le bouton rond à droite apparaît/disparaît.
      _scrubOriginX = renderBox.localToGlobal(Offset.zero).dx;
      _scrubWidth = renderBox.size.width;
    }

    final originX = _scrubOriginX;
    final width = _scrubWidth;
    final dx = (originX != null && width != null && width > 0)
        ? (globalPosition.dx - originX).clamp(0.0, width)
        : 0.0;

    if (!_isScrubbing) {
      setState(() {
        _isScrubbing = true;
        _scrubFingerDx = dx;
      });
      if (withHoldHaptic) {
        CimeHaptics.light();
      }
    }
    _scrubToGlobal(globalPosition);
  }

  void _scrubToGlobal(Offset globalPosition) {
    final originX = _scrubOriginX;
    final width = _scrubWidth;
    if (originX == null || width == null || width <= 0) return;

    final clampedDx = (globalPosition.dx - originX).clamp(0.0, width);
    if ((clampedDx - _scrubFingerDx).abs() > 0.5) {
      setState(() => _scrubFingerDx = clampedDx);
    }

    final ratio = (clampedDx / width).clamp(0.0, 0.9999);
    final index = (ratio * AppTab.values.length).floor();
    final targetTab = AppTab.values[index];

    if (targetTab != widget.currentTab) {
      CimeHaptics.selection();
      widget.onSelect(targetTab);
    }
  }

  void _endScrub() {
    _scrubOriginX = null;
    _scrubWidth = null;
    if (_isScrubbing) {
      setState(() => _isScrubbing = false);
    }
  }

  double _measureLabelWidth(String label, TextScaler textScaler) {
    final tp = TextPainter(
      text: TextSpan(
        text: label,
        style: const TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w600,
          letterSpacing: -0.1,
        ),
      ),
      textDirection: TextDirection.ltr,
      textScaler: textScaler,
      maxLines: 1,
    )..layout();
    return tp.width.ceilToDouble();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isCompact = widget.isCompact && !_isScrubbing;
    final textScaler = MediaQuery.textScalerOf(context);
    final pad = isCompact ? 5.0 : 8.0;
    final unselectedWidth = isCompact ? 48.0 : 59.0;
    final itemHeight = isCompact ? 42.0 : 54.0;
    final selectedIndex = widget.currentTab.index;
    final rawSelectedWidth = isCompact
        ? 48.0
        : 44.0 +
            23.0 +
            10.0 +
            _measureLabelWidth(widget.currentTab.label, textScaler);
    final screenW = MediaQuery.sizeOf(context).width;
    final trailingReserve = widget.trailingAction != null ? 68.0 : 0.0;
    final maxBarWidth =
        screenW - AppDimensions.screenMargin * 2 - trailingReserve;
    final maxSelectedWidth = math.max(
      unselectedWidth,
      maxBarWidth - pad * 2 - (AppTab.values.length - 1) * unselectedWidth,
    );
    final selectedWidth =
        isCompact ? 48.0 : math.min(rawSelectedWidth, maxSelectedWidth);
    final totalBarWidth =
        pad * 2 + selectedWidth + (AppTab.values.length - 1) * unselectedWidth;

    final pillWidth = _isScrubbing ? selectedWidth + 10.0 : selectedWidth;
    final double pillLeft;
    if (_isScrubbing) {
      const minLeft = -5.0;
      final maxLeft = totalBarWidth - pillWidth + 5.0;
      pillLeft = (_scrubFingerDx - pillWidth * 0.5).clamp(minLeft, maxLeft);
    } else {
      pillLeft = pad + selectedIndex * unselectedWidth;
    }

    return SafeArea(
      top: false,
      maintainBottomViewPadding: true,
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
                clipBehavior: Clip.none,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: <Widget>[
                    IgnorePointer(
                      ignoring: widget.hidePillOnly,
                      child: AnimatedSlide(
                        offset: widget.hidePillOnly
                            ? const Offset(0, 0.45)
                            : Offset.zero,
                        duration: _duration,
                        curve: _springCurve,
                        child: AnimatedOpacity(
                          opacity: widget.hidePillOnly ? 0.0 : 1.0,
                          duration: const Duration(milliseconds: 200),
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onLongPressStart: (details) => _startScrub(
                              details.globalPosition,
                              withHoldHaptic: true,
                            ),
                      onLongPressMoveUpdate: (details) =>
                          _scrubToGlobal(details.globalPosition),
                      onLongPressEnd: (_) => _endScrub(),
                      onLongPressCancel: _endScrub,
                      onHorizontalDragStart: (details) => _startScrub(
                        details.globalPosition,
                        withHoldHaptic: false,
                      ),
                      onHorizontalDragUpdate: (details) =>
                          _scrubToGlobal(details.globalPosition),
                      onHorizontalDragEnd: (_) => _endScrub(),
                      onHorizontalDragCancel: _endScrub,
                      child: Stack(
                        key: _pillKey,
                        clipBehavior: Clip.none,
                        alignment: Alignment.centerLeft,
                        children: <Widget>[
                          // 1. Surface de fond de la barre de nav
                          Positioned.fill(
                            child: FrostedGlassSurface(
                              borderRadius: BorderRadius.circular(
                                AppDimensions.pillRadius,
                              ),
                              blueSheen: true,
                              softSheen: !isDark,
                              child: const SizedBox.expand(),
                            ),
                          ),
                          // 2. Pilule bleu nuit : déborde et grandit au-delà de la barre au maintien
                          //    en suivant directement le doigt
                          AnimatedPositioned(
                            duration: _isScrubbing
                                ? const Duration(milliseconds: 65)
                                : _duration,
                            curve: _isScrubbing ? Curves.easeOut : _springCurve,
                            left: pillLeft,
                            top: _isScrubbing ? -6.0 : pad,
                            bottom: _isScrubbing ? -6.0 : pad,
                            width: pillWidth,
                            child: AnimatedContainer(
                              duration: AppAnimations.expressiveFastDuration,
                              curve: Curves.easeOutCubic,
                              decoration: DeepBlueRelief.decoration(
                                borderRadius: BorderRadius.circular(
                                  _isScrubbing ? 18.0 : (itemHeight * 0.5),
                                ),
                                withShadow: false,
                                isDark: isDark,
                              ),
                            ),
                          ),
                          // 3. Onglets par-dessus la pilule glissante
                          AnimatedPadding(
                            duration: _duration,
                            curve: _springCurve,
                            padding: EdgeInsets.all(pad),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: <Widget>[
                                for (final tab in AppTab.values)
                                  _PillNavItem(
                                    icon: _iconFor(tab),
                                    label: tab.label,
                                    isSelected: tab == widget.currentTab,
                                    isCompact: isCompact,
                                    width: tab == widget.currentTab
                                        ? selectedWidth
                                        : unselectedWidth,
                                    height: itemHeight,
                                    duration: _duration,
                                    curve: _springCurve,
                                    onTap: () {
                                      CimeHaptics.selection();
                                      widget.onSelect(tab);
                                    },
                                  ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                        ),
                      ),
                    ),
                    PillNavTrailingSlot(
                      action: widget.trailingAction,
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
    required this.width,
    required this.height,
    required this.duration,
    required this.curve,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool isSelected;
  final bool isCompact;
  final double width;
  final double height;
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
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final showLabel = widget.isSelected && !widget.isCompact;
    final fgColor = widget.isSelected
        ? AppColors.pureWhite
        : AppColors.primaryText(isDark);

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
        child: AnimatedContainer(
          duration: widget.duration,
          curve: widget.curve,
          width: widget.width,
          height: widget.height,
          alignment: Alignment.center,
          child: ClipRect(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                AnimatedScale(
                  scale: widget.isSelected ? 1.12 : 0.94,
                  duration: widget.duration,
                  curve: widget.curve,
                  child: Icon(
                    widget.icon,
                    size: widget.isCompact ? 20 : 23,
                    color: fgColor,
                  ),
                ),
                if (showLabel)
                  Flexible(
                    child: Padding(
                      padding: const EdgeInsets.only(left: 10),
                      child: Text(
                        widget.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        softWrap: false,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.2,
                          color: AppColors.pureWhite,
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
