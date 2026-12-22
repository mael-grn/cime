import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import 'package:cime/core/theme/app_colors.dart';
import 'package:cime/core/theme/app_dimensions.dart';
import 'package:cime/models/carnet_node.dart';
import 'package:cime/models/track.dart';
import 'package:cime/utils/cime_haptics.dart';
import 'package:cime/widgets/cime_press_darken.dart';
import 'package:cime/widgets/static_track_thumbnail.dart';

/// Grille 2×2 d'éléments épinglés (max 4, sans titre, masquée si vide) avec
/// vraies animations d'entrée (épinglage) et de sortie (désépinglage) :
/// les éléments désépinglés restent montés le temps de jouer leur animation inverse.
final class LibraryPinnedGrid extends StatefulWidget {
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
  State<LibraryPinnedGrid> createState() => _LibraryPinnedGridState();
}

final class _LibraryPinnedGridState extends State<LibraryPinnedGrid>
    with TickerProviderStateMixin {
  final List<String> _order = <String>[];
  final Map<String, CarnetNode> _nodeMap = <String, CarnetNode>{};
  final Map<String, AnimationController> _controllers =
      <String, AnimationController>{};

  @override
  void initState() {
    super.initState();
    for (final node in widget.nodes.take(4)) {
      _order.add(node.id);
      _nodeMap[node.id] = node;
      _controllers[node.id] = AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 360),
        reverseDuration: const Duration(milliseconds: 280),
        value: 1.0,
      );
    }
  }

  @override
  void reassemble() {
    super.reassemble();
    _syncNodes(widget.nodes);
  }

  @override
  void didUpdateWidget(covariant LibraryPinnedGrid oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncNodes(widget.nodes);
  }

  void _syncNodes(List<CarnetNode> nodes) {
    final incoming = nodes.take(4).toList(growable: false);
    final incomingIds = <String>{for (final n in incoming) n.id};

    // Ajouts / mises à jour
    for (final node in incoming) {
      _nodeMap[node.id] = node;
      final existingCtrl = _controllers[node.id];
      if (existingCtrl == null) {
        final ctrl = AnimationController(
          vsync: this,
          duration: const Duration(milliseconds: 360),
          reverseDuration: const Duration(milliseconds: 280),
          value: 0.0,
        );
        _controllers[node.id] = ctrl;
        _order.add(node.id);
        ctrl.forward();
      } else if (existingCtrl.status == AnimationStatus.reverse ||
          existingCtrl.status == AnimationStatus.dismissed) {
        existingCtrl.forward();
      }
    }

    // Suppressions (joue la sortie avant de retirer du layout)
    for (final id in _order.toList(growable: false)) {
      if (!incomingIds.contains(id)) {
        final ctrl = _controllers[id];
        if (ctrl != null && ctrl.status != AnimationStatus.reverse) {
          ctrl.reverse().then((_) {
            if (!mounted) return;
            if (!widget.nodes.any((n) => n.id == id)) {
              setState(() {
                _order.remove(id);
                _nodeMap.remove(id);
                _controllers.remove(id)?.dispose();
              });
            }
          });
        }
      }
    }
  }

  @override
  void dispose() {
    for (final ctrl in _controllers.values) {
      ctrl.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final visibleIds = _order.where(_nodeMap.containsKey).toList(growable: false);
    final activeIds = visibleIds
        .where((id) {
          final ctrl = _controllers[id];
          return ctrl != null && ctrl.status != AnimationStatus.reverse;
        })
        .toList(growable: false);

    if (visibleIds.isEmpty) {
      return const AnimatedSize(
        duration: Duration(milliseconds: 300),
        curve: Curves.easeOutCubic,
        alignment: Alignment.topCenter,
        child: SizedBox.shrink(),
      );
    }

    const gap = 16.0;
    const hPad = AppDimensions.screenMargin + 4;
    final activeIndexMap = <String, int>{
      for (var i = 0; i < activeIds.length; i++) activeIds[i]: i,
    };

    return LayoutBuilder(
      builder: (context, constraints) {
        final usableW = math.max(0.0, constraints.maxWidth - hPad * 2);
        final cellSize = math.max(0.0, (usableW - gap) * 0.5);
        final activeRows =
            activeIds.isEmpty ? 0 : ((activeIds.length + 1) ~/ 2);
        final targetHeight = activeRows == 0
            ? 0.0
            : (activeRows * cellSize) + ((activeRows - 1) * gap) + 4 + 42;

        return AnimatedContainer(
          duration: const Duration(milliseconds: 320),
          curve: Curves.easeOutCubic,
          height: targetHeight,
          child: Stack(
            clipBehavior: Clip.none,
            children: <Widget>[
              for (var i = 0; i < visibleIds.length; i++)
                _buildPositionedSlot(
                  id: visibleIds[i],
                  slotIndex: activeIndexMap[visibleIds[i]] ?? i,
                  cellSize: cellSize,
                  gap: gap,
                  hPad: hPad,
                  isDark: isDark,
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildPositionedSlot({
    required String id,
    required int slotIndex,
    required double cellSize,
    required double gap,
    required double hPad,
    required bool isDark,
  }) {
    final row = slotIndex ~/ 2;
    final col = slotIndex % 2;
    final left = hPad + col * (cellSize + gap);
    final top = 4.0 + row * (cellSize + gap);

    return AnimatedPositioned(
      key: ValueKey<String>('pinned_pos_$id'),
      duration: const Duration(milliseconds: 320),
      curve: Curves.easeOutCubic,
      left: left,
      top: top,
      width: cellSize,
      height: cellSize,
      child: _buildAnimatedSlot(id, isDark),
    );
  }

  Widget _buildAnimatedSlot(String id, bool isDark) {
    final node = _nodeMap[id];
    final ctrl = _controllers[id];
    if (node == null || ctrl == null) return const SizedBox.shrink();

    final tile = _PinnedCircleTile(
      key: ValueKey<String>('pinned_tile_$id'),
      node: node,
      isDark: isDark,
      isSelected: widget.selectedIds.contains(id),
      onTap: () => widget.onTapNode(node),
      onLongPress: () => widget.onToggleSelect(node),
    );

    return AnimatedBuilder(
      animation: ctrl,
      child: tile,
      builder: (context, child) {
        final t = Curves.easeOutCubic.transform(ctrl.value.clamp(0.0, 1.0));
        return Opacity(
          opacity: t,
          child: Transform.translate(
            offset: Offset(0, (1.0 - t) * 28.0),
            child: Transform.scale(
              scale: 0.68 + 0.32 * t,
              child: child,
            ),
          ),
        );
      },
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
    final isFolder = widget.node is CarnetFolderComposite;
    final primaryText = AppColors.primaryText(widget.isDark);
    final mutedText = AppColors.secondaryText(widget.isDark);
    final folderBg = widget.isDark
        ? AppColors.pureWhite.withAlpha(0x14)
        : AppColors.pureWhite;
    final folderIconBg = widget.isDark
        ? AppColors.pureWhite.withAlpha(0x18)
        : AppColors.inkBlack.withAlpha(0x08);
    final folderBorder = widget.isDark
        ? AppColors.pureWhite.withAlpha(0x18)
        : AppColors.inkBlack.withAlpha(0x0D);
    final fallbackBg = widget.isDark
        ? AppColors.pureWhite.withAlpha(0x12)
        : AppColors.inkBlack.withAlpha(0x0A);

    final previewTrack = _previewTrack();
    final (title, typeTag) = _labels();
    final Widget baseChild = isFolder
        ? DecoratedBox(
            decoration: BoxDecoration(
              color: folderBg,
              border: Border.all(color: folderBorder, width: 1.0),
            ),
            child: Stack(
              fit: StackFit.expand,
              children: <Widget>[
                // Grande icône dossier directement intégrée dans la forme (aucun sous-conteneur)
                Align(
                  alignment: const Alignment(0, -0.34),
                  child: Icon(
                    Icons.folder_rounded,
                    size: 78,
                    color: primaryText.withAlpha(widget.isDark ? 0xD8 : 0xE2),
                  ),
                ),
                Positioned(
                  left: 14,
                  right: 14,
                  bottom: 16,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.2,
                          color: primaryText,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: folderIconBg,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          typeTag,
                          maxLines: 1,
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w600,
                            color: mutedText,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          )
        : (previewTrack != null
            ? StaticTrackThumbnail(
                key: ValueKey<String>('pinned_thumb_${previewTrack.id}'),
                track: previewTrack,
              )
            : ColoredBox(color: fallbackBg));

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
            child: baseChild,
            builder: (context, mapChild) {
              final clamped = _morph.value.clamp(0.0, 1.0);
              final checkT = ((clamped - 0.18) / 0.82).clamp(0.0, 1.0);

              return ClipPath(
                clipBehavior: Clip.antiAlias,
                clipper: isFolder && clamped <= 0.002
                    ? const _M3SquircleClipper()
                    : _CircleToExpressiveClipper(morphT: clamped),
                child: Stack(
                  fit: StackFit.expand,
                  children: <Widget>[
                    ?mapChild,
                    if (!isFolder)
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
                    ColoredBox(
                      color: _selectedGreen.withAlpha((clamped * 255).round()),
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

/// Silhouette Material 3 Expressive très arrondie (superellipse / squircle continu).
final class _M3SquircleClipper extends CustomClipper<Path> {
  const _M3SquircleClipper();

  @override
  Path getClip(Size size) {
    final cx = size.width * 0.5;
    final cy = size.height * 0.5;
    final rx = size.width * 0.49;
    final ry = size.height * 0.49;
    const double n = 2.85; // Courbe très arrondie organique (entre cercle et carré)
    const int samples = 160;
    final path = Path();
    for (int i = 0; i <= samples; i++) {
      final theta = (i / samples) * math.pi * 2.0;
      final ct = math.cos(theta);
      final st = math.sin(theta);
      final x = cx + ct.sign * math.pow(ct.abs(), 2.0 / n) * rx;
      final y = cy + st.sign * math.pow(st.abs(), 2.0 / n) * ry;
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
  bool shouldReclip(_M3SquircleClipper oldClipper) => false;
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
