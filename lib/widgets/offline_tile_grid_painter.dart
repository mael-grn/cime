import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter_map/flutter_map.dart';
import 'package:material_ui/material_ui.dart';
import 'package:cime/controllers/offline_grid_controller.dart';
import 'package:cime/models/grid_sector.dart';

/// État visuel animé d'une tuile de la grille (interpolé à 60/120 fps).
final class TileVisualState {
  TileVisualState({
    required this.join,
    required this.nJoin,
    required this.sJoin,
    required this.wJoin,
    required this.eJoin,
    required this.color,
    required this.noise,
  });

  double join;
  double nJoin;
  double sJoin;
  double wJoin;
  double eJoin;
  Color color;
  double noise;
}

/// Peint le quadrillage hors-ligne semi-transparent sans bordure nette :
/// - Non téléchargées : grises, plus petites, séparées
/// - Téléchargées : bleues, plus grandes et fusionnées en un bloc continu
/// - Nouvelles sélections : rejoignent le bloc en morphisme, bleu clair bruité
///   avec transition floue + bruitée sur la bordure partagée
/// - Suppressions : détachées du bloc, plus petites et rouges.
final class OfflineTileGridPainter extends CustomPainter {
  const OfflineTileGridPainter({
    required this.camera,
    required this.visibleSectors,
    required this.visuals,
    required this.controller,
    required this.noiseImage,
    required this.overlayOpacity,
  });

  final MapCamera camera;
  final List<GridSector> visibleSectors;
  final Map<GridSector, TileVisualState> visuals;
  final OfflineGridController controller;
  final ui.Image? noiseImage;
  final double overlayOpacity;

  static final Float64List _noiseMatrix = Float64List.fromList(const <double>[
    0.45, 0, 0, 0,
    0, 0.45, 0, 0,
    0, 0, 1, 0,
    0, 0, 0, 1,
  ]);

  Rect _sectorScreenRect(GridSector sector) {
    final nw = camera.latLngToScreenOffset(sector.northWest);
    final se = camera.latLngToScreenOffset(sector.southEast);
    return Rect.fromLTRB(
      math.min(nw.dx, se.dx),
      math.min(nw.dy, se.dy),
      math.max(nw.dx, se.dx),
      math.max(nw.dy, se.dy),
    );
  }

  RRect _buildMorphedRRect(Rect base, TileVisualState v) {
    final tileSize = math.min(base.width, base.height);
    final smallInset = tileSize * 0.115;
    final outerInset = tileSize * 0.025;
    final openInset = ui.lerpDouble(smallInset, outerInset, v.join) ?? smallInset;
    const fusedOverlap = -0.6; // Évite tout micro-interstice entre tuiles jointes

    final topInset = ui.lerpDouble(openInset, fusedOverlap, v.nJoin) ?? openInset;
    final bottomInset =
        ui.lerpDouble(openInset, fusedOverlap, v.sJoin) ?? openInset;
    final leftInset =
        ui.lerpDouble(openInset, fusedOverlap, v.wJoin) ?? openInset;
    final rightInset =
        ui.lerpDouble(openInset, fusedOverlap, v.eJoin) ?? openInset;

    final rect = Rect.fromLTRB(
      base.left + leftInset,
      base.top + topInset,
      base.right - rightInset,
      base.bottom - bottomInset,
    );

    final cornerBase = (tileSize * 0.22).clamp(4.0, 26.0);
    final tl = cornerBase * (1.0 - math.max(v.nJoin, v.wJoin));
    final tr = cornerBase * (1.0 - math.max(v.nJoin, v.eJoin));
    final bl = cornerBase * (1.0 - math.max(v.sJoin, v.wJoin));
    final br = cornerBase * (1.0 - math.max(v.sJoin, v.eJoin));

    return RRect.fromRectAndCorners(
      rect,
      topLeft: Radius.circular(tl),
      topRight: Radius.circular(tr),
      bottomLeft: Radius.circular(bl),
      bottomRight: Radius.circular(br),
    );
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty || overlayOpacity <= 0.01) return;

    final img = noiseImage;
    final noiseShader = img == null
        ? null
        : ui.ImageShader(
            img,
            ui.TileMode.repeated,
            ui.TileMode.repeated,
            _noiseMatrix,
          );

