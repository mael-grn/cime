import 'dart:convert';
import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:cime/controllers/app_scope.dart';
import 'package:cime/controllers/navigation_controller.dart';
import 'package:cime/core/theme/app_colors.dart';
import 'package:cime/core/theme/app_dimensions.dart';
import 'package:cime/core/theme/app_typography.dart';
import 'package:cime/utils/geo_utils.dart';
import 'package:cime/widgets/page_bottom_artwork.dart';
import 'package:cime/widgets/track_list_item.dart';

/// Vue des itinéraires sur fond blanc légèrement bleuté avec `bg_1.png` en bas.
final class TracksView extends StatelessWidget {
  const TracksView({super.key});

  Future<void> _importGpx(BuildContext context) async {
    final scope = AppScope.of(context);
    final result = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: const <String>['gpx'],
    );
    final filePath = result.firstOrNull?.path;
    if (filePath == null) return;

    try {
      final xmlContent = await File(filePath).readAsString();
      await scope.trackController.importGpxXml(xmlContent);
    } catch (_) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Impossible de lire le fichier GPX')),
      );
    }
  }

  Future<void> _toggleRecording(BuildContext context) async {
    final controller = AppScope.of(context).trackController;
    if (controller.isRecording) {
      controller.stopRecording();
      return;
    }
    try {
      await controller.startRecording();
    } catch (_) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Permission GPS requise')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    final controller = scope.trackController;

    return ColoredBox(
      color: AppColors.snowWhite,
      child: Column(
        children: <Widget>[
          Expanded(
            child: SafeArea(
              bottom: false,
              child: ListenableBuilder(
                listenable: controller,
                builder: (context, _) {
                  final tracks = controller.tracks;
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Padding(
                        padding: const EdgeInsets.fromLTRB(
                          AppDimensions.screenMargin,
                          16,
                          AppDimensions.screenMargin,
                          0,
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.baseline,
                          textBaseline: TextBaseline.alphabetic,
                          children: <Widget>[
                            const Text(
                              'Traces',
                              style: TextStyle(
                                fontSize: 28,
                                fontWeight: FontWeight.w600,
                                letterSpacing: -0.5,
                                color: AppColors.deepMidnightBlue,
                              ),
                            ),
                            const Spacer(),
                            Text(
                              GeoUtils.formatElevation(
                                controller.totalSeasonElevationGain,
                              ),
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                                color: AppColors.electricCobalt,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      Padding(
                        padding: AppDimensions.horizontalScreenPadding,
                        child: _LightSearchField(
                          onChanged: controller.setSearchQuery,
                        ),
                      ),
                      const SizedBox(height: 14),
                      Padding(
                        padding: AppDimensions.horizontalScreenPadding,
                        child: Row(
                          children: <Widget>[
                            Expanded(
                              child: ElevatedButton(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: AppColors.deepMidnightBlue,
                                  foregroundColor: AppColors.pureWhite,
                                  minimumSize: const Size.fromHeight(48),
                                ),
                                onPressed: () => _importGpx(context),
                                child: const Text('IMPORT GPX'),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: ElevatedButton(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: controller.isRecording
                                      ? AppColors.slope40
                                      : const Color(0xFFE7EEF7),
                                  foregroundColor: controller.isRecording
                                      ? AppColors.pureWhite
                                      : AppColors.deepMidnightBlue,
                                  minimumSize: const Size.fromHeight(48),
                                ),
                                onPressed: () => _toggleRecording(context),
                                child: Text(
                                  controller.isRecording ? 'STOP' : 'RECORD',
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      Expanded(
                        child: ListView.separated(
                          key: const PageStorageKey<String>('tracks_list'),
                          padding: const EdgeInsets.fromLTRB(
                            AppDimensions.screenMargin,
                            6,
                            AppDimensions.screenMargin,
                            16,
                          ),
                          itemCount: tracks.length,
                          separatorBuilder: (_, _) => const SizedBox(
                            height: AppDimensions.listItemGap,
                          ),
                          itemBuilder: (context, index) {
                            final track = tracks[index];
                            return Row(
                              children: <Widget>[
                                Expanded(
                                  child: TrackListItem(
                                    track: track,
                                    onTap: () {
                                      scope.mapController.selectTrack(track);
                                      scope.navigationController.selectTab(
                                        AppTab.map,
                                      );
                                    },
                                  ),
                                ),
                                const SizedBox(width: 8),
                                IconButton(
                                  icon: const Icon(
                                    Icons.ios_share_rounded,
                                    size: 18,
                                    color: AppColors.neutralGray,
                                  ),
                                  onPressed: () async {
                                    final xml = controller.exportTrackGpx(track);
                                    await FilePicker.saveFile(
                                      dialogTitle: 'Exporter GPX',
                                      fileName: '${track.name}.gpx',
                                      bytes: utf8.encode(xml),
                                    );
                                  },
                                ),
                              ],
                            );
                          },
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
          const PageBottomArtwork(
            tab: AppTab.tracks,
            assetPath: 'assets/images/bg_1.png',
          ),
        ],
      ),
    );
  }
}

final class _LightSearchField extends StatelessWidget {
  const _LightSearchField({required this.onChanged});

  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 44,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(
        color: const Color(0xFFEBF1F8),
        borderRadius: BorderRadius.circular(AppDimensions.pillRadius),
      ),
      child: Row(
        children: <Widget>[
          const Icon(
            Icons.search_rounded,
            size: 18,
            color: AppColors.neutralGray,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: TextField(
              onChanged: onChanged,
              style: AppTypography.listTitle,
              cursorColor: AppColors.deepMidnightBlue,
              decoration: const InputDecoration(
                hintText: 'Rechercher une trace',
                hintStyle: AppTypography.listSubtitle,
                isDense: true,
                border: InputBorder.none,
                contentPadding: EdgeInsets.zero,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
