import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:cime/controllers/navigation_controller.dart';
import 'package:cime/controllers/track_controller.dart';
import 'package:cime/core/theme/app_colors.dart';
import 'package:cime/core/theme/app_dimensions.dart';
import 'package:cime/utils/geo_utils.dart';
import 'package:cime/widgets/frosted_glass_surface.dart';

/// Dock unifié d'activité avec morphing continu :
/// - Sur `Traces` au repos : bouton "Activité" + bouton circulaire `+` GPX
/// - Au lancement : le bouton "Activité" se transforme en pilule d'enregistrement
/// - Pilule compacte : bouton Pause circulaire à gauche + Durée · Distance · D+
/// - Sur `Carte` : mini pilule Pause circulaire + Durée uniquement
/// - Au clic : morphing organique (corner radius continu) vers toutes les métriques,
///   bouton Pause centré avec texte, puis décalé à gauche pour révéler "Terminer" en pause
/// - À la fermeture : redevient le bouton "Activité" sur `Traces`, sinon scale vers 0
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
  static const Duration _morphDuration = Duration(milliseconds: 420);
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
    final isOnTracks = widget.currentTab == AppTab.tracks;
    final isOnMap = widget.currentTab == AppTab.map;

    // Visible si enregistrement en cours OU au repos sur l'onglet Traces
    final isVisible = (isRecording || isOnTracks) && !widget.isHidden;
    final showGpxButton = !isRecording && isOnTracks;
    final targetRadius = _isExpanded ? 28.0 : 32.0;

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
              // Conteneur principal morphant : bouton Activité <-> pilule <-> panneau déplié
              TweenAnimationBuilder<double>(
                tween: Tween<double>(end: targetRadius),
                duration: _morphDuration,
                curve: _morphCurve,
                builder: (context, radius, child) {
                  return GestureDetector(
                    onTap: isRecording ? _toggleExpanded : widget.onStartActivity,
                    behavior: HitTestBehavior.opaque,
                    child: FrostedGlassSurface(
                      borderRadius: BorderRadius.circular(radius),
                      topAlpha: isRecording ? 0xA6 : 0x00,
                      bottomAlpha: isRecording ? 0x85 : 0x00,
                      blurSigma: isRecording ? 14.0 : 0.0,
                      noiseOpacity: isRecording ? 0.045 : 0.0,
                      child: AnimatedContainer(
                        duration: _morphDuration,
                        curve: _morphCurve,
                        decoration: BoxDecoration(
                          color: isRecording
                              ? Colors.transparent
                              : AppColors.deepMidnightBlue,
                          borderRadius: BorderRadius.circular(radius),
                        ),
                        child: child,
                      ),
                    ),
                  );
                },
                child: AnimatedSize(
                  duration: _morphDuration,
                  curve: _morphCurve,
                  alignment: Alignment.bottomCenter,
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 300),
                    switchInCurve: _morphCurve,
                    switchOutCurve: Curves.easeIn,
                    layoutBuilder: (currentChild, previousChildren) {
                      return Stack(
                        alignment: Alignment.center,
                        children: <Widget>[
                          ...previousChildren,
                          ?currentChild,
                        ],
                      );
                    },
                    transitionBuilder: (child, animation) {
                      return FadeTransition(
                        opacity: animation,
                        child: ScaleTransition(
                          scale: Tween<double>(begin: 0.92, end: 1.0)
                              .animate(animation),
                          child: child,
                        ),
                      );
                    },
                    child: !isRecording
                        ? _buildStartButton()
                        : (_isExpanded
                            ? _buildExpanded(controller)
                            : (isOnMap
                                ? _buildMapMini(controller)
                                : _buildCompact(controller))),
                  ),
                ),
              ),
              // Bouton circulaire "+" GPX qui se replie quand l'activité démarre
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

  Widget _buildStartButton() {
    return const Padding(
      key: ValueKey<String>('idle_start'),
      padding: EdgeInsets.symmetric(horizontal: 24, vertical: 16),
      child: Row(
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
    );
  }

  Widget _buildRoundPauseButton(bool isPaused, {double size = 44}) {
    return GestureDetector(
      onTap: _togglePause,
      behavior: HitTestBehavior.opaque,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 260),
        curve: _morphCurve,
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: isPaused
              ? AppColors.electricCobalt
              : AppColors.deepMidnightBlue,
          borderRadius: BorderRadius.circular(AppDimensions.pillRadius),
        ),
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 200),
          child: Icon(
            isPaused ? Icons.play_arrow_rounded : Icons.pause_rounded,
            key: ValueKey<bool>(isPaused),
            color: AppColors.pureWhite,
            size: size * 0.52,
          ),
        ),
      ),
    );
  }

  Widget _buildStatusDot(bool isPaused) {
    if (isPaused) {
      return Container(
        width: 9,
        height: 9,
        decoration: const BoxDecoration(
          color: AppColors.slope35,
          shape: BoxShape.circle,
        ),
      );
    }
    return FadeTransition(
      opacity: Tween<double>(begin: 0.35, end: 1.0).animate(_pulseController),
      child: Container(
        width: 9,
        height: 9,
        decoration: const BoxDecoration(
          color: AppColors.slope40,
          shape: BoxShape.circle,
        ),
      ),
    );
  }

  /// Sur la carte : bouton pause circulaire à gauche + durée uniquement.
  Widget _buildMapMini(TrackController controller) {
    return Padding(
      key: const ValueKey<String>('map_mini'),
      padding: const EdgeInsets.fromLTRB(7, 7, 18, 7),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          _buildRoundPauseButton(controller.isPaused, size: 38),
          const SizedBox(width: 12),
          _buildStatusDot(controller.isPaused),
          const SizedBox(width: 8),
          Text(
            _formatDuration(controller.recordingDuration),
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              fontFeatures: <FontFeature>[FontFeature.tabularFigures()],
              color: AppColors.deepMidnightBlue,
            ),
          ),
        ],
      ),
    );
  }

  /// Sur les autres pages : bouton pause circulaire à gauche + Durée · Distance · D+.
  Widget _buildCompact(TrackController controller) {
    return Padding(
      key: const ValueKey<String>('compact'),
      padding: const EdgeInsets.fromLTRB(9, 9, 20, 9),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          _buildRoundPauseButton(controller.isPaused, size: 46),
          const SizedBox(width: 14),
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
        ],
      ),
    );
  }

  /// Déplié : toutes les métriques + bouton Pause centré avec texte qui se décale
  /// à gauche pour faire apparaître "Terminer" à droite uniquement en pause.
  Widget _buildExpanded(TrackController controller) {
    final isPaused = controller.isPaused;
    final maxSpeed = '${controller.recordingMaxSpeedKmh.toStringAsFixed(0)} km/h';

    return Padding(
      key: const ValueKey<String>('expanded'),
      padding: const EdgeInsets.fromLTRB(22, 20, 22, 20),
      child: SizedBox(
        width: 326,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Row(
              children: <Widget>[
                _buildStatusDot(isPaused),
                const SizedBox(width: 10),
                Text(
                  _formatDuration(controller.recordingDuration),
                  style: const TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.6,
                    fontFeatures: <FontFeature>[FontFeature.tabularFigures()],
                    color: AppColors.deepMidnightBlue,
                  ),
                ),
                const Spacer(),
                const Icon(
                  Icons.keyboard_arrow_down_rounded,
                  size: 24,
                  color: AppColors.deepMidnightBlue,
                ),
              ],
            ),
            const SizedBox(height: 18),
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
            const SizedBox(height: 14),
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
            const SizedBox(height: 20),
            // Zone actions : Pause centré avec texte ; en pause, décale à gauche + "Terminer" apparaît à droite
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                Expanded(
                  child: GestureDetector(
                    onTap: _togglePause,
                    behavior: HitTestBehavior.opaque,
                    child: AnimatedContainer(
                      duration: _morphDuration,
                      curve: _morphCurve,
                      height: 50,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: isPaused
                            ? AppColors.electricCobalt
                            : AppColors.deepMidnightBlue,
                        borderRadius: BorderRadius.circular(
                          AppDimensions.pillRadius,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          Icon(
                            isPaused
                                ? Icons.play_arrow_rounded
                                : Icons.pause_rounded,
                            color: AppColors.pureWhite,
                            size: 22,
                          ),
                          const SizedBox(width: 8),
                          AnimatedSwitcher(
                            duration: const Duration(milliseconds: 220),
                            child: Text(
                              isPaused ? 'Reprendre' : 'Pause',
                              key: ValueKey<bool>(isPaused),
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                                color: AppColors.pureWhite,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                AnimatedSize(
                  duration: _morphDuration,
                  curve: _morphCurve,
                  alignment: Alignment.centerRight,
                  child: isPaused
                      ? Padding(
                          padding: const EdgeInsets.only(left: 10),
                          child: AnimatedOpacity(
                            opacity: isPaused ? 1.0 : 0.0,
                            duration: const Duration(milliseconds: 260),
                            curve: _morphCurve,
                            child: GestureDetector(
                              onTap: _finishActivity,
                              behavior: HitTestBehavior.opaque,
                              child: Container(
                                height: 50,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 22,
                                ),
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
                        )
                      : const SizedBox.shrink(),
                ),
              ],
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
        fontSize: isPrimary ? 17 : 15,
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
      padding: EdgeInsets.symmetric(horizontal: 9),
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
