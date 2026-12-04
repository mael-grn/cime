import 'dart:convert';
import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:cime/controllers/app_scope.dart';
import 'package:cime/controllers/navigation_controller.dart';
import 'package:cime/core/theme/app_colors.dart';
import 'package:cime/core/theme/app_dimensions.dart';
import 'package:cime/widgets/page_bottom_artwork.dart';
import 'package:cime/widgets/track_list_item.dart';

/// Vue des traces épurée (sans titre ni barre de recherche).
/// Les boutons flottants "Activité" et "+" GPX sont gérés dans AppShellView
/// pour un morphing continu vers la pilule d'activité persistante.
final class TracksView extends StatelessWidget {
  const TracksView({super.key});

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
    );
  }
}
