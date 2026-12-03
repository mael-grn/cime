import 'package:material_ui/material_ui.dart';
import 'package:cime/controllers/app_scope.dart';
import 'package:cime/core/theme/app_colors.dart';
import 'package:cime/core/theme/app_dimensions.dart';
import 'package:cime/core/theme/app_typography.dart';
import 'package:cime/utils/geo_utils.dart';
import 'package:cime/widgets/frosted_mesh_background.dart';

/// Gestion minimaliste des zones cartographiques hors-ligne et du cache SQLite.
final class OfflineView extends StatefulWidget {
  const OfflineView({super.key});

  @override
  State<OfflineView> createState() => _OfflineViewState();
}

final class _OfflineViewState extends State<OfflineView> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        AppScope.of(context).offlineController.refresh();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final controller = AppScope.of(context).offlineController;

    return Scaffold(
      body: FrostedMeshBackground(
        child: SafeArea(
          bottom: false,
          child: ListenableBuilder(
            listenable: controller,
            builder: (context, _) {
              final regions = controller.regions;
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
                          'Hors-ligne',
                          style: AppTypography.screenTitle,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),
                  Padding(
                    padding: AppDimensions.horizontalScreenPadding,
                    child: Text(
                      GeoUtils.formatBytes(controller.totalCacheBytes),
                      style: AppTypography.heroNumber,
                    ),
                  ),
                  if (controller.isDownloading) ...<Widget>[
                    const SizedBox(height: 16),
                    Padding(
                      padding: AppDimensions.horizontalScreenPadding,
                      child: LinearProgressIndicator(
                        value: controller.downloadProgress,
                        backgroundColor: AppColors.surfaceDarkTranslucent,
                        color: AppColors.pureWhite,
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                  ],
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
                      child: ListView(
                        padding: const EdgeInsets.all(
                          AppDimensions.screenMargin,
                        ),
                        children: <Widget>[
                          Row(
                            children: <Widget>[
                              const Text(
                                'Zones',
                                style: AppTypography.sectionTitle,
                              ),
                              const Spacer(),
                              if (controller.totalCacheBytes > 0)
                                GestureDetector(
                                  onTap: controller.clearAll,
                                  child: const Text(
                                    'Vider',
                                    style: AppTypography.listSubtitle,
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: 20),
                          if (regions.isEmpty)
                            const Text(
                              'Aucune zone enregistrée',
                              style: AppTypography.listSubtitle,
                            ),
                          for (final region in regions) ...<Widget>[
                            Row(
                              children: <Widget>[
                                Container(
                                  width: AppDimensions.listIconBox,
                                  height: AppDimensions.listIconBox,
                                  decoration: BoxDecoration(
                                    color: AppColors.iconContainerLight,
                                    borderRadius: BorderRadius.circular(
                                      AppDimensions.listIconRadius,
                                    ),
                                  ),
                                  child: const Icon(
                                    Icons.cloud_done_rounded,
                                    color: AppColors.inkBlack,
                                    size: 20,
                                  ),
                                ),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: <Widget>[
                                      Text(
                                        region.name,
                                        style: AppTypography.listTitle,
                                      ),
                                      Text(
                                        'Zoom ${region.minZoom}–${region.maxZoom}',
                                        style: AppTypography.listSubtitle,
                                      ),
                                    ],
                                  ),
                                ),
                                Text(
                                  GeoUtils.formatBytes(region.sizeBytes),
                                  style: AppTypography.listValue,
                                ),
                                IconButton(
                                  icon: const Icon(
                                    Icons.delete_outline_rounded,
                                    size: 18,
                                    color: AppColors.neutralGray,
                                  ),
                                  onPressed: () =>
                                      controller.deleteRegion(region.id),
                                ),
                              ],
                            ),
                            const SizedBox(height: AppDimensions.listItemGap),
                          ],
                        ],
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
