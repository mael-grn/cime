import 'package:material_ui/material_ui.dart';
import 'package:cime/controllers/app_scope.dart';
import 'package:cime/controllers/map_state_controller.dart';
import 'package:cime/core/theme/app_colors.dart';
import 'package:cime/dialogs/rename_track_dialog.dart';
import 'package:cime/models/track.dart';
import 'package:cime/utils/cime_haptics.dart';
import 'package:cime/utils/geo_utils.dart';
import 'package:cime/widgets/cime_grouped_column.dart';
import 'package:cime/widgets/cime_pill_button.dart';
import 'package:cime/widgets/cime_sub_page.dart';
import 'package:cime/widgets/modern_toggle.dart';
import 'package:cime/widgets/track_map_preview.dart';

/// Sous-page affichant le détail complet d'une trace, activité ou point sauvegardé :
/// aperçu IGN cliquable, panneau de statistiques, puis dans la continuité de la page
/// le toggle « Afficher sur la carte » et les boutons Renommer / Supprimer.
final class TrackDetailPage extends StatelessWidget {
  const TrackDetailPage({
    super.key,
    required this.track,
    required this.mapController,
    required this.onOpenOnMap,
    required this.onDelete,
  });

  final Track track;
  final MapStateController mapController;
  final VoidCallback onOpenOnMap;
  final Future<bool> Function() onDelete;

  static Future<void> push(
    BuildContext context, {
    required Track track,
    required MapStateController mapController,
    required VoidCallback onOpenOnMap,
    required Future<bool> Function() onDelete,
  }) {
    return CimeSubPage.push<void>(
      context,
      builder: (_) => TrackDetailPage(
        track: track,
        mapController: mapController,
        onOpenOnMap: onOpenOnMap,
        onDelete: onDelete,
      ),
    );
  }

  Future<void> _editTitle(BuildContext context, Track current) async {
    final currentTitle =
        current.massif.isNotEmpty ? current.massif : current.name;
    final nextTitle = await RenameTrackDialog.show(
      context,
      initialTitle: currentTitle,
    );
    if (nextTitle == null || !context.mounted) return;
    AppScope.of(context).trackController.renameTrack(current.id, nextTitle);
  }

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryText = AppColors.primaryText(isDark);

    return ListenableBuilder(
      listenable: Listenable.merge(<Listenable>[
        mapController,
        scope.trackController,
      ]),
      builder: (context, _) {
        final current = scope.trackController.tracks
                .where((t) => t.id == track.id)
                .firstOrNull ??
            track;
        final title = current.massif.isNotEmpty ? current.massif : current.name;
        final formattedDuration = current.duration != null
            ? GeoUtils.formatDuration(current.duration ?? Duration.zero)
            : null;
        final isVisibleOnMap = mapController.isTrackVisible(current.id);
        final secondaryText = AppColors.secondaryText(isDark);
        final infoRows = <(String, String)>[
          (
            'Type',
            current.isPoint
                ? 'Point'
                : (current.isActivity ? 'Activité' : 'Tracé'),
          ),
          ('Date', GeoUtils.formatDateShort(current.createdAt)),
        ];
        if (current.isPoint) {
          final pt = current.points.firstOrNull;
          if (pt != null) {
            infoRows.add((
              'Latitude',
              '${pt.lat.abs().toStringAsFixed(4)}° ${pt.lat >= 0 ? 'N' : 'S'}',
            ));
            infoRows.add((
              'Longitude',
              '${pt.lng.abs().toStringAsFixed(4)}° ${pt.lng >= 0 ? 'E' : 'O'}',
            ));
            final elev = pt.elevationM;
            if (elev != null) {
              infoRows.add(('Altitude', '${elev.round()} m'));
            }
          }
        } else {
          infoRows.add(
            ('Distance', GeoUtils.formatDistance(current.distanceMeters)),
          );
          infoRows.add((
            'Dénivelé +',
            GeoUtils.formatElevation(current.elevationGainMeters),
          ));
          if (formattedDuration != null) {
            infoRows.add(('Durée', formattedDuration));
          }
          final dur = current.duration;
          if (dur != null && dur.inSeconds > 0 && current.distanceMeters > 0) {
            final kmh = (current.distanceMeters / 1000.0) /
                (dur.inSeconds / 3600.0);
            infoRows.add(('Vitesse moy.', '${kmh.toStringAsFixed(1)} km/h'));
          }
        }

        return CimeSubPage(
          title: title,
          children: <Widget>[
            SizedBox(
              width: double.infinity,
              height: 220,
              child: TrackMapPreview(
                track: current,
                borderRadius: 110,
                aspectRatio: null,
                interactive: true,
              ),
            ),
            const SizedBox(height: 18),
            CimeGroupedColumn(
              itemPadding: const EdgeInsets.symmetric(
                horizontal: 20,
                vertical: 15,
              ),
              children: <Widget>[
                for (final (label, value) in infoRows)
                  Row(
                    children: <Widget>[
                      Text(
                        label,
                        style: TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w500,
                          color: secondaryText,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          value,
                          textAlign: TextAlign.right,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            fontFeatures: const <FontFeature>[
                              FontFeature.tabularFigures(),
                            ],
                            color: primaryText,
                          ),
                        ),
                      ),
                    ],
                  ),
              ],
            ),
            const SizedBox(height: 20),
            CimeGroupedColumn(
              itemPadding: EdgeInsets.zero,
              children: <Widget>[
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 14,
                  ),
                  child: Row(
                    children: <Widget>[
                      Icon(
                        isVisibleOnMap
                            ? Icons.visibility_rounded
                            : Icons.visibility_off_rounded,
                        size: 21,
                        color: primaryText,
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Text(
                          'Afficher sur la carte',
                          style: TextStyle(
                            fontSize: 15.5,
                            fontWeight: FontWeight.w600,
                            color: primaryText,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      ModernToggle(
                        value: isVisibleOnMap,
                        onChanged: (_) =>
                            mapController.toggleTrackVisibility(current),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 14,
                  ),
                  child: Row(
                    children: <Widget>[
                      Icon(
                        Icons.edit_rounded,
                        size: 21,
                        color: primaryText,
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Text(
                          'Renommer',
                          style: TextStyle(
                            fontSize: 15.5,
                            fontWeight: FontWeight.w600,
                            color: primaryText,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      CimePillButton(
                        variant: CimeButtonVariant.secondary,
                        height: 40,
                        expand: false,
                        padding: const EdgeInsets.symmetric(horizontal: 18),
                        onPressed: () => _editTitle(context, current),
                        child: const Text('Modifier'),
                      ),
                    ],
                  ),
                ),
                ColoredBox(
                  color: AppColors.dangerRed.withAlpha(isDark ? 0x28 : 0x16),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 14,
                    ),
                    child: Row(
                      children: <Widget>[
                        Icon(
                          Icons.delete_rounded,
                          size: 21,
                          color: primaryText,
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Text(
                            'Supprimer',
                            style: TextStyle(
                              fontSize: 15.5,
                              fontWeight: FontWeight.w600,
                              color: primaryText,
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        CimePillButton(
                          variant: CimeButtonVariant.danger,
                          height: 40,
                          expand: false,
                          padding: const EdgeInsets.symmetric(horizontal: 18),
                          onPressed: () async {
                            final deleted = await onDelete();
                            if (deleted && context.mounted) {
                              Navigator.of(context).pop();
                            }
                          },
                          child: const Text('Supprimer'),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ],
        );
      },
    );
  }
}
