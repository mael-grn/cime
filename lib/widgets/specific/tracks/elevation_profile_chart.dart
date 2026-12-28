// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import 'package:cime/core/theme/app_colors.dart';
import 'package:cime/models/elevation_point.dart';
import 'package:cime/services/dem_tile_service.dart';
import 'package:cime/utils/cime_haptics.dart';
import 'package:cime/utils/geo_utils.dart';

/// Courbe de profil minimaliste directement intégrée à l'écran (sans fond, sans grille,
/// sans remplissage ni légendes statiques).
/// Au maintien ou glissement du doigt, affiche au-dessus la pente (°), l'altitude et la distance.
final class ElevationProfileChart extends StatefulWidget {
  const ElevationProfileChart({
    super.key,
    required this.elevationsM,
    required this.totalDistanceMeters,
    required this.accentColor,
    required this.descending,
    this.slopesDeg,
    this.height = 84.0,
    this.backgroundColor,
  });

  final List<double> elevationsM;
  final double totalDistanceMeters;
  final Color accentColor;
  final bool descending;

  /// Pentes réelles du terrain (°) issues du MNT, alignées sur [elevationsM].
  /// Si absent, la pente est estimée par `atan(|Δz| / Δdist)`.
  final List<double>? slopesDeg;
  final double height;
  final Color? backgroundColor;

  /// Extrait et sous-échantillonne jusqu'à [maxPoints] altitudes depuis une liste d'[ElevationPoint].
  static List<double> fromElevationPoints(
    List<ElevationPoint> points, {
    int maxPoints = 48,
  }) {
    final valid = <double>[
      for (final p in points)
        if (p.elevationM != null) p.elevationM ?? 0.0,
    ];
    if (valid.length < 2) return const <double>[];
    if (valid.length <= maxPoints) return valid;

    final out = <double>[];
    final last = valid.length - 1;
    for (var i = 0; i < maxPoints; i++) {
      final idx = (i * last / (maxPoints - 1)).round().clamp(0, last);
      out.add(valid[idx]);
    }
    return out;
  }

  /// Échantillonne [maxPoints] points régulièrement interpolés le long des segments
  /// du tracé sur le MNT pour capter les vraies pentes terrain (°) y compris entre
  /// deux sommets espacés.
  static Future<({List<double> elevationsM, List<double> slopesDeg})?>
      sampleDemProfile(
    List<ElevationPoint> points,
    DemTileService demService, {
    int maxPoints = 64,
  }) async {
    if (points.length < 2) return null;

    final cumulative = List<double>.filled(points.length, 0.0);
    for (var i = 1; i < points.length; i++) {
      final dLat = (points[i].lat - points[i - 1].lat) * 111195.0;
      final dLon = (points[i].lng - points[i - 1].lng) * 78626.0;
      cumulative[i] = cumulative[i - 1] + math.sqrt(dLat * dLat + dLon * dLon);
    }
    final totalDist = cumulative.last;

    final coords = <({double lat, double lng})>[];
    if (totalDist <= 1.0) {
      coords.add((lat: points.first.lat, lng: points.first.lng));
      coords.add((lat: points.last.lat, lng: points.last.lng));
    } else {
      final cap = maxPoints.clamp(12, 64);
      final target = (totalDist / 15.0).round().clamp(12, cap);
      var seg = 0;
      for (var k = 0; k < target; k++) {
        final d = totalDist * (k / (target - 1));
        while (seg < points.length - 2 && cumulative[seg + 1] < d) {
          seg++;
        }
        final segStart = cumulative[seg];
        final segLen = cumulative[seg + 1] - segStart;
        final t = segLen > 0.0 ? ((d - segStart) / segLen).clamp(0.0, 1.0) : 0.0;
        final a = points[seg];
        final b = points[seg + 1];
        coords.add((
          lat: a.lat + (b.lat - a.lat) * t,
          lng: a.lng + (b.lng - a.lng) * t,
        ));
      }
    }

    try {
      final results = await demService.samplePoints(points: coords);
      final elevs = <double>[];
      final slopes = <double>[];
      for (final r in results) {
        if (r != null) {
          elevs.add(r.elevationM);
          slopes.add(r.slopeDeg);
        }
      }
      if (elevs.length < 2) return null;
      return (elevationsM: elevs, slopesDeg: slopes);
    } catch (_) {
      return null;
    }
  }

