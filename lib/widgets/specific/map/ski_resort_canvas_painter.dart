// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart' hide Path;
import 'package:material_ui/material_ui.dart';
import 'package:cime/models/ski_feature.dart';
import 'package:cime/utils/ski_hit_test.dart';

/// Scène vectorielle pré-construite en coordonnées locales centrées sur
/// [anchorLatLng], réutilisable à 120 FPS pendant tout pan/zoom/rotation via
/// une simple transformation GPU (`translate` + `rotate` + `scale`).
final class CachedSkiScene {
  const CachedSkiScene({
    required this.anchorLatLng,
    required this.zoom,
    required this.rotationRad,
    required this.cellKeySignature,
    required this.lodTier,
    required this.excludedPisteId,
    required this.excludedLiftId,
    required this.areaPathsByDiff,
    required this.ribbonVertices,
    required this.freeridePath,
    required this.liftCablesPath,
    required this.liftChevronsPath,
    required this.liftTerminals,
  });

  final LatLng anchorLatLng;
  final double zoom;
  final double rotationRad;
  final int cellKeySignature;
  final int lodTier;
  final int? excludedPisteId;
  final int? excludedLiftId;
  final Map<SkiPisteDifficulty, Path> areaPathsByDiff;
  final ui.Vertices? ribbonVertices;
  final Path? freeridePath;
  final Path? liftCablesPath;
  final Path? liftChevronsPath;
  final List<Offset> liftTerminals;

  bool isReusableFor({
    required int cellSignature,
    required double currentZoom,
    required int currentLodTier,
    required int? excludedPiste,
    required int? excludedLift,
  }) =>
      cellSignature == cellKeySignature &&
      currentLodTier == lodTier &&
      excludedPiste == excludedPisteId &&
      excludedLift == excludedLiftId &&
      (currentZoom - zoom).abs() < 0.75;
}

/// Construit une [CachedSkiScene] (appelé uniquement au changement de cellule
/// `0.1°`, de palier LOD, de palier de zoom `0.75` ou d'élément surélevé).
CachedSkiScene buildCachedSkiScene({
  required MapCamera camera,
  required List<SkiPiste> pistes,
  required List<SkiLift> lifts,
  required int cellKeySignature,
  required int lodTier,
  bool smoothCurves = true,
  bool includeLiftChevrons = true,
  int? excludedPisteId,
  int? excludedLiftId,
}) {
  final anchorLatLng = camera.center;
  final anchorScreen = camera.latLngToScreenOffset(anchorLatLng);
  final latRad = anchorLatLng.latitude * math.pi / 180.0;
  final metersPerPx =
      156543.03392 * math.cos(latRad) / math.pow(2.0, camera.zoom);

  final areaPathsByDiff = <SkiPisteDifficulty, Path>{};
  final posBuf = <double>[];
  final colBuf = <int>[];
  Path? freeridePath;

  for (final p in pistes) {
    if (excludedPisteId != null && p.id == excludedPisteId) continue;
    final pts = <Offset>[
      for (final ll in p.points)
        camera.latLngToScreenOffset(ll) - anchorScreen,
    ];
    if (pts.length < 2) continue;

    if (p.isArea) {
      if (pts.length < 4) continue;
      final batchArea = areaPathsByDiff[p.difficulty] ??= Path();
      SkiResortCanvasPainter.appendSmoothClosedPolygon(batchArea, pts);
      continue;
    }

    final drawPts =
        smoothCurves ? SkiResortCanvasPainter.smoothChaikin(pts) : pts;
    SkiResortCanvasPainter.extrudeRibbon(
      drawPts,
      halfW: p.halfWidthPx(metersPerPx),
      colorArgb: p.difficulty.color.toARGB32(),
      posBuf: posBuf,
      colBuf: colBuf,
    );

    if (smoothCurves && p.difficulty == SkiPisteDifficulty.freeride) {
      freeridePath ??= Path();
      SkiResortCanvasPainter.appendDashedPolyline(freeridePath, drawPts, 3.5, 6.0);
    }
  }

  final ui.Vertices? vertices = posBuf.isEmpty
      ? null
      : ui.Vertices.raw(
          ui.VertexMode.triangles,
          Float32List.fromList(posBuf),
          colors: Int32List.fromList(colBuf),
        );

  Path? liftCablesPath;
  Path? liftChevronsPath;
  final liftTerminals = <Offset>[];

  if (lifts.isNotEmpty) {
    final cables = Path();
    final chevrons = includeLiftChevrons ? Path() : null;
    for (final lift in lifts) {
      if (excludedLiftId != null && lift.id == excludedLiftId) continue;
      final pts = <Offset>[
        for (final ll in lift.points)
          camera.latLngToScreenOffset(ll) - anchorScreen,
      ];
      if (pts.length < 2) continue;
      cables.moveTo(pts.first.dx, pts.first.dy);
      for (var i = 1; i < pts.length; i++) {
        cables.lineTo(pts[i].dx, pts[i].dy);
      }
      if (chevrons != null) {
        SkiResortCanvasPainter.appendChevronsAlongPolyline(
          chevrons,
          pts,
          spacing: 24.0,
          size: 4.4,
        );
        liftTerminals
          ..add(pts.first)
          ..add(pts.last);
      }
    }
    liftCablesPath = cables;
    liftChevronsPath = chevrons;
  }

  return CachedSkiScene(
    anchorLatLng: anchorLatLng,
    zoom: camera.zoom,
    rotationRad: camera.rotationRad,
    cellKeySignature: cellKeySignature,
    lodTier: lodTier,
    excludedPisteId: excludedPisteId,
    excludedLiftId: excludedLiftId,
    areaPathsByDiff: areaPathsByDiff,
    ribbonVertices: vertices,
    freeridePath: freeridePath,
    liftCablesPath: liftCablesPath,
    liftChevronsPath: liftChevronsPath,
    liftTerminals: liftTerminals,
  );
}

