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

/// Peint le quadrillage hors-ligne semi-transparent à bords nets :
/// - Le bloc fusionné (téléchargé + à télécharger) est rendu en couleurs opaques
///   dans un `saveLayer` unique puis composité à opacité uniforme : zéro ligne
///   sombre de surimpression entre tuiles adjacentes et congés intérieurs parfaits.
/// - Fondu de couleur symétrique de part et d'autre de la frontière entre
///   téléchargé (bleu foncé) et à télécharger (bleu clair).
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
    // Léger chevauchement (sans artefact car rendu opaque dans saveLayer)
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

    // 1. Tuiles détachées (grises non téléchargées & rouges à supprimer)
    for (final item in detached) {
      final rrect = _buildMorphedRRect(item.$2, item.$3);
      if (rrect.width <= 0 || rrect.height <= 0) continue;
      final alpha =
          ((item.$3.color.a * 255.0) * overlayOpacity).round().clamp(0, 255);
      canvas.drawRRect(rrect, Paint()..color = item.$3.color.withAlpha(alpha));
    }

    if (joined.isEmpty) return;

    // 2. Bloc unifié rendu en opaque dans un saveLayer unique -> zéro couture
    final layerAlpha =
        (_joinedLayerAlpha * overlayOpacity * 255).round().clamp(0, 255);
    canvas.saveLayer(
      Offset.zero & size,
      Paint()..color = Color.fromARGB(layerAlpha, 255, 255, 255),
    );

    // Construit le clip global exact du bloc (tuiles + congés intérieurs)
    final unionClip = Path();
    for (final item in joined) {
      final rrect = _buildMorphedRRect(item.$2, item.$3);
      if (rrect.width <= 0 || rrect.height <= 0) continue;
      unionClip.addRRect(rrect);
      _addConcaveFilletsToPath(unionClip, item.$2, item.$3);
    }

    canvas.save();
    canvas.clipPath(unionClip);

    // 2a. Remplissage opaque de chaque tuile + congés intérieurs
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

    // 2b. Fondu symétrique bilatéral entre téléchargé (bleu foncé) et à télécharger (bleu clair)
    for (final item in joined) {
      final sector = item.$1;
      if (controller.stateOf(sector) != GridSectorState.pendingAdd) continue;
      _paintSymmetricSeamFade(canvas, sector, item.$2);
    }

    canvas.restore();
    canvas.restore();
  }

  void _addConcaveFilletsToPath(Path target, Rect base, TileVisualState v) {
    final tileSize = math.min(base.width, base.height);
    final outerInset = tileSize * 0.025;
    final maxR = (tileSize * 0.22).clamp(4.0, 26.0);

    if (v.nwNotch > 0.02) {
      target.addPath(
        _buildFilletNW(base.left + outerInset, base.top + outerInset, maxR * v.nwNotch),
        Offset.zero,
      );
    }
    if (v.neNotch > 0.02) {
      target.addPath(
        _buildFilletNE(base.right - outerInset, base.top + outerInset, maxR * v.neNotch),
        Offset.zero,
      );
    }
    if (v.seNotch > 0.02) {
      target.addPath(
        _buildFilletSE(base.right - outerInset, base.bottom - outerInset, maxR * v.seNotch),
        Offset.zero,
      );
    }
    if (v.swNotch > 0.02) {
      target.addPath(
        _buildFilletSW(base.left + outerInset, base.bottom - outerInset, maxR * v.swNotch),
        Offset.zero,
      );
    }
  }

  void _paintConcaveFillets(
    Canvas canvas,
    Rect base,
    TileVisualState v,
    Color color,
  ) {
    final tileSize = math.min(base.width, base.height);
    final outerInset = tileSize * 0.025;
    final maxR = (tileSize * 0.22).clamp(4.0, 26.0);
    final paint = Paint()..color = color;

    if (v.nwNotch > 0.02) {
      canvas.drawPath(
        _buildFilletNW(base.left + outerInset, base.top + outerInset, maxR * v.nwNotch),
        paint,
      );
    }
    if (v.neNotch > 0.02) {
      canvas.drawPath(
        _buildFilletNE(base.right - outerInset, base.top + outerInset, maxR * v.neNotch),
        paint,
      );
    }
    if (v.seNotch > 0.02) {
      canvas.drawPath(
        _buildFilletSE(base.right - outerInset, base.bottom - outerInset, maxR * v.seNotch),
        paint,
      );
    }
    if (v.swNotch > 0.02) {
      canvas.drawPath(
        _buildFilletSW(base.left + outerInset, base.bottom - outerInset, maxR * v.swNotch),
        paint,
      );
    }
  }

  Path _buildFilletNW(double px, double py, double r) => Path()
    ..moveTo(px, py)
    ..lineTo(px, py - r)
    ..arcToPoint(Offset(px - r, py), radius: Radius.circular(r), clockwise: true)
    ..close();

  Path _buildFilletNE(double px, double py, double r) => Path()
    ..moveTo(px, py)
    ..lineTo(px, py - r)
    ..arcToPoint(Offset(px + r, py), radius: Radius.circular(r), clockwise: false)
    ..close();

  Path _buildFilletSE(double px, double py, double r) => Path()
    ..moveTo(px, py)
    ..lineTo(px, py + r)
    ..arcToPoint(Offset(px + r, py), radius: Radius.circular(r), clockwise: true)
    ..close();

  Path _buildFilletSW(double px, double py, double r) => Path()
    ..moveTo(px, py)
    ..lineTo(px, py + r)
    ..arcToPoint(Offset(px - r, py), radius: Radius.circular(r), clockwise: false)
    ..close();

  /// Fondu symétrique de part et d'autre de la jointure (clipped par `unionClip`),
  /// éliminant toute démarcation nette entre bleu foncé et bleu clair.
  void _paintSymmetricSeamFade(Canvas canvas, GridSector sector, Rect rect) {
    final halfSpan = (math.min(rect.width, rect.height) * 0.14).clamp(8.0, 20.0);

    if (controller.stateOf(sector.north) == GridSectorState.downloaded) {
      final band = Rect.fromLTRB(
        rect.left,
        rect.top - halfSpan,
        rect.right,
        rect.top + halfSpan,
      );
      canvas.drawRect(
        band,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: <Color>[_downloadedOpaque, _pendingAddOpaque],
          ).createShader(band),
      );
    }
    if (controller.stateOf(sector.south) == GridSectorState.downloaded) {
      final band = Rect.fromLTRB(
        rect.left,
        rect.bottom - halfSpan,
        rect.right,
        rect.bottom + halfSpan,
      );
      canvas.drawRect(
        band,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: <Color>[_pendingAddOpaque, _downloadedOpaque],
          ).createShader(band),
      );
    }
    if (controller.stateOf(sector.west) == GridSectorState.downloaded) {
      final band = Rect.fromLTRB(
        rect.left - halfSpan,
        rect.top,
        rect.left + halfSpan,
        rect.bottom,
      );
      canvas.drawRect(
        band,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
            colors: <Color>[_downloadedOpaque, _pendingAddOpaque],
          ).createShader(band),
      );
    }
    if (controller.stateOf(sector.east) == GridSectorState.downloaded) {
      final band = Rect.fromLTRB(
        rect.right - halfSpan,
        rect.top,
        rect.right + halfSpan,
        rect.bottom,
      );
      canvas.drawRect(
        band,
        Paint()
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
