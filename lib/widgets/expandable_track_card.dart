import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:cime/core/theme/app_colors.dart';
import 'package:cime/core/theme/app_dimensions.dart';
import 'package:cime/core/theme/app_typography.dart';
import 'package:cime/models/track.dart';
import 'package:cime/utils/geo_utils.dart';
import 'package:cime/widgets/modern_toggle.dart';
import 'package:cime/widgets/noisy_card_surface.dart';

/// Carte dépliable pour une trace GPX ou une activité enregistrée.
/// - Trace simple : icône trace, lieu, D+, distance (+ toggle carte & supprimer au clic)
/// - Activité : icône ski, lieu, durée, distance, D+ (+ D-, Vmax, toggle carte & supprimer)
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

  bool _isExpanded = false;

  String _formatDuration(Duration d) {
    final h = d.inHours;
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return h > 0 ? '${h}h$m' : '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    final track = widget.track;
    final isActivity = track.isActivity;

    return GestureDetector(
      onTap: () {
        HapticFeedback.selectionClick();
        setState(() => _isExpanded = !_isExpanded);
      },
      behavior: HitTestBehavior.opaque,
      child: NoisyCardSurface(
        borderRadius: BorderRadius.circular(22),
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: isActivity
                        ? AppColors.deepMidnightBlue
                        : AppColors.pureWhite,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(
                    isActivity
                        ? Icons.downhill_skiing_rounded
                        : Icons.route_rounded,
                    color: isActivity
                        ? AppColors.pureWhite
                        : AppColors.deepMidnightBlue,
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
                if (isActivity)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      _CompactStat(
                        value: _formatDuration(track.duration ?? Duration.zero),
                        bold: true,
                      ),
                      const SizedBox(width: 10),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: <Widget>[
                          _CompactStat(
                            value: GeoUtils.formatElevation(
                              track.elevationGainMeters,
                            ),
                            bold: true,
                          ),
                          Text(
                            GeoUtils.formatDistance(track.distanceMeters),
                            style: AppTypography.listSubtitle,
                          ),
                        ],
                      ),
                    ],
                  )
                else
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
            ),
            AnimatedSize(
              duration: _duration,
              curve: _curve,
              alignment: Alignment.topCenter,
              child: _isExpanded
                  ? Padding(
                      padding: const EdgeInsets.only(top: 16),
                      child: Column(
                        children: <Widget>[
                          if (isActivity) ...<Widget>[
                            Row(
                              children: <Widget>[
                                Expanded(
                                  child: _DetailStat(
                                    label: 'D-',
                                    value:
                                        '-${track.elevationLossMeters.round()} m',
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
                                value: widget.isVisibleOnMap,
                                onChanged: (_) =>
                                    widget.onToggleMapVisibility(),
                              ),
                              const Spacer(),
                              GestureDetector(
                                onTap: () {
                                  HapticFeedback.mediumImpact();
                                  widget.onDelete();
                                },
                                behavior: HitTestBehavior.opaque,
                                child: Container(
                                  height: 36,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                  ),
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
                    )
                  : const SizedBox.shrink(),
            ),
          ],
        ),
      ),
    );
  }
}

final class _CompactStat extends StatelessWidget {
  const _CompactStat({required this.value, this.bold = false});

  final String value;
  final bool bold;

  @override
  Widget build(BuildContext context) {
    return Text(
      value,
      style: TextStyle(
        fontSize: 14,
        fontWeight: bold ? FontWeight.w600 : FontWeight.w500,
        fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
        color: AppColors.deepMidnightBlue,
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