/// Rendu vectoriel GPU 120 FPS :
/// - En régime établi (`progress >= 0.999`) : simple transformation GPU de la
///   [CachedSkiScene] (zéro projection, zéro tessellation pendant le pan/zoom).
/// - Pendant l'animation (`progress < 0.999`) : onde de propagation fluide.
final class SkiResortCanvasPainter extends CustomPainter {
  const SkiResortCanvasPainter({
    required this.camera,
    required this.pistes,
    required this.lifts,
    required this.cachedScene,
    required this.pisteOpacity,
    required this.progress,
    required this.isDark,
    required this.showLiftBadges,
    this.highlightedHit,
    this.highlightProgress = 0.0,
  });

  final MapCamera camera;
  final List<SkiPiste> pistes;
  final List<SkiLift> lifts;
  final CachedSkiScene? cachedScene;
  final double pisteOpacity;
  final double progress;
  final bool isDark;
  final bool showLiftBadges;
  final SkiHitResult? highlightedHit;
  final double highlightProgress;

  @override
  void paint(Canvas canvas, Size size) {
    if (progress <= 0.001) return;

    final scene = cachedScene;
    if (progress >= 0.999 && scene != null) {
      _paintCachedScene(canvas, size, scene);
    } else {
      _paintAnimatedPropagation(canvas, size);
    }

    final hit = highlightedHit;
    if (hit != null && highlightProgress > 0.001) {
      _paintElevatedFeature(
        canvas,
        hit,
        Curves.easeOutCubic.transform(highlightProgress.clamp(0.0, 1.0)),
      );
    }
  }

