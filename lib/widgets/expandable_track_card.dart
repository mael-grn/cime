import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:cime/core/theme/app_animations.dart';
import 'package:cime/core/theme/app_colors.dart';
import 'package:cime/core/theme/app_typography.dart';
import 'package:cime/models/track.dart';
import 'package:cime/widgets/noisy_card_surface.dart';
import 'package:cime/widgets/track_card_parts.dart';
import 'package:cime/widgets/track_map_preview.dart';
import 'package:cime/widgets/track_shape_miniature.dart';

/// Tuile dépliable en verre dépoli à morphisme complet :
/// - Rayon constant (36px) entre état replié et déplié
/// - Micro-réduction tactile à l'appui
/// - Le tracé glisse au centre dessous et s'agrandit sur fond IGN
/// - La pilule de droite glisse dessous, s'élargit à 100 % et révèle les stats
/// - Case à cocher "Afficher" + bouton supprimer rouge icône seule.
final class ExpandableTrackCard extends StatefulWidget {
  const ExpandableTrackCard({
    super.key,
    required this.track,
    required this.isExpanded,
    required this.isVisibleOnMap,
    required this.onToggleExpand,
    required this.onToggleMapVisibility,
    required this.onOpenOnMap,
    required this.onDelete,
  });

  final Track track;
  final bool isExpanded;
  final bool isVisibleOnMap;
  final VoidCallback onToggleExpand;
  final VoidCallback onToggleMapVisibility;
  final VoidCallback onOpenOnMap;
  final VoidCallback onDelete;

  @override
  State<ExpandableTrackCard> createState() => _ExpandableTrackCardState();
}

