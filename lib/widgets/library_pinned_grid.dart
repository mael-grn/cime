import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import 'package:cime/core/theme/app_colors.dart';
import 'package:cime/core/theme/app_dimensions.dart';
import 'package:cime/models/carnet_node.dart';
import 'package:cime/models/track.dart';
import 'package:cime/utils/cime_haptics.dart';
import 'package:cime/widgets/cime_press_darken.dart';
import 'package:cime/widgets/static_track_thumbnail.dart';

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
    final isDark = Theme.of(context).brightness == Brightness.dark;

    Widget content;
    if (items.isEmpty) {
      content = const SizedBox.shrink(key: ValueKey<String>('pinned_empty'));
    } else {
      final rows = <Widget>[];
      for (var i = 0; i < items.length; i += 2) {
        if (i > 0) rows.add(const SizedBox(height: 16));
        final first = items[i];
        final second = (i + 1 < items.length) ? items[i + 1] : null;
        rows.add(
          Row(
            children: <Widget>[
              Expanded(
                child: _PinnedPresenceMorph(
                  key: ValueKey<String>('pinned_presence_${first.id}'),
                  child: _PinnedCircleTile(
                    key: ValueKey<String>('pinned_tile_${first.id}'),
                    node: first,
                    isDark: isDark,
                    isSelected: selectedIds.contains(first.id),
                    onTap: () => onTapNode(first),
                    onLongPress: () => onToggleSelect(first),
                  ),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: second != null
                    ? _PinnedPresenceMorph(
                        key: ValueKey<String>('pinned_presence_${second.id}'),
                        child: _PinnedCircleTile(
                          key: ValueKey<String>('pinned_tile_${second.id}'),
                          node: second,
                          isDark: isDark,
                          isSelected: selectedIds.contains(second.id),
                          onTap: () => onTapNode(second),
                          onLongPress: () => onToggleSelect(second),
                        ),
                      )
                    : const SizedBox.shrink(),
              ),
            ],
          ),
        );
      }

      content = Padding(
        key: const ValueKey<String>('pinned_grid'),
        padding: const EdgeInsets.fromLTRB(
          AppDimensions.screenMargin + 4,
          4,
          AppDimensions.screenMargin + 4,
          42,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: rows,
        ),
      );
    }

    return AnimatedSize(
      duration: const Duration(milliseconds: 340),
      curve: Curves.easeOutCubic,
      alignment: Alignment.topCenter,
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 300),
        switchInCurve: Curves.easeOutCubic,
        switchOutCurve: Curves.easeInCubic,
        transitionBuilder: (child, animation) {
          final slide = Tween<Offset>(
            begin: const Offset(0, -0.06),
            end: Offset.zero,
          ).animate(animation);
          return FadeTransition(
            opacity: animation,
            child: SlideTransition(position: slide, child: child),
          );
        },
        child: content,
      ),
    );
  }
}

/// Animation d'apparition/déplacement + morphisme d'échelle/glissement
/// lorsqu'un élément est épinglé ou désépinglé.
final class _PinnedPresenceMorph extends StatelessWidget {
  const _PinnedPresenceMorph({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0.0, end: 1.0),
      duration: const Duration(milliseconds: 380),
      curve: Curves.easeOutCubic,
      builder: (context, t, inner) {
        final clamped = t.clamp(0.0, 1.0);
        final scale = 0.72 + 0.28 * clamped;
        final dy = (1.0 - clamped) * 28.0;
        return Opacity(
          opacity: clamped,
          child: Transform.translate(
            offset: Offset(0, dy),
            child: Transform.scale(
              scale: scale,
              child: inner,
            ),
          ),
        );
      },
      child: child,
    );
  }
}

final class _PinnedCircleTile extends StatefulWidget {
  const _PinnedCircleTile({
    super.key,
    required this.node,
    required this.isDark,
    required this.isSelected,
    required this.onTap,
    required this.onLongPress,
  });

  final CarnetNode node;
  final bool isDark;
  final bool isSelected;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  @override
  State<_PinnedCircleTile> createState() => _PinnedCircleTileState();
}