  void _paintCachedScene(Canvas canvas, Size size, CachedSkiScene scene) {
    final nowAnchor = camera.latLngToScreenOffset(scene.anchorLatLng);
    final scale = math.pow(2.0, camera.zoom - scene.zoom).toDouble();
    final dRot = camera.rotationRad - scene.rotationRad;
    final widthScale =
        camera.zoom >= 14.5 ? 1.25 : (camera.zoom >= 13.0 ? 1.0 : 0.8);

    // 1. Pistes (dans 1 saveLayer unique -> zéro accumulation d'opacité)
    if (pisteOpacity > 0.01 &&
        (scene.areaPathsByDiff.isNotEmpty || scene.ribbonVertices != null)) {
      canvas.saveLayer(
        Offset.zero & size,
        Paint()..color = Color.fromRGBO(255, 255, 255, pisteOpacity),
      );
      canvas.save();
      canvas.translate(nowAnchor.dx, nowAnchor.dy);
      if (dRot != 0.0) canvas.rotate(dRot);
      if (scale != 1.0) canvas.scale(scale);

      if (scene.areaPathsByDiff.isNotEmpty) {
        final areaPaint = Paint()
          ..style = PaintingStyle.fill
          ..isAntiAlias = true;
        for (final entry in scene.areaPathsByDiff.entries) {
          areaPaint.color = entry.key.color;
          canvas.drawPath(entry.value, areaPaint);
        }
      }

      final vertices = scene.ribbonVertices;
      if (vertices != null) {
        canvas.drawVertices(vertices, BlendMode.dst, Paint()..isAntiAlias = true);
      }

      final freeride = scene.freeridePath;
      if (freeride != null) {
        canvas.drawPath(
          freeride,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeCap = StrokeCap.round
            ..strokeWidth = (2.0 * widthScale) / scale
            ..color = SkiPisteDifficulty.freeride.color
            ..isAntiAlias = true,
        );
      }

      canvas.restore();
      canvas.restore();
    }

    // 2. Remontées mécaniques (Flèches de Montée #03 : câble continu halo clair
    //    + petits chevrons directionnels tout le long + points gares discrets)
    final cables = scene.liftCablesPath;
    if (cables != null) {
      const fg = Color(0xFF1C222B);
      const haloLight = Color(0xFFF4F6F9);

      canvas.save();
      canvas.translate(nowAnchor.dx, nowAnchor.dy);
      if (dRot != 0.0) canvas.rotate(dRot);
      if (scale != 1.0) canvas.scale(scale);

      canvas.drawPath(
        cables,
        Paint()
          ..color = haloLight
          ..style = PaintingStyle.stroke
          ..strokeWidth = (3.6 * widthScale) / scale
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..isAntiAlias = true,
      );
      canvas.drawPath(
        cables,
        Paint()
          ..color = fg
          ..style = PaintingStyle.stroke
          ..strokeWidth = (1.8 * widthScale) / scale
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..isAntiAlias = true,
      );

      final chevrons = scene.liftChevronsPath;
      if (chevrons != null && showLiftBadges) {
        canvas.drawPath(
          chevrons,
          Paint()
            ..color = fg
            ..style = PaintingStyle.stroke
            ..strokeWidth = (1.65 * widthScale) / scale
            ..strokeCap = StrokeCap.round
            ..strokeJoin = StrokeJoin.round
            ..isAntiAlias = true,
        );
      }

      if (showLiftBadges) {
        final dotPaint = Paint()
          ..color = fg
          ..style = PaintingStyle.fill
          ..isAntiAlias = true;
        final dotR = 3.2 / scale;
        for (final pt in scene.liftTerminals) {
          canvas.drawCircle(pt, dotR, dotPaint);
        }
      }

      canvas.restore();
    }
  }

