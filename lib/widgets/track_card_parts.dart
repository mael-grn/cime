import 'package:material_ui/material_ui.dart';
import 'package:cime/core/theme/app_animations.dart';
import 'package:cime/core/theme/app_colors.dart';
import 'package:cime/core/theme/app_dimensions.dart';
import 'package:cime/models/track.dart';
import 'package:cime/utils/cime_haptics.dart';
import 'package:cime/utils/geo_utils.dart';
import 'package:cime/widgets/cime_info_panel.dart';
import 'package:cime/widgets/cime_wave_toggle_button.dart';

/// Panneau de statistiques (ou coordonnées pour un point) dans `TrackDetailDialog`.
final class TrackStatsPanel extends StatelessWidget {
  const TrackStatsPanel({
    super.key,
    required this.track,
    required this.formattedDuration,
  });

  final Track track;
  final String? formattedDuration;

  @override
  Widget build(BuildContext context) {
    return CimeInfoPanel(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      alignment: Alignment.center,
      child: track.isPoint
          ? _PointCoordinatesInfo(track: track)
          : _StatsGrid(track: track, formattedDuration: formattedDuration),
    );
  }
}

final class _PointCoordinatesInfo extends StatelessWidget {
  const _PointCoordinatesInfo({required this.track});

  final Track track;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final point = track.points.firstOrNull;
    final coords = point != null
        ? GeoUtils.formatCoordinates(point.lat, point.lng)
        : '—';

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(
          'COORDONNÉES',
          style: TextStyle(
            fontSize: 10.5,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.7,
            color: AppColors.secondaryText(isDark),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          coords,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
            color: AppColors.primaryText(isDark),
          ),
        ),
      ],
    );
  }
}

final class _StatsGrid extends StatelessWidget {
  const _StatsGrid({
    required this.track,
    required this.formattedDuration,
  });

  final Track track;
  final String? formattedDuration;

  @override
  Widget build(BuildContext context) {
    final duration = formattedDuration;
    final lossLabel = GeoUtils.formatElevation(track.elevationLossMeters)
        .replaceFirst('+', '-');

    if (duration != null) {
      return Column(
        mainAxisAlignment: MainAxisAlignment.center,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: _StatCell(label: 'DURÉE', value: duration, large: true),
              ),
              Expanded(
                child: _StatCell(
                  label: 'DISTANCE',
                  value: GeoUtils.formatDistance(track.distanceMeters),
                  large: true,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: <Widget>[
              Expanded(
                child: _StatCell(
                  label: 'D+',
                  value: GeoUtils.formatElevation(track.elevationGainMeters),
                ),
              ),
              Expanded(
                child: _StatCell(label: 'D-', value: lossLabel),
              ),
              if (track.isActivity)
                Expanded(
                  child: _StatCell(
                    label: 'VITESSE MAX',
                    value:
                        '${(track.maxSpeedKmh ?? 0).toStringAsFixed(0)} km/h',
                  ),
                ),
            ],
          ),
        ],
      );
    }

    return Row(
      children: <Widget>[
        Expanded(
          child: _StatCell(
            label: 'DISTANCE',
            value: GeoUtils.formatDistance(track.distanceMeters),
            large: true,
          ),
        ),
        Expanded(
          child: _StatCell(
            label: 'D+',
            value: GeoUtils.formatElevation(track.elevationGainMeters),
            large: true,
          ),
        ),
        Expanded(
          child: _StatCell(label: 'D-', value: lossLabel, large: true),
        ),
      ],
    );
  }
}

final class _StatCell extends StatelessWidget {
  const _StatCell({
    required this.label,
    required this.value,
    this.large = false,
  });

  final String label;
  final String value;
  final bool large;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(
          label,
          maxLines: 1,
          style: TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.6,
            color: AppColors.secondaryText(isDark),
          ),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          maxLines: 1,
          style: TextStyle(
            fontSize: large ? 19 : 16,
            fontWeight: FontWeight.w700,
            fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
            color: AppColors.primaryText(isDark),
          ),
        ),
      ],
    );
  }
}

