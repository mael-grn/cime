import 'package:material_ui/material_ui.dart';
import 'package:cime/core/theme/app_colors.dart';
import 'package:cime/core/theme/app_dimensions.dart';
import 'package:cime/models/carnet_node.dart';
import 'package:cime/utils/cime_haptics.dart';
import 'package:cime/widgets/cime_press_darken.dart';

/// Grille 2×2 d'éléments épinglés (max 4, sans titre, sans scroll horizontal,
/// masquée si vide) dans un style minimaliste Material 3 Expressive.
final class LibraryPinnedGrid extends StatelessWidget {
  const LibraryPinnedGrid({
    super.key,
    required this.nodes,
    required this.onTapNode,
    required this.onUnpinNode,
  });

  final List<CarnetNode> nodes;
  final ValueChanged<CarnetNode> onTapNode;
  final ValueChanged<CarnetNode> onUnpinNode;

  @override
  Widget build(BuildContext context) {
    final items = nodes.take(4).toList(growable: false);
    if (items.isEmpty) return const SizedBox.shrink();

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final rows = <Widget>[];
    for (var i = 0; i < items.length; i += 2) {
      if (i > 0) rows.add(const SizedBox(height: 10));
      final first = items[i];
      final second = (i + 1 < items.length) ? items[i + 1] : null;
      rows.add(
        Row(
          children: <Widget>[
            Expanded(
              child: _PinnedTile(
                node: first,
                isDark: isDark,
                onTap: () => onTapNode(first),
                onLongPress: () => onUnpinNode(first),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: second != null
                  ? _PinnedTile(
                      node: second,
                      isDark: isDark,
                      onTap: () => onTapNode(second),
                      onLongPress: () => onUnpinNode(second),
                    )
                  : const SizedBox.shrink(),
            ),
          ],
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppDimensions.screenMargin,
        0,
        AppDimensions.screenMargin,
        14,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: rows,
      ),
    );
  }
}

final class _PinnedTile extends StatelessWidget {
  const _PinnedTile({
    required this.node,
    required this.isDark,
    required this.onTap,
    required this.onLongPress,
  });

  final CarnetNode node;
  final bool isDark;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  @override
  Widget build(BuildContext context) {
    final primaryText = AppColors.primaryText(isDark);
    final mutedText = AppColors.secondaryText(isDark);
    final tileBg = isDark
        ? AppColors.pureWhite.withAlpha(0x14)
        : AppColors.pureWhite;
    final iconBg = isDark
        ? AppColors.pureWhite.withAlpha(0x16)
        : AppColors.inkBlack.withAlpha(0x08);
    final border = isDark
        ? AppColors.pureWhite.withAlpha(0x14)
        : AppColors.inkBlack.withAlpha(0x0A);

    final (IconData icon, String title, String subtitle) = switch (node) {
      CarnetFolderComposite(:final folder, :final children) => (
          Icons.folder_rounded,
          folder.name,
          '${children.length} élément(s)',
        ),
      CarnetTrackLeaf(:final track) => track.points.length <= 1
          ? (
              Icons.place_rounded,
              track.name,
              track.massif.isNotEmpty ? track.massif : 'Point',
            )
          : (
              Icons.route_rounded,
              track.name,
              '${(track.distanceMeters / 1000.0).toStringAsFixed(1)} km · +${track.elevationGainMeters.round()} m',
            ),
    };

    return GestureDetector(
      onLongPress: () {
        CimeHaptics.medium();
        onLongPress();
      },
      child: CimePressable(
        onTap: () {
          CimeHaptics.selection();
          onTap();
        },
        child: Container(
        height: 118,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: tileBg,
          borderRadius: BorderRadius.circular(28),
          border: Border.all(color: border, width: 1.0),
          boxShadow: isDark
              ? const <BoxShadow>[]
              : const <BoxShadow>[
                  BoxShadow(
                    color: Color(0x0A000000),
                    blurRadius: 14,
                    offset: Offset(0, 6),
                  ),
                ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: <Widget>[
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: <Widget>[
                Container(
                  width: 40,
                  height: 40,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: iconBg,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(icon, size: 22, color: primaryText),
                ),
                Icon(
                  Icons.push_pin_rounded,
                  size: 15,
                  color: mutedText,
                ),
              ],
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.2,
                    color: primaryText,
                  ),
                ),
                const SizedBox(height: 1),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: mutedText,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    ),
    );
  }
}