  void _paintAnimatedPropagation(Canvas canvas, Size size) {
    final center = Offset(size.width * 0.5, size.height * 0.5);
    final maxDist = math.max(
      1.0,
      math.sqrt(center.dx * center.dx + center.dy * center.dy),
    );
    final latRad = camera.center.latitude * math.pi / 180.0;
    final metersPerPx =
        156543.03392 * math.cos(latRad) / math.pow(2.0, camera.zoom);
    final widthScale =
        camera.zoom >= 14.5 ? 1.25 : (camera.zoom >= 13.0 ? 1.0 : 0.8);

    if (pistes.isNotEmpty && pisteOpacity > 0.01) {
      final areaPathsByDiff = <SkiPisteDifficulty, Path>{};
      final posBuf = <double>[];
      final colBuf = <int>[];
      Path? freeridePath;

      for (final p in pistes) {
        final rawPts = <Offset>[
          for (final ll in p.points) camera.latLngToScreenOffset(ll),
        ];
        if (rawPts.length < 2) continue;

        if (p.isArea) {
          if (rawPts.length < 4) continue;
          final centroid = _polygonCentroid(rawPts);
          final t = _elementProgress(centroid, center, maxDist);
          if (t <= 0.001) continue;
          final scaledPts = <Offset>[
            for (final pt in rawPts) Offset.lerp(centroid, pt, t) ?? pt,
          ];
          final batchArea = areaPathsByDiff[p.difficulty] ??= Path();
          appendSmoothClosedPolygon(batchArea, scaledPts);
          continue;
        }

        final mid = rawPts[rawPts.length ~/ 2];
        final t = _elementProgress(mid, center, maxDist);
        if (t <= 0.001) continue;

        final trimmedPts = _trimPoints(rawPts, t);
        if (trimmedPts.length < 2) continue;

        final smoothPts = smoothChaikin(trimmedPts);
        extrudeRibbon(
          smoothPts,
          halfW: p.halfWidthPx(metersPerPx),
          colorArgb: p.difficulty.color.toARGB32(),
          posBuf: posBuf,
          colBuf: colBuf,
        );

        if (p.difficulty == SkiPisteDifficulty.freeride) {
          freeridePath ??= Path();
          appendDashedPolyline(freeridePath, smoothPts, 3.5, 6.0);
        }
      }

      if (posBuf.isNotEmpty || areaPathsByDiff.isNotEmpty) {
        canvas.saveLayer(
          Offset.zero & size,
          Paint()..color = Color.fromRGBO(255, 255, 255, pisteOpacity),
        );
        if (areaPathsByDiff.isNotEmpty) {
          final areaPaint = Paint()
            ..style = PaintingStyle.fill
            ..isAntiAlias = true;
          for (final entry in areaPathsByDiff.entries) {
            areaPaint.color = entry.key.color;
            canvas.drawPath(entry.value, areaPaint);
          }
        }
        if (posBuf.isNotEmpty) {
          final vertices = ui.Vertices.raw(
            ui.VertexMode.triangles,
            Float32List.fromList(posBuf),
            colors: Int32List.fromList(colBuf),
          );
          canvas.drawVertices(vertices, BlendMode.dst, Paint()..isAntiAlias = true);
        }
        if (freeridePath != null) {
          canvas.drawPath(
            freeridePath,
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeCap = StrokeCap.round
              ..strokeWidth = 2.0 * widthScale
              ..color = SkiPisteDifficulty.freeride.color
              ..isAntiAlias = true,
          );
        }
        canvas.restore();
      }
    }

    if (lifts.isNotEmpty) {
      const fg = Color(0xFF1C222B);
      const haloLight = Color(0xFFF4F6F9);
      final haloPaint = Paint()
        ..color = haloLight
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.6 * widthScale
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..isAntiAlias = true;
      final cablePaint = Paint()
        ..color = fg
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8 * widthScale
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..isAntiAlias = true;
      final chevronPaint = Paint()
        ..color = fg
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.65 * widthScale
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..isAntiAlias = true;
      final dotPaint = Paint()
        ..color = fg
        ..style = PaintingStyle.fill
        ..isAntiAlias = true;

      for (final lift in lifts) {
        final pts = <Offset>[
          for (final ll in lift.points) camera.latLngToScreenOffset(ll),
        ];
        if (pts.length < 2) continue;

        final mid = pts[pts.length ~/ 2];
        final t = _elementProgress(mid, center, maxDist);
        if (t <= 0.001) continue;

        final activePts = _trimPoints(pts, t);
        if (activePts.length < 2) continue;

        final cablePath = Path()..moveTo(activePts.first.dx, activePts.first.dy);
        for (var i = 1; i < activePts.length; i++) {
          cablePath.lineTo(activePts[i].dx, activePts[i].dy);
        }
        canvas.drawPath(cablePath, haloPaint);
        canvas.drawPath(cablePath, cablePaint);

        if (showLiftBadges) {
          final chevrons = Path();
          appendChevronsAlongPolyline(
            chevrons,
            activePts,
            spacing: 24.0,
            size: 4.4,
          );
          canvas.drawPath(chevrons, chevronPaint);

          final startScale = (t * 2.5).clamp(0.0, 1.0);
          canvas.drawCircle(pts.first, 3.2 * startScale, dotPaint);
          if (t > 0.85) {
            final endScale = ((t - 0.85) / 0.15).clamp(0.0, 1.0);
            canvas.drawCircle(pts.last, 3.2 * endScale, dotPaint);
          }
        }
      }
    }
  }

