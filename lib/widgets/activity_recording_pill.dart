import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:cime/controllers/navigation_controller.dart';
import 'package:cime/controllers/track_controller.dart';
import 'package:cime/core/theme/app_colors.dart';
import 'package:cime/core/theme/app_dimensions.dart';
import 'package:cime/utils/geo_utils.dart';
import 'package:cime/widgets/frosted_glass_surface.dart';

/// Pilule d'activité à morphisme continu (un seul Stack chorégraphié) :
/// - Le bouton "Activité" se transforme physiquement en bouton Pause circulaire à gauche,
///   puis glisse et s'élargit au centre en bas lors du déploiement, puis se décale à gauche
///   en pause pour laisser apparaître "Terminer" à droite.
/// - Le chrono se déplace et change de taille fluidement dans le même widget.
final class ActivityRecordingPill extends StatefulWidget {
  const ActivityRecordingPill({
    super.key,
    required this.controller,
    required this.currentTab,
    required this.isHidden,
    required this.onStartActivity,
    required this.onImportGpx,
  });

  final TrackController controller;
  final AppTab currentTab;
  final bool isHidden;
  final VoidCallback onStartActivity;
  final VoidCallback onImportGpx;

  @override
  State<ActivityRecordingPill> createState() => _ActivityRecordingPillState();
}

