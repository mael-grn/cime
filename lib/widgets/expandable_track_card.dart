import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:cime/core/theme/app_colors.dart';
import 'package:cime/core/theme/app_dimensions.dart';
import 'package:cime/core/theme/app_typography.dart';
import 'package:cime/models/track.dart';
import 'package:cime/utils/geo_utils.dart';
import 'package:cime/widgets/modern_toggle.dart';
import 'package:cime/widgets/noisy_card_surface.dart';
import 'package:cime/widgets/track_shape_miniature.dart';

/// Carte dépliable pour une trace GPX ou une activité enregistrée.
/// - Activité : pilule full-rounded par défaut, icône nue, silhouette du tracé,
///   titre = ville/montagne + date, pilule droite durée & distance (sans D+).
/// - Trace simple : icône trace, lieu, D+, distance.
final class ExpandableTrackCard extends StatefulWidget {
  const ExpandableTrackCard({
    super.key,
    required this.track,
    required this.isVisibleOnMap,
    required this.onToggleMapVisibility,
    required this.onDelete,
  });

  final Track track;
  final bool isVisibleOnMap;
  final VoidCallback onToggleMapVisibility;
  final VoidCallback onDelete;

  @override
  State<ExpandableTrackCard> createState() => _ExpandableTrackCardState();
}

final class _ExpandableTrackCardState extends State<ExpandableTrackCard> {
  static const Duration _duration = Duration(milliseconds: 300);
  static const Curve _curve = Cubic(0.22, 1.0, 0.36, 1.0);
  static const List<String> _months = <String>[
    'janv.',
    'févr.',
    'mars',
    'avr.',
    'mai',
    'juin',
    'juil.',
    'août',
    'sept.',
    'oct.',
    'nov.',
    'déc.',
  ];

  bool _isExpanded = false;

  String _formatDuration(Duration d) {
    final h = d.inHours;
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return h > 0 ? '${h}h$m' : '$m:$s';
  }

  String _formatDate(DateTime date) {
    final month = _months[(date.month - 1).clamp(0, 11)];
    return '${date.day} $month ${date.year}';
  }

  @override
  Widget build(BuildContext context) {
    final track = widget.track;
    final isActivity = track.isActivity;
    final targetRadius = isActivity ? (_isExpanded ? 24.0 : 38.0) : 22.0;

    return GestureDetector(
      onTap: () {
        HapticFeedback.selectionClick();
        setState(() => _isExpanded = !_isExpanded);
      },
      behavior: HitTestBehavior.opaque,
      child: TweenAnimationBuilder<double>(
        tween: Tween<double>(end: targetRadius),
        duration: _duration,
        curve: _curve,
        builder: (context, radius, child) {
          return NoisyCardSurface(
            borderRadius: BorderRadius.circular(radius),
            padding: isActivity
                ? const EdgeInsets.fromLTRB(18, 10, 10, 10)
                : const EdgeInsets.all(16),
            child: child ?? const SizedBox.shrink(),
          );
        },
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            if (isActivity)
              _ActivityHeader(
                track: track,
                formattedDate: _formatDate(track.createdAt),
                formattedDuration:
                    _formatDuration(track.duration ?? Duration.zero),
              )
            else
              _SimpleTrackHeader(track: track),
            AnimatedSize(
              duration: _duration,
              curve: _curve,
              alignment: Alignment.topCenter,
              child: _isExpanded
                  ? _ExpandedBody(
                      track: track,
                      isVisibleOnMap: widget.isVisibleOnMap,
                      onToggleMapVisibility: widget.onToggleMapVisibility,
                      onDelete: widget.onDelete,
                    )
                  : const SizedBox.shrink(),
            ),
          ],
        ),
      ),
    );
  }
}

final class _ActivityHeader extends StatelessWidget {
  const _ActivityHeader({
    required this.track,
    required this.formattedDate,
    required this.formattedDuration,
  });

  final Track track;
  final String formattedDate;
  final String formattedDuration;

