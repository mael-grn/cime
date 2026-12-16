import 'package:material_ui/material_ui.dart';
import 'package:cime/core/theme/app_animations.dart';
import 'package:cime/core/theme/app_colors.dart';
import 'package:cime/models/track.dart';
import 'package:cime/utils/geo_utils.dart';
import 'package:cime/widgets/cime_section_card.dart';
import 'package:cime/widgets/track_map_preview.dart';
import 'package:cime/utils/cime_haptics.dart';

/// Tuile de l'onglet Traces avec hauteur fixe :
/// - Aperçu cartographique Plan IGN + tracé prenant 1/3 de la largeur à gauche
/// - Toutes les données (titre, date, métriques / coordonnées) alignées à droite.
final class TrackSummaryCard extends StatefulWidget {
  const TrackSummaryCard({
    super.key,
    required this.track,
    required this.onTap,
  });

  final Track track;
  final VoidCallback onTap;

  static const double cardHeight = 122.0;

  @override
  State<TrackSummaryCard> createState() => _TrackSummaryCardState();
}

final class _TrackSummaryCardState extends State<TrackSummaryCard> {
  bool _isPressed = false;

  @override
  Widget build(BuildContext context) {
    final track = widget.track;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryText = AppColors.primaryText(isDark);
    final secondaryText = AppColors.secondaryText(isDark);

    final title = track.massif.isNotEmpty ? track.massif : track.name;
    final formattedDuration = track.duration != null
        ? GeoUtils.formatDuration(track.duration ?? Duration.zero)
        : null;

    return GestureDetector(
      onTapDown: (_) => setState(() => _isPressed = true),
      onTapCancel: () => setState(() => _isPressed = false),
      onTapUp: (_) {
        setState(() => _isPressed = false);
        CimeHaptics.selection();
        widget.onTap();
      },
      behavior: HitTestBehavior.opaque,
      child: AnimatedScale(
        scale: _isPressed ? 0.97 : 1.0,
        duration: const Duration(milliseconds: 140),
        curve: AppAnimations.appleCurve,
        child: CimeSectionCard(
          padding: const EdgeInsets.all(14),
          child: SizedBox(
            height: TrackSummaryCard.cardHeight - 28,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Expanded(
                  flex: 1,
                  child: TrackMapPreview(
                    track: track,
                    borderRadius: 14,
                    aspectRatio: null,
                    compact: true,
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  flex: 1,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 2,
                      vertical: 4,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: <Widget>[
                        Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: <Widget>[
                                Expanded(
                                  child: Text(
                                    title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w600,
                                      letterSpacing: -0.25,
                                      color: primaryText,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                TrackTypeTag(track: track),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              GeoUtils.formatDateShort(track.createdAt),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w400,
                                color: secondaryText,
                              ),
                            ),
                          ],
                        ),
                        _SummaryMetricsLine(
                          track: track,
                          formattedDuration: formattedDuration,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Tag pilule compact indiquant le type d'entrée (Point, Activité ou Tracé).
final class TrackTypeTag extends StatelessWidget {
  const TrackTypeTag({super.key, required this.track});

  final Track track;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final (String label, Color bg, Color fg) = track.isPoint
        ? (
            'Point',
            isDark
                ? AppColors.darkAccentBlue.withAlpha(0x4D)
                : AppColors.iceMistBlue,
            isDark ? AppColors.darkAccentMist : AppColors.deepMidnightBlue,
          )
        : track.isActivity
            ? (
                'Activité',
                isDark
                    ? AppColors.darkAccentBlue.withAlpha(0x55)
                    : AppColors.electricCobalt.withAlpha(0x1E),
                AppColors.accentText(isDark),
              )
            : (
                'Tracé',
                isDark
                    ? AppColors.snowWhite.withAlpha(0x26)
                    : AppColors.deepMidnightBlue.withAlpha(0x14),
                isDark ? AppColors.snowWhite : AppColors.deepMidnightBlue,
              );

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2.5),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 10.5,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.1,
          color: fg,
        ),
      ),
    );
  }
}

final class _SummaryMetricsLine extends StatelessWidget {
  const _SummaryMetricsLine({
    required this.track,
    required this.formattedDuration,
  });

  final Track track;
  final String? formattedDuration;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final metricColor =
        isDark ? AppColors.iceMistBlue : AppColors.deepMidnightBlue;
    final metricStyle = TextStyle(
      fontSize: 13.5,
      fontWeight: FontWeight.w600,
      letterSpacing: -0.15,
      fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
      color: metricColor,
    );
    final String first;
    final String second;

    if (track.isPoint) {
      final pt = track.points.firstOrNull;
      if (pt == null) return const SizedBox.shrink();
      first = '${pt.lat.abs().toStringAsFixed(3)}°${pt.lat >= 0 ? 'N' : 'S'}';
      second = '${pt.lng.abs().toStringAsFixed(3)}°${pt.lng >= 0 ? 'E' : 'O'}';
    } else {
      first = GeoUtils.formatDistance(track.distanceMeters);
      second = formattedDuration ??
          GeoUtils.formatElevation(track.elevationGainMeters);
    }

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Flexible(
          child: Text(
            first,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: metricStyle,
          ),
        ),
        Container(
          width: 1.2,
          height: 11,
          margin: const EdgeInsets.symmetric(horizontal: 7),
          decoration: BoxDecoration(
            color: metricColor.withAlpha(0x45),
            borderRadius: BorderRadius.circular(1),
          ),
        ),
        Flexible(
          child: Text(
            second,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: metricStyle,
          ),
        ),
      ],
    );
  }
}