  static void extrudeRibbon(
    List<Offset> pts, {
    required double halfW,
    required int colorArgb,
    required List<double> posBuf,
    required List<int> colBuf,
  }) {
    final n = pts.length;
    if (n < 2) return;

    final leftOffsets = List<Offset>.filled(n, Offset.zero);
    final rightOffsets = List<Offset>.filled(n, Offset.zero);

    Offset? prevNormal;
    for (var i = 0; i < n; i++) {
      Offset? nextNormal;
      if (i < n - 1) {
        final d = pts[i + 1] - pts[i];
        final len = d.distance;
        if (len > 0.001) {
          nextNormal = Offset(-d.dy / len, d.dx / len);
        }
      }

      Offset normal;
      var miterScale = 1.0;
      if (prevNormal != null && nextNormal != null) {
        final sum = prevNormal + nextNormal;
        final sumLen = sum.distance;
        if (sumLen > 0.001) {
          normal = sum / sumLen;
          final dot = normal.dx * nextNormal.dx + normal.dy * nextNormal.dy;
          miterScale = dot > 0.2 ? (1.0 / dot).clamp(1.0, 1.45) : 1.0;
        } else {
          normal = nextNormal;
        }
      } else {
        normal = nextNormal ?? prevNormal ?? const Offset(0, 1);
      }

      final offset = normal * (halfW * miterScale);
      leftOffsets[i] = pts[i] + offset;
      rightOffsets[i] = pts[i] - offset;
      if (nextNormal != null) prevNormal = nextNormal;
    }

    for (var i = 0; i < n - 1; i++) {
      final l0 = leftOffsets[i];
      final r0 = rightOffsets[i];
      final l1 = leftOffsets[i + 1];
      final r1 = rightOffsets[i + 1];

      _pushTri(posBuf, colBuf, l0, r0, l1, colorArgb);
      _pushTri(posBuf, colBuf, r0, r1, l1, colorArgb);
    }

    if (halfW >= 1.8) {
      final startDir = pts[1] - pts[0];
      if (startDir.distance > 0.001) {
        _pushRoundCap(
          posBuf,
          colBuf,
          pts.first,
          math.atan2(-startDir.dy, -startDir.dx),
          halfW,
          colorArgb,
        );
      }
      final endDir = pts[n - 1] - pts[n - 2];
      if (endDir.distance > 0.001) {
        _pushRoundCap(
          posBuf,
          colBuf,
          pts.last,
          math.atan2(endDir.dy, endDir.dx),
          halfW,
          colorArgb,
        );
      }
    }
  }

  static void _pushRoundCap(
    List<double> posBuf,
    List<int> colBuf,
    Offset center,
    double forwardAngle,
    double radius,
    int argb,
  ) {
    const steps = 5;
    final startAngle = forwardAngle - math.pi * 0.5;
    const stepAngle = math.pi / steps;
    var prev = Offset(
      center.dx + math.cos(startAngle) * radius,
      center.dy + math.sin(startAngle) * radius,
    );
    for (var s = 1; s <= steps; s++) {
      final a = startAngle + stepAngle * s;
      final cur = Offset(
        center.dx + math.cos(a) * radius,
        center.dy + math.sin(a) * radius,
      );
      _pushTri(posBuf, colBuf, center, prev, cur, argb);
      prev = cur;
    }
  }

