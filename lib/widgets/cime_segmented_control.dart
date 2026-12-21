import 'package:material_ui/material_ui.dart';
import 'package:cime/core/theme/app_animations.dart';
import 'package:cime/core/theme/app_colors.dart';
import 'package:cime/core/theme/app_dimensions.dart';
import 'package:cime/utils/cime_haptics.dart';
import 'package:cime/widgets/deep_blue_relief.dart';

/// Option générique pour le sélecteur segmenté global `CimeSegmentedControl`.
final class CimeSegmentOption<T> {
  const CimeSegmentOption({
    required this.value,
    required this.label,
  });

  final T value;
  final String label;
}

/// Sélecteur segmenté global Cîme :
/// - Piste pilule unie avec curseur actif coulissant en relief (`DeepBlueRelief`)
/// - Glissement / appui maintenu au doigt : le curseur grandit au-delà de la
///   piste (comme la barre de navigation), suit le doigt, émet un retour
///   haptique à chaque changement d'option cible et valide au relâchement.
final class CimeSegmentedControl<T> extends StatefulWidget {
  const CimeSegmentedControl({
    super.key,
    required this.options,
    required this.selected,
    required this.onSelected,
    this.height = 48.0,
    this.fontSize = 14.0,
  });

  final List<CimeSegmentOption<T>> options;
  final T selected;
  final ValueChanged<T> onSelected;
  final double height;
  final double fontSize;

  @override
  State<CimeSegmentedControl<T>> createState() =>
      _CimeSegmentedControlState<T>();
}

