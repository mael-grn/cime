import 'package:material_ui/material_ui.dart';
import 'package:cime/core/theme/app_colors.dart';
import 'package:cime/core/theme/app_dimensions.dart';
import 'package:cime/core/theme/app_typography.dart';
import 'package:cime/models/track.dart';
import 'package:cime/utils/geo_utils.dart';

/// Item de liste minimaliste d'itinéraire (zéro Divider, carré 44x44).
final class TrackListItem extends StatelessWidget {
  const TrackListItem({
    super.key,
    required this.track,
    required this.onTap,
  });

  final Track track;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Row(
        children: <Widget>[
          Container(
            width: AppDimensions.listIconBox,
            height: AppDimensions.listIconBox,
            decoration: BoxDecoration(
              color: AppColors.iconContainerLight,
              borderRadius: BorderRadius.circular(AppDimensions.listIconRadius),
            ),
            child: const Icon(
              Icons.terrain_rounded,
              color: AppColors.inkBlack,
              size: 20,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  track.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.listTitle,
                ),
                const SizedBox(height: 2),
                Text(
                  track.massif,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.listSubtitle,
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: <Widget>[
              Text(
                GeoUtils.formatElevation(track.elevationGainMeters),
                style: AppTypography.listValue,
              ),
              const SizedBox(height: 2),
              Text(
                GeoUtils.formatDistance(track.distanceMeters),
                style: AppTypography.listSubtitle,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
