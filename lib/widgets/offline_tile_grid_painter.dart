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
    required this.nwNotch,
    required this.neNotch,
    required this.seNotch,
    required this.swNotch,
    required this.color,
    required this.noise,
    required this.fillProgress,
  });

  double join;
  double nJoin;
  double sJoin;
  double wJoin;
  double eJoin;
  double nwNotch;
  double neNotch;
  double seNotch;
  double swNotch;
  Color color;
  double noise;
  double fillProgress;
}

/// Peint le quadrillage hors-ligne semi-transparent à bords nets sans bordure
/// de couleur différente :
/// - Coins extérieurs ET coins intérieurs (concaves) arrondis en douceur
/// - Petit fondu de couleur sur la jointure entre téléchargé et à télécharger
/// - Remplissage progressif case par case pendant le téléchargement.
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

  static const Color _downloadedFillColor = Color(0x7011326E);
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
    const fusedOverlap = -0.35;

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
      _paintConcaveFillets(canvas, item.$2, item.$3);
    }

    // Petit fondu de couleur doux (sans bruit) sur la jointure entre
    // la zone déjà téléchargée (bleu foncé) et les nouvelles tuiles (bleu clair).
    for (final item in joined) {
      final sector = item.$1;
      if (controller.stateOf(sector) != GridSectorState.pendingAdd) continue;
      _paintSeamColorFade(canvas, sector, item.$2);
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

    // Grain bruité léger uniquement sur les tuiles à télécharger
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

    // Remplissage progressif du bas vers le haut pendant le téléchargement de la case
    if (v.fillProgress > 0.005) {
      final clamped = v.fillProgress.clamp(0.0, 1.0);
      final fillTop = rrect.bottom - rrect.height * clamped;
      final fillAlpha =
          ((_downloadedFillColor.a * 255.0) * overlayOpacity).round().clamp(0, 255);
      canvas.save();
      canvas.clipRRect(rrect);
      canvas.drawRect(
        Rect.fromLTRB(rrect.left, fillTop, rrect.right, rrect.bottom),
        Paint()..color = _downloadedFillColor.withAlpha(fillAlpha),
      );
      canvas.restore();
    }
  }

  /// Dessine les congés arrondis sur les angles intérieurs (concaves) des formes en L.
  void _paintConcaveFillets(Canvas canvas, Rect base, TileVisualState v) {
    final tileSize = math.min(base.width, base.height);
    final outerInset = tileSize * 0.025;
    final maxR = (tileSize * 0.22).clamp(4.0, 26.0);
    final alpha = ((v.color.a * 255.0) * overlayOpacity).round().clamp(0, 255);
    final paint = Paint()..color = v.color.withAlpha(alpha);

    // Angle intérieur Nord-Ouest
    if (v.nwNotch > 0.02) {
      final r = maxR * v.nwNotch;
      final px = base.left + outerInset;
      final py = base.top + outerInset;
      final path = Path()
        ..moveTo(px, py)
        ..lineTo(px, py - r)
        ..arcToPoint(
          Offset(px - r, py),
          radius: Radius.circular(r),
          clockwise: true,
        )
        ..close();
      canvas.drawPath(path, paint);
    }

    // Angle intérieur Nord-Est
    if (v.neNotch > 0.02) {
      final r = maxR * v.neNotch;
      final px = base.right - outerInset;
      final py = base.top + outerInset;
      final path = Path()
        ..moveTo(px, py)
        ..lineTo(px, py - r)
        ..arcToPoint(
          Offset(px + r, py),
          radius: Radius.circular(r),
          clockwise: false,
        )
        ..close();
      canvas.drawPath(path, paint);
    }

    // Angle intérieur Sud-Est
    if (v.seNotch > 0.02) {
      final r = maxR * v.seNotch;
      final px = base.right - outerInset;
      final py = base.bottom - outerInset;
      final path = Path()
        ..moveTo(px, py)
        ..lineTo(px, py + r)
        ..arcToPoint(
          Offset(px + r, py),
          radius: Radius.circular(r),
          clockwise: true,
        )
        ..close();
      canvas.drawPath(path, paint);
    }

    // Angle intérieur Sud-Ouest
    if (v.swNotch > 0.02) {
      final r = maxR * v.swNotch;
      final px = base.left + outerInset;
      final py = base.bottom - outerInset;
      final path = Path()
        ..moveTo(px, py)
        ..lineTo(px, py + r)
        ..arcToPoint(
          Offset(px - r, py),
          radius: Radius.circular(r),
          clockwise: false,
        )
        ..close();
      canvas.drawPath(path, paint);
    }
  }

  /// Petit fondu de couleur discret sur la frontière partagée entre
  /// une tuile téléchargée (bleu foncé) et une nouvelle tuile (bleu clair).
  void _paintSeamColorFade(Canvas canvas, GridSector sector, Rect rect) {
    final fadeSpan = (math.min(rect.width, rect.height) * 0.16).clamp(8.0, 20.0);
    final deepAlpha = (48 * overlayOpacity).round().clamp(0, 255);
    final fadeColor = Color.fromARGB(deepAlpha, 17, 50, 110);
    const transparent = Color(0x0011326E);

    if (controller.stateOf(sector.north) == GridSectorState.downloaded) {
      final band =
          Rect.fromLTRB(rect.left, rect.top, rect.right, rect.top + fadeSpan);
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
      final band = Rect.fromLTRB(
        rect.left,
        rect.bottom - fadeSpan,
        rect.right,
        rect.bottom,
      );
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
      final band =
          Rect.fromLTRB(rect.left, rect.top, rect.left + fadeSpan, rect.bottom);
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
      final band = Rect.fromLTRB(
        rect.right - fadeSpan,
        rect.top,
        rect.right,
        rect.bottom,
      );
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
