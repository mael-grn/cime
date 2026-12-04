import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:cime/controllers/track_controller.dart';
import 'package:cime/core/theme/app_colors.dart';
import 'package:cime/core/theme/app_dimensions.dart';
import 'package:cime/utils/geo_utils.dart';
import 'package:cime/widgets/frosted_glass_surface.dart';

/// Pilule d'activité persistante au-dessus de la barre de navigation sur toutes les pages :
/// - Sur la carte (non dépliée) : mini pilule avec uniquement la durée pour économiser l'espace
/// - Sur les autres pages (non dépliée) : durée · distance · D+
/// - Au clic : s'agrandit avec transition fluide pour afficher toutes les métriques (D-, Vmax)
final class ActivityRecordingPill extends StatefulWidget {
  const ActivityRecordingPill({
    super.key,
    required this.controller,
    required this.isOnMap,
    required this.isHidden,
  });

  final TrackController controller;
  final bool isOnMap;
  final bool isHidden;

  @override
  State<ActivityRecordingPill> createState() => _ActivityRecordingPillState();
}

final class _ActivityRecordingPillState extends State<ActivityRecordingPill>
    with SingleTickerProviderStateMixin {
  static const Duration _duration = Duration(milliseconds: 340);
  static const Curve _curve = Cubic(0.22, 1.0, 0.36, 1.0);

  late final AnimationController _pulseController;
  bool _isExpanded = false;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    )..repeat(reverse: true);
  }

  @override
  void didUpdateWidget(covariant ActivityRecordingPill oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isOnMap && !oldWidget.isOnMap && _isExpanded) {
      _isExpanded = false;
    }
    if (!widget.controller.isRecording && _isExpanded) {
      _isExpanded = false;
    }
  }

  @override
  void dispose() {
    _pulseController.dispose();
    super.dispose();
  }

  String _formatDuration(Duration d) {
    final hours = d.inHours;
    final minutes = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final seconds = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    if (hours > 0) {
      return '$hours:$minutes:$seconds';
    }
    return '$minutes:$seconds';
  }

  void _toggleExpanded() {
    HapticFeedback.selectionClick();
    setState(() => _isExpanded = !_isExpanded);
  }

  void _stopActivity() {
    HapticFeedback.mediumImpact();
    setState(() => _isExpanded = false);
    widget.controller.stopRecording();
  }

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    final visible = controller.isRecording && !widget.isHidden;

    return IgnorePointer(
      ignoring: !visible,
      child: AnimatedOpacity(
        opacity: visible ? 1.0 : 0.0,
        duration: _duration,
        curve: _curve,
        child: AnimatedSlide(
          offset: visible ? Offset.zero : const Offset(0, 0.35),
          duration: _duration,
          curve: _curve,
          child: AnimatedScale(
            scale: visible ? 1.0 : 0.90,
            duration: _duration,
            curve: _curve,
            child: GestureDetector(
              onTap: _toggleExpanded,
              behavior: HitTestBehavior.opaque,
              child: FrostedGlassSurface(
                borderRadius: BorderRadius.circular(_isExpanded ? 26 : 999),
                topAlpha: 0x99,
                bottomAlpha: 0x7A,
                child: AnimatedSize(
                  duration: _duration,
                  curve: _curve,
                  alignment: Alignment.bottomCenter,
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 240),
                    switchInCurve: _curve,
                    switchOutCurve: Curves.easeIn,
                    transitionBuilder: (child, anim) {
                      return FadeTransition(
                        opacity: anim,
                        child: ScaleTransition(
                          scale: Tween<double>(begin: 0.95, end: 1.0)
                              .animate(anim),
                          child: child,
                        ),
                      );
                    },
                    child: _isExpanded
                        ? _buildExpanded(controller)
                        : (widget.isOnMap
                            ? _buildMapMini(controller)
                            : _buildCompact(controller)),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildRecordingDot() {
    return FadeTransition(
      opacity: Tween<double>(begin: 0.35, end: 1.0).animate(_pulseController),
      child: Container(
        width: 8,
        height: 8,
        decoration: const BoxDecoration(
          color: AppColors.slope40,
          shape: BoxShape.circle,
        ),
      ),
    );
  }

  /// Sur la carte : mini pilule avec uniquement la durée.
  Widget _buildMapMini(TrackController controller) {
    return Padding(
      key: const ValueKey<String>('map_mini'),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          _buildRecordingDot(),
          const SizedBox(width: 8),
          Text(
            _formatDuration(controller.recordingDuration),
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              fontFeatures: <FontFeature>[FontFeature.tabularFigures()],
              color: AppColors.deepMidnightBlue,
            ),
          ),
        ],
      ),
    );
  }

  /// Sur les autres pages : durée · distance · D+.
  Widget _buildCompact(TrackController controller) {
    return Padding(
      key: const ValueKey<String>('compact'),
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          _buildRecordingDot(),
          const SizedBox(width: 10),
          _InlineMetric(
            value: _formatDuration(controller.recordingDuration),
            isPrimary: true,
          ),
          const _DotSeparator(),
          _InlineMetric(
            value: GeoUtils.formatDistance(controller.recordingDistanceMeters),
          ),
          const _DotSeparator(),
          _InlineMetric(
            value: GeoUtils.formatElevation(controller.recordingGainMeters),
          ),
          const SizedBox(width: 10),
          const Icon(
            Icons.keyboard_arrow_up_rounded,
            size: 18,
            color: AppColors.deepMidnightBlue,
          ),
        ],
      ),
    );
  }

  /// Mode déplié : toutes les métriques + bouton Terminer.
  Widget _buildExpanded(TrackController controller) {
    final maxSpeed = '${controller.recordingMaxSpeedKmh.toStringAsFixed(0)} km/h';

    return Padding(
      key: const ValueKey<String>('expanded'),
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
      child: SizedBox(
        width: 312,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Row(
              children: <Widget>[
                _buildRecordingDot(),
                const SizedBox(width: 8),
                Text(
                  _formatDuration(controller.recordingDuration),
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.4,
                    fontFeatures: <FontFeature>[FontFeature.tabularFigures()],
                    color: AppColors.deepMidnightBlue,
                  ),
                ),
                const Spacer(),
                const Icon(
                  Icons.keyboard_arrow_down_rounded,
                  size: 20,
                  color: AppColors.deepMidnightBlue,
                ),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              children: <Widget>[
                Expanded(
                  child: _StatCell(
                    label: 'DISTANCE',
                    value: GeoUtils.formatDistance(
                      controller.recordingDistanceMeters,
                    ),
                  ),
                ),
                Expanded(
                  child: _StatCell(
                    label: 'D+',
                    value: GeoUtils.formatElevation(
                      controller.recordingGainMeters,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: <Widget>[
                Expanded(
                  child: _StatCell(
                    label: 'D-',
                    value: '-${controller.recordingLossMeters.round()} m',
                  ),
                ),
                Expanded(
                  child: _StatCell(
                    label: 'VITESSE MAX',
                    value: maxSpeed,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            GestureDetector(
              onTap: _stopActivity,
              behavior: HitTestBehavior.opaque,
              child: Container(
                height: 44,
                width: double.infinity,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: AppColors.deepMidnightBlue,
                  borderRadius: BorderRadius.circular(AppDimensions.pillRadius),
                ),
                child: const Text(
                  'TERMINER',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.6,
                    color: AppColors.pureWhite,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

final class _InlineMetric extends StatelessWidget {
  const _InlineMetric({required this.value, this.isPrimary = false});

  final String value;
  final bool isPrimary;

  @override
  Widget build(BuildContext context) {
    return Text(
      value,
      style: TextStyle(
        fontSize: 13,
        fontWeight: isPrimary ? FontWeight.w700 : FontWeight.w600,
        fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
        color: AppColors.deepMidnightBlue,
      ),
    );
  }
}

final class _DotSeparator extends StatelessWidget {
  const _DotSeparator();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.symmetric(horizontal: 8),
      child: Text(
        '·',
        style: TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w700,
          color: Color(0x660C1E3E),
        ),
      ),
    );
  }
}

final class _StatCell extends StatelessWidget {
  const _StatCell({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          label,
          style: const TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.6,
            color: Color(0x990C1E3E),
          ),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w600,
            fontFeatures: <FontFeature>[FontFeature.tabularFigures()],
            color: AppColors.deepMidnightBlue,
          ),
        ),
      ],
    );
  }
}
