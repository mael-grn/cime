// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'dart:async';
import 'dart:math' as math;
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';
import 'package:cime/core/theme/app_colors.dart';
import 'package:cime/models/grid_sector.dart';
import 'package:cime/models/track.dart';
import 'package:cime/services/ski_resort_service.dart';
import 'package:cime/utils/cime_haptics.dart';
import 'package:cime/widgets/specific/map/map_empty_backdrop.dart';
import 'package:cime/widgets/specific/map/ski_resort_vector_layer.dart';

/// Encadré carte avec quadrillage simple (sans changement d'échelle ni boutons +/-),
/// rendu en un seul `CustomPainter` ultra fluide pour sélectionner des carrés.
final class OfflineZoneGridPicker extends StatefulWidget {
  const OfflineZoneGridPicker({
    super.key,
    required this.tileProvider,
    required this.initialCenter,
    required this.selectedSectors,
    required this.onToggleSector,
    this.enabled = true,
    this.track,
    this.showSkiResorts = false,
  });

  final TileProvider tileProvider;
  final LatLng initialCenter;
  final Set<GridSector> selectedSectors;
  final ValueChanged<GridSector> onToggleSector;
  final bool enabled;
  final Track? track;
  final bool showSkiResorts;

  @override
  State<OfflineZoneGridPicker> createState() => _OfflineZoneGridPickerState();
}

