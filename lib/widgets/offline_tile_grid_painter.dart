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

/// Peint le quadrillage hors-ligne semi-transparent avec bordures nettes :
/// - Non téléchargées : grises, plus petites, séparées
/// - Téléchargées : bleu plus foncé, plus grandes et fusionnées (bordure extérieure)
/// - Nouvelles sélections : bleu plus clair légèrement bruité rejoignant le bloc
///   avec un petit fondu de couleur doux sur la jointure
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
    final openInset =
        ui.lerpDouble(smallInset, outerInset, v.join) ?? smallInset;
    const fusedOverlap = -0.5;

    final topInset =
        ui.lerpDouble(openInset, fusedOverlap, v.nJoin) ?? openInset;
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

    // Petit fondu de couleur doux (sans bruit) sur la jointure entre
    // la zone déjà téléchargée (bleu foncé) et les nouvelles tuiles (bleu clair).
    for (final item in joined) {
      final sector = item.$1;
      if (controller.stateOf(sector) != GridSectorState.pendingAdd) continue;
      _paintSeamColorFade(canvas, sector, item.$2);
    }

    // Bordures nettes dessinées par-dessus (uniquement les côtés extérieurs
    // pour les tuiles fusionnées, tout le contour pour les tuiles détachées).
    for (final item in detached) {
      _paintCrispBorder(canvas, item.$2, item.$3);
    }
    for (final item in joined) {
      _paintCrispBorder(canvas, item.$2, item.$3);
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
    canvas.drawRRect(rrect, Paint()..color = v.color.withAlpha(alpha));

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

  void _paintCrispBorder(Canvas canvas, Rect baseRect, TileVisualState v) {
    final rrect = _buildMorphedRRect(baseRect, v);
    if (rrect.width <= 0 || rrect.height <= 0) return;

    final borderAlpha = (205 * overlayOpacity).round().clamp(0, 255);
    final borderColor = Color.fromARGB(
      borderAlpha,
      (v.color.r * 255.0 * 0.78).round().clamp(0, 255),
      (v.color.g * 255.0 * 0.78).round().clamp(0, 255),
      (v.color.b * 255.0 * 0.85).round().clamp(0, 255),
    );
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = borderColor;

    // Tuile détachée : contour complet net
    if (v.nJoin < 0.05 &&
        v.sJoin < 0.05 &&
        v.wJoin < 0.05 &&
        v.eJoin < 0.05) {
      canvas.drawRRect(rrect.deflate(0.8), paint);
      return;
    }

    // Tuile fusionnée : ne dessiner que les bords extérieurs exposés
    final r = rrect.deflate(0.8);
    final path = Path();

    if (v.nJoin < 0.5) {
      path.moveTo(r.left + r.tlRadiusX, r.top);
      path.lineTo(r.right - r.trRadiusX, r.top);
    }
    if (v.eJoin < 0.5) {
      path.moveTo(r.right, r.top + r.trRadiusY);
      path.lineTo(r.right, r.bottom - r.brRadiusY);
    }
    if (v.sJoin < 0.5) {
      path.moveTo(r.right - r.brRadiusX, r.bottom);
      path.lineTo(r.left + r.blRadiusX, r.bottom);
    }
    if (v.wJoin < 0.5) {
      path.moveTo(r.left, r.bottom - r.blRadiusY);
      path.lineTo(r.left, r.top + r.tlRadiusY);
    }

    // Coins arrondis extérieurs uniquement quand les 2 côtés adjacents sont ouverts
    if (v.nJoin < 0.5 && v.wJoin < 0.5 && r.tlRadiusX > 0.5) {
      path.addArc(
        Rect.fromLTWH(r.left, r.top, r.tlRadiusX * 2, r.tlRadiusY * 2),
        math.pi,
        math.pi * 0.5,
      );
    }
    if (v.nJoin < 0.5 && v.eJoin < 0.5 && r.trRadiusX > 0.5) {
      path.addArc(
        Rect.fromLTWH(
          r.right - r.trRadiusX * 2,
          r.top,
          r.trRadiusX * 2,
          r.trRadiusY * 2,
        ),
        -math.pi * 0.5,
        math.pi * 0.5,
      );
    }
    if (v.sJoin < 0.5 && v.eJoin < 0.5 && r.brRadiusX > 0.5) {
      path.addArc(
        Rect.fromLTWH(
          r.right - r.brRadiusX * 2,
          r.bottom - r.brRadiusY * 2,
          r.brRadiusX * 2,
          r.brRadiusY * 2,
        ),
        0,
        math.pi * 0.5,
      );
    }
    if (v.sJoin < 0.5 && v.wJoin < 0.5 && r.blRadiusX > 0.5) {
      path.addArc(
        Rect.fromLTWH(
          r.left,
          r.bottom - r.blRadiusY * 2,
          r.blRadiusX * 2,
          r.blRadiusY * 2,
        ),
        math.pi * 0.5,
        math.pi * 0.5,
      );
    }

    canvas.drawPath(path, paint);
  }

  /// Petit fondu de couleur discret le long de la frontière partagée entre
  /// une tuile téléchargée (bleu foncé) et une nouvelle tuile (bleu clair).
  void _paintSeamColorFade(Canvas canvas, GridSector sector, Rect rect) {
    final fadeSpan = (math.min(rect.width, rect.height) * 0.16).clamp(8.0, 20.0);
    final deepAlpha = (48 * overlayOpacity).round().clamp(0, 255);
    final fadeColor = Color.fromARGB(deepAlpha, 17, 50, 110);
    const transparent = Color(0x0011326E);

    if (controller.stateOf(sector.north) == GridSectorState.downloaded) {
      final band = Rect.fromLTRB(rect.left, rect.top, rect.right, rect.top + fadeSpan);
      canvas.drawRect(
        band,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: <Color>[fadeColor, transparent],
          ).createShader(band),
      );
    }
    if (controller.stateOf(sector.south) == GridSectorState.downloaded) {
      final band = Rect.fromLTRB(rect.left, rect.bottom - fadeSpan, rect.right, rect.bottom);
      canvas.drawRect(
        band,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.bottomCenter,
            end: Alignment.topCenter,
            colors: <Color>[fadeColor, transparent],
          ).createShader(band),
      );
    }
    if (controller.stateOf(sector.west) == GridSectorState.downloaded) {
      final band = Rect.fromLTRB(rect.left, rect.top, rect.left + fadeSpan, rect.bottom);
      canvas.drawRect(
        band,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
            colors: <Color>[fadeColor, transparent],
          ).createShader(band),
      );
    }
    if (controller.stateOf(sector.east) == GridSectorState.downloaded) {
      final band = Rect.fromLTRB(rect.right - fadeSpan, rect.top, rect.right, rect.bottom);
      canvas.drawRect(
        band,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.centerRight,
            end: Alignment.centerLeft,
            colors: <Color>[fadeColor, transparent],
          ).createShader(band),
      );
    }
  }

  @override
  bool shouldRepaint(covariant OfflineTileGridPainter oldDelegate) => true;
}