final class _ExpandableTrackCardState extends State<ExpandableTrackCard>
    with SingleTickerProviderStateMixin {
  static const double _cardRadius = 36.0;
  static const double _collapsedInnerHeight = 52.0;
  static const double _mapTop = 56.0;
  static const double _mapHeight = 196.0;
  static const double _pillTop = _mapTop + _mapHeight + 12.0;
  static const double _actionsHeight = 44.0;

  static const List<String> _months = <String>[
    'janv.',
    'févr.',
    'mars',
    'avr.',
    'mai',
    'juin',
    'juil.',
    'août',
    'sept.',
    'oct.',
    'nov.',
    'déc.',
  ];

  late final AnimationController _controller;
  late final Animation<double> _anim;
  bool _isPressed = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 540),
      reverseDuration: const Duration(milliseconds: 420),
      value: widget.isExpanded ? 1.0 : 0.0,
    );
    _anim = CurvedAnimation(
      parent: _controller,
      curve: AppAnimations.appleCurve,
      reverseCurve: AppAnimations.appleReverseCurve,
    );
  }

  @override
  void didUpdateWidget(covariant ExpandableTrackCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isExpanded != oldWidget.isExpanded) {
      if (widget.isExpanded) {
        _controller.forward();
      } else {
        _controller.reverse();
      }
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  String _formatDuration(Duration d) {
    final h = d.inHours;
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return h > 0 ? '${h}h$m' : '$m:$s';
  }

  String _formatDate(DateTime date) {
    final month = _months[(date.month - 1).clamp(0, 11)];
    return '${date.day} $month ${date.year}';
  }

  @override
  Widget build(BuildContext context) {
    final track = widget.track;
    final formattedDuration = track.duration != null
        ? _formatDuration(track.duration ?? Duration.zero)
        : null;
    final formattedDate = _formatDate(track.createdAt);
    final title = track.massif.isNotEmpty ? track.massif : track.name;
    final expandedPillHeight =
        track.isPoint ? 74.0 : (formattedDuration != null ? 132.0 : 78.0);
    final actionsTop = _pillTop + expandedPillHeight + 12.0;
    final expandedInnerHeight = actionsTop + _actionsHeight;

    return GestureDetector(
      onTapDown: (_) => setState(() => _isPressed = true),
      onTapCancel: () => setState(() => _isPressed = false),
      onTapUp: (_) {
        setState(() => _isPressed = false);
        HapticFeedback.selectionClick();
        widget.onToggleExpand();
      },
      behavior: HitTestBehavior.opaque,
      child: AnimatedScale(
        scale: _isPressed ? 0.965 : 1.0,
        duration: const Duration(milliseconds: 120),
        curve: Curves.easeOutCubic,
        child: NoisyCardSurface(
          borderRadius: BorderRadius.circular(_cardRadius),
          padding: const EdgeInsets.all(12),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final maxW = constraints.maxWidth;
              final collapsedPillW = math.min(
                maxW * 0.46,
                formattedDuration != null ? 136.0 : 88.0,
              );

              return AnimatedBuilder(
                animation: _anim,
                builder: (context, _) {
                  final t = _anim.value.clamp(0.0, 1.0);
                  final currentHeight = ui.lerpDouble(
                        _collapsedInnerHeight,
                        expandedInnerHeight,
                        t,
                      ) ??
                      _collapsedInnerHeight;

                  // Géométrie continue du tracé -> carte IGN pleine largeur
                  final trackLeft = ui.lerpDouble(36.0, 0.0, t) ?? 0.0;
                  final trackTop = ui.lerpDouble(11.0, _mapTop, t) ?? _mapTop;
                  final trackW = ui.lerpDouble(34.0, maxW, t) ?? maxW;
                  final trackH =
                      ui.lerpDouble(30.0, _mapHeight, t) ?? _mapHeight;
                  final trackRadius = ui.lerpDouble(8.0, 24.0, t) ?? 24.0;
                  final mapOpacity = ((t - 0.14) / 0.56).clamp(0.0, 1.0);
                  final miniOpacity = (1.0 - (t - 0.12) / 0.42).clamp(0.0, 1.0);

                  // Géométrie continue de la pilule de stats
                  final pillLeft =
                      ui.lerpDouble(maxW - collapsedPillW, 0.0, t) ?? 0.0;
                  final pillTop = ui.lerpDouble(4.0, _pillTop, t) ?? _pillTop;
                  final pillW =
                      ui.lerpDouble(collapsedPillW, maxW, t) ?? maxW;
                  final pillH =
                      ui.lerpDouble(44.0, expandedPillHeight, t) ?? 44.0;

                  // Géométrie du titre (récupère la place du tracé au dépliage)
                  final titleLeft = track.isPoint
                      ? 40.0
                      : (ui.lerpDouble(80.0, 40.0, t) ?? 40.0);
                  final titleRight =
                      ui.lerpDouble(collapsedPillW + 8.0, 6.0, t) ?? 6.0;
                  final actionsOpacity = ((t - 0.45) / 0.50).clamp(0.0, 1.0);

                  return SizedBox(
                    width: maxW,
                    height: currentHeight,
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: <Widget>[
                        // 1. Icône nue en haut à gauche
                        Positioned(
                          left: 6,
                          top: ui.lerpDouble(15.0, 11.0, t) ?? 11.0,
                          child: Icon(
                            track.isPoint
                                ? Icons.place_rounded
                                : track.isActivity
                                    ? Icons.downhill_skiing_rounded
                                    : Icons.route_rounded,
                            color: AppColors.deepMidnightBlue,
                            size: 22,
                          ),
                        ),
                        // 2. Titre (ville/montagne) + date
                        Positioned(
                          left: titleLeft,
                          right: titleRight,
                          top: ui.lerpDouble(7.0, 4.0, t) ?? 4.0,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: <Widget>[
                              Text(
                                title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTypography.listTitle,
                              ),
                              const SizedBox(height: 2),
                              Text(
                                formattedDate,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTypography.listSubtitle,
                              ),
                            ],
                          ),
                        ),
                        // 3. Tracé qui glisse dessous et s'agrandit sur fond IGN
                        Positioned(
                          left: trackLeft,
                          top: trackTop,
                          width: trackW,
                          height: trackH,
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: t > 0.7
                                ? () {
                                    HapticFeedback.mediumImpact();
                                    widget.onOpenOnMap();
                                  }
                                : null,
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(trackRadius),
                              child: Stack(
                                fit: StackFit.expand,
                                children: <Widget>[
                                  if (t > 0.02)
                                    IgnorePointer(
                                      child: Opacity(
                                        opacity: mapOpacity,
                                        child: OverflowBox(
                                          minWidth: maxW,
                                          maxWidth: maxW,
                                          minHeight: _mapHeight,
                                          maxHeight: _mapHeight,
                                          alignment: Alignment.center,
                                          child: TrackMapPreview(
                                            track: track,
                                            borderRadius: trackRadius,
                                            aspectRatio: null,
                                          ),
                                        ),
                                      ),
                                    ),
                                  if (miniOpacity > 0.01 && !track.isPoint)
                                    Opacity(
                                      opacity: miniOpacity,
                                      child: Center(
                                        child: TrackShapeMiniature(
                                          points: track.points,
                                          width: trackW,
                                          height: trackH,
                                          color: AppColors.deepMidnightBlue,
                                          strokeWidth:
                                              ui.lerpDouble(2.1, 3.0, t) ?? 2.1,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        // 4. Pilule de stats qui glisse dessous et s'élargit à 100 %
                        Positioned(
                          left: pillLeft,
                          top: pillTop,
                          width: pillW,
                          height: pillH,
                          child: MorphingStatsPill(
                            track: track,
                            formattedDuration: formattedDuration,
                            progress: t,
                          ),
                        ),
                        // 5. Case à cocher "Afficher" + bouton supprimer rouge icône seule
                        if (actionsOpacity > 0.01)
                          Positioned(
                            left: 0,
                            right: 0,
                            top: actionsTop,
                            height: _actionsHeight,
                            child: IgnorePointer(
                              ignoring: t < 0.7,
                              child: Opacity(
                                opacity: actionsOpacity,
                                child: Transform.translate(
                                  offset: Offset(
                                    0,
                                    (1.0 - actionsOpacity) * 8.0,
                                  ),
                                  child: TrackCardActionsRow(
                                    isVisibleOnMap: widget.isVisibleOnMap,
                                    onToggleMapVisibility:
                                        widget.onToggleMapVisibility,
                                    onDelete: widget.onDelete,
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  );
                },
              );
            },
          ),
        ),
      ),
    );
  }
}
