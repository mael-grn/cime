import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter_map/flutter_map.dart';
import 'package:material_ui/material_ui.dart';
import 'package:cime/core/theme/app_colors.dart';
import 'package:cime/models/grid_sector.dart';
import 'package:cime/widgets/frosted_glass_surface.dart';

/// État visuel simple d'une case du quadrillage (couleur, bruit, progression).
final class TileVisualState {
  TileVisualState({
    required this.color,
    required this.noise,
    required this.fillProgress,
  });

  Color color;
  double noise;
  double fillProgress;
}

/// Quadrillage simple, net et semi-transparent sans arrondi ni fondu :
/// - Gris : non téléchargée
/// - Bleu foncé : déjà téléchargée
/// - Bleu clair (léger grain) : à télécharger (se remplit progressivement)
/// - Rouge : marquée pour suppression.
final class OfflineTileGridPainter extends CustomPainter {
  const OfflineTileGridPainter({
    required this.camera,
    required this.visibleSectors,
    required this.visuals,
    required this.noiseImage,
    required this.overlayOpacity,
  });

  final MapCamera camera;
  final List<GridSector> visibleSectors;
  final Map<GridSector, TileVisualState> visuals;
  final ui.Image? noiseImage;
  final double overlayOpacity;

  static const Color _downloadedColor = AppColors.offlineDownloaded;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty || overlayOpacity <= 0.01) return;

    final tilePx =
        256.0 * math.pow(2.0, camera.zoom - GridSector.defaultZoom).toDouble();
    if (tilePx < 4.0) return;

    final centerWorld = camera.projectAtZoom(camera.center);
    final noiseShader = NoiseTextureCache.shader;

    canvas.save();
    canvas
      ..translate(size.width * 0.5, size.height * 0.5)
      ..rotate(camera.rotationRad)
      ..translate(-centerWorld.dx, -centerWorld.dy);

    final gridGap = (tilePx * 0.015).clamp(0.75, 2.0);

    for (final sector in visibleSectors) {
      final v = visuals[sector];
      if (v == null) continue;

      final rect = Rect.fromLTWH(
        sector.x * tilePx + gridGap,
        sector.y * tilePx + gridGap,
        tilePx - gridGap * 2,
        tilePx - gridGap * 2,
      );
      if (rect.width <= 0 || rect.height <= 0) continue;

      final alpha =
          ((v.color.a * 255.0) * overlayOpacity).round().clamp(0, 255);
      canvas.drawRect(rect, Paint()..color = v.color.withAlpha(alpha));

      if (noiseShader != null && v.noise > 0.01) {
        canvas.drawRect(
          rect,
          Paint()
            ..shader = noiseShader
            ..color = Color.fromARGB(
              (v.noise * overlayOpacity * 255).round().clamp(0, 255),
              255,
              255,
              255,
            ),
        );
      }

      if (v.fillProgress > 0.005) {
        final clamped = v.fillProgress.clamp(0.0, 1.0);
        final fillTop = rect.bottom - rect.height * clamped;
        final fillAlpha = ((_downloadedColor.a * 255.0) * overlayOpacity)
            .round()
            .clamp(0, 255);
        canvas.drawRect(
          Rect.fromLTRB(rect.left, fillTop, rect.right, rect.bottom),
          Paint()..color = _downloadedColor.withAlpha(fillAlpha),
        );
      }
    }

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant OfflineTileGridPainter oldDelegate) => true;
}
