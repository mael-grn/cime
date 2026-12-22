import 'dart:math' as math;
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';
import 'package:cime/core/theme/app_colors.dart';
import 'package:cime/models/grid_sector.dart';
import 'package:cime/utils/cime_haptics.dart';

/// Encadré carte interactif haute fluidité (1 seul `CustomPainter`, zéro rebuild
/// de widgets au pan/zoom) permettant de sélectionner des carrés contigus qui
/// fusionnent avec une animation fluide entre voisins.
final class OfflineZoneGridPicker extends StatefulWidget {
  const OfflineZoneGridPicker({
    super.key,
    required this.tileProvider,
    required this.initialCenter,
    required this.selectedSectors,
    required this.onToggleSector,
    this.enabled = true,
  });

  final TileProvider tileProvider;
  final LatLng initialCenter;
  final Set<GridSector> selectedSectors;
  final ValueChanged<GridSector> onToggleSector;
  final bool enabled;

  @override
  State<OfflineZoneGridPicker> createState() => _OfflineZoneGridPickerState();
}

final class _OfflineZoneGridPickerState extends State<OfflineZoneGridPicker>
    with SingleTickerProviderStateMixin {
  final MapController _mapCtrl = MapController();
  late final AnimationController _animCtrl;

  /// Progression visuelle `[0.0 .. 1.0]` par secteur pour animer sélection/désélection.
  final Map<GridSector, double> _sectorProgress = <GridSector, double>{};
  final Set<GridSector> _lastSelected = <GridSector>{};
  DateTime _lastTick = DateTime.now();

  @override
  void initState() {
    super.initState();
    _lastSelected.addAll(widget.selectedSectors);
    for (final s in widget.selectedSectors) {
      _sectorProgress[s] = 1.0;
    }
    _animCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 260),
    )..addListener(_stepAnimations);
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
        _sectorProgress.putIfAbsent(s, () => 0.0);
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
    final speed = dt * 6.5;
    final keys = _sectorProgress.keys.toList(growable: false);
    for (final sector in keys) {
      final target = _lastSelected.contains(sector) ? 1.0 : 0.0;
      final current = _sectorProgress[sector] ?? 0.0;
      final diff = target - current;
      if (diff.abs() <= speed) {
        if (target == 0.0) {
          _sectorProgress.remove(sector);
        } else {
          _sectorProgress[sector] = 1.0;
        }
      } else {
        _sectorProgress[sector] = (current + diff.sign * speed).clamp(0.0, 1.0);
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
    _mapCtrl.dispose();
    super.dispose();
  }

  void _stepZoom(double delta) {
    final cam = _mapCtrl.camera;
    final next = (cam.zoom + delta).clamp(8.5, 13.5);
    _mapCtrl.move(cam.center, next);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final border = isDark
        ? AppColors.pureWhite.withAlpha(0x22)
        : AppColors.inkBlack.withAlpha(0x14);
    final controlBg = isDark
        ? AppColors.obsidianBlack.withAlpha(0xBF)
        : AppColors.pureWhite.withAlpha(0xE8);
    final iconColor = AppColors.primaryText(isDark);

    return ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: border, width: 1.2),
        ),
        child: Stack(
          children: <Widget>[
            FlutterMap(
              mapController: _mapCtrl,
              options: MapOptions(
                initialCenter: widget.initialCenter,
                initialZoom: 11.2,
                minZoom: 8.5,
                maxZoom: 13.5,
                interactionOptions: const InteractionOptions(
                  flags: InteractiveFlag.drag |
                      InteractiveFlag.pinchZoom |
                      InteractiveFlag.pinchMove |
                      InteractiveFlag.doubleTapZoom,
                ),
                onTap: (_, latLng) {
                  if (!widget.enabled) return;
                  CimeHaptics.selection();
                  widget.onToggleSector(GridSector.fromLatLng(latLng));
                },
              ),
              children: <Widget>[
                TileLayer(
                  tileProvider: widget.tileProvider,
                  maxNativeZoom: 17,
                ),
                Builder(
                  builder: (context) {
                    final camera = MapCamera.of(context);
                    return IgnorePointer(
                      child: RepaintBoundary(
                        child: CustomPaint(
                          size: Size.infinite,
                          painter: _ReactiveGridPainter(
                            camera: camera,
                            selected: widget.selectedSectors,
                            progressMap: _sectorProgress,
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
            // Boutons zoom discrets intégrés dans le cadre
            Positioned(
              right: 12,
              bottom: 12,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  _MiniMapButton(
                    icon: Icons.add_rounded,
                    bg: controlBg,
                    color: iconColor,
                    onTap: () => _stepZoom(0.65),
                  ),
                  const SizedBox(height: 6),
                  _MiniMapButton(
                    icon: Icons.remove_rounded,
                    bg: controlBg,
                    color: iconColor,
                    onTap: () => _stepZoom(-0.65),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

final class _MiniMapButton extends StatelessWidget {
  const _MiniMapButton({
    required this.icon,
    required this.bg,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final Color bg;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 34,
        height: 34,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: bg,
          shape: BoxShape.circle,
          boxShadow: const <BoxShadow>[
            BoxShadow(
              color: Color(0x22000000),
              blurRadius: 6,
              offset: Offset(0, 2),
            ),
          ],
        ),
        child: Icon(icon, size: 18, color: color),
      ),
    );
  }
}

final class _ReactiveGridPainter extends CustomPainter {
  _ReactiveGridPainter({
    required this.camera,
    required this.selected,
    required this.progressMap,
    required this.isDark,
    required Listenable repaint,
  }) : super(repaint: repaint);

  final MapCamera camera;
  final Set<GridSector> selected;
  final Map<GridSector, double> progressMap;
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

    if ((maxX - minX + 1) * (maxY - minY + 1) > 220) return;

    final idleFill = Paint()
      ..color = isDark
          ? AppColors.pureWhite.withAlpha(0x0E)
          : AppColors.inkBlack.withAlpha(0x09)
      ..style = PaintingStyle.fill;
    final idleBorder = Paint()
      ..color = AppColors.pureWhite.withAlpha(0x52)
      ..strokeWidth = 1.0
      ..style = PaintingStyle.stroke;

    final selStroke = Paint()
      ..color = AppColors.pureWhite.withAlpha(0xE8)
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    // 1. Cases non sélectionnées (ou en cours d'animation).
    for (var y = minY; y <= maxY; y++) {
      for (var x = minX; x <= maxX; x++) {
        final sector = GridSector(x: x, y: y);
        final b = sector.bounds;
        final tl = camera.latLngToScreenOffset(LatLng(b.maxLat, b.minLng));
        final br = camera.latLngToScreenOffset(LatLng(b.minLat, b.maxLng));
        final rawRect = Rect.fromLTRB(tl.dx, tl.dy, br.dx, br.dy);
        if (rawRect.width <= 4 || rawRect.height <= 4) continue;

        final p = (progressMap[sector] ?? 0.0).clamp(0.0, 1.0);
        if (p < 0.01) {
          final inset = math.min(3.0, math.min(rawRect.width, rawRect.height) * 0.1);
          final rrect = RRect.fromRectAndRadius(
            rawRect.deflate(inset),
            const Radius.circular(8.0),
          );
          canvas.drawRRect(rrect, idleFill);
          canvas.drawRRect(rrect, idleBorder);
          continue;
        }

        // Courbe souple sans overshoot négatif.
        final eased = Curves.easeOutCubic.transform(p);
        final isSel = selected.contains(sector);
        final joinTop = isSel && selected.contains(GridSector(x: x, y: y - 1));
        final joinBottom = isSel && selected.contains(GridSector(x: x, y: y + 1));
        final joinLeft = isSel && selected.contains(GridSector(x: x - 1, y: y));
        final joinRight = isSel && selected.contains(GridSector(x: x + 1, y: y));

        final baseInset = (1.0 - eased) *
            math.min(3.0, math.min(rawRect.width, rawRect.height) * 0.1);
        final cellRect = Rect.fromLTRB(
          rawRect.left + (joinLeft ? 0.0 : baseInset),
          rawRect.top + (joinTop ? 0.0 : baseInset),
          rawRect.right - (joinRight ? 0.0 : baseInset),
          rawRect.bottom - (joinBottom ? 0.0 : baseInset),
        );

        final cornerR = Radius.circular(8.0 + eased * 4.0);
        final rrect = RRect.fromRectAndCorners(
          cellRect,
          topLeft: (joinTop || joinLeft) ? Radius.zero : cornerR,
          topRight: (joinTop || joinRight) ? Radius.zero : cornerR,
          bottomLeft: (joinBottom || joinLeft) ? Radius.zero : cornerR,
          bottomRight: (joinBottom || joinRight) ? Radius.zero : cornerR,
        );

        final fillPaint = Paint()
          ..color = AppColors.deepMidnightBlue
              .withAlpha((0x14 + (eased * 0x4E)).round().clamp(0, 255))
          ..style = PaintingStyle.fill;
        canvas.drawRRect(rrect, fillPaint);

        // Dessine uniquement les bords extérieurs (jamais de bord interne entre voisins).
        final r = cornerR.x;
        if (!joinTop) {
          canvas.drawLine(
            Offset(cellRect.left + (joinLeft ? 0 : r * 0.4), cellRect.top),
            Offset(cellRect.right - (joinRight ? 0 : r * 0.4), cellRect.top),
            selStroke,
          );
        }
        if (!joinBottom) {
          canvas.drawLine(
            Offset(cellRect.left + (joinLeft ? 0 : r * 0.4), cellRect.bottom),
            Offset(cellRect.right - (joinRight ? 0 : r * 0.4), cellRect.bottom),
            selStroke,
          );
        }
        if (!joinLeft) {
          canvas.drawLine(
            Offset(cellRect.left, cellRect.top + (joinTop ? 0 : r * 0.4)),
            Offset(cellRect.left, cellRect.bottom - (joinBottom ? 0 : r * 0.4)),
            selStroke,
          );
        }
        if (!joinRight) {
          canvas.drawLine(
            Offset(cellRect.right, cellRect.top + (joinTop ? 0 : r * 0.4)),
            Offset(cellRect.right, cellRect.bottom - (joinBottom ? 0 : r * 0.4)),
            selStroke,
          );
        }
      }
    }
  }

  @override
  bool shouldRepaint(covariant _ReactiveGridPainter old) => true;
}
