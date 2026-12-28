// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'package:material_ui/material_ui.dart';
import 'package:cime/controllers/app_scope.dart';
import 'package:cime/controllers/track_controller.dart';
import 'package:cime/core/theme/app_animations.dart';
import 'package:cime/core/theme/app_colors.dart';
import 'package:cime/dialogs/activity_summary_dialog.dart';
import 'package:cime/models/elevation_point.dart';
import 'package:cime/services/geocoding_service.dart';
import 'package:cime/utils/geo_utils.dart';
import 'package:cime/widgets/generic/cime_loader.dart';
import 'package:cime/widgets/generic/cime_pill_button.dart';
import 'package:cime/widgets/generic/frosted_glass_surface.dart';
import 'package:cime/utils/cime_haptics.dart';

/// Pilule d'activité persistante : format minimaliste partout (bouton pause + chrono),
/// ouverture auto en pause, stats centrées, boutons "Reprendre" et "Terminer" au style
/// unifié [CimePillButton], et fermeture systématique en scale 0 vers le bas.
final class ActivityRecordingPill extends StatefulWidget {
  const ActivityRecordingPill({
    super.key,
    required this.controller,
    required this.isExpanded,
    required this.isHidden,
    required this.onExpandedChanged,
  });

  final TrackController controller;
  final bool isExpanded;
  final bool isHidden;
  final ValueChanged<bool> onExpandedChanged;

  @override
  State<ActivityRecordingPill> createState() => _ActivityRecordingPillState();
}

