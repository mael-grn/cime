import 'dart:math' as math;
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';
import 'package:cime/core/theme/app_colors.dart';
import 'package:cime/models/grid_sector.dart';
import 'package:cime/utils/cime_haptics.dart';

/// Encadré carte interactif recodé de zéro pour sélectionner des carrés contigus
/// avec réaction visuelle fluide entre voisins (fusion des bordures et des arrondis).
/// Complètement indépendant : n'affiche jamais les anciennes zones déjà téléchargées.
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

final class _OfflineZoneGridPickerState extends State<OfflineZoneGridPicker> {
  final MapController _mapCtrl = MapController();
  double _zoom = 11.4;

  @override
  void dispose() {
    _mapCtrl.dispose();
    super.dispose();
  }

  void _stepZoom(double delta) {
    final cam = _mapCtrl.camera;
    final next = (cam.zoom + delta).clamp(10.0, 12.6);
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
        : AppColors.pureWhite.withAlpha(0xE6);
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
                initialZoom: _zoom,
                minZoom: 10.0,
                maxZoom: 12.6,
                interactionOptions: const InteractionOptions(
                  flags: InteractiveFlag.drag | InteractiveFlag.pinchZoom,
                ),
                onPositionChanged: (camera, _) {
                  if ((camera.zoom - _zoom).abs() > 0.02) {
                    setState(() => _zoom = camera.zoom);
                  }
                },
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
                _ReactiveGridLayer(
                  selectedSectors: widget.selectedSectors,
                  isDark: isDark,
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
                    onTap: () => _stepZoom(0.6),
                  ),
                  const SizedBox(height: 6),
                  _MiniMapButton(
                    icon: Icons.remove_rounded,
                    bg: controlBg,
                    color: iconColor,
                    onTap: () => _stepZoom(-0.6),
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

/// Grille de tuiles réactives en écran : les cases sélectionnées fusionnent
/// visuellement avec leurs voisines directes (bords joints plats, coins libres arrondis).
final class _ReactiveGridLayer extends StatelessWidget {
  const _ReactiveGridLayer({
    required this.selectedSectors,
    required this.isDark,
  });

  final Set<GridSector> selectedSectors;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    final camera = MapCamera.of(context);
    final bounds = camera.visibleBounds;
    final nw = GridSector.fromLatLng(bounds.northWest);
    final se = GridSector.fromLatLng(bounds.southEast);

    final minX = math.min(nw.x, se.x) - 1;
    final maxX = math.max(nw.x, se.x) + 1;
    final minY = math.min(nw.y, se.y) - 1;
    final maxY = math.max(nw.y, se.y) + 1;

    // Évite une explosion de widgets à très faible zoom.
    if ((maxX - minX + 1) * (maxY - minY + 1) > 120) {
      return const SizedBox.shrink();
    }

    final children = <Widget>[];
    for (var y = minY; y <= maxY; y++) {
      for (var x = minX; x <= maxX; x++) {
        final sector = GridSector(x: x, y: y);
        final b = sector.bounds;
        final topLeft = camera.latLngToScreenOffset(LatLng(b.maxLat, b.minLng));
        final bottomRight =
            camera.latLngToScreenOffset(LatLng(b.minLat, b.maxLng));
        final w = bottomRight.dx - topLeft.dx;
        final h = bottomRight.dy - topLeft.dy;
        if (w <= 6 || h <= 6) continue;

        final selected = selectedSectors.contains(sector);
        final joinTop =
            selected && selectedSectors.contains(GridSector(x: x, y: y - 1));
        final joinBottom =
            selected && selectedSectors.contains(GridSector(x: x, y: y + 1));
        final joinLeft =
            selected && selectedSectors.contains(GridSector(x: x - 1, y: y));
        final joinRight =
            selected && selectedSectors.contains(GridSector(x: x + 1, y: y));

        final r = Radius.circular(selected ? 12.0 : 8.0);
        final radius = BorderRadius.only(
          topLeft: (joinTop || joinLeft) ? Radius.zero : r,
          topRight: (joinTop || joinRight) ? Radius.zero : r,
          bottomLeft: (joinBottom || joinLeft) ? Radius.zero : r,
          bottomRight: (joinBottom || joinRight) ? Radius.zero : r,
        );

        final inset = selected ? 0.0 : 3.5;
        children.add(
          Positioned(
            left: topLeft.dx,
            top: topLeft.dy,
            width: w,
            height: h,
            child: IgnorePointer(
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOutBack,
                margin: EdgeInsets.fromLTRB(
                  joinLeft ? 0.0 : inset,
                  joinTop ? 0.0 : inset,
                  joinRight ? 0.0 : inset,
                  joinBottom ? 0.0 : inset,
                ),
                decoration: BoxDecoration(
                  borderRadius: radius,
                  color: selected
                      ? AppColors.deepMidnightBlue.withAlpha(0x52)
                      : (isDark
                          ? AppColors.pureWhite.withAlpha(0x10)
                          : AppColors.inkBlack.withAlpha(0x0B)),
                  border: Border(
                    top: joinTop
                        ? BorderSide.none
                        : BorderSide(
                            color: selected
                                ? AppColors.pureWhite.withAlpha(0xD9)
                                : AppColors.pureWhite.withAlpha(0x45),
                            width: selected ? 2.0 : 1.0,
                          ),
                    bottom: joinBottom
                        ? BorderSide.none
                        : BorderSide(
                            color: selected
                                ? AppColors.pureWhite.withAlpha(0xD9)
                                : AppColors.pureWhite.withAlpha(0x45),
                            width: selected ? 2.0 : 1.0,
                          ),
                    left: joinLeft
                        ? BorderSide.none
                        : BorderSide(
                            color: selected
                                ? AppColors.pureWhite.withAlpha(0xD9)
                                : AppColors.pureWhite.withAlpha(0x45),
                            width: selected ? 2.0 : 1.0,
                          ),
                    right: joinRight
                        ? BorderSide.none
                        : BorderSide(
                            color: selected
                                ? AppColors.pureWhite.withAlpha(0xD9)
                                : AppColors.pureWhite.withAlpha(0x45),
                            width: selected ? 2.0 : 1.0,
                          ),
                  ),
                ),
              ),
            ),
          ),
        );
      }
    }

    return Stack(children: children);
  }
}