  /// Oriente le profil selon [descending] (haut -> bas pour pistes, bas -> haut pour GPX/activités).
  static List<double> orientProfile(
    List<double> raw, {
    required bool descending,
  }) {
    if (raw.length < 2) return raw;
    final isCurrentlyDescending = raw.first >= raw.last;
    if (descending == isCurrentlyDescending) return raw;
    return raw.reversed.toList(growable: false);
  }

  /// Calcule la pente longitudinale réelle (°) le long du profil à la fraction [frac] (`0..1`),
  /// sur une fenêtre centrée (`±1` segment) pour lisser le bruit MNT tout en restant fidèle
  /// aux ruptures de pente locales (ne confond jamais avec le dévers du versant).
  static double computeLongitudinalSlopeDeg({
    required List<double> orientedElevations,
    required double totalDistanceMeters,
    required double frac,
  }) {
    final n = orientedElevations.length;
    if (n < 2 || totalDistanceMeters <= 1.0) return 0.0;

    final clampedFrac = frac.clamp(0.0, 1.0);
    final segDistM = totalDistanceMeters / (n - 1);
    if (segDistM <= 0.5) return 0.0;

    final pos = clampedFrac * (n - 1);
    final centerIdx = pos.round().clamp(0, n - 1);
    final lo = (centerIdx - 1).clamp(0, n - 1);
    final hi = (centerIdx + 1).clamp(0, n - 1);
    final spanSegs = hi - lo;
    if (spanSegs <= 0) return 0.0;

    final dElev = (orientedElevations[hi] - orientedElevations[lo]).abs();
    final runM = segDistM * spanSegs;
    return math.atan(dElev / runM) * (180.0 / math.pi);
  }

  /// Calcule la pente longitudinale maximale (°) sur une fenêtre glissante
  /// d'au moins [minWindowMeters] (par défaut 40 m) afin d'ignorer les artefacts
  /// MNT ponctuels sur de très courtes distances.
  static double? computeMaxLongitudinalSlopeDeg({
    required List<double> elevationsM,
    required double totalDistanceMeters,
    double minWindowMeters = 40.0,
  }) {
    final n = elevationsM.length;
    if (n < 2 || totalDistanceMeters <= 10.0) return null;

    final segDistM = totalDistanceMeters / (n - 1);
    if (segDistM <= 0.1) return null;

    final windowSegs =
        (minWindowMeters / segDistM).ceil().clamp(1, n - 1);
    var maxDeg = 0.0;
    for (var i = 0; i + windowSegs < n; i++) {
      final dElev = (elevationsM[i + windowSegs] - elevationsM[i]).abs();
      final runM = segDistM * windowSegs;
      final deg = math.atan(dElev / runM) * (180.0 / math.pi);
      if (deg > maxDeg) maxDeg = deg;
    }
    return maxDeg;
  }

  @override
  State<ElevationProfileChart> createState() => _ElevationProfileChartState();
}

final class _ElevationProfileChartState extends State<ElevationProfileChart> {
  static const double _padH = 0.0;
  static const double _extraTopMargin = 28.0;

  double? _scrubFrac;

  void _updateScrub(double localDx, double width, {required bool isStart}) {
    final usableW = width - _padH * 2.0;
    if (usableW <= 0) return;
    final frac = ((localDx - _padH) / usableW).clamp(0.0, 1.0);
    if (isStart) {
      CimeHaptics.selection();
    }
    setState(() => _scrubFrac = frac);
  }

  void _clearScrub() {
    if (_scrubFrac == null) return;
    setState(() => _scrubFrac = null);
  }

