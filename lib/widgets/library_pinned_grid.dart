import 'package:material_ui/material_ui.dart';
import 'package:cime/core/theme/app_colors.dart';
import 'package:cime/core/theme/app_dimensions.dart';
import 'package:cime/models/carnet_node.dart';
import 'package:cime/models/track.dart';
import 'package:cime/utils/cime_haptics.dart';
import 'package:cime/widgets/cime_press_darken.dart';
import 'package:cime/widgets/track_map_preview.dart';

/// Grille 2×2 d'éléments épinglés (max 4, sans titre, masquée si vide) :
/// tuiles rondes avec aperçu carte, nom + petit tag de type en bas,
/// et icône d'épingle inclinée qui dépasse légèrement en haut à droite.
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
      if (i > 0) rows.add(const SizedBox(height: 16));
      final first = items[i];
      final second = (i + 1 < items.length) ? items[i + 1] : null;
      rows.add(
        Row(
          children: <Widget>[
            Expanded(
              child: _PinnedCircleTile(
                node: first,
                isDark: isDark,
                onTap: () => onTapNode(first),
                onLongPress: () => onUnpinNode(first),
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: second != null
                  ? _PinnedCircleTile(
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
        AppDimensions.screenMargin + 4,
        4,
        AppDimensions.screenMargin + 4,
        18,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: rows,
      ),
    );
  }
}

final class _PinnedCircleTile extends StatelessWidget {
  const _PinnedCircleTile({
    required this.node,
    required this.isDark,
    required this.onTap,
    required this.onLongPress,
  });

  final CarnetNode node;
  final bool isDark;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  Track? _previewTrack() {
    return switch (node) {
      CarnetTrackLeaf(:final track) => track,
      CarnetFolderComposite(:final children) =>
        children.whereType<CarnetTrackLeaf>().firstOrNull?.track,
    };
  }

  (String title, String typeTag) _labels() {
    return switch (node) {
      CarnetFolderComposite(:final folder) => (folder.name, 'Dossier'),
      CarnetTrackLeaf(:final track) => (
          track.name,
          track.points.length <= 1 ? 'Point' : 'Tracé',
        ),
    };
  }

  @override
  Widget build(BuildContext context) {
    final primaryText = AppColors.primaryText(isDark);
    final pinBadgeBg = isDark ? AppColors.darkSurface : AppColors.pureWhite;
    final border = isDark
        ? AppColors.pureWhite.withAlpha(0x22)
        : AppColors.inkBlack.withAlpha(0x14);
    final fallbackBg = isDark
        ? AppColors.pureWhite.withAlpha(0x12)
        : AppColors.inkBlack.withAlpha(0x0A);

    final previewTrack = _previewTrack();
    final (title, typeTag) = _labels();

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
        child: AspectRatio(
          aspectRatio: 1.0,
          child: Stack(
            clipBehavior: Clip.none,
            children: <Widget>[
              // Cercle principal avec aperçu de la carte
              Positioned.fill(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: border, width: 1.5),
                    boxShadow: isDark
                        ? const <BoxShadow>[]
                        : const <BoxShadow>[
                            BoxShadow(
                              color: Color(0x14000000),
                              blurRadius: 16,
                              offset: Offset(0, 6),
                            ),
                          ],
                  ),
                  child: ClipOval(
                    child: Stack(
                      fit: StackFit.expand,
                      children: <Widget>[
                        if (previewTrack != null)
                          TrackMapPreview(
                            track: previewTrack,
                            compact: true,
                            clipCompact: false,
                            aspectRatio: null,
                          )
                        else
                          ColoredBox(color: fallbackBg),
                        // Dégradé bas pour la lisibilité du nom et du tag
                        const DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              stops: <double>[0.42, 1.0],
                              colors: <Color>[
                                Colors.transparent,
                                Color(0xBD000000),
                              ],
                            ),
                          ),
                        ),
                        // Nom + petit tag de type centrés en bas du rond
                        Positioned(
                          left: 16,
                          right: 16,
                          bottom: 14,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: <Widget>[
                              Text(
                                title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: -0.2,
                                  color: AppColors.pureWhite,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.pureWhite.withAlpha(0x2E),
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Text(
                                  typeTag,
                                  maxLines: 1,
                                  style: const TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.pureWhite,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              // Icône d'épingle inclinée qui dépasse légèrement en haut à droite
              Positioned(
                top: 2,
                right: 2,
                child: Transform.rotate(
                  angle: 0.44,
                  child: Container(
                    width: 30,
                    height: 30,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: pinBadgeBg,
                      shape: BoxShape.circle,
                      border: Border.all(color: border, width: 1.0),
                      boxShadow: const <BoxShadow>[
                        BoxShadow(
                          color: Color(0x24000000),
                          blurRadius: 6,
                          offset: Offset(0, 2),
                        ),
                      ],
                    ),
                    child: Icon(
                      Icons.push_pin_rounded,
                      size: 16,
                      color: primaryText,
                    ),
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
