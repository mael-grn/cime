import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:cime/controllers/app_scope.dart';
import 'package:cime/controllers/navigation_controller.dart';
import 'package:cime/controllers/track_controller.dart';
import 'package:cime/core/theme/app_colors.dart';
import 'package:cime/core/theme/app_dimensions.dart';
import 'package:cime/dialogs/activity_summary_dialog.dart';
import 'package:cime/models/elevation_point.dart';
import 'package:cime/services/geocoding_service.dart';
import 'package:cime/utils/geo_utils.dart';
import 'package:cime/widgets/frosted_glass_surface.dart';

/// Dock d'activité :
/// - Boutons "Activité" + "+" GPX sur `Traces` au repos (scale 0 <-> 1 depuis le bas)
/// - Pilule d'activité persistante : pause blanc à gauche, données alignées sans point,
///   ouverture auto en pause, stats centrées, bouton "Terminer" rouge, et fermeture
///   systématique en scale 0 vers le bas.
final class ActivityRecordingPill extends StatefulWidget {
  const ActivityRecordingPill({
    super.key,
    required this.controller,
    required this.currentTab,
    required this.isExpanded,
    required this.isHidden,
    required this.onExpandedChanged,
    required this.onStartActivity,
    required this.onImportGpx,
  });

  final TrackController controller;
  final AppTab currentTab;
  final bool isExpanded;
  final bool isHidden;
  final ValueChanged<bool> onExpandedChanged;
  final VoidCallback onStartActivity;
  final VoidCallback onImportGpx;

  @override
  State<ActivityRecordingPill> createState() => _ActivityRecordingPillState();
}

