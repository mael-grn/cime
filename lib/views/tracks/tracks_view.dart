import 'dart:convert';
import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:cime/controllers/app_scope.dart';
import 'package:cime/core/router/app_routes.dart';
import 'package:cime/core/theme/app_colors.dart';
import 'package:cime/core/theme/app_dimensions.dart';
import 'package:cime/core/theme/app_typography.dart';
import 'package:cime/widgets/frosted_mesh_background.dart';
import 'package:cime/widgets/track_list_item.dart';

/// Vue des itinéraires ski de randonnée, import/export GPX et enregistrement live.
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

    return Scaffold(
      body: FrostedMeshBackground(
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
                      12,
                      AppDimensions.screenMargin,
                      0,
                    ),
                    child: Row(
                      children: <Widget>[
                        GestureDetector(
                          onTap: () => Navigator.of(context).pop(),
                          child: const Icon(
                            Icons.arrow_back_rounded,
                            color: AppColors.pureWhite,
                          ),
                        ),
                        const SizedBox(width: 14),
                        const Text(
                          'Itinéraires',
                          style: AppTypography.screenTitle,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  Padding(
                    padding: AppDimensions.horizontalScreenPadding,
                    child: Row(
                      children: <Widget>[
                        Expanded(
                          child: ElevatedButton(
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
                                  : AppColors.surfaceDarkTranslucent,
                              foregroundColor: AppColors.pureWhite,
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
                  const SizedBox(height: AppDimensions.sectionGap),
                  Expanded(
                    child: Container(
                      width: double.infinity,
                      decoration: const BoxDecoration(
                        color: AppColors.pureWhite,
                        borderRadius: BorderRadius.vertical(
                          top: Radius.circular(AppDimensions.sheetTopRadius),
                        ),
                      ),
                      child: ListView.separated(
                        padding: const EdgeInsets.all(
                          AppDimensions.screenMargin,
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
                                    Navigator.of(context).pushNamed(
                                      AppRoutes.map,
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
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}
