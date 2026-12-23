import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';
import 'package:cime/controllers/app_scope.dart';
import 'package:cime/core/config/french_ski_resorts.dart';
import 'package:cime/core/config/ign_config.dart';
import 'package:cime/core/provider/cached_ign_tile_provider.dart';
import 'package:cime/core/theme/app_colors.dart';
import 'package:cime/dialogs/cancel_download_dialog.dart';
import 'package:cime/dialogs/confirm_delete_outing_dialog.dart';
import 'package:cime/enums/layer_type.dart';
import 'package:cime/models/grid_sector.dart';
import 'package:cime/models/offline_outing.dart';
import 'package:cime/models/track.dart';
import 'package:cime/utils/cime_haptics.dart';
import 'package:cime/utils/geo_utils.dart';
import 'package:cime/views/offline/offline_zone_grid_picker.dart';
import 'package:cime/widgets/cime_grouped_column.dart';
import 'package:cime/widgets/cime_loader.dart';
import 'package:cime/widgets/cime_pill_button.dart';
import 'package:cime/widgets/cime_sub_page.dart';
import 'package:cime/widgets/expressive_wavy_progress_bar.dart';

/// Page de détail d'une sortie hors-ligne téléchargée (ou en cours) :
/// quadrillage non modifiable, date, date de suppression automatique (sur-lendemain),
/// progression en direct et suppression manuelle (désactivée pendant le téléchargement).
final class OfflineOutingDetailPage extends StatefulWidget {
  const OfflineOutingDetailPage({
    super.key,
    required this.outingId,
    required this.track,
  });

  final String outingId;
  final Track track;

  static Future<void> push(
    BuildContext context, {
    required String outingId,
    required Track track,
  }) {
    return CimeSubPage.push<void>(
      context,
      builder: (_) => OfflineOutingDetailPage(
        outingId: outingId,
        track: track,
      ),
    );
  }

  @override
  State<OfflineOutingDetailPage> createState() =>
      _OfflineOutingDetailPageState();
}

