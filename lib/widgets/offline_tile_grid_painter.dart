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

/// Peint le quadrillage hors-ligne semi-transparent dans l'espace monde exact
/// de `FlutterMap` (gère parfaitement la rotation et le zoom sans aucun décalage).
/// Le bloc fusionné est rendu en opaque dans un `saveLayer` unique puis composité
/// à opacité uniforme : zéro ligne sombre, zéro trou, angles intérieurs parfaits.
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

  static const Color _downloadedOpaque = Color(0xFF11326E);
  static const Color _pendingAddOpaque = Color(0xFF85C7FF);
  static const double _joinedLayerAlpha = 0.44;
  static const double _smallInsetRatio = 0.115;
  static const double _outerInsetRatio = 0.025;
  static const double _cornerRatio = 0.22;

  static final Float64List _noiseMatrix = Float64List.fromList(const <double>[
    0.45, 0, 0, 0,
    0, 0.45, 0, 0,
    0, 0, 1, 0,
    0, 0, 0, 1,
  ]);

  void _applyCameraTransform(Canvas canvas, Size size, Offset centerWorld) {
    canvas
      ..translate(size.width * 0.5, size.height * 0.5)
      ..rotate(camera.rotationRad)
      ..translate(-centerWorld.dx, -centerWorld.dy);
  }

  double _outerInsetFor(double tileSize) =>
      (tileSize * _outerInsetRatio).clamp(1.0, 6.0);

  double _cornerRadiusFor(double tileSize) =>
      (tileSize * _cornerRatio).clamp(4.0, 32.0);

  RRect _buildMorphedRRect(Rect base, TileVisualState v) {
    final tileSize = base.width;
    final smallInset = (tileSize * _smallInsetRatio).clamp(2.0, 34.0);
    final outerInset = _outerInsetFor(tileSize);
    final openInset =
        ui.lerpDouble(smallInset, outerInset, v.join) ?? smallInset;
    const fusedOverlap = -0.8;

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

    final cornerBase = _cornerRadiusFor(tileSize);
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

    final tilePx =
        256.0 * math.pow(2.0, camera.zoom - GridSector.defaultZoom).toDouble();
    if (tilePx < 4.0) return;

    final centerWorld = camera.projectAtZoom(camera.center);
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
      final rect = Rect.fromLTWH(
        sector.x * tilePx,
        sector.y * tilePx,
        tilePx,
        tilePx,
      );
      if (v.join > 0.35) {
        joined.add((sector, rect, v));
      } else {
        detached.add((sector, rect, v));
      }
    }

    // 1. Tuiles détachées (grises & rouges) dans le repère exact de la carte
    canvas.save();
    _applyCameraTransform(canvas, size, centerWorld);
    for (final item in detached) {
      final rrect = _buildMorphedRRect(item.$2, item.$3);
      if (rrect.width <= 0 || rrect.height <= 0) continue;
      final alpha =
          ((item.$3.color.a * 255.0) * overlayOpacity).round().clamp(0, 255);
      canvas.drawRRect(rrect, Paint()..color = item.$3.color.withAlpha(alpha));
    }
    canvas.restore();

    if (joined.isEmpty) return;

    // 2. Bloc unifié rendu en opaque dans un saveLayer écran -> opacité uniforme,
    // zéro ligne sombre de surimpression et zéro artefact de découpe.
    final layerAlpha =
        (_joinedLayerAlpha * overlayOpacity * 255).round().clamp(0, 255);
    canvas.saveLayer(
      Offset.zero & size,
      Paint()..color = Color.fromARGB(layerAlpha, 255, 255, 255),
    );
    _applyCameraTransform(canvas, size, centerWorld);

    // 2a. Remplissage opaque de chaque tuile + congés intérieurs concaves
    for (final item in joined) {
      final base = item.$2;
      final v = item.$3;
      final rrect = _buildMorphedRRect(base, v);
      if (rrect.width <= 0 || rrect.height <= 0) continue;

      final opaqueColor = v.color.withAlpha(255);
      canvas.drawRRect(rrect, Paint()..color = opaqueColor);
      _paintConcaveFillets(canvas, base, v, opaqueColor);

      // Grain léger uniquement sur les tuiles à télécharger
      if (noiseShader != null && v.noise > 0.01) {
        canvas.save();
        canvas.clipRRect(rrect);
        canvas.drawRect(
          rrect.outerRect,
          Paint()
            ..shader = noiseShader
            ..color = Color.fromARGB(
              (v.noise * 255).round().clamp(0, 255),
              255,
              255,
              255,
            ),
        );
        canvas.restore();
      }

      // Remplissage progressif du bas vers le haut pendant le téléchargement
      if (v.fillProgress > 0.005) {
        final clamped = v.fillProgress.clamp(0.0, 1.0);
        final fillTop = rrect.bottom - rrect.height * clamped;
        canvas.save();
        canvas.clipRRect(rrect);
        canvas.drawRect(
          Rect.fromLTRB(rrect.left, fillTop, rrect.right, rrect.bottom),
          Paint()..color = _downloadedOpaque,
        );
        canvas.restore();
      }
    }

    // 2b. Fondu symétrique doux via BlendMode.srcATop (suit exactement la
    // silhouette fusionnée + congés intérieurs sans jamais déborder).
    for (final item in joined) {
      final sector = item.$1;
      if (controller.stateOf(sector) != GridSectorState.pendingAdd) continue;
      _paintSymmetricSeamFade(canvas, sector, item.$2);
    }

    canvas.restore();
  }

  /// Dessine les congés arrondis sur les angles intérieurs concaves des formes en L.
  void _paintConcaveFillets(
    Canvas canvas,
    Rect base,
    TileVisualState v,
    Color color,
  ) {
    final outerInset = _outerInsetFor(base.width);
    final maxR = _cornerRadiusFor(base.width);
    final paint = Paint()..color = color;

    if (v.nwNotch > 0.02) {
      final r = maxR * v.nwNotch;
      final px = base.left + outerInset;
      final py = base.top + outerInset;
      canvas.drawPath(
        Path()
          ..moveTo(px, py)
          ..lineTo(px, py - r)
          ..arcToPoint(
            Offset(px - r, py),
            radius: Radius.circular(r),
            clockwise: true,
          )
          ..close(),
        paint,
      );
    }
    if (v.neNotch > 0.02) {
      final r = maxR * v.neNotch;
      final px = base.right - outerInset;
      final py = base.top + outerInset;
      canvas.drawPath(
        Path()
          ..moveTo(px, py)
          ..lineTo(px, py - r)
          ..arcToPoint(
            Offset(px + r, py),
            radius: Radius.circular(r),
            clockwise: false,
          )
          ..close(),
        paint,
      );
    }
    if (v.seNotch > 0.02) {
      final r = maxR * v.seNotch;
      final px = base.right - outerInset;
      final py = base.bottom - outerInset;
      canvas.drawPath(
        Path()
          ..moveTo(px, py)
          ..lineTo(px, py + r)
          ..arcToPoint(
            Offset(px + r, py),
            radius: Radius.circular(r),
            clockwise: true,
          )
          ..close(),
        paint,
      );
    }
    if (v.swNotch > 0.02) {
      final r = maxR * v.swNotch;
      final px = base.left + outerInset;
      final py = base.bottom - outerInset;
      canvas.drawPath(
        Path()
          ..moveTo(px, py)
          ..lineTo(px, py + r)
          ..arcToPoint(
            Offset(px - r, py),
            radius: Radius.circular(r),
            clockwise: false,
          )
          ..close(),
        paint,
      );
    }
  }

  /// Fondu symétrique bilatéral peint avec `BlendMode.srcATop` : s'adapte
  /// automatiquement aux congés intérieurs et coins arrondis sans jamais déborder.
  void _paintSymmetricSeamFade(
    Canvas canvas,
    GridSector sector,
    Rect base,
  ) {
    final halfSpan = (base.width * 0.18).clamp(12.0, 56.0);
    final filletPad = _cornerRadiusFor(base.width);
    final padW =
        controller.stateOf(sector.west) == GridSectorState.downloaded
            ? 0.0
            : filletPad;
    final padE =
        controller.stateOf(sector.east) == GridSectorState.downloaded
            ? 0.0
            : filletPad;
    final padN =
        controller.stateOf(sector.north) == GridSectorState.downloaded
            ? 0.0
            : filletPad;
    final padS =
        controller.stateOf(sector.south) == GridSectorState.downloaded
            ? 0.0
            : filletPad;

    if (controller.stateOf(sector.north) == GridSectorState.downloaded) {
      final band = Rect.fromLTRB(
        base.left - padW,
        base.top - halfSpan,
        base.right + padE,
        base.top + halfSpan,
      );
      canvas.drawRect(
        band,
        Paint()
          ..blendMode = BlendMode.srcATop
          ..shader = const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: <Color>[_downloadedOpaque, _pendingAddOpaque],
          ).createShader(band),
      );
    }
    if (controller.stateOf(sector.south) == GridSectorState.downloaded) {
      final band = Rect.fromLTRB(
        base.left - padW,
        base.bottom - halfSpan,
        base.right + padE,
        base.bottom + halfSpan,
      );
      canvas.drawRect(
        band,
        Paint()
          ..blendMode = BlendMode.srcATop
          ..shader = const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: <Color>[_pendingAddOpaque, _downloadedOpaque],
          ).createShader(band),
      );
    }
    if (controller.stateOf(sector.west) == GridSectorState.downloaded) {
      final band = Rect.fromLTRB(
        base.left - halfSpan,
        base.top - padN,
        base.left + halfSpan,
        base.bottom + padS,
      );
      canvas.drawRect(
        band,
        Paint()
          ..blendMode = BlendMode.srcATop
          ..shader = const LinearGradient(
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
            colors: <Color>[_downloadedOpaque, _pendingAddOpaque],
          ).createShader(band),
      );
    }
    if (controller.stateOf(sector.east) == GridSectorState.downloaded) {
      final band = Rect.fromLTRB(
        base.right - halfSpan,
        base.top - padN,
        base.right + halfSpan,
        base.bottom + padS,
      );
      canvas.drawRect(
        band,
        Paint()
          ..blendMode = BlendMode.srcATop
          ..shader = const LinearGradient(
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
            colors: <Color>[_pendingAddOpaque, _downloadedOpaque],
          ).createShader(band),
      );
    }
  }

  @override
  bool shouldRepaint(covariant OfflineTileGridPainter oldDelegate) => true;
}
