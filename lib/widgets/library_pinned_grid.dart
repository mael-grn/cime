import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import 'package:cime/core/theme/app_animations.dart';
import 'package:cime/core/theme/app_colors.dart';
import 'package:cime/core/theme/app_dimensions.dart';
import 'package:cime/models/carnet_node.dart';
import 'package:cime/models/track.dart';
import 'package:cime/utils/cime_haptics.dart';
import 'package:cime/widgets/cime_press_darken.dart';
import 'package:cime/widgets/track_map_preview.dart';

/// Grille 2×2 d'éléments épinglés (max 4, sans titre, masquée si vide) :
/// tuiles rondes avec aperçu carte isolé dans un `RepaintBoundary`, nom + tag
/// de type en bas, et morphing Material 3 Expressive vert avec check à la sélection.
final class LibraryPinnedGrid extends StatelessWidget {
  const LibraryPinnedGrid({
    super.key,
    required this.nodes,
    required this.selectedIds,
    required this.onTapNode,
    required this.onToggleSelect,
  });

  final List<CarnetNode> nodes;
  final Set<String> selectedIds;
  final ValueChanged<CarnetNode> onTapNode;
  final ValueChanged<CarnetNode> onToggleSelect;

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
                isSelected: selectedIds.contains(first.id),
                onTap: () => onTapNode(first),
                onLongPress: () => onToggleSelect(first),
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: second != null
                  ? _PinnedCircleTile(
                      node: second,
                      isDark: isDark,
                      isSelected: selectedIds.contains(second.id),
                      onTap: () => onTapNode(second),
                      onLongPress: () => onToggleSelect(second),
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
    required this.isSelected,
    required this.onTap,
    required this.onLongPress,
  });

  static const Color _selectedGreen = Color(0xFF2E9E5B);

  final CarnetNode node;
  final bool isDark;
  final bool isSelected;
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
          child: TweenAnimationBuilder<double>(
            tween: Tween<double>(end: isSelected ? 1.0 : 0.0),
            duration: AppAnimations.expressiveDefaultDuration,
            curve: Curves.easeOutCubic,
            builder: (context, t, mapChild) {
              final clamped = t.clamp(0.0, 1.0);
              final checkT = ((clamped - 0.15) / 0.85).clamp(0.0, 1.0);

              return RepaintBoundary(
                child: ClipPath(
                  clipBehavior: Clip.antiAlias,
                  clipper: _CircleToExpressiveClipper(morphT: clamped),
                  child: Stack(
                    fit: StackFit.expand,
                    children: <Widget>[
                      ?mapChild,
                      // Dégradé bas + nom et tag (s'estompent lors de la sélection)
                      if (clamped < 0.99)
                        Opacity(
                          opacity: (1.0 - clamped).clamp(0.0, 1.0),
                          child: Stack(
                            fit: StackFit.expand,
                            children: <Widget>[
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
                                        color:
                                            AppColors.pureWhite.withAlpha(0x2E),
                                        borderRadius:
                                            BorderRadius.circular(999),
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
                      // Voile vert + check Material 3 Expressive
                      if (clamped > 0.005)
                        ColoredBox(
                          color: _selectedGreen
                              .withAlpha((clamped * 255).round()),
                        ),
                      if (checkT > 0.005)
                        Center(
                          child: Opacity(
                            opacity: checkT,
                            child: Transform.scale(
                              scale: 0.55 + 0.45 * checkT,
                              child: const Icon(
                                Icons.check_rounded,
                                size: 42,
                                color: AppColors.pureWhite,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              );
            },
            child: IgnorePointer(
              child: RepaintBoundary(
                child: previewTrack != null
                    ? TrackMapPreview(
                        track: previewTrack,
                        compact: true,
                        clipCompact: false,
                        aspectRatio: null,
                      )
                    : ColoredBox(color: fallbackBg),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Morphing fluide d'un cercle parfait (`morphT = 0`) vers la forme
/// Material 3 Expressive à 12 lobes (`morphT = 1`).
final class _CircleToExpressiveClipper extends CustomClipper<Path> {
  const _CircleToExpressiveClipper({required this.morphT});

  final double morphT;

  @override
  Path getClip(Size size) {
    final center = Offset(size.width * 0.5, size.height * 0.5);
    final baseR = size.shortestSide * 0.5;
    if (morphT <= 0.002) {
      return Path()
        ..addOval(Rect.fromCircle(center: center, radius: baseR));
    }
    const int samples = 96;
    final path = Path();
    for (int i = 0; i <= samples; i++) {
      final theta = (i / samples) * math.pi * 2;
      final rTo = 0.91 + 0.085 * math.cos(12.0 * theta);
      final r = baseR * (1.0 + (rTo - 1.0) * morphT);
      final x = center.dx + r * math.cos(theta);
      final y = center.dy + r * math.sin(theta);
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }
    path.close();
    return path;
  }

  @override
  bool shouldReclip(_CircleToExpressiveClipper oldClipper) =>
      oldClipper.morphT != morphT;
}