final class _OfflineOutingDetailPageState
    extends State<OfflineOutingDetailPage> {
  bool _isDeleting = false;

  static LatLng _centerOfTrack(Track track) {
    if (track.points.isEmpty) {
      return const LatLng(IgnConfig.defaultLat, IgnConfig.defaultLng);
    }
    var minLat = 90.0;
    var maxLat = -90.0;
    var minLng = 180.0;
    var maxLng = -180.0;
    for (final p in track.points) {
      if (p.lat < minLat) minLat = p.lat;
      if (p.lat > maxLat) maxLat = p.lat;
      if (p.lng < minLng) minLng = p.lng;
      if (p.lng > maxLng) maxLng = p.lng;
    }
    return LatLng((minLat + maxLat) * 0.5, (minLng + maxLng) * 0.5);
  }

  static bool _isSkiResort(Track track) {
    if (!track.isPoint || track.points.isEmpty) return false;
    final pt = track.points.first;
    final normTitle =
        (track.massif.isNotEmpty ? track.massif : track.name).toLowerCase();
    for (final resort in FrenchSkiResorts.all) {
      if (resort.name.toLowerCase() == normTitle) return true;
      if ((pt.lat - resort.lat).abs() < 0.015 &&
          (pt.lng - resort.lng).abs() < 0.015) {
        return true;
      }
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryText = AppColors.primaryText(isDark);
    final secondaryText = AppColors.secondaryText(isDark);

    return ListenableBuilder(
      listenable: scope.offlineController,
      builder: (context, _) {
        final OfflineOuting? outing =
            scope.offlineController.outingById(widget.outingId);
        if (outing == null) {
          if (_isDeleting) {
            return const CimeSubPage(
              title: 'Suppression…',
              children: <Widget>[
                SizedBox(height: 40),
                Center(child: CimeLoader(size: 28)),
              ],
            );
          }
          return CimeSubPage(
            title: 'Sortie hors ligne',
            children: <Widget>[
              Text(
                'Cette sortie hors ligne a été supprimée.',
                style: TextStyle(fontSize: 15, color: secondaryText),
              ),
            ],
          );
        }

        final tileProvider = CachedIgnTileProvider(
          layer: LayerType.planIgn,
          cacheService: scope.tileCacheService,
          httpClient: scope.httpTileClient,
        );

        final dateLabel = GeoUtils.formatDateShort(outing.outingDate);
        final expiresLabel = GeoUtils.formatDateShort(outing.expiresAt);

        return CimeSubPage(
          title: 'Sortie du $dateLabel',
          children: <Widget>[
            SizedBox(
              height: 320,
              child: OfflineZoneGridPicker(
                tileProvider: tileProvider,
                showSkiResorts: _isSkiResort(widget.track),
                track: widget.track,
                initialCenter: _centerOfTrack(widget.track),
                selectedSectors: outing.sectors.toSet(),
                onToggleSector: (GridSector _) {},
                enabled: false,
              ),
            ),
            if (outing.isDownloading) ...<Widget>[
              const SizedBox(height: 18),
              ExpressiveWavyProgressBar(
                progress: outing.progress,
                activeColor: primaryText,
                trackColor: isDark
                    ? AppColors.pureWhite.withAlpha(0x22)
                    : AppColors.inkBlack.withAlpha(0x14),
                height: 14,
              ),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: <Widget>[
                  Expanded(
                    child: Text(
                      outing.statusText.isNotEmpty
                          ? outing.statusText
                          : 'Téléchargement en cours…',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        color: primaryText,
                      ),
                    ),
                  ),
                  Text(
                    '${(outing.progress * 100).round()} %',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: primaryText,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              CimePillButton(
                variant: outing.isPaused
                    ? CimeButtonVariant.primary
                    : CimeButtonVariant.secondary,
                height: 46,
                onPressed: () {
                  CimeHaptics.selection();
                  if (outing.isPaused) {
                    scope.offlineController.resumeOutingDownload(
                      outing.id,
                      snowConfig: scope.snowController.algorithmConfig,
                    );
                  } else {
                    scope.offlineController.pauseOutingDownload(outing.id);
                  }
                },
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Icon(
                      outing.isPaused
                          ? Icons.play_arrow_rounded
                          : Icons.pause_rounded,
                      size: 20,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      outing.isPaused ? 'Reprendre' : 'Mettre en pause',
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              CimePillButton(
                variant: CimeButtonVariant.danger,
                height: 46,
                onPressed: () async {
                  final ok = await CancelDownloadDialog.show(context);
                  if (!ok || !context.mounted) return;
                  await scope.offlineController.cancelOutingDownload(outing.id);
                  scope.snowController.clearPointCaches();
                  scope.mapController.bumpTileRefresh();
                  scope.navigationController.exitOfflineRegion();
                  if (mounted) {
                    Navigator.of(this.context).pop();
                  }
                },
                child: const Text('Annuler le téléchargement'),
              ),
            ] else ...<Widget>[
              const SizedBox(height: 18),
              CimeGroupedColumn(
                itemPadding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 15,
                ),
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Text(
                        'Date de la sortie',
                        style: TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w500,
                          color: secondaryText,
                        ),
                      ),
                      const Spacer(),
                      Text(
                        dateLabel,
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: primaryText,
                        ),
                      ),
                    ],
                  ),
                  Row(
                    children: <Widget>[
                      Text(
                        'Suppression auto.',
                        style: TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w500,
                          color: secondaryText,
                        ),
                      ),
                      const Spacer(),
                      Text(
                        expiresLabel,
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: primaryText,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 20),
              Opacity(
                opacity: _isDeleting ? 0.55 : 1.0,
                child: CimePillButton(
                  variant: CimeButtonVariant.danger,
                  height: 48,
                  onPressed: _isDeleting
                      ? null
                      : () async {
                          final ok =
                              await ConfirmDeleteOutingDialog.show(context);
                          if (!ok || !context.mounted) return;
                          CimeHaptics.medium();
                          setState(() => _isDeleting = true);
                          await scope.offlineController.deleteOuting(outing.id);
                          scope.snowController.clearPointCaches();
                          scope.mapController.bumpTileRefresh();
                          scope.navigationController.exitOfflineRegion();
                          if (mounted) {
                            Navigator.of(this.context).pop();
                          }
                        },
                  child: _isDeleting
                      ? const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            CimeLoader(
                              size: 18,
                              color: AppColors.pureWhite,
                            ),
                            SizedBox(width: 10),
                            Text('Suppression…'),
                          ],
                        )
                      : const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            Icon(Icons.delete_outline_rounded, size: 20),
                            SizedBox(width: 8),
                            Text('Supprimer la sortie'),
                          ],
                        ),
                ),
              ),
            ],
          ],
        );
      },
    );
  }
}