    // Passe 1 : tuiles détachées (grises & rouges) puis bloc unifié (bleu & bleu clair)
    final detached = <(GridSector, Rect, TileVisualState)>[];
    final joined = <(GridSector, Rect, TileVisualState)>[];

    for (final sector in visibleSectors) {
      final v = visuals[sector];
      if (v == null) continue;
      final rect = _sectorScreenRect(sector);
      if (rect.width < 4 || rect.height < 4) continue;
      if (v.join > 0.35) {
        joined.add((sector, rect, v));
      } else {
        detached.add((sector, rect, v));
      }
    }

    for (final item in detached) {
      _paintTile(canvas, item.$2, item.$3, noiseShader);
    }
    for (final item in joined) {
      _paintTile(canvas, item.$2, item.$3, noiseShader);
    }

    // Passe 2 : transition floue + bruitée sur les bordures partagées
    // entre la zone téléchargée (bleu) et les nouvelles zones ajoutées (bleu clair).
    for (final item in joined) {
      final sector = item.$1;
      if (controller.stateOf(sector) != GridSectorState.pendingAdd) continue;
      final rect = item.$2;
      _paintSeamTransition(canvas, sector, rect, noiseShader);
    }
  }

  void _paintTile(
    Canvas canvas,
    Rect baseRect,
    TileVisualState v,
    ui.ImageShader? noiseShader,
  ) {
    final rrect = _buildMorphedRRect(baseRect, v);
    if (rrect.width <= 0 || rrect.height <= 0) return;

    final alpha = ((v.color.a * 255.0) * overlayOpacity).round().clamp(0, 255);
    final fillColor = v.color.withAlpha(alpha);
    final blurSigma = ui.lerpDouble(2.6, 4.2, v.join) ?? 3.2;

    canvas.drawRRect(
      rrect,
      Paint()
        ..color = fillColor
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, blurSigma),
    );

    if (noiseShader != null && v.noise > 0.01) {
      canvas.save();
      canvas.clipRRect(rrect);
      canvas.drawRect(
        rrect.outerRect,
        Paint()
          ..shader = noiseShader
          ..color = Color.fromARGB(
            (v.noise * overlayOpacity * 255).round().clamp(0, 255),
            255,
            255,
            255,
          ),
      );
      canvas.restore();
    }
  }

  void _paintSeamTransition(
    Canvas canvas,
    GridSector sector,
    Rect rect,
    ui.ImageShader? noiseShader,
  ) {
    final seamWidth = (math.min(rect.width, rect.height) * 0.24).clamp(10.0, 28.0);
    final checks = <(GridSector, Rect)>[
      (
        sector.north,
        Rect.fromLTRB(
          rect.left,
          rect.top - seamWidth * 0.5,
          rect.right,
          rect.top + seamWidth * 0.5,
        ),
      ),
      (
        sector.south,
        Rect.fromLTRB(
          rect.left,
          rect.bottom - seamWidth * 0.5,
          rect.right,
          rect.bottom + seamWidth * 0.5,
        ),
      ),
      (
        sector.west,
        Rect.fromLTRB(
          rect.left - seamWidth * 0.5,
          rect.top,
          rect.left + seamWidth * 0.5,
          rect.bottom,
        ),
      ),
      (
        sector.east,
        Rect.fromLTRB(
          rect.right - seamWidth * 0.5,
          rect.top,
          rect.right + seamWidth * 0.5,
          rect.bottom,
        ),
      ),
    ];

    for (final entry in checks) {
      if (controller.stateOf(entry.$1) != GridSectorState.downloaded) continue;
      final band = entry.$2;
      canvas.drawRect(
        band,
        Paint()
          ..color = Color.fromARGB(
            (overlayOpacity * 88).round().clamp(0, 255),
            96,
            165,
            250,
          )
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10),
      );
      if (noiseShader != null) {
        canvas.save();
        canvas.clipRect(band);
        canvas.drawRect(
          band,
          Paint()
            ..shader = noiseShader
            ..color = Color.fromARGB(
              (overlayOpacity * 95).round().clamp(0, 255),
              255,
              255,
              255,
            ),
        );
        canvas.restore();
      }
    }
  }

  @override
  bool shouldRepaint(covariant OfflineTileGridPainter oldDelegate) => true;
}