/// Ligne d'actions de la popup détail :
/// - Bouton principal « Afficher / Affiché » basé sur `CimeWaveToggleButton`
/// - Bouton compact « Supprimer » rouge carmin alpin avec relief.
final class TrackCardActionsRow extends StatefulWidget {
  const TrackCardActionsRow({
    super.key,
    required this.isVisibleOnMap,
    required this.onToggleMapVisibility,
    required this.onDelete,
  });

  final bool isVisibleOnMap;
  final VoidCallback onToggleMapVisibility;
  final VoidCallback onDelete;

  @override
  State<TrackCardActionsRow> createState() => _TrackCardActionsRowState();
}

final class _TrackCardActionsRowState extends State<TrackCardActionsRow> {
  static const Duration _contentDuration = Duration(milliseconds: 300);
  static const Curve _curve = AppAnimations.appleCurve;

  bool _deletePressed = false;

  @override
  Widget build(BuildContext context) {
    final isVisible = widget.isVisibleOnMap;
    final pillRadius = BorderRadius.circular(AppDimensions.pillRadius);

    return Row(
      children: <Widget>[
        Expanded(
          child: CimeWaveToggleButton(
            height: 48,
            isActive: isVisible,
            onTap: widget.onToggleMapVisibility,
            builder: (context, fgColor) => Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                SizedBox(
                  width: 22,
                  height: 22,
                  child: Center(
                    child: AnimatedSwitcher(
                      duration: _contentDuration,
                      switchInCurve: _curve,
                      switchOutCurve: AppAnimations.appleReverseCurve,
                      transitionBuilder: (child, animation) => FadeTransition(
                        opacity: animation,
                        child: ScaleTransition(
                          scale: Tween<double>(begin: 0.72, end: 1.0)
                              .animate(animation),
                          child: child,
                        ),
                      ),
                      child: Icon(
                        isVisible
                            ? Icons.visibility_rounded
                            : Icons.visibility_off_outlined,
                        key: ValueKey<bool>(isVisible),
                        size: 19,
                        color: fgColor,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  isVisible ? 'Affiché' : 'Afficher',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: fgColor,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 10),
        GestureDetector(
          onTapDown: (_) => setState(() => _deletePressed = true),
          onTapCancel: () => setState(() => _deletePressed = false),
          onTapUp: (_) {
            setState(() => _deletePressed = false);
            CimeHaptics.medium();
            widget.onDelete();
          },
          behavior: HitTestBehavior.opaque,
          child: AnimatedScale(
            scale: _deletePressed ? 0.92 : 1.0,
            duration: const Duration(milliseconds: 110),
            curve: Curves.easeOut,
            child: Container(
              width: 48,
              height: 48,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                borderRadius: pillRadius,
                gradient: const LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  stops: <double>[0.0, 0.48, 1.0],
                  colors: <Color>[
                    AppColors.dangerRedTop,
                    AppColors.dangerRed,
                    AppColors.dangerRedBottom,
                  ],
                ),
                border: Border.all(
                  color: AppColors.pureWhite.withAlpha(0x2A),
                  width: 0.9,
                ),
                boxShadow: <BoxShadow>[
                  BoxShadow(
                    color: AppColors.dangerShadow.withAlpha(0x2B),
                    blurRadius: 8,
                    offset: const Offset(0, 3),
                    spreadRadius: -2,
                  ),
                  BoxShadow(
                    color: AppColors.dangerShadow.withAlpha(0x16),
                    blurRadius: 2,
                    offset: const Offset(0, 1),
                  ),
                ],
              ),
              child: const Icon(
                Icons.delete_outline_rounded,
                size: 21,
                color: AppColors.pureWhite,
              ),
            ),
          ),
        ),
      ],
    );
  }
}