  ({double elevM, double slopeDeg, double distM}) _sampleAt(
    List<double> oriented,
    List<double>? orientedSlopes,
    double frac,
  ) {
    final n = oriented.length;
    final pos = frac * (n - 1);
    final idx = pos.floor().clamp(0, n - 2);
    final t = (pos - idx).clamp(0.0, 1.0);
    final elevM = oriented[idx] + (oriented[idx + 1] - oriented[idx]) * t;

    final distM = widget.totalDistanceMeters * frac;
    final slopeDeg = ElevationProfileChart.computeLongitudinalSlopeDeg(
      orientedElevations: oriented,
      totalDistanceMeters: widget.totalDistanceMeters,
      frac: frac,
    );

    return (elevM: elevM, slopeDeg: slopeDeg, distM: distM);
  }

  String _formatDistanceKm(double meters) {
    if (meters >= 1000.0) {
      return '${(meters / 1000.0).toStringAsFixed(2).replaceAll('.', ',')} km';
    }
    return '${meters.round()} m';
  }

  @override
  Widget build(BuildContext context) {
    if (widget.elevationsM.length < 2) return const SizedBox.shrink();

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryText = AppColors.primaryText(isDark);
    final secondaryText = AppColors.secondaryText(isDark);

    final rawElevs = widget.elevationsM;
    final wasReversed = rawElevs.length >= 2 &&
        (widget.descending != (rawElevs.first >= rawElevs.last));
    final oriented = ElevationProfileChart.orientProfile(
      rawElevs,
      descending: widget.descending,
    );
    final rawSlopes = widget.slopesDeg;
    final List<double>? orientedSlopes =
        (rawSlopes != null && rawSlopes.length == rawElevs.length)
            ? (wasReversed ? rawSlopes.reversed.toList(growable: false) : rawSlopes)
            : null;
    var minElev = double.infinity;
    var maxElev = double.negativeInfinity;
    for (final e in oriented) {
      if (e < minElev) minElev = e;
      if (e > maxElev) maxElev = e;
    }

    final frac = _scrubFrac;
    final sample =
        frac != null ? _sampleAt(oriented, orientedSlopes, frac) : null;

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (d) => _updateScrub(d.localPosition.dx, width, isStart: true),
          onTapUp: (_) => _clearScrub(),
          onTapCancel: _clearScrub,
          onLongPressStart: (d) =>
              _updateScrub(d.localPosition.dx, width, isStart: true),
          onLongPressMoveUpdate: (d) =>
              _updateScrub(d.localPosition.dx, width, isStart: false),
          onLongPressEnd: (_) => _clearScrub(),
          onLongPressCancel: _clearScrub,
          onHorizontalDragStart: (d) =>
              _updateScrub(d.localPosition.dx, width, isStart: true),
          onHorizontalDragUpdate: (d) =>
              _updateScrub(d.localPosition.dx, width, isStart: false),
          onHorizontalDragEnd: (_) => _clearScrub(),
          onHorizontalDragCancel: _clearScrub,
          child: Stack(
            clipBehavior: Clip.none,
            children: <Widget>[
              ClipRRect(
                borderRadius: BorderRadius.circular(24),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: widget.backgroundColor ??
                        (isDark
                            ? AppColors.darkSurface
                            : AppColors.pureWhite),
                  ),
                  child: SizedBox(
                    width: double.infinity,
                    height: widget.height + _extraTopMargin,
                    child: CustomPaint(
                      painter: _ElevationProfilePainter(
                        elevations: oriented,
                        minElev: minElev,
                        maxElev: maxElev,
                        lineColor: widget.accentColor,
                        indicatorColor: widget.accentColor,
                        padH: _padH,
                        topMargin: _extraTopMargin,
                        scrubFrac: frac,
                      ),
                    ),
                  ),
                ),
              ),
              if (sample != null && frac != null)
                Positioned(
                  top: -42,
                  left: (frac * width - 86).clamp(0.0, math.max(0.0, width - 172)),
                  child: IgnorePointer(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        color: isDark
                            ? AppColors.darkSurface
                            : AppColors.pureWhite,
                        borderRadius: BorderRadius.circular(999),
                        boxShadow: <BoxShadow>[
                          BoxShadow(
                            color: AppColors.inkBlack.withAlpha(
                              isDark ? 0x55 : 0x1A,
                            ),
                            blurRadius: 12,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          Text(
                            '${sample.slopeDeg.round()}°',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              fontFeatures: const <FontFeature>[
                                FontFeature.tabularFigures(),
                              ],
                              color: primaryText,
                            ),
                          ),
                          Text(
                            ' · ',
                            style: TextStyle(
                              fontSize: 12.5,
                              color: secondaryText,
                            ),
                          ),
                          Text(
                            GeoUtils.formatElevation(sample.elevM),
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              fontFeatures: const <FontFeature>[
                                FontFeature.tabularFigures(),
                              ],
                              color: primaryText,
                            ),
                          ),
                          if (widget.totalDistanceMeters > 10.0) ...<Widget>[
                            Text(
                              ' · ',
                              style: TextStyle(
                                fontSize: 12.5,
                                color: secondaryText,
                              ),
                            ),
                            Text(
                              _formatDistanceKm(sample.distM),
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w500,
                                fontFeatures: const <FontFeature>[
                                  FontFeature.tabularFigures(),
                                ],
                                color: secondaryText,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

final class _ElevationProfilePainter extends CustomPainter {
  const _ElevationProfilePainter({
    required this.elevations,
    required this.minElev,
    required this.maxElev,
    required this.lineColor,
    required this.indicatorColor,
    required this.padH,
    required this.topMargin,
    required this.scrubFrac,
  });

  final List<double> elevations;
  final double minElev;
  final double maxElev;
  final Color lineColor;
  final Color indicatorColor;
  final double padH;
  final double topMargin;
  final double? scrubFrac;

  @override
  void paint(Canvas canvas, Size size) {
    if (elevations.length < 2 || size.isEmpty) return;

    final span = math.max(10.0, maxElev - minElev);
    final padTop = topMargin + 10.0;
    const padBottom = 14.0;
    final usableW = math.max(1.0, size.width - padH * 2.0);
    final usableH = math.max(1.0, size.height - padTop - padBottom);
    final count = elevations.length;

    final pts = <Offset>[];
    for (var i = 0; i < count; i++) {
      final x = padH + usableW * (i / (count - 1));
      final norm = ((elevations[i] - minElev) / span).clamp(0.0, 1.0);
      final y = padTop + usableH * (1.0 - norm);
      pts.add(Offset(x, y));
    }

    final linePath = Path()..moveTo(pts.first.dx, pts.first.dy);
    for (var i = 1; i < pts.length; i++) {
      final prev = pts[i - 1];
      final cur = pts[i];
      final midX = (prev.dx + cur.dx) * 0.5;
      final midY = (prev.dy + cur.dy) * 0.5;
      if (i == 1) {
        linePath.lineTo(midX, midY);
      } else {
        linePath.quadraticBezierTo(prev.dx, prev.dy, midX, midY);
      }
    }
    linePath.lineTo(pts.last.dx, pts.last.dy);

    // Remplissage plein de bout en bout sous la courbe jusqu'au bas du conteneur
    final fillPath = Path.from(linePath)
      ..lineTo(size.width, size.height)
      ..lineTo(0.0, size.height)
      ..close();

    canvas.drawPath(
      fillPath,
      Paint()
        ..color = lineColor
        ..style = PaintingStyle.fill
        ..isAntiAlias = true,
    );

    canvas.drawPath(
      linePath,
      Paint()
        ..color = lineColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.2
        ..strokeCap = StrokeCap.butt
        ..strokeJoin = StrokeJoin.round
        ..isAntiAlias = true,
    );

    // Barre verticale nette (couleur d'accent de l'app) qui suit le doigt
    final frac = scrubFrac;
    if (frac != null) {
      final scrubX = padH + usableW * frac;
      canvas.drawLine(
        Offset(scrubX, 0.0),
        Offset(scrubX, size.height),
        Paint()
          ..color = indicatorColor
          ..strokeWidth = 2.0
          ..isAntiAlias = true,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _ElevationProfilePainter oldDelegate) =>
      oldDelegate.elevations != elevations ||
      oldDelegate.lineColor != lineColor ||
      oldDelegate.indicatorColor != indicatorColor ||
      oldDelegate.padH != padH ||
      oldDelegate.topMargin != topMargin ||
      oldDelegate.scrubFrac != scrubFrac;
}