final class _ActivityRecordingPillState extends State<ActivityRecordingPill>
    with SingleTickerProviderStateMixin {
  static const Duration _morphDuration = Duration(milliseconds: 440);
  static const Curve _morphCurve = Cubic(0.18, 1.0, 0.30, 1.0);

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
    if (widget.currentTab == AppTab.map &&
        oldWidget.currentTab != AppTab.map &&
        _isExpanded) {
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
    return hours > 0 ? '$hours:$minutes:$seconds' : '$minutes:$seconds';
  }

  void _toggleExpanded() {
    HapticFeedback.selectionClick();
    setState(() => _isExpanded = !_isExpanded);
  }

  void _togglePause() {
    HapticFeedback.selectionClick();
    widget.controller.togglePause();
  }

  void _finishActivity() {
    HapticFeedback.mediumImpact();
    setState(() => _isExpanded = false);
    widget.controller.stopRecording();
  }

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    final isRecording = controller.isRecording;
    final isPaused = controller.isPaused;
    final isOnTracks = widget.currentTab == AppTab.tracks;
    final isOnMap = widget.currentTab == AppTab.map;
    final isMini = isRecording && isOnMap && !_isExpanded;
    final isCompact = isRecording && !isOnMap && !_isExpanded;
    final isExpanded = isRecording && _isExpanded;

    final isVisible = (isRecording || isOnTracks) && !widget.isHidden;
    final showGpxButton = !isRecording && isOnTracks;

    // Dimensions continues du conteneur principal
    final double containerWidth;
    final double containerHeight;
    final double containerRadius;
    if (!isRecording) {
      containerWidth = 148.0;
      containerHeight = 56.0;
      containerRadius = 28.0;
    } else if (isExpanded) {
      containerWidth = 326.0;
      containerHeight = 264.0;
      containerRadius = 28.0;
    } else if (isMini) {
      containerWidth = 148.0;
      containerHeight = 52.0;
      containerRadius = 26.0;
    } else {
      containerWidth = 296.0;
      containerHeight = 64.0;
      containerRadius = 32.0;
    }

    // Géométrie continue du bouton principal (Activité -> Pause rond -> Pause large -> Reprendre gauche)
    final double btnLeft;
    final double btnTop;
    final double btnWidth;
    final double btnHeight;
    if (!isRecording) {
      btnLeft = 0.0;
      btnTop = 0.0;
      btnWidth = 148.0;
      btnHeight = 56.0;
    } else if (isExpanded) {
      btnLeft = 22.0;
      btnTop = 194.0;
      btnWidth = isPaused ? 144.0 : 282.0;
      btnHeight = 50.0;
    } else if (isMini) {
      btnLeft = 7.0;
      btnTop = 7.0;
      btnWidth = 38.0;
      btnHeight = 38.0;
    } else {
      btnLeft = 9.0;
      btnTop = 9.0;
      btnWidth = 46.0;
      btnHeight = 46.0;
    }

    final showBtnLabel = !isRecording || isExpanded;
    final btnLabel = !isRecording
        ? 'Activité'
        : (isPaused ? 'Reprendre' : 'Pause');
    final btnIcon = !isRecording || isPaused
        ? Icons.play_arrow_rounded
        : Icons.pause_rounded;

    // Géométrie continue du chrono (se centre horizontalement et grandit au déploiement)
    final double timerLeft = isExpanded ? 0.0 : (isMini ? 56.0 : 68.0);
    final double timerWidth = isExpanded ? containerWidth : 92.0;
    final double timerTop = isExpanded ? 18.0 : (isMini ? 15.0 : 21.0);
    final double timerFontSize = isExpanded ? 28.0 : (isMini ? 16.0 : 17.0);

    final Color btnBg =
        isRecording ? AppColors.pureWhite : AppColors.deepMidnightBlue;
    final Color btnFg =
        isRecording ? AppColors.deepMidnightBlue : AppColors.pureWhite;

    return IgnorePointer(
      ignoring: !isVisible,
      child: AnimatedScale(
        scale: isVisible ? 1.0 : 0.0,
        alignment: Alignment.bottomCenter,
        duration: _morphDuration,
        curve: _morphCurve,
        child: AnimatedOpacity(
          opacity: isVisible ? 1.0 : 0.0,
          duration: const Duration(milliseconds: 280),
          curve: _morphCurve,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: <Widget>[
              GestureDetector(
                onTap: isRecording ? _toggleExpanded : null,
                behavior: HitTestBehavior.opaque,
                child: TweenAnimationBuilder<double>(
                  tween: Tween<double>(end: containerRadius),
                  duration: _morphDuration,
                  curve: _morphCurve,
                  builder: (context, radius, child) {
                    return FrostedGlassSurface(
                      borderRadius: BorderRadius.circular(radius),
                      topAlpha: isRecording ? 0xA6 : 0x00,
                      bottomAlpha: isRecording ? 0x85 : 0x00,
                      blurSigma: isRecording ? 14.0 : 0.0,
                      noiseOpacity: isRecording ? 0.045 : 0.0,
                      child: child ?? const SizedBox.shrink(),
                    );
                  },
                  child: AnimatedContainer(
                    duration: _morphDuration,
                    curve: _morphCurve,
                    width: containerWidth,
                    height: containerHeight,
                    child: Stack(
                      clipBehavior: Clip.hardEdge,
                      children: <Widget>[
                        // 1. Chrono persistant qui glisse au centre et grandit pendant le morphisme
                        AnimatedPositioned(
                          duration: _morphDuration,
                          curve: _morphCurve,
                          left: timerLeft,
                          top: timerTop,
                          width: timerWidth,
                          child: AnimatedOpacity(
                            opacity: isRecording ? 1.0 : 0.0,
                            duration: const Duration(milliseconds: 260),
                            curve: _morphCurve,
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
                        ),
                        // 2. Métriques inline compactes (Distance · D+)
                        AnimatedPositioned(
                          duration: _morphDuration,
                          curve: _morphCurve,
                          left: isCompact ? 142.0 : 120.0,
                          top: isCompact ? 22.0 : 14.0,
                          child: IgnorePointer(
                            child: AnimatedOpacity(
                              opacity: isCompact ? 1.0 : 0.0,
                              duration: const Duration(milliseconds: 200),
                              curve: _morphCurve,
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: <Widget>[
                                  const _DotSeparator(),
                                  _InlineMetric(
                                    value: GeoUtils.formatDistance(
                                      controller.recordingDistanceMeters,
                                    ),
                                  ),
                                  const _DotSeparator(),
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
                        // 3. Grille complète 2×2 en mode déplié (Distance, D+, D-, Vitesse max)
                        AnimatedPositioned(
                          duration: _morphDuration,
                          curve: _morphCurve,
                          left: 22.0,
                          right: 22.0,
                          top: isExpanded ? 68.0 : 44.0,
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
                        // 4. Bouton "Terminer" à droite : apparaît uniquement en pause en mode déplié
                        AnimatedPositioned(
                          duration: _morphDuration,
                          curve: _morphCurve,
                          left: isExpanded && isPaused ? 176.0 : 210.0,
                          top: 194.0,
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
                                      color: AppColors.deepMidnightBlue,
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
                        // 5. Bouton morphant unique : Activité -> Pause rond gauche -> Pause centré bas -> Reprendre gauche
                        AnimatedPositioned(
                          duration: _morphDuration,
                          curve: _morphCurve,
                          left: btnLeft,
                          top: btnTop,
                          width: btnWidth,
                          height: btnHeight,
                          child: GestureDetector(
                            onTap: isRecording
                                ? _togglePause
                                : widget.onStartActivity,
                            behavior: HitTestBehavior.opaque,
                            child: AnimatedContainer(
                              duration: _morphDuration,
                              curve: _morphCurve,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: btnBg,
                                borderRadius: BorderRadius.circular(
                                  AppDimensions.pillRadius,
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: <Widget>[
                                  AnimatedSwitcher(
                                    duration: const Duration(milliseconds: 200),
                                    child: Icon(
                                      btnIcon,
                                      key: ValueKey<IconData>(btnIcon),
                                      color: btnFg,
                                      size: isMini ? 20 : 23,
                                    ),
                                  ),
                                  AnimatedSize(
                                    duration: _morphDuration,
                                    curve: _morphCurve,
                                    alignment: Alignment.centerLeft,
                                    child: showBtnLabel
                                        ? Padding(
                                            padding:
                                                const EdgeInsets.only(left: 8),
                                            child: AnimatedSwitcher(
                                              duration: const Duration(
                                                milliseconds: 200,
                                              ),
                                              child: Text(
                                                btnLabel,
                                                key: ValueKey<String>(btnLabel),
                                                maxLines: 1,
                                                style: TextStyle(
                                                  fontSize: 15,
                                                  fontWeight: FontWeight.w600,
                                                  color: btnFg,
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
              // Bouton circulaire "+" GPX (se replie au lancement de l'activité)
              AnimatedSize(
                duration: _morphDuration,
                curve: _morphCurve,
                alignment: Alignment.centerLeft,
                child: showGpxButton
                    ? Padding(
                        padding: const EdgeInsets.only(left: 10),
                        child: GestureDetector(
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
                      )
                    : const SizedBox.shrink(),
              ),
            ],
          ),
        ),
      ),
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

final class _DotSeparator extends StatelessWidget {
  const _DotSeparator();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.symmetric(horizontal: 7),
      child: Text(
        '·',
        style: TextStyle(
          fontSize: 16,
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
            fontSize: 11,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.6,
            color: Color(0x990C1E3E),
          ),
        ),
        const SizedBox(height: 3),
        Text(
          value,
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