  @override
  Widget build(BuildContext context) {
    final title = track.massif.isNotEmpty ? track.massif : track.name;
    return Row(
      children: <Widget>[
        const Icon(
          Icons.downhill_skiing_rounded,
          color: AppColors.deepMidnightBlue,
          size: 22,
        ),
        const SizedBox(width: 10),
        TrackShapeMiniature(points: track.points),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.listTitle,
              ),
              const SizedBox(height: 2),
              Text(
                formattedDate,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.listSubtitle,
              ),
            ],
          ),
        ),
        const SizedBox(width: 10),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            color: AppColors.pureWhite,
            borderRadius: BorderRadius.circular(AppDimensions.pillRadius),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(
                formattedDuration,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  fontFeatures: <FontFeature>[FontFeature.tabularFigures()],
                  color: AppColors.deepMidnightBlue,
                ),
              ),
              const SizedBox(height: 1),
              Text(
                GeoUtils.formatDistance(track.distanceMeters),
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  fontFeatures: <FontFeature>[FontFeature.tabularFigures()],
                  color: AppColors.neutralGray,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

final class _SimpleTrackHeader extends StatelessWidget {
  const _SimpleTrackHeader({required this.track});

  final Track track;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: AppColors.pureWhite,
            borderRadius: BorderRadius.circular(14),
          ),
          child: const Icon(
            Icons.route_rounded,
            color: AppColors.deepMidnightBlue,
            size: 21,
          ),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                track.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.listTitle,
              ),
              const SizedBox(height: 2),
              Text(
                track.massif,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.listSubtitle,
              ),
            ],
          ),
        ),
        const SizedBox(width: 10),
        Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: <Widget>[
            Text(
              GeoUtils.formatElevation(track.elevationGainMeters),
              style: AppTypography.listValue,
            ),
            const SizedBox(height: 2),
            Text(
              GeoUtils.formatDistance(track.distanceMeters),
              style: AppTypography.listSubtitle,
            ),
          ],
        ),
      ],
    );
  }
}

final class _ExpandedBody extends StatelessWidget {
  const _ExpandedBody({
    required this.track,
    required this.isVisibleOnMap,
    required this.onToggleMapVisibility,
    required this.onDelete,
  });

  final Track track;
  final bool isVisibleOnMap;
  final VoidCallback onToggleMapVisibility;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final horizontalPad = track.isActivity ? 6.0 : 0.0;
    return Padding(
      padding: EdgeInsets.fromLTRB(horizontalPad, 16, horizontalPad, 4),
      child: Column(
        children: <Widget>[
          if (track.isActivity) ...<Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  child: _DetailStat(
                    label: 'D+',
                    value: GeoUtils.formatElevation(track.elevationGainMeters),
                  ),
                ),
                Expanded(
                  child: _DetailStat(
                    label: 'D-',
                    value: '-${track.elevationLossMeters.round()} m',
                  ),
                ),
                Expanded(
                  child: _DetailStat(
                    label: 'VITESSE MAX',
                    value:
                        '${(track.maxSpeedKmh ?? 0).toStringAsFixed(0)} km/h',
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
          ],
          Row(
            children: <Widget>[
              const Text(
                'Sur la carte',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  color: AppColors.deepMidnightBlue,
                ),
              ),
              const SizedBox(width: 12),
              ModernToggle(
                value: isVisibleOnMap,
                onChanged: (_) => onToggleMapVisibility(),
              ),
              const Spacer(),
              GestureDetector(
                onTap: () {
                  HapticFeedback.mediumImpact();
                  onDelete();
                },
                behavior: HitTestBehavior.opaque,
                child: Container(
                  height: 36,
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: const Color(0x1FEF4444),
                    borderRadius: BorderRadius.circular(
                      AppDimensions.pillRadius,
                    ),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Icon(
                        Icons.delete_outline_rounded,
                        size: 16,
                        color: AppColors.slope40,
                      ),
                      SizedBox(width: 4),
                      Text(
                        'Supprimer',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: AppColors.slope40,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

final class _DetailStat extends StatelessWidget {
  const _DetailStat({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: <Widget>[
        Text(
          label,
          style: const TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.6,
            color: AppColors.neutralGray,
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