  static void _pushTri(
    List<double> posBuf,
    List<int> colBuf,
    Offset a,
    Offset b,
    Offset c,
    int argb,
  ) {
    posBuf
      ..add(a.dx)
      ..add(a.dy)
      ..add(b.dx)
      ..add(b.dy)
      ..add(c.dx)
      ..add(c.dy);
    colBuf
      ..add(argb)
      ..add(argb)
      ..add(argb);
  }

  static List<Offset> smoothChaikin(List<Offset> pts) {
    if (pts.length < 3) return pts;
    final outPts = <Offset>[pts.first];
    for (var i = 0; i < pts.length - 1; i++) {
      final a = pts[i];
      final b = pts[i + 1];
      if (i > 0) {
        outPts.add(Offset(a.dx * 0.75 + b.dx * 0.25, a.dy * 0.75 + b.dy * 0.25));
      }
      if (i < pts.length - 2) {
        outPts.add(Offset(a.dx * 0.25 + b.dx * 0.75, a.dy * 0.25 + b.dy * 0.75));
      }
    }
    outPts.add(pts.last);
    return outPts;
  }

  static Offset _polygonCentroid(List<Offset> pts) {
    final count = pts.length > 1 ? pts.length - 1 : pts.length;
    var sx = 0.0;
    var sy = 0.0;
    for (var i = 0; i < count; i++) {
      sx += pts[i].dx;
      sy += pts[i].dy;
    }
    return Offset(sx / count, sy / count);
  }

  static void appendSmoothClosedPolygon(Path path, List<Offset> pts) {
    final ring = pts.length > 3 && pts.first == pts.last
        ? pts.sublist(0, pts.length - 1)
        : pts;
    final n = ring.length;
    if (n < 3) return;
    final startMid = Offset(
      (ring[n - 1].dx + ring[0].dx) * 0.5,
      (ring[n - 1].dy + ring[0].dy) * 0.5,
    );
    path.moveTo(startMid.dx, startMid.dy);
    for (var i = 0; i < n; i++) {
      final cur = ring[i];
      final next = ring[(i + 1) % n];
      path.quadraticBezierTo(
        cur.dx,
        cur.dy,
        (cur.dx + next.dx) * 0.5,
        (cur.dy + next.dy) * 0.5,
      );
    }
    path.close();
  }

  static void appendDashedPolyline(
    Path path,
    List<Offset> pts,
    double dash,
    double gap,
  ) {
    var draw = true;
    var remaining = dash;
    for (var i = 1; i < pts.length; i++) {
      var a = pts[i - 1];
      final b = pts[i];
      var seg = (b - a).distance;
      if (seg <= 0.001) continue;
      final dir = (b - a) / seg;
      while (seg > 0.001) {
        final step = math.min(seg, remaining);
        final next = a + dir * step;
        if (draw) {
          path
            ..moveTo(a.dx, a.dy)
            ..lineTo(next.dx, next.dy);
        }
        a = next;
        seg -= step;
        remaining -= step;
        if (remaining <= 0.001) {
          draw = !draw;
          remaining = draw ? dash : gap;
        }
      }
    }
  }

  double _elementProgress(Offset pt, Offset center, double maxDist) {
    if (progress >= 0.999) return 1.0;
    final distNorm = ((pt - center).distance / maxDist).clamp(0.0, 1.0);
    final raw = ((progress - distNorm * 0.55) / 0.45).clamp(0.0, 1.0);
    return Curves.easeInOutCubic.transform(raw);
  }

  static List<Offset> _trimPoints(List<Offset> pts, double fraction) {
    var totalLen = 0.0;
    for (var i = 1; i < pts.length; i++) {
      totalLen += (pts[i] - pts[i - 1]).distance;
    }
    if (totalLen <= 0.0) return pts;
    final targetLen = totalLen * fraction;
    final out = <Offset>[pts.first];
    var acc = 0.0;
    for (var i = 1; i < pts.length; i++) {
      final prev = pts[i - 1];
      final cur = pts[i];
      final seg = (cur - prev).distance;
      if (seg <= 0.0) continue;
      if (acc + seg >= targetLen) {
        final t = ((targetLen - acc) / seg).clamp(0.0, 1.0);
        out.add(Offset.lerp(prev, cur, t) ?? cur);
        break;
      }
      out.add(cur);
      acc += seg;
    }
    return out;
  }