final class _ActivityRecordingPillState extends State<ActivityRecordingPill>
    with SingleTickerProviderStateMixin {
  static const Duration _morphDuration = Duration(milliseconds: 420);
  static const Duration _appearDuration = Duration(milliseconds: 650);
  static const Curve _morphCurve = AppAnimations.appleCurve;

  final GlobalKey _pillSurfaceKey = GlobalKey();
  late final AnimationController _pulseController;
  bool _isFinalizing = false;
  bool _isMorphedToSummary = false;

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
    if (_isFinalizing) return;
    CimeHaptics.selection();
    widget.onExpandedChanged(!widget.isExpanded);
  }

  void _togglePause() {
    if (_isFinalizing) return;
    CimeHaptics.selection();
    final willPause = !widget.controller.isPaused;
    widget.controller.togglePause();
    // Mettre en pause développe automatiquement la pilule
    if (willPause && !widget.isExpanded) {
      widget.onExpandedChanged(true);
    }
  }

  Future<void> _finishActivity() async {
    if (_isFinalizing) return;
    CimeHaptics.medium();

    final scope = AppScope.of(context);
    setState(() => _isFinalizing = true);

    final draft = widget.controller.stopRecording(addToList: false);
    if (draft == null || !mounted) {
      if (mounted) {
        setState(() => _isFinalizing = false);
        widget.onExpandedChanged(false);
      }
      return;
    }

    // Résout rapidement la position de départ (points -> GPS mémoire -> dernier fix OS)
    ElevationPoint? departure =
        draft.points.firstOrNull ?? scope.mapController.currentPosition;
    if (departure == null) {
      try {
        departure = await scope.gpsService
            .getLastKnownPoint()
            .timeout(const Duration(milliseconds: 800));
      } catch (_) {}
    }

    var resolvedDraft = draft;
    if (departure != null) {
      final geocoder = GeocodingService();
      try {
        final city = await geocoder.reverseNearestCity(
          lat: departure.lat,
          lng: departure.lng,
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

    Rect? sourceRect;
    final renderBox =
        _pillSurfaceKey.currentContext?.findRenderObject() as RenderBox?;
    if (renderBox != null && renderBox.hasSize) {
      sourceRect = renderBox.localToGlobal(Offset.zero) & renderBox.size;
    }

    setState(() => _isMorphedToSummary = true);
    widget.onExpandedChanged(false);

    final validated = await ActivitySummaryDialog.show(
      context,
      track: resolvedDraft,
      sourceRect: sourceRect,
      sourceRadius: 28.0,
      morphOverlayChild: const CimeLoader(size: 32),
    );
    if (validated && mounted) {
      // Laisse la popup glisser vers le bas avant d'insérer la carte en haut
      // de la liste pour garantir deux animations fluides et bien visibles.
      await Future<void>.delayed(const Duration(milliseconds: 220));
      if (mounted) {
        widget.controller.addTrack(resolvedDraft);
      }
    }
    if (mounted) {
      setState(() {
        _isFinalizing = false;
        _isMorphedToSummary = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final controller = widget.controller;
    final isRecording = controller.isRecording;
    final isPaused = controller.isPaused;

    final showPill =
        (isRecording || (_isFinalizing && !_isMorphedToSummary)) &&
            !widget.isHidden;
    final isExpanded = (_isFinalizing && !_isMorphedToSummary) ||
        (isRecording && widget.isExpanded);
    final appearDuration =
        _isMorphedToSummary ? Duration.zero : _appearDuration;
    final morphDuration = _isMorphedToSummary ? Duration.zero : _morphDuration;
    final opacityDuration = _isMorphedToSummary
        ? Duration.zero
        : const Duration(milliseconds: 420);

    final double pillWidth = isExpanded ? 326.0 : 148.0;
    final double pillHeight = isExpanded ? 266.0 : 52.0;
    final double pillRadius = isExpanded ? 28.0 : 26.0;

    // Géométrie continue du bouton Pause blanc
    final double pauseLeft = isExpanded ? 22.0 : 7.0;
    final double pauseTop = isExpanded ? 196.0 : 7.0;
    final double pauseWidth = isExpanded ? (isPaused ? 144.0 : 282.0) : 38.0;
    final double pauseHeight = isExpanded ? 50.0 : 38.0;

    // Géométrie continue du chrono (centré entre le bouton pause et le bord droit en minimaliste, centré en déplié)
    final double timerLeft = isExpanded ? 0.0 : 45.0;
    final double timerWidth = isExpanded ? pillWidth : 103.0;
    final double timerTop = isExpanded ? 18.0 : 0.0;
    final double timerHeight = isExpanded ? 38.0 : pillHeight;
    final double timerFontSize = isExpanded ? 28.0 : 16.0;

    return Visibility(
      visible: !_isMorphedToSummary,
      maintainState: true,
      child: IgnorePointer(
        ignoring: !showPill || _isFinalizing,
        child: AnimatedSlide(
          offset: showPill ? Offset.zero : const Offset(0, 0.55),
          duration: appearDuration,
          curve: _morphCurve,
          child: AnimatedScale(
            scale: showPill ? 1.0 : 0.0,
            alignment: Alignment.bottomCenter,
            duration: appearDuration,
            curve: _morphCurve,
            child: AnimatedOpacity(
              opacity: showPill ? 1.0 : 0.0,
              duration: opacityDuration,
              curve: _morphCurve,
              child: GestureDetector(
                onTap: _toggleExpanded,
                behavior: HitTestBehavior.opaque,
                child: TweenAnimationBuilder<double>(
                  tween: Tween<double>(end: pillRadius),
                  duration: morphDuration,
                  curve: _morphCurve,
                  builder: (context, radius, child) {
                    return FrostedGlassSurface(
                      key: _pillSurfaceKey,
                      borderRadius: BorderRadius.circular(radius),
                      child: child ?? const SizedBox.shrink(),
                    );
                  },
                  child: AnimatedContainer(
                    duration: morphDuration,
                    curve: _morphCurve,
                    width: pillWidth,
                    height: pillHeight,
                    child: Stack(
                      clipBehavior: Clip.hardEdge,
                      children: <Widget>[
                        // Contenu activité (s'efface immédiatement au profit du loader lors de la finalisation)
                        Positioned.fill(
                          child: AnimatedOpacity(
                            opacity: _isFinalizing ? 0.0 : 1.0,
                            duration: const Duration(milliseconds: 180),
                            curve: _morphCurve,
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
                            child: Center(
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
                                      color: AppColors.primaryText(isDark),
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
                          // 2. Grille 2×2 en mode déplié (texte + légende centrés dans chaque partie)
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
                                  child: CimePillButton(
                                    variant: CimeButtonVariant.danger,
                                    height: 50.0,
                                    showNoise: false,
                                    onPressed: _finishActivity,
                                    child: const Text('Terminer'),
                                  ),
                                ),
                              ),
                            ),
                          ),
                          // 5. Bouton Pause / Reprendre morphant (rond à gauche -> centré avec texte -> gauche en pause)
                          AnimatedPositioned(
                            duration: _morphDuration,
                            curve: _morphCurve,
                            left: pauseLeft,
                            top: pauseTop,
                            width: pauseWidth,
                            height: pauseHeight,
                            child: CimePillButton(
                              variant: CimeButtonVariant.secondary,
                              height: pauseHeight,
                              restBorderRadius: isPaused ? 14.0 : null,
                              showNoise: false,
                              onPressed: _togglePause,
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
                                      size: isExpanded ? 23 : 20,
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
                                              ),
                                            ),
                                          )
                                        : const SizedBox.shrink(),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                        // Loader immédiat centré dans la section pendant la préparation du résumé
                        Positioned.fill(
                          child: IgnorePointer(
                            child: AnimatedOpacity(
                              opacity: _isFinalizing ? 1.0 : 0.0,
                              duration: const Duration(milliseconds: 180),
                              curve: _morphCurve,
                              child: const Center(
                                child: CimeLoader(size: 32),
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

final class _StatCell extends StatelessWidget {
  const _StatCell({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: <Widget>[
        Text(
          label,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.6,
            color: isDark
                ? AppColors.darkSecondaryText
                : AppColors.inkBlack.withAlpha(0x99),
          ),
        ),
        const SizedBox(height: 3),
        Text(
          value,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 19,
            fontWeight: FontWeight.w600,
            fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
            color: AppColors.primaryText(isDark),
          ),
        ),
      ],
    );
  }
}
