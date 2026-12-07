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

/// Carte dépliable unifiée pour chaque activité et trace GPX de la liste :
/// - Pilule full-rounded par défaut (s'arrondit en douceur au dépliage)
/// - Icône nue sans arrière-plan à gauche + silhouette du tracé sans carte
/// - Titre = montagne / ville la plus proche, date en dessous
/// - À droite dans une pilule plus grande : durée et distance (sans dénivelé).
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
    final targetRadius = _isExpanded ? 24.0 : 44.0;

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
            padding: const EdgeInsets.fromLTRB(18, 10, 10, 10),
            child: child ?? const SizedBox.shrink(),
          );
        },
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            _TrackPillHeader(
              track: track,
              formattedDate: _formatDate(track.createdAt),
              formattedDuration: track.duration != null
                  ? _formatDuration(track.duration ?? Duration.zero)
                  : null,
            ),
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

final class _TrackPillHeader extends StatelessWidget {
  const _TrackPillHeader({
    required this.track,
    required this.formattedDate,
    required this.formattedDuration,
  });

  final Track track;
  final String formattedDate;
  final String? formattedDuration;

  @override
  Widget build(BuildContext context) {
    final title = track.massif.isNotEmpty ? track.massif : track.name;
    final duration = formattedDuration;

    return Row(
      children: <Widget>[
        Icon(
          track.isActivity
              ? Icons.downhill_skiing_rounded
              : Icons.route_rounded,
          color: AppColors.deepMidnightBlue,
          size: 23,
        ),
        const SizedBox(width: 10),
        TrackShapeMiniature(
          points: track.points,
          width: 40,
          height: 32,
          color: AppColors.deepMidnightBlue,
          strokeWidth: 2.2,
        ),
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
          constraints: const BoxConstraints(minHeight: 54, minWidth: 84),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: <Color>[
                Color(0xFAFFFFFF),
                Color(0xF0F1F6FC),
              ],
            ),
            borderRadius: BorderRadius.circular(AppDimensions.pillRadius),
            border: Border.all(
              color: const Color(0xCCFFFFFF),
              width: 0.9,
            ),
            boxShadow: const <BoxShadow>[
              BoxShadow(
                color: Color(0x120C1E3E),
                blurRadius: 8,
                offset: Offset(0, 2),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              if (duration != null) ...<Widget>[
                Text(
                  duration,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    fontFeatures: <FontFeature>[FontFeature.tabularFigures()],
                    color: AppColors.deepMidnightBlue,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  GeoUtils.formatDistance(track.distanceMeters),
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w500,
                    fontFeatures: <FontFeature>[FontFeature.tabularFigures()],
                    color: AppColors.neutralGray,
                  ),
                ),
              ] else
                Text(
                  GeoUtils.formatDistance(track.distanceMeters),
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    fontFeatures: <FontFeature>[FontFeature.tabularFigures()],
                    color: AppColors.deepMidnightBlue,
                  ),
                ),
            ],
          ),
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
    return Padding(
      padding: const EdgeInsets.fromLTRB(6, 16, 6, 4),
      child: Column(
        children: <Widget>[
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
              if (track.isActivity)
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