  static void appendChevronsAlongPolyline(
    Path path,
    List<Offset> pts, {
    required double spacing,
    required double size,
  }) {
    var acc = spacing * 0.5;
    for (var i = 1; i < pts.length; i++) {
      final a = pts[i - 1];
      final b = pts[i];
      final d = b - a;
      final seg = d.distance;
      if (seg <= 0.001) continue;
      final dir = d / seg;
      final perp = Offset(-dir.dy, dir.dx);
      var dist = acc;
      while (dist < seg - size) {
        final tip = a + dir * dist;
        final back = tip - dir * size;
        path
          ..moveTo(back.dx + perp.dx * size, back.dy + perp.dy * size)
          ..lineTo(tip.dx, tip.dy)
          ..lineTo(back.dx - perp.dx * size, back.dy - perp.dy * size);
        dist += spacing;
      }
      acc = dist - seg;
      if (acc < 0.0) acc = spacing * 0.5;
    }
  }

  void _paintElevatedFeature(Canvas canvas, SkiHitResult hit, double t) {
    final latRad = camera.center.latitude * math.pi / 180.0;
    final metersPerPx =
        156543.03392 * math.cos(latRad) / math.pow(2.0, camera.zoom);
    final widthScale =
        camera.zoom >= 14.5 ? 1.25 : (camera.zoom >= 13.0 ? 1.0 : 0.8);

    switch (hit) {
      case SkiPisteHit(:final piste):
        final pts = <Offset>[
          for (final ll in piste.points) camera.latLngToScreenOffset(ll),
        ];
        if (pts.length < 2) return;

        final pisteAlpha = pisteOpacity + (1.0 - pisteOpacity) * t;

        if (piste.isArea && pts.length >= 4) {
          final areaPath = Path();
          appendSmoothClosedPolygon(areaPath, pts);
          // Ombre portée nette au sol (sans flou GPU)
          canvas.save();
          canvas.translate(0, 3.5 * t);
          canvas.drawPath(
            areaPath,
            Paint()
              ..color = Color.fromRGBO(14, 19, 26, 0.24 * t)
              ..style = PaintingStyle.fill
              ..isAntiAlias = true,
          );
          canvas.restore();
          // Surface surélevée (opacité interpolée pisteOpacity -> 1.0)
          canvas.save();
          canvas.translate(0, -5.0 * t);
          canvas.drawPath(
            areaPath,
            Paint()
              ..color = piste.difficulty.color.withValues(alpha: pisteAlpha)
              ..style = PaintingStyle.fill
              ..isAntiAlias = true,
          );
          canvas.drawPath(
            areaPath,
            Paint()
              ..color = Color.fromRGBO(255, 255, 255, 0.85 * t)
              ..style = PaintingStyle.stroke
              ..strokeWidth = 2.2 * t
              ..strokeJoin = StrokeJoin.round
              ..isAntiAlias = true,
          );
          canvas.restore();
          return;
        }

        final smoothPts = smoothChaikin(pts);
        final path = Path()..moveTo(smoothPts.first.dx, smoothPts.first.dy);
        for (var i = 1; i < smoothPts.length; i++) {
          path.lineTo(smoothPts[i].dx, smoothPts[i].dy);
        }
        final baseW = piste.halfWidthPx(metersPerPx) * 2.0;
        final elevatedW = baseW * (1.0 + 0.22 * t);

        // 1. Ombre portée plate au sol (zéro flou)
        canvas.save();
        canvas.translate(0, 3.5 * t);
        canvas.drawPath(
          path,
          Paint()
            ..color = Color.fromRGBO(14, 19, 26, 0.24 * t)
            ..style = PaintingStyle.stroke
            ..strokeWidth = elevatedW
            ..strokeCap = StrokeCap.round
            ..strokeJoin = StrokeJoin.round
            ..isAntiAlias = true,
        );
        canvas.restore();

        // 2. Ruban surélevé (opacité interpolée pisteOpacity -> 1.0) + liseré fin
        canvas.save();
        canvas.translate(0, -5.0 * t);
        canvas.drawPath(
          path,
          Paint()
            ..color = Color.fromRGBO(255, 255, 255, 0.85 * t)
            ..style = PaintingStyle.stroke
            ..strokeWidth = elevatedW + 3.0 * t
            ..strokeCap = StrokeCap.round
            ..strokeJoin = StrokeJoin.round
            ..isAntiAlias = true,
        );
        canvas.drawPath(
          path,
          Paint()
            ..color = piste.difficulty.color.withValues(alpha: pisteAlpha)
            ..style = PaintingStyle.stroke
            ..strokeWidth = elevatedW
            ..strokeCap = StrokeCap.round
            ..strokeJoin = StrokeJoin.round
            ..isAntiAlias = true,
        );
        canvas.restore();

      case SkiLiftHit(:final lift):
        final pts = <Offset>[
          for (final ll in lift.points) camera.latLngToScreenOffset(ll),
        ];
        if (pts.length < 2) return;

        final cablePath = Path()..moveTo(pts.first.dx, pts.first.dy);
        for (var i = 1; i < pts.length; i++) {
          cablePath.lineTo(pts[i].dx, pts[i].dy);
        }
        final chevrons = Path();
        appendChevronsAlongPolyline(
          chevrons,
          pts,
          spacing: 24.0,
          size: 4.4 + 1.0 * t,
        );

        // Ombre portée nette au sol
        canvas.save();
        canvas.translate(0, 3.0 * t);
        canvas.drawPath(
          cablePath,
          Paint()
            ..color = Color.fromRGBO(14, 19, 26, 0.22 * t)
            ..style = PaintingStyle.stroke
            ..strokeWidth = (3.8 + 1.2 * t) * widthScale
            ..strokeCap = StrokeCap.round
            ..strokeJoin = StrokeJoin.round
            ..isAntiAlias = true,
        );
        canvas.restore();

        // Remontée surélevée
        const fg = Color(0xFF1C222B);
        const haloLight = Color(0xFFF4F6F9);
        canvas.save();
        canvas.translate(0, -4.5 * t);
        canvas.drawPath(
          cablePath,
          Paint()
            ..color = haloLight
            ..style = PaintingStyle.stroke
            ..strokeWidth = (4.2 + 1.4 * t) * widthScale
            ..strokeCap = StrokeCap.round
            ..strokeJoin = StrokeJoin.round
            ..isAntiAlias = true,
        );
        canvas.drawPath(
          cablePath,
          Paint()
            ..color = fg
            ..style = PaintingStyle.stroke
            ..strokeWidth = (2.1 + 0.6 * t) * widthScale
            ..strokeCap = StrokeCap.round
            ..strokeJoin = StrokeJoin.round
            ..isAntiAlias = true,
        );
        canvas.drawPath(
          chevrons,
          Paint()
            ..color = fg
            ..style = PaintingStyle.stroke
            ..strokeWidth = (1.85 + 0.4 * t) * widthScale
            ..strokeCap = StrokeCap.round
            ..strokeJoin = StrokeJoin.round
            ..isAntiAlias = true,
        );
        final dotPaint = Paint()
          ..color = fg
          ..style = PaintingStyle.fill
          ..isAntiAlias = true;
        final dotR = 3.4 + 1.2 * t;
        canvas.drawCircle(pts.first, dotR, dotPaint);
        canvas.drawCircle(pts.last, dotR, dotPaint);
        canvas.restore();
    }
  }

  @override
  bool shouldRepaint(SkiResortCanvasPainter oldDelegate) =>
      oldDelegate.camera != camera ||
      oldDelegate.cachedScene != cachedScene ||
      oldDelegate.pisteOpacity != pisteOpacity ||
      oldDelegate.progress != progress ||
      oldDelegate.isDark != isDark ||
      oldDelegate.showLiftBadges != showLiftBadges ||
      oldDelegate.highlightedHit != highlightedHit ||
      oldDelegate.highlightProgress != highlightProgress;
}
