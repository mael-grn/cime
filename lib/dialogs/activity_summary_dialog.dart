import 'package:material_ui/material_ui.dart';
import 'package:cime/core/theme/app_colors.dart';
import 'package:cime/core/theme/app_dimensions.dart';
import 'package:cime/dialogs/cime_bottom_sheet.dart';
import 'package:cime/models/track.dart';
import 'package:cime/utils/geo_utils.dart';

/// Popup ancrée en bas affichant le résumé de l'activité terminée.
/// Retourne `true` lorsque l'utilisateur valide pour l'ajouter en haut de la liste.
final class ActivitySummaryDialog extends StatelessWidget {
  const ActivitySummaryDialog({
    super.key,
    required this.track,
  });

  final Track track;

  static Future<bool> show(
    BuildContext context, {
    required Track track,
  }) async {
    final validated = await CimeBottomSheet.show<bool>(
      context,
      barrierDismissible: false,
      builder: (_) => ActivitySummaryDialog(track: track),
    );
    return validated ?? false;
  }

  String _formatDuration(Duration d) {
    final h = d.inHours;
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return h > 0 ? '$h:$m:$s' : '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppDimensions.screenMargin,
          18,
          AppDimensions.screenMargin,
          24,
        ),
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
            const SizedBox(height: 10),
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
            const SizedBox(height: 26),
            SizedBox(
              width: double.infinity,
              height: 52,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.deepMidnightBlue,
                  foregroundColor: AppColors.pureWhite,
                  shape: const StadiumBorder(),
                  elevation: 0,
                ),
                onPressed: () => Navigator.of(context).pop(true),
                child: const Text('VALIDER'),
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