final class _CimeSegmentedControlState<T>
    extends State<CimeSegmentedControl<T>> {
  static const Duration _settleDuration = AppAnimations.expressiveDefaultDuration;
  static const Duration _scrubTrackDuration = Duration(milliseconds: 55);
  static const Curve _curve = AppAnimations.expressiveSpringCurve;
  static const double _trackPad = 4.0;

  bool _isScrubbing = false;
  double _fingerDx = 0.0;
  int? _hoveredIndex;

  int get _selectedIndex {
    final idx = widget.options.indexWhere((o) => o.value == widget.selected);
    return idx < 0 ? 0 : idx;
  }

  int _indexForDx(double dx, double totalWidth) {
    final count = widget.options.length;
    if (count <= 1 || totalWidth <= 0) return 0;
    final ratio = (dx / totalWidth).clamp(0.0, 0.9999);
    return (ratio * count).floor();
  }

  void _startScrub(
    double localDx,
    double totalWidth, {
    required bool withHoldHaptic,
  }) {
    final target = _indexForDx(localDx, totalWidth);
    final current = _selectedIndex;
    if (withHoldHaptic) {
      CimeHaptics.selection();
    } else if (target != current) {
      CimeHaptics.selection();
    }
    setState(() {
      _isScrubbing = true;
      _fingerDx = localDx;
      _hoveredIndex = target;
    });
  }

  void _updateScrub(double localDx, double totalWidth) {
    if (!_isScrubbing) return;
    final target = _indexForDx(localDx, totalWidth);
    final previous = _hoveredIndex ?? _selectedIndex;
    if (target != previous) {
      CimeHaptics.selection();
    }
    setState(() {
      _fingerDx = localDx;
      _hoveredIndex = target;
    });
  }

  void _endScrub({required bool commit}) {
    if (!_isScrubbing) return;
    final target = _hoveredIndex;
    final current = _selectedIndex;
    setState(() {
      _isScrubbing = false;
      _hoveredIndex = null;
    });
    if (commit &&
        target != null &&
        target != current &&
        target >= 0 &&
        target < widget.options.length) {
      widget.onSelected(widget.options[target].value);
    }
  }

  @override
  Widget build(BuildContext context) {
    final count = widget.options.length;
    if (count == 0) return const SizedBox.shrink();

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final activeIndex =
        _isScrubbing ? (_hoveredIndex ?? _selectedIndex) : _selectedIndex;
    final radius = BorderRadius.circular(AppDimensions.pillRadius);

    return LayoutBuilder(
      builder: (context, constraints) {
        final totalWidth = constraints.maxWidth;
        final innerWidth = (totalWidth - _trackPad * 2).clamp(0.0, totalWidth);
        final segmentWidth = innerWidth / count;

        final pillWidth = _isScrubbing ? segmentWidth + 14.0 : segmentWidth;
        final double pillLeft;
        if (_isScrubbing) {
          const minLeft = -7.0;
          final maxLeft = totalWidth - pillWidth + 7.0;
          pillLeft = (_fingerDx - pillWidth * 0.5).clamp(minLeft, maxLeft);
        } else {
          pillLeft = _trackPad + activeIndex * segmentWidth;
        }

        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onLongPressStart: (details) => _startScrub(
            details.localPosition.dx,
            totalWidth,
            withHoldHaptic: true,
          ),
          onLongPressMoveUpdate: (details) =>
              _updateScrub(details.localPosition.dx, totalWidth),
          onLongPressEnd: (_) => _endScrub(commit: true),
          onLongPressCancel: () => _endScrub(commit: false),
          onHorizontalDragStart: (details) => _startScrub(
            details.localPosition.dx,
            totalWidth,
            withHoldHaptic: false,
          ),
          onHorizontalDragUpdate: (details) =>
              _updateScrub(details.localPosition.dx, totalWidth),
          onHorizontalDragEnd: (_) => _endScrub(commit: true),
          onHorizontalDragCancel: () => _endScrub(commit: false),
          child: SizedBox(
            height: widget.height,
            child: Stack(
              clipBehavior: Clip.none,
              children: <Widget>[
                // 1. Piste de fond
                Positioned.fill(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: isDark
                          ? AppColors.darkPillIdle
                          : AppColors.pillIdleLight,
                      borderRadius: radius,
                    ),
                  ),
                ),
                // 2. Curseur pilule M3 Expressive : rebondit avec ressort et
                //    se morphose en squircle lors du glissement
                AnimatedPositioned(
                  duration:
                      _isScrubbing ? _scrubTrackDuration : _settleDuration,
                  curve: _isScrubbing ? Curves.easeOut : _curve,
                  left: pillLeft,
                  top: _isScrubbing ? -6.0 : _trackPad,
                  bottom: _isScrubbing ? -6.0 : _trackPad,
                  width: pillWidth,
                  child: AnimatedContainer(
                    duration: AppAnimations.expressiveFastDuration,
                    curve: Curves.easeOutCubic,
                    decoration: DeepBlueRelief.decoration(
                      borderRadius: BorderRadius.circular(
                        _isScrubbing ? 14.0 : (widget.height * 0.5),
                      ),
                      withShadow: false,
                      isDark: isDark,
                    ),
                  ),
                ),
                // 3. Libellés des options par-dessus le curseur
                Positioned.fill(
                  child: Padding(
                    padding: const EdgeInsets.all(_trackPad),
                    child: Row(
                      children: <Widget>[
                        for (var i = 0; i < count; i++)
                          _SegmentOptionItem(
                            label: widget.options[i].label,
                            selected: i == activeIndex,
                            fontSize: widget.fontSize,
                            duration: _settleDuration,
                            curve: _curve,
                            onTap: () {
                              if (widget.options[i].value == widget.selected) {
                                return;
                              }
                              CimeHaptics.selection();
                              widget.onSelected(widget.options[i].value);
                            },
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

final class _SegmentOptionItem extends StatelessWidget {
  const _SegmentOptionItem({
    required this.label,
    required this.selected,
    required this.fontSize,
    required this.duration,
    required this.curve,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final double fontSize;
  final Duration duration;
  final Curve curve;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: AnimatedDefaultTextStyle(
              duration: duration,
              curve: curve,
              style: TextStyle(
                fontSize: fontSize,
                fontWeight: FontWeight.w600,
                color: selected
                    ? AppColors.pureWhite
                    : AppColors.primaryText(isDark),
              ),
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
