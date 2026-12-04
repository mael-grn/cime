import 'package:material_ui/material_ui.dart';
import 'package:cime/core/theme/app_colors.dart';
import 'package:cime/models/track.dart';
import 'package:cime/utils/geo_utils.dart';

/// Popup résumé moderne affiché à la fin d'une activité enregistrée.
final class ActivitySummaryDialog extends StatelessWidget {
  const ActivitySummaryDialog({
    super.key,
    required this.track,
  });

  final Track track;

  static Future<void> show(BuildContext context, {required Track track}) {
    return showDialog<void>(
      context: context,
      barrierColor: const Color(0x66070B12),
      builder: (_) => ActivitySummaryDialog(track: track),
    );
  }

  String _formatDuration(Duration d) {
    final h = d.inHours;
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return h > 0 ? '$h:$m:$s' : '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: AppColors.snowWhite,
      elevation: 0,
      insetPadding: const EdgeInsets.symmetric(horizontal: 24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 24, 24, 22),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            const Text(
              'Activité terminée',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w600,
                color: AppColors.deepMidnightBlue,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              _formatDuration(track.duration ?? Duration.zero),
              style: const TextStyle(
                fontSize: 34,
                fontWeight: FontWeight.w700,
                letterSpacing: -0.8,
                fontFeatures: <FontFeature>[FontFeature.tabularFigures()],
                color: AppColors.deepMidnightBlue,
              ),
            ),
            const SizedBox(height: 22),
            Row(
              children: <Widget>[
                Expanded(
                  child: _SummaryCell(
                    label: 'DISTANCE',
                    value: GeoUtils.formatDistance(track.distanceMeters),
                  ),
                ),
                Expanded(
                  child: _SummaryCell(
                    label: 'D+',
                    value: GeoUtils.formatElevation(track.elevationGainMeters),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              children: <Widget>[
                Expanded(
                  child: _SummaryCell(
                    label: 'D-',
                    value: '-${track.elevationLossMeters.round()} m',
                  ),
                ),
                Expanded(
                  child: _SummaryCell(
                    label: 'VITESSE MAX',
                    value:
                        '${(track.maxSpeedKmh ?? 0).toStringAsFixed(0)} km/h',
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.deepMidnightBlue,
                  foregroundColor: AppColors.pureWhite,
                  shape: const StadiumBorder(),
                  elevation: 0,
                ),
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('OK'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

final class _SummaryCell extends StatelessWidget {
  const _SummaryCell({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: <Widget>[
        Text(
          label,
          style: const TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.6,
            color: AppColors.neutralGray,
          ),
        ),
        const SizedBox(height: 3),
        Text(
          value,
          style: const TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w600,
            fontFeatures: <FontFeature>[FontFeature.tabularFigures()],
            color: AppColors.deepMidnightBlue,
          ),
        ),
      ],
    );
  }
}
