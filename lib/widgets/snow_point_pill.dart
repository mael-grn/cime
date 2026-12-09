import 'package:material_ui/material_ui.dart';
import 'package:cime/core/theme/app_colors.dart';
import 'package:cime/core/theme/app_dimensions.dart';
import 'package:cime/enums/snow_overlay_mode.dart';
import 'package:cime/models/snow_lookup_table.dart';
import 'package:cime/models/snow_profile.dart';
import 'package:cime/widgets/frosted_glass_surface.dart';

/// Pilule minimaliste (verre dépoli) affichant l'estimation ponctuelle sur appui long.
final class SnowPointPill extends StatelessWidget {
  const SnowPointPill({
    super.key,
    required this.estimate,
    required this.mode,
    required this.onDismiss,
  });

  final SnowPointEstimate estimate;
  final SnowOverlayMode mode;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final profile = estimate.profile;
    final hasSnow = profile.depthCm >= 5.0;
    final depthText = hasSnow ? '~${profile.depthCm.round()} cm' : '< 5 cm';

    final Color dotColor;
    if (!hasSnow) {
      dotColor = AppColors.neutralGray;
    } else if (mode == SnowOverlayMode.depth) {
      final c = SnowLookupTable.depthToRgba(profile.depthCm);
      dotColor = Color.fromARGB(255, c.$1, c.$2, c.$3);
    } else {
      dotColor = profile.quality.color;
    }

    final primaryLabel = '$depthText · ${profile.quality.label}';

    return FrostedGlassSurface(
      borderRadius: BorderRadius.circular(AppDimensions.pillRadius),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 10, 10, 10),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Container(
              width: 10,
              height: 10,
              decoration: BoxDecoration(
                color: dotColor,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 10),
            Text(
              primaryLabel,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: AppColors.inkBlack,
              ),
            ),
            const SizedBox(width: 8),
            Text(
              '${estimate.elevationM.round()} m · ${estimate.aspectCardinal} ${estimate.slopeDeg.round()}°',
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: AppColors.neutralGray,
              ),
            ),
            const SizedBox(width: 6),
            GestureDetector(
              onTap: onDismiss,
              behavior: HitTestBehavior.opaque,
              child: const Padding(
                padding: EdgeInsets.all(4),
                child: Icon(
                  Icons.close_rounded,
                  size: 16,
                  color: AppColors.neutralGray,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