final class _PinnedCircleTileState extends State<_PinnedCircleTile>
    with SingleTickerProviderStateMixin {
  static const Color _selectedGreen = Color(0xFF2E9E5B);

  late final AnimationController _ctrl;
  late final Animation<double> _morph;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 340),
      reverseDuration: const Duration(milliseconds: 260),
      value: widget.isSelected ? 1.0 : 0.0,
    );
    _morph = CurvedAnimation(
      parent: _ctrl,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInCubic,
    );
  }

  @override
  void didUpdateWidget(covariant _PinnedCircleTile oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isSelected != oldWidget.isSelected) {
      if (widget.isSelected) {
        _ctrl.forward();
      } else {
        _ctrl.reverse();
      }
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  Track? _previewTrack() {
    return switch (widget.node) {
      CarnetTrackLeaf(:final track) => track,
      CarnetFolderComposite(:final children) =>
        children.whereType<CarnetTrackLeaf>().firstOrNull?.track,
    };
  }

  (String title, String typeTag) _labels() {
    return switch (widget.node) {
      CarnetFolderComposite(:final folder) => (folder.name, 'Dossier'),
      CarnetTrackLeaf(:final track) => (
          track.massif.isNotEmpty ? track.massif : track.name,
          track.points.length <= 1 ? 'Point' : 'Tracé',
        ),
    };
  }

  @override
  Widget build(BuildContext context) {
    final fallbackBg = widget.isDark
        ? AppColors.pureWhite.withAlpha(0x12)
        : AppColors.inkBlack.withAlpha(0x0A);

    final previewTrack = _previewTrack();
    final (title, typeTag) = _labels();
    final mapChild = previewTrack != null
        ? StaticTrackThumbnail(
            key: ValueKey<String>('pinned_thumb_${previewTrack.id}'),
            track: previewTrack,
          )
        : ColoredBox(color: fallbackBg);

    return GestureDetector(
      onLongPress: () {
        CimeHaptics.medium();
        widget.onLongPress();
      },
      child: CimePressable(
        onTap: () {
          CimeHaptics.selection();
          widget.onTap();
        },
        child: AspectRatio(
          aspectRatio: 1.0,
          child: AnimatedBuilder(
            animation: _morph,
            child: mapChild,
            builder: (context, mapChild) {
              final clamped = _morph.value.clamp(0.0, 1.0);
              final checkT = ((clamped - 0.18) / 0.82).clamp(0.0, 1.0);

              return ClipPath(
                clipBehavior: Clip.antiAlias,
                clipper: _CircleToExpressiveClipper(morphT: clamped),
                child: Stack(
                    fit: StackFit.expand,
                    children: <Widget>[
                      ?mapChild,
                      // Dégradé bas + nom et tag (s'estompent lors de la sélection)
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
                      // Voile vert + check Material 3 Expressive
                      ColoredBox(
                        color: _selectedGreen
                            .withAlpha((clamped * 255).round()),
                      ),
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
                );
            },
          ),
        ),
      ),
    );
  }
}

/// Morphing fluide d'un cercle parfait (`morphT = 0`) vers la forme
/// Material 3 Expressive à 12 lobes (`morphT = 1`), échantillonné finement
/// pour un contour parfaitement lisse sans facettes ni angles.
final class _CircleToExpressiveClipper extends CustomClipper<Path> {
  const _CircleToExpressiveClipper({required this.morphT});

  final double morphT;

  @override
  Path getClip(Size size) {
    final center = Offset(size.width * 0.5, size.height * 0.5);
    final baseR = size.shortestSide * 0.5;
    if (morphT <= 0.002) {
      return Path()..addOval(Rect.fromCircle(center: center, radius: baseR));
    }
    const int samples = 240;
    final path = Path();
    for (int i = 0; i <= samples; i++) {
      final theta = (i / samples) * math.pi * 2.0;
      // 12 lobes doux (amplitude 0.068 pour des vagues rondes, sans pointes)
      final rTo = 0.922 + 0.068 * math.cos(12.0 * theta);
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