final class _OfflineZoneGridPickerState extends State<OfflineZoneGridPicker>
    with SingleTickerProviderStateMixin {
  late final AnimationController _animCtrl;
  final Map<GridSector, double> _sectorAlpha = <GridSector, double>{};
  final Set<GridSector> _lastSelected = <GridSector>{};
  final SkiResortService _skiResortService = SkiResortService();
  SkiResortIndex _skiResortIndex =
      SkiResortService.cachedIndex ?? SkiResortIndex.empty;
  DateTime _lastTick = DateTime.now();

  @override
  void initState() {
    super.initState();
    _lastSelected.addAll(widget.selectedSectors);
    for (final s in widget.selectedSectors) {
      _sectorAlpha[s] = 1.0;
    }
    _animCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 220),
    )..addListener(_stepAnimations);
    if (widget.showSkiResorts && _skiResortIndex.isEmpty) {
      unawaited(_loadSkiResorts());
    }
  }

  Future<void> _loadSkiResorts() async {
    final loaded = await _skiResortService.loadIndex();
    if (!mounted) return;
    setState(() => _skiResortIndex = loaded);
  }

  @override
  void didUpdateWidget(covariant OfflineZoneGridPicker oldWidget) {
    super.didUpdateWidget(oldWidget);
    final changed = widget.selectedSectors.length != _lastSelected.length ||
        !widget.selectedSectors.containsAll(_lastSelected);
    if (changed) {
      _lastSelected
        ..clear()
        ..addAll(widget.selectedSectors);
      for (final s in _lastSelected) {
        _sectorAlpha.putIfAbsent(s, () => 0.0);
      }
      _lastTick = DateTime.now();
      if (!_animCtrl.isAnimating) {
        _animCtrl.repeat();
      }
    }
  }

  void _stepAnimations() {
    final now = DateTime.now();
    final dt = (now.difference(_lastTick).inMicroseconds / 1000000.0)
        .clamp(0.0, 0.05);
    _lastTick = now;

    var anyActive = false;
    final speed = dt * 7.5;
    final keys = _sectorAlpha.keys.toList(growable: false);
    for (final sector in keys) {
      final target = _lastSelected.contains(sector) ? 1.0 : 0.0;
      final current = _sectorAlpha[sector] ?? 0.0;
      final diff = target - current;
      if (diff.abs() <= speed) {
        if (target == 0.0) {
          _sectorAlpha.remove(sector);
        } else {
          _sectorAlpha[sector] = 1.0;
        }
      } else {
        _sectorAlpha[sector] = (current + diff.sign * speed).clamp(0.0, 1.0);
        anyActive = true;
      }
    }
    if (!anyActive && _animCtrl.isAnimating) {
      _animCtrl.stop();
    }
  }

  @override
  void dispose() {
    _animCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final border = isDark
        ? AppColors.pureWhite.withAlpha(0x22)
        : AppColors.inkBlack.withAlpha(0x14);

    return ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: border, width: 1.2),
        ),
        child: FlutterMap(
          options: MapOptions(
            backgroundColor: Colors.transparent,
            initialCenter: widget.initialCenter,
            initialZoom: 11.2,
            minZoom: 10.2,
            maxZoom: 13.5,
            interactionOptions: const InteractionOptions(
              flags: InteractiveFlag.drag |
                  InteractiveFlag.pinchZoom |
                  InteractiveFlag.pinchMove,
            ),
            onTap: (_, latLng) {
              if (!widget.enabled) return;
              CimeHaptics.selection();
              widget.onToggleSector(GridSector.fromLatLng(latLng));
            },
          ),
          children: <Widget>[
            const MapEmptyBackdrop(),
            TileLayer(
              tileProvider: widget.tileProvider,
              maxNativeZoom: 17,
            ),
            if (widget.showSkiResorts)
              SkiResortVectorLayer(
                visible: true,
                opacity: 1.0,
                index: _skiResortIndex,
              ),
            if (widget.track case final track? when track.points.isNotEmpty)
              if (track.isPoint)
                MarkerLayer(
                  markers: <Marker>[
                    Marker(
                      point: LatLng(
                        track.points.first.lat,
                        track.points.first.lng,
                      ),
                      width: 22,
                      height: 22,
                      child: Container(
                        decoration: BoxDecoration(
                          color: AppColors.deepMidnightBlue,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: AppColors.pureWhite,
                            width: 2.5,
                          ),
                        ),
                      ),
                    ),
                  ],
                )
              else
                PolylineLayer(
                  polylines: <Polyline>[
                    Polyline(
                      points: track.points
                          .map((p) => LatLng(p.lat, p.lng))
                          .toList(growable: false),
                      color: track.isActivity
                          ? AppColors.deepMidnightBlue
                          : AppColors.electricCobalt,
                      strokeWidth: 5.5,
                    ),
                    Polyline(
                      points: track.points
                          .map((p) => LatLng(p.lat, p.lng))
                          .toList(growable: false),
                      color: AppColors.pureWhite.withAlpha(235),
                      strokeWidth: 2.0,
                      pattern: StrokePattern.dashed(
                        segments: const <double>[5.0, 6.0],
                      ),
                    ),
                  ],
                ),
            Builder(
              builder: (context) {
                final camera = MapCamera.of(context);
                return IgnorePointer(
                  child: RepaintBoundary(
                    child: CustomPaint(
                      size: Size.infinite,
                      painter: _SimpleGridPainter(
                        camera: camera,
                        alphaMap: _sectorAlpha,
                        isDark: isDark,
                        repaint: _animCtrl,
                      ),
                    ),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

final class _SimpleGridPainter extends CustomPainter {
  _SimpleGridPainter({
    required this.camera,
    required this.alphaMap,
    required this.isDark,
    required Listenable repaint,
  }) : super(repaint: repaint);

  final MapCamera camera;
  final Map<GridSector, double> alphaMap;
  final bool isDark;

  @override
  void paint(Canvas canvas, Size size) {
    final bounds = camera.visibleBounds;
    final nw = GridSector.fromLatLng(bounds.northWest);
    final se = GridSector.fromLatLng(bounds.southEast);

    final minX = math.min(nw.x, se.x) - 1;
    final maxX = math.max(nw.x, se.x) + 1;
    final minY = math.min(nw.y, se.y) - 1;
    final maxY = math.max(nw.y, se.y) + 1;

    if ((maxX - minX + 1) * (maxY - minY + 1) > 260) return;

    final gridLine = Paint()
      ..color = isDark
          ? AppColors.pureWhite.withAlpha(0x38)
          : AppColors.inkBlack.withAlpha(0x28)
      ..strokeWidth = 1.0
      ..style = PaintingStyle.stroke;

    // 1. Remplissage des cases sélectionnées (sans aucun changement d'échelle).
    for (final entry in alphaMap.entries) {
      final t = Curves.easeOutCubic.transform(entry.value.clamp(0.0, 1.0));
      if (t <= 0.005) continue;
      final b = entry.key.bounds;
      final tl = camera.latLngToScreenOffset(LatLng(b.maxLat, b.minLng));
      final br = camera.latLngToScreenOffset(LatLng(b.minLat, b.maxLng));
      final rect = Rect.fromLTRB(tl.dx, tl.dy, br.dx, br.dy);
      if (rect.right < 0 || rect.left > size.width || rect.bottom < 0 || rect.top > size.height) {
        continue;
      }
      final fill = Paint()
        ..color = AppColors.deepMidnightBlue
            .withAlpha((t * 0x62).round().clamp(0, 255))
        ..style = PaintingStyle.fill;
      canvas.drawRect(rect, fill);
    }

    // 2. Quadrillage net continu par-dessus.
    for (var x = minX; x <= maxX + 1; x++) {
      final b = GridSector(x: x, y: minY).bounds;
      final sx = camera.latLngToScreenOffset(LatLng(b.maxLat, b.minLng)).dx;
      canvas.drawLine(Offset(sx, 0), Offset(sx, size.height), gridLine);
    }
    for (var y = minY; y <= maxY + 1; y++) {
      final b = GridSector(x: minX, y: y).bounds;
      final sy = camera.latLngToScreenOffset(LatLng(b.maxLat, b.minLng)).dy;
      canvas.drawLine(Offset(0, sy), Offset(size.width, sy), gridLine);
    }
  }

  @override
  bool shouldRepaint(covariant _SimpleGridPainter old) => true;
}
