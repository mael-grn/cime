import 'package:material_ui/material_ui.dart';
import 'package:cime/core/theme/app_colors.dart';
import 'package:cime/models/offline_region.dart';
import 'package:cime/utils/cime_haptics.dart';
import 'package:cime/widgets/cime_press_darken.dart';
import 'package:cime/widgets/frosted_glass_surface.dart';

/// Carrousel horizontal des zones hors-ligne téléchargées affiché tout en haut
/// du Carnet. Cliquer sur une tuile ouvre la carte en mode hors-ligne strict.
final class CarnetOfflineZonesStrip extends StatelessWidget {
  const CarnetOfflineZonesStrip({
    super.key,
    required this.regions,
    required this.onOpenRegion,
  });

  final List<OfflineRegion> regions;
  final ValueChanged<OfflineRegion> onOpenRegion;

  String _formatMb(int bytes) {
    final mb = bytes / (1024.0 * 1024.0);
    if (mb < 10) return '${mb.toStringAsFixed(1)} Mo';
    return '${mb.round()} Mo';
  }

  @override
  Widget build(BuildContext context) {
    if (regions.isEmpty) return const SizedBox.shrink();

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryText = AppColors.primaryText(isDark);
    final mutedText = AppColors.secondaryText(isDark);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
          child: Text(
            'Contenus épinglés',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: mutedText,
            ),
          ),
        ),
        SizedBox(
          height: 82,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: regions.length,
            separatorBuilder: (_, _) => const SizedBox(width: 10),
            itemBuilder: (context, index) {
              final region = regions[index];
              return CimePressable(
                onTap: () {
                  CimeHaptics.selection();
                  onOpenRegion(region);
                },
                child: SizedBox(
                  width: 168,
                  child: FrostedGlassSurface(
                    borderRadius: BorderRadius.circular(20),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: <Widget>[
                        Row(
                          children: <Widget>[
                            Icon(
                              Icons.offline_pin_rounded,
                              size: 16,
                              color: primaryText,
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                region.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w600,
                                  color: primaryText,
                                ),
                              ),
                            ),
                          ],
                        ),
                        Text(
                          '${_formatMb(region.sizeBytes)} · ${region.tileCount} tuiles',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w500,
                            color: mutedText,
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
      ],
    );
  }
}
