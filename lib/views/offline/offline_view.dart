import 'package:material_ui/material_ui.dart';
import 'package:cime/controllers/app_scope.dart';
import 'package:cime/controllers/navigation_controller.dart';
import 'package:cime/core/theme/app_colors.dart';
import 'package:cime/core/theme/app_dimensions.dart';
import 'package:cime/core/theme/app_typography.dart';
import 'package:cime/utils/geo_utils.dart';
import 'package:cime/widgets/page_bottom_artwork.dart';

/// Gestion des zones hors-ligne sur fond blanc légèrement bleuté avec `bg_2.png` en bas.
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
                  final regions = controller.regions;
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
                              'Offline',
                              style: TextStyle(
                                fontSize: 28,
                                fontWeight: FontWeight.w600,
                                letterSpacing: -0.5,
                                color: AppColors.deepMidnightBlue,
                              ),
                            ),
                            const Spacer(),
                            Text(
                              GeoUtils.formatBytes(controller.totalCacheBytes),
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                                color: AppColors.electricCobalt,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (controller.isDownloading) ...<Widget>[
                        const SizedBox(height: 16),
                        Padding(
                          padding: AppDimensions.horizontalScreenPadding,
                          child: LinearProgressIndicator(
                            value: controller.downloadProgress,
                            backgroundColor: const Color(0xFFE7EEF7),
                            color: AppColors.deepMidnightBlue,
                            borderRadius: BorderRadius.circular(999),
                          ),
                        ),
                      ],
                      const SizedBox(height: 24),
                      Expanded(
                        child: ListView(
                          key: const PageStorageKey<String>('offline_list'),
                          padding: const EdgeInsets.fromLTRB(
                            AppDimensions.screenMargin,
                            0,
                            AppDimensions.screenMargin,
                            16,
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
                                      color: const Color(0xFFEBF1F8),
                                      borderRadius: BorderRadius.circular(
                                        AppDimensions.listIconRadius,
                                      ),
                                    ),
                                    child: const Icon(
                                      Icons.cloud_done_rounded,
                                      color: AppColors.deepMidnightBlue,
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
                    ],
                  );
                },
              ),
            ),
          ),
          const PageBottomArtwork(
            tab: AppTab.offline,
            assetPath: 'assets/images/bg_2.png',
          ),
        ],
      ),
    );
  }
}
