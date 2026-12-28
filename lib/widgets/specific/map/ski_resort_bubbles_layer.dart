// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';
import 'package:cime/core/config/french_ski_resorts.dart';
import 'package:cime/core/theme/app_animations.dart';
import 'package:cime/core/theme/app_colors.dart';
import 'package:cime/utils/cime_haptics.dart';

/// Bulles minimalistes affichant le nom des stations de ski quand la carte est
/// dézoomée (`zoom < maxZoomExclusive`), avec hystérésis anti-clignotement
/// et animation fluide d'apparition / disparition.
final class SkiResortBubblesLayer extends StatefulWidget {
  const SkiResortBubblesLayer({
    super.key,
    required this.visible,
    required this.maxZoomExclusive,
    required this.onResortSelected,
  });

  final bool visible;
  final double maxZoomExclusive;
  final ValueChanged<LatLng> onResortSelected;

  @override
  State<SkiResortBubblesLayer> createState() => _SkiResortBubblesLayerState();
}

final class _SkiResortBubblesLayerState extends State<SkiResortBubblesLayer> {
  static const double _enterMinDx = 106.0;
  static const double _enterMinDy = 38.0;
  static const double _keepMinDx = 76.0;
  static const double _keepMinDy = 27.0;
  static const Duration _animDuration = Duration(milliseconds: 220);

  /// Noms des stations actuellement actives (utilisé pour l'hystérésis).
  final Set<String> _activeNames = <String>{};

  /// Stations en cours d'animation (actives + sortantes en fondu).
  final Map<String, SkiResortPoint> _mountedResorts = <String, SkiResortPoint>{};

  void _onBubbleExitComplete(String name) {
    if (!mounted || _activeNames.contains(name)) return;
    setState(() {
      _mountedResorts.remove(name);
    });
  }

  Set<String> _computeNextVisible(MapCamera camera) {
    final zoom = camera.zoom;
    if (!widget.visible || zoom >= widget.maxZoomExclusive || zoom < 6.5) {
      return const <String>{};
    }

    final bounds = camera.visibleBounds;
    final candidates = <SkiResortPoint>[
      for (final r in FrenchSkiResorts.all)
        if (r.lat >= bounds.south - 0.15 &&
            r.lat <= bounds.north + 0.15 &&
            r.lng >= bounds.west - 0.15 &&
            r.lng <= bounds.east + 0.15)
          r,
    ];

    // Priorité d'abord, puis avantage aux bulles déjà visibles (évite toute alternance A/B).
    candidates.sort((a, b) {
      final pCmp = a.priority.compareTo(b.priority);
      if (pCmp != 0) return pCmp;
      final aActive = _activeNames.contains(a.name) ? 0 : 1;
      final bActive = _activeNames.contains(b.name) ? 0 : 1;
      if (aActive != bActive) return aActive.compareTo(bActive);
      return a.name.compareTo(b.name);
    });

    final placed = <({SkiResortPoint resort, Offset screen})>[];
    final nextNames = <String>{};

    for (final resort in candidates) {
      final pos = camera.latLngToScreenOffset(resort.latLng);
      final wasVisible = _activeNames.contains(resort.name);
      final minDx = wasVisible ? _keepMinDx : _enterMinDx;
      final minDy = wasVisible ? _keepMinDy : _enterMinDy;

      var overlaps = false;
      for (final other in placed) {
        if ((pos.dx - other.screen.dx).abs() < minDx &&
            (pos.dy - other.screen.dy).abs() < minDy) {
          overlaps = true;
          break;
        }
      }
      if (!overlaps) {
        placed.add((resort: resort, screen: pos));
        nextNames.add(resort.name);
        _mountedResorts[resort.name] = resort;
      }
    }

    return nextNames;
  }

  @override
  Widget build(BuildContext context) {
    final camera = MapCamera.of(context);
    final nextNames = _computeNextVisible(camera);

    _activeNames
      ..clear()
      ..addAll(nextNames);

    if (_mountedResorts.isEmpty) return const SizedBox.shrink();

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isDark ? AppColors.darkSurface : AppColors.pureWhite;
    final fg = AppColors.primaryText(isDark);

    return Stack(
      clipBehavior: Clip.none,
      children: <Widget>[
        for (final resort in _mountedResorts.values)
          _AnimatedResortBubble(
            key: ValueKey<String>('resort_bubble_${resort.name}'),
            resort: resort,
            screenPos: camera.latLngToScreenOffset(resort.latLng),
            isVisible: _activeNames.contains(resort.name),
            duration: _animDuration,
            backgroundColor: bg,
            foregroundColor: fg,
            onTap: () {
              CimeHaptics.selection();
              widget.onResortSelected(resort.latLng);
            },
            onExitComplete: () => _onBubbleExitComplete(resort.name),
          ),
      ],
    );
  }
}

final class _AnimatedResortBubble extends StatefulWidget {
  const _AnimatedResortBubble({
    super.key,
    required this.resort,
    required this.screenPos,
    required this.isVisible,
    required this.duration,
    required this.backgroundColor,
    required this.foregroundColor,
    required this.onTap,
    required this.onExitComplete,
  });

  final SkiResortPoint resort;
  final Offset screenPos;
  final bool isVisible;
  final Duration duration;
  final Color backgroundColor;
  final Color foregroundColor;
  final VoidCallback onTap;
  final VoidCallback onExitComplete;

  @override
  State<_AnimatedResortBubble> createState() => _AnimatedResortBubbleState();
}

final class _AnimatedResortBubbleState extends State<_AnimatedResortBubble>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  late final Animation<double> _opacity;
  late final Animation<double> _scale;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: widget.duration,
      reverseDuration: const Duration(milliseconds: 170),
    );
    _opacity = CurvedAnimation(
      parent: _ctrl,
      curve: Curves.easeOut,
      reverseCurve: Curves.easeIn,
    );
    _scale = Tween<double>(begin: 0.82, end: 1.0).animate(
      CurvedAnimation(
        parent: _ctrl,
        curve: AppAnimations.appleCurve,
        reverseCurve: AppAnimations.appleReverseCurve,
      ),
    );
    _ctrl.addStatusListener((status) {
      if (status == AnimationStatus.dismissed) {
        widget.onExitComplete();
      }
    });
    if (widget.isVisible) {
      _ctrl.forward();
    }
  }

  @override
  void didUpdateWidget(covariant _AnimatedResortBubble oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isVisible && !oldWidget.isVisible) {
      _ctrl.forward();
    } else if (!widget.isVisible && oldWidget.isVisible) {
      _ctrl.reverse();
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Positioned(
      left: widget.screenPos.dx,
      top: widget.screenPos.dy,
      child: FractionalTranslation(
        translation: const Offset(-0.5, -0.5),
        child: IgnorePointer(
          ignoring: !widget.isVisible,
          child: FadeTransition(
            opacity: _opacity,
            child: ScaleTransition(
              scale: _scale,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: widget.onTap,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 11,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: widget.backgroundColor,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Icon(
                        Icons.downhill_skiing_rounded,
                        size: 13,
                        color: widget.foregroundColor,
                      ),
                      const SizedBox(width: 5),
                      Text(
                        widget.resort.name,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          letterSpacing: -0.15,
                          color: widget.foregroundColor,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
