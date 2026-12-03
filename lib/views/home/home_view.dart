import 'package:material_ui/material_ui.dart';
import 'package:cime/controllers/app_scope.dart';
import 'package:cime/core/router/app_routes.dart';
import 'package:cime/core/theme/app_colors.dart';
import 'package:cime/core/theme/app_dimensions.dart';
import 'package:cime/core/theme/app_typography.dart';
import 'package:cime/dialogs/safety_warning_dialog.dart';
import 'package:cime/utils/geo_utils.dart';
import 'package:cime/widgets/bento_action_card.dart';
import 'package:cime/widgets/dark_search_bar.dart';
import 'package:cime/widgets/frosted_mesh_background.dart';
import 'package:cime/widgets/track_list_item.dart';

/// Écran d'accueil minimaliste CIME (Frosted Mesh + Bento + Sheet blanc).
final class HomeView extends StatelessWidget {
  const HomeView({super.key});

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    final trackController = scope.trackController;
    final mapController = scope.mapController;

    return Scaffold(
      body: FrostedMeshBackground(
        child: SafeArea(
          bottom: false,
          child: Column(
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
                    Expanded(
                      child: DarkSearchBar(
                        onChanged: trackController.setSearchQuery,
                      ),
                    ),
                    const SizedBox(width: 12),
                    GestureDetector(
                      onTap: () => Navigator.of(context).pushNamed(
                        AppRoutes.settings,
                      ),
                      child: Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: AppColors.surfaceDarkTranslucent,
                          borderRadius: BorderRadius.circular(
                            AppDimensions.pillRadius,
                          ),
                        ),
                        child: const Icon(
                          Icons.tune_rounded,
                          color: AppColors.pureWhite,
                          size: 20,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 28),
              Padding(
                padding: AppDimensions.horizontalScreenPadding,
                child: ListenableBuilder(
                  listenable: trackController,
                  builder: (context, _) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          GeoUtils.formatElevation(
                            trackController.totalSeasonElevationGain,
                          ),
                          style: AppTypography.heroNumber,
                        ),
                        const SizedBox(height: 4),
                        const Text(
                          'CIME',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            letterSpacing: 1.4,
                            color: AppColors.iceMistBlue,
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
              const SizedBox(height: 28),
              Padding(
                padding: AppDimensions.horizontalScreenPadding,
                child: Row(
                  children: <Widget>[
                    BentoActionCard(
                      icon: Icons.map_rounded,
                      label: 'Carte',
                      onTap: () => Navigator.of(context).pushNamed(
                        AppRoutes.map,
                      ),
                    ),
                    const SizedBox(width: AppDimensions.bentoGap),
                    BentoActionCard(
                      icon: Icons.warning_amber_rounded,
                      label: 'Pentes',
                      onTap: () {
                        if (!mapController.slopesLayer.isVisible) {
                          mapController.toggleSlopes();
                        }
                        Navigator.of(context).pushNamed(AppRoutes.map);
                      },
                    ),
                    const SizedBox(width: AppDimensions.bentoGap),
                    BentoActionCard(
                      icon: Icons.route_rounded,
                      label: 'Traces',
                      onTap: () => Navigator.of(context).pushNamed(
                        AppRoutes.tracks,
                      ),
                    ),
                    const SizedBox(width: AppDimensions.bentoGap),
                    BentoActionCard(
                      icon: Icons.cloud_off_rounded,
                      label: 'Offline',
                      onTap: () => Navigator.of(context).pushNamed(
                        AppRoutes.offline,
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
                  child: ListenableBuilder(
                    listenable: trackController,
                    builder: (context, _) {
                      final items = trackController.tracks;
                      return ListView(
                        padding: const EdgeInsets.fromLTRB(
                          AppDimensions.screenMargin,
                          24,
                          AppDimensions.screenMargin,
                          28,
                        ),
                        children: <Widget>[
                          Row(
                            children: <Widget>[
                              const Text(
                                'Itinéraires',
                                style: AppTypography.sectionTitle,
                              ),
                              const Spacer(),
                              GestureDetector(
                                onTap: () => Navigator.of(context).pushNamed(
                                  AppRoutes.tracks,
                                ),
                                child: const Text(
                                  'Tout voir',
                                  style: AppTypography.listSubtitle,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 20),
                          for (var i = 0; i < items.length; i++) ...<Widget>[
                            TrackListItem(
                              track: items[i],
                              onTap: () {
                                mapController.selectTrack(items[i]);
                                Navigator.of(context).pushNamed(AppRoutes.map);
                              },
                            ),
                            if (i < items.length - 1)
                              const SizedBox(height: AppDimensions.listItemGap),
                          ],
                          const SizedBox(height: 24),
                          GestureDetector(
                            onTap: () => SafetyWarningDialog.show(context),
                            child: const Text(
                              'BERA & sécurité montagne',
                              style: AppTypography.listSubtitle,
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