final class _ActivityRecordingPillState extends State<ActivityRecordingPill>
    with SingleTickerProviderStateMixin {
  static const Duration _morphDuration = Duration(milliseconds: 420);
  static const Duration _appearDuration = Duration(milliseconds: 650);
  static const Curve _morphCurve = Cubic(0.18, 1.0, 0.30, 1.0);

  late final AnimationController _pulseController;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    )..repeat(reverse: true);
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
    return hours > 0 ? '$hours:$minutes:$seconds' : '$minutes:$seconds';
  }

  void _toggleExpanded() {
    HapticFeedback.selectionClick();
    widget.onExpandedChanged(!widget.isExpanded);
  }

  void _togglePause() {
    HapticFeedback.selectionClick();
    final willPause = !widget.controller.isPaused;
    widget.controller.togglePause();
    // Mettre en pause développe automatiquement la pilule
    if (willPause && !widget.isExpanded) {
      widget.onExpandedChanged(true);
    }
  }

  Future<void> _finishActivity() async {
    HapticFeedback.mediumImpact();
    widget.onExpandedChanged(false);
    final scope = AppScope.of(context);
    final draft = widget.controller.stopRecording(addToList: false);
    if (draft == null || !mounted) return;

    // Résout la ville la plus proche de la zone de départ (IGN Géoplateforme)
    ElevationPoint? departure = draft.points.firstOrNull;
    if (departure == null) {
      try {
        departure = await scope.gpsService.getLastKnownPoint();
      } catch (_) {}
    }

    var resolvedDraft = draft;
    if (departure != null) {
      final geocoder = GeocodingService();
      try {
        final city = await geocoder.reverseNearestCity(
          lat: departure.lat,
          lng: departure.lng,
          offlineOnly: scope.mapController.offlineOnly,
        );
        final fallbackLabel = '${departure.lat.toStringAsFixed(2)}°N, '
            '${departure.lng.toStringAsFixed(2)}°E';
        resolvedDraft = draft.copyWith(
          massif: city ?? fallbackLabel,
          points: draft.points.isEmpty
              ? <ElevationPoint>[departure]
              : draft.points,
        );
      } finally {
        geocoder.dispose();
      }
    }

    if (!mounted) return;
    final validated =
        await ActivitySummaryDialog.show(context, track: resolvedDraft);
    if (validated && mounted) {
      widget.controller.addTrack(resolvedDraft);
    }
  }

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    final isRecording = controller.isRecording;
    final isPaused = controller.isPaused;
    final isOnTracks = widget.currentTab == AppTab.tracks;
    final isOnMap = widget.currentTab == AppTab.map;

    final showIdleButtons = !isRecording && isOnTracks && !widget.isHidden;
    final showPill = isRecording && !widget.isHidden;
    final isExpanded = isRecording && widget.isExpanded;
    final isMini = isRecording && isOnMap && !isExpanded;
    final isCompact = isRecording && !isOnMap && !isExpanded;

    final double pillWidth;
    final double pillHeight;
    final double pillRadius;
    if (isExpanded) {
      pillWidth = 326.0;
      pillHeight = 266.0;
      pillRadius = 28.0;
    } else if (isMini) {
      pillWidth = 148.0;
      pillHeight = 52.0;
      pillRadius = 26.0;
    } else {
      pillWidth = 300.0;
      pillHeight = 64.0;
      pillRadius = 32.0;
    }

    // Géométrie continue du bouton Pause blanc
    final double pauseLeft;
    final double pauseTop;
    final double pauseWidth;
    final double pauseHeight;
    if (isExpanded) {
      pauseLeft = 22.0;
      pauseTop = 196.0;
      pauseWidth = isPaused ? 144.0 : 282.0;
      pauseHeight = 50.0;
    } else if (isMini) {
      pauseLeft = 7.0;
      pauseTop = 7.0;
      pauseWidth = 38.0;
      pauseHeight = 38.0;
    } else {
      pauseLeft = 9.0;
      pauseTop = 9.0;
      pauseWidth = 46.0;
      pauseHeight = 46.0;
    }

    // Géométrie continue du chrono (aligné verticalement au centre en compact, centré horizontalement en déplié)
    final double timerLeft = isExpanded ? 0.0 : (isMini ? 56.0 : 68.0);
    final double timerWidth = isExpanded ? pillWidth : 88.0;
    final double timerTop = isExpanded ? 18.0 : 0.0;
    final double timerHeight = isExpanded ? 38.0 : pillHeight;
    final double timerFontSize = isExpanded ? 28.0 : (isMini ? 16.0 : 17.0);

    return Stack(
      alignment: Alignment.bottomCenter,
      clipBehavior: Clip.none,
      children: <Widget>[
        // Couche 1 : Boutons au repos ("Activité" + "+" GPX) — apparaissent depuis le bas scale 0 -> 1
        IgnorePointer(
          ignoring: !showIdleButtons,
          child: AnimatedSlide(
            offset: showIdleButtons ? Offset.zero : const Offset(0, 0.55),
            duration: _appearDuration,
            curve: _morphCurve,
            child: AnimatedScale(
              scale: showIdleButtons ? 1.0 : 0.0,
              alignment: Alignment.bottomCenter,
              duration: _appearDuration,
              curve: _morphCurve,
              child: AnimatedOpacity(
                opacity: showIdleButtons ? 1.0 : 0.0,
                duration: const Duration(milliseconds: 420),
                curve: _morphCurve,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    GestureDetector(
                      onTap: widget.onStartActivity,
                      behavior: HitTestBehavior.opaque,
                      child: Container(
                        height: 56,
                        padding: const EdgeInsets.symmetric(horizontal: 24),
                        decoration: BoxDecoration(
                          color: AppColors.deepMidnightBlue,
                          borderRadius: BorderRadius.circular(
                            AppDimensions.pillRadius,
                          ),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            Icon(
                              Icons.play_arrow_rounded,
                              color: AppColors.pureWhite,
                              size: 24,
                            ),
                            SizedBox(width: 8),
                            Text(
                              'Activité',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                                color: AppColors.pureWhite,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    GestureDetector(
                      onTap: widget.onImportGpx,
                      behavior: HitTestBehavior.opaque,
                      child: FrostedGlassSurface(
                        borderRadius: BorderRadius.circular(
                          AppDimensions.pillRadius,
                        ),
                        topAlpha: 0x9E,
                        bottomAlpha: 0x7A,
                        child: const SizedBox(
                          width: 56,
                          height: 56,
                          child: Icon(
                            Icons.add_rounded,
                            color: AppColors.deepMidnightBlue,
                            size: 26,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        // Couche 2 : Pilule d'activité — se ferme toujours en scale 0 vers le bas
        IgnorePointer(
          ignoring: !showPill,
          child: AnimatedSlide(
            offset: showPill ? Offset.zero : const Offset(0, 0.55),
            duration: _appearDuration,
            curve: _morphCurve,
            child: AnimatedScale(
              scale: showPill ? 1.0 : 0.0,
              alignment: Alignment.bottomCenter,
              duration: _appearDuration,
              curve: _morphCurve,
              child: AnimatedOpacity(
                opacity: showPill ? 1.0 : 0.0,
                duration: const Duration(milliseconds: 420),
                curve: _morphCurve,
                child: GestureDetector(
                  onTap: _toggleExpanded,
                  behavior: HitTestBehavior.opaque,
                  child: TweenAnimationBuilder<double>(
                    tween: Tween<double>(end: pillRadius),
                    duration: _morphDuration,
                    curve: _morphCurve,
                    builder: (context, radius, child) {
                      return FrostedGlassSurface(
                        borderRadius: BorderRadius.circular(radius),
                        topAlpha: 0xA6,
                        bottomAlpha: 0x85,
                        child: child ?? const SizedBox.shrink(),
                      );
                    },
                    child: AnimatedContainer(
                      duration: _morphDuration,
                      curve: _morphCurve,
                      width: pillWidth,
                      height: pillHeight,
                      child: Stack(
                        clipBehavior: Clip.hardEdge,
                        children: <Widget>[
                          // 1. Chrono persistant (centré verticalement en compact, centré horizontalement en déplié)
                          AnimatedPositioned(
                            duration: _morphDuration,
                            curve: _morphCurve,
                            left: timerLeft,
                            top: timerTop,
                            width: timerWidth,
                            height: timerHeight,
                            child: AnimatedAlign(
                              duration: _morphDuration,
                              curve: _morphCurve,
                              alignment: isExpanded
                                  ? Alignment.center
                                  : Alignment.centerLeft,
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: <Widget>[
                                  _buildStatusDot(isPaused),
                                  SizedBox(width: isExpanded ? 10 : 8),
                                  AnimatedDefaultTextStyle(
                                    duration: _morphDuration,
                                    curve: _morphCurve,
                                    style: TextStyle(
                                      fontSize: timerFontSize,
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: isExpanded ? -0.6 : -0.1,
                                      fontFeatures: const <FontFeature>[
                                        FontFeature.tabularFigures(),
                                      ],
                                      color: AppColors.deepMidnightBlue,
                                    ),
                                    child: Text(
                                      _formatDuration(
                                        controller.recordingDuration,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          // 2. Métriques inline compactes alignées verticalement, sans point séparateur
                          AnimatedPositioned(
                            duration: _morphDuration,
                            curve: _morphCurve,
                            left: isCompact ? 154.0 : 128.0,
                            top: 0,
                            height: isCompact ? pillHeight : 52.0,
                            child: IgnorePointer(
                              child: AnimatedOpacity(
                                opacity: isCompact ? 1.0 : 0.0,
                                duration: const Duration(milliseconds: 200),
                                curve: _morphCurve,
                                child: Align(
                                  alignment: Alignment.centerLeft,
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: <Widget>[
                                      _InlineMetric(
                                        value: GeoUtils.formatDistance(
                                          controller.recordingDistanceMeters,
                                        ),
                                      ),
                                      const SizedBox(width: 14),
                                      _InlineMetric(
                                        value: GeoUtils.formatElevation(
                                          controller.recordingGainMeters,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                          // 3. Grille 2×2 en mode déplié (texte + légende centrés dans chaque partie)
                          AnimatedPositioned(
                            duration: _morphDuration,
                            curve: _morphCurve,
                            left: 22.0,
                            right: 22.0,
                            top: isExpanded ? 72.0 : 48.0,
                            child: IgnorePointer(
                              ignoring: !isExpanded,
                              child: AnimatedOpacity(
                                opacity: isExpanded ? 1.0 : 0.0,
                                duration: const Duration(milliseconds: 260),
                                curve: _morphCurve,
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: <Widget>[
                                    Row(
                                      children: <Widget>[
                                        Expanded(
                                          child: _StatCell(
                                            label: 'DISTANCE',
                                            value: GeoUtils.formatDistance(
                                              controller
                                                  .recordingDistanceMeters,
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
                                    const SizedBox(height: 14),
                                    Row(
                                      children: <Widget>[
                                        Expanded(
                                          child: _StatCell(
                                            label: 'D-',
                                            value:
                                                '-${controller.recordingLossMeters.round()} m',
                                          ),
                                        ),
                                        Expanded(
                                          child: _StatCell(
                                            label: 'VITESSE MAX',
                                            value:
                                                '${controller.recordingMaxSpeedKmh.toStringAsFixed(0)} km/h',
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          // 4. Bouton "Terminer" rouge à droite (uniquement en pause)
                          AnimatedPositioned(
                            duration: _morphDuration,
                            curve: _morphCurve,
                            left: isExpanded && isPaused ? 176.0 : 210.0,
                            top: 196.0,
                            width: 128.0,
                            height: 50.0,
                            child: IgnorePointer(
                              ignoring: !(isExpanded && isPaused),
                              child: AnimatedOpacity(
                                opacity: isExpanded && isPaused ? 1.0 : 0.0,
                                duration: const Duration(milliseconds: 260),
                                curve: _morphCurve,
                                child: AnimatedScale(
                                  scale: isExpanded && isPaused ? 1.0 : 0.88,
                                  duration: _morphDuration,
                                  curve: _morphCurve,
                                  child: GestureDetector(
                                    onTap: _finishActivity,
                                    behavior: HitTestBehavior.opaque,
                                    child: Container(
                                      alignment: Alignment.center,
                                      decoration: BoxDecoration(
                                        color: AppColors.slope40,
                                        borderRadius: BorderRadius.circular(
                                          AppDimensions.pillRadius,
                                        ),
                                      ),
                                      child: const Text(
                                        'Terminer',
                                        style: TextStyle(
                                          fontSize: 15,
                                          fontWeight: FontWeight.w600,
                                          color: AppColors.pureWhite,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                          // 5. Bouton Pause blanc morphant (rond à gauche -> centré avec texte -> gauche en pause)
                          AnimatedPositioned(
                            duration: _morphDuration,
                            curve: _morphCurve,
                            left: pauseLeft,
                            top: pauseTop,
                            width: pauseWidth,
                            height: pauseHeight,
                            child: GestureDetector(
                              onTap: _togglePause,
                              behavior: HitTestBehavior.opaque,
                              child: Container(
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: AppColors.pureWhite,
                                  borderRadius: BorderRadius.circular(
                                    AppDimensions.pillRadius,
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: <Widget>[
                                    AnimatedSwitcher(
                                      duration:
                                          const Duration(milliseconds: 200),
                                      child: Icon(
                                        isPaused
                                            ? Icons.play_arrow_rounded
                                            : Icons.pause_rounded,
                                        key: ValueKey<bool>(isPaused),
                                        color: AppColors.deepMidnightBlue,
                                        size: isMini ? 20 : 23,
                                      ),
                                    ),
                                    AnimatedSize(
                                      duration: _morphDuration,
                                      curve: _morphCurve,
                                      alignment: Alignment.centerLeft,
                                      child: isExpanded
                                          ? Padding(
                                              padding:
                                                  const EdgeInsets.only(left: 8),
                                              child: AnimatedSwitcher(
                                                duration: const Duration(
                                                  milliseconds: 200,
                                                ),
                                                child: Text(
                                                  isPaused
                                                      ? 'Reprendre'
                                                      : 'Pause',
                                                  key: ValueKey<bool>(isPaused),
                                                  maxLines: 1,
                                                  style: const TextStyle(
                                                    fontSize: 15,
                                                    fontWeight: FontWeight.w600,
                                                    color: AppColors
                                                        .deepMidnightBlue,
                                                  ),
                                                ),
                                              ),
                                            )
                                          : const SizedBox.shrink(),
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
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildStatusDot(bool isPaused) {
    if (isPaused) {
      return Container(
        width: 8,
        height: 8,
        decoration: const BoxDecoration(
          color: AppColors.slope35,
          shape: BoxShape.circle,
        ),
      );
    }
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
}

final class _InlineMetric extends StatelessWidget {
  const _InlineMetric({required this.value});

  final String value;

  @override
  Widget build(BuildContext context) {
    return Text(
      value,
      style: const TextStyle(
        fontSize: 15,
        fontWeight: FontWeight.w600,
        fontFeatures: <FontFeature>[FontFeature.tabularFigures()],
        color: AppColors.deepMidnightBlue,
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
      crossAxisAlignment: CrossAxisAlignment.center,
      children: <Widget>[
        Text(
          label,
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.6,
            color: Color(0x990C1E3E),
          ),
        ),
        const SizedBox(height: 3),
        Text(
          value,
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 19,
            fontWeight: FontWeight.w600,
            fontFeatures: <FontFeature>[FontFeature.tabularFigures()],
            color: AppColors.deepMidnightBlue,
          ),
        ),
      ],
    );
  }
}
