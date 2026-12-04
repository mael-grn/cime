import 'dart:convert';
import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:cime/controllers/app_scope.dart';
import 'package:cime/controllers/navigation_controller.dart';
import 'package:cime/core/theme/app_colors.dart';
import 'package:cime/core/theme/app_dimensions.dart';
import 'package:cime/widgets/frosted_glass_surface.dart';
import 'package:cime/widgets/page_bottom_artwork.dart';
import 'package:cime/widgets/track_list_item.dart';

/// Vue des traces épurée : pas de titre ni de barre de recherche.
/// Deux boutons flottants en bas au-dessus de la barre de nav :
/// - Icône + "Activité" pour lancer un enregistrement
/// - Icône seule (+) pour importer manuellement un fichier GPX
final class TracksView extends StatelessWidget {
  const TracksView({super.key});

  static const Duration _duration = Duration(milliseconds: 300);
  static const Curve _curve = Cubic(0.22, 1.0, 0.36, 1.0);

  Future<void> _importGpx(BuildContext context) async {
    HapticFeedback.selectionClick();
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

  Future<void> _startActivity(BuildContext context) async {
    HapticFeedback.mediumImpact();
    final controller = AppScope.of(context).trackController;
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
      child: Stack(
        children: <Widget>[
          Column(
            children: <Widget>[
              Expanded(
                child: SafeArea(
                  bottom: false,
                  child: ListenableBuilder(
                    listenable: controller,
                    builder: (context, _) {
                      final tracks = controller.tracks;
                      return ListView.separated(
                        key: const PageStorageKey<String>('tracks_list'),
                        padding: const EdgeInsets.fromLTRB(
                          AppDimensions.screenMargin,
                          20,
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
          // Deux boutons flottants au-dessus de la barre de navigation
          // (s'effacent en morphant dès qu'une activité est lancée)
          Align(
            alignment: Alignment.bottomCenter,
            child: SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.only(bottom: 84),
                child: ListenableBuilder(
                  listenable: controller,
                  builder: (context, _) {
                    final showActions = !controller.isRecording;
                    return IgnorePointer(
                      ignoring: !showActions,
                      child: AnimatedOpacity(
                        opacity: showActions ? 1.0 : 0.0,
                        duration: _duration,
                        curve: _curve,
                        child: AnimatedScale(
                          scale: showActions ? 1.0 : 0.90,
                          duration: _duration,
                          curve: _curve,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: <Widget>[
                              GestureDetector(
                                onTap: () => _startActivity(context),
                                behavior: HitTestBehavior.opaque,
                                child: Container(
                                  height: 50,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 22,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppColors.deepMidnightBlue,
                                    borderRadius: BorderRadius.circular(
                                      AppDimensions.pillRadius,
                                    ),
                                  ),
                                  child: const Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: <Widget>[
                                      Icon(
                                        Icons.play_arrow_rounded,
                                        color: AppColors.pureWhite,
                                        size: 22,
                                      ),
                                      SizedBox(width: 8),
                                      Text(
                                        'Activité',
                                        style: TextStyle(
                                          fontSize: 15,
                                          fontWeight: FontWeight.w600,
                                          color: AppColors.pureWhite,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              GestureDetector(
                                onTap: () => _importGpx(context),
                                behavior: HitTestBehavior.opaque,
                                child: FrostedGlassSurface(
                                  borderRadius: BorderRadius.circular(
                                    AppDimensions.pillRadius,
                                  ),
                                  topAlpha: 0x99,
                                  bottomAlpha: 0x7A,
                                  child: const SizedBox(
                                    width: 50,
                                    height: 50,
                                    child: Icon(
                                      Icons.add_rounded,
                                      color: AppColors.deepMidnightBlue,
                                      size: 24,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
