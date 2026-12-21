import 'dart:math' as math;
import 'package:latlong2/latlong.dart' hide Path;
import 'package:material_ui/material_ui.dart';
import 'package:cime/core/theme/app_colors.dart';
import 'package:cime/dialogs/cime_bottom_sheet.dart';
import 'package:cime/models/ski_feature.dart';
import 'package:cime/services/dem_tile_service.dart';
import 'package:cime/utils/geo_utils.dart';
import 'package:cime/utils/ski_hit_test.dart';
import 'package:cime/widgets/cime_close_button.dart';
import 'package:cime/widgets/cime_grouped_column.dart';

/// Popup détaillée affichée au clic sur une piste de ski ou une remontée mécanique.
final class SkiFeatureInfoSheet extends StatefulWidget {
  const SkiFeatureInfoSheet({
    super.key,
    required this.hit,
    required this.demService,
  });

  final SkiHitResult hit;
  final DemTileService demService;

  static Future<void> show(
    BuildContext context, {
    required SkiHitResult hit,
    required DemTileService demService,
  }) {
    return CimeBottomSheet.show<void>(
      context,
      transitionDuration: const Duration(milliseconds: 260),
      reverseTransitionDuration: const Duration(milliseconds: 200),
      builder: (_) => SkiFeatureInfoSheet(
        hit: hit,
        demService: demService,
      ),
    );
  }

  @override
  State<SkiFeatureInfoSheet> createState() => _SkiFeatureInfoSheetState();
}

final class _SkiFeatureInfoSheetState extends State<SkiFeatureInfoSheet> {
  double? _startElevM;
  double? _endElevM;

  @override
  void initState() {
    super.initState();
    _loadElevations();
  }

  Future<void> _loadElevations() async {
    final List<LatLng> pts = switch (widget.hit) {
      SkiPisteHit(:final piste) => piste.isArea ? const <LatLng>[] : piste.points,
      SkiLiftHit(:final lift) => lift.points,
    };
    if (pts.length < 2) return;

    try {
      final results = await Future.wait<
          ({double elevationM, double slopeDeg, double aspectDeg})?>(<Future<
          ({double elevationM, double slopeDeg, double aspectDeg})?>>[
        widget.demService.samplePoint(
          lat: pts.first.latitude,
          lng: pts.first.longitude,
        ),
        widget.demService.samplePoint(
          lat: pts.last.latitude,
          lng: pts.last.longitude,
        ),
      ]);
      if (!mounted) return;
      final a = results[0]?.elevationM;
      final b = results[1]?.elevationM;
      if (a != null && b != null) {
        setState(() {
          _startElevM = a;
          _endElevM = b;
        });
      }
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryText = AppColors.primaryText(isDark);
    final secondaryText = AppColors.secondaryText(isDark);
    final tileBg = isDark ? AppColors.darkPillIdle : AppColors.pillIdleLight;

    return switch (widget.hit) {
      SkiPisteHit(:final piste) => _buildPisteSheet(
          context,
          piste,
          isDark,
          primaryText,
          secondaryText,
          tileBg,
        ),
      SkiLiftHit(:final lift) => _buildLiftSheet(
          context,
          lift,
          isDark,
          primaryText,
          secondaryText,
          tileBg,
        ),
    };
  }

  Widget _buildPisteSheet(
    BuildContext context,
    SkiPiste piste,
    bool isDark,
    Color primaryText,
    Color secondaryText,
    Color tileBg,
  ) {
    final title = piste.name.isNotEmpty
        ? piste.name
        : 'Piste ${piste.difficulty.label.toLowerCase()}';
    final lengthM = piste.lengthMeters > 0
        ? piste.lengthMeters
        : SkiPiste.computeLengthMeters(piste.points);

    final startElev = _startElevM;
    final endElev = _endElevM;
    final double? highElev;
    final double? lowElev;
    final double? dropM;
    if (startElev != null && endElev != null) {
      highElev = math.max(startElev, endElev);
      lowElev = math.min(startElev, endElev);
      dropM = highElev - lowElev;
    } else {
      highElev = null;
      lowElev = null;
      dropM = null;
    }
    final avgSlopePct = (dropM != null && lengthM > 10.0)
        ? (dropM / lengthM * 100.0)
        : null;

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 22),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(
                Icons.downhill_skiing_rounded,
                size: 24,
                color: primaryText,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 18.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.3,
                    color: primaryText,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              CimeCloseButton(onTap: () => Navigator.of(context).pop()),
            ],
          ),
          const SizedBox(height: 16),
          CimeGroupedColumn(
            tileColor: tileBg,
            outerRadius: 22,
            innerRadius: 6,
            itemSpacing: 3.5,
            itemPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            children: <Widget>[
              _InfoRow(
                icon: Icons.terrain_rounded,
                label: 'Difficulté',
                valueWidget: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Container(
                      width: 10,
                      height: 10,
                      decoration: BoxDecoration(
                        color: piste.difficulty.color,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 7),
                    Text(
                      piste.difficulty.label,
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w600,
                        color: primaryText,
                      ),
                    ),
                  ],
                ),
              ),
              if (piste.ref.isNotEmpty)
                _InfoRow(
                  icon: Icons.tag_rounded,
                  label: 'Numéro',
                  value: piste.ref,
                ),
              _InfoRow(
                icon: Icons.straighten_rounded,
                label: piste.isArea ? 'Périmètre' : 'Longueur',
                value: GeoUtils.formatDistance(lengthM),
              ),
              if (highElev != null && lowElev != null)
                _InfoRow(
                  icon: Icons.landscape_rounded,
                  label: 'Altitude',
                  valueWidget: _ElevationRangeValue(
                    fromElevM: highElev,
                    toElevM: lowElev,
                    primaryText: primaryText,
                    secondaryText: secondaryText,
                  ),
                ),
              if (dropM != null && dropM >= 1.0)
                _InfoRow(
                  icon: Icons.south_east_rounded,
                  label: 'Dénivelé',
                  value: '-${GeoUtils.formatElevation(dropM)}',
                ),
              if (avgSlopePct != null && avgSlopePct >= 1.0)
                _InfoRow(
                  icon: Icons.show_chart_rounded,
                  label: 'Pente moyenne',
                  value: '${avgSlopePct.round()} %',
                ),
              if (piste.points.isNotEmpty)
                _InfoRow(
                  icon: Icons.my_location_rounded,
                  label: 'Coordonnées',
                  value: GeoUtils.formatCoordinates(
                    piste.points.first.latitude,
                    piste.points.first.longitude,
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildLiftSheet(
    BuildContext context,
    SkiLift lift,
    bool isDark,
    Color primaryText,
    Color secondaryText,
    Color tileBg,
  ) {
    final title = lift.name.isNotEmpty ? lift.name : lift.type.label;
    final lengthM = SkiPiste.computeLengthMeters(lift.points);

    final startElev = _startElevM;
    final endElev = _endElevM;
    final double? lowElev;
    final double? highElev;
    final double? gainM;
    if (startElev != null && endElev != null) {
      lowElev = math.min(startElev, endElev);
      highElev = math.max(startElev, endElev);
      gainM = highElev - lowElev;
    } else {
      lowElev = null;
      highElev = null;
      gainM = null;
    }
    final avgSlopePct = (gainM != null && lengthM > 10.0)
        ? (gainM / lengthM * 100.0)
        : null;

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 22),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              CustomPaint(
                size: const Size.square(24),
                painter: _LiftGlyphPainter(
                  type: lift.type,
                  color: primaryText,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 18.5,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.3,
                        color: primaryText,
                      ),
                    ),
                    Text(
                      'Remontée mécanique',
                      style: TextStyle(
                        fontSize: 12.5,
                        color: secondaryText,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              CimeCloseButton(onTap: () => Navigator.of(context).pop()),
            ],
          ),
          const SizedBox(height: 16),
          CimeGroupedColumn(
            tileColor: tileBg,
            outerRadius: 22,
            innerRadius: 6,
            itemSpacing: 3.5,
            itemPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            children: <Widget>[
              _InfoRow(
                icon: Icons.layers_rounded,
                label: 'Type',
                value: lift.type.label,
              ),
              _InfoRow(
                icon: Icons.straighten_rounded,
                label: 'Longueur',
                value: GeoUtils.formatDistance(lengthM),
              ),
              if (lowElev != null && highElev != null)
                _InfoRow(
                  icon: Icons.landscape_rounded,
                  label: 'Altitude',
                  valueWidget: _ElevationRangeValue(
                    fromElevM: lowElev,
                    toElevM: highElev,
                    primaryText: primaryText,
                    secondaryText: secondaryText,
                  ),
                ),
              if (gainM != null && gainM >= 1.0)
                _InfoRow(
                  icon: Icons.north_east_rounded,
                  label: 'Dénivelé',
                  value: '+${GeoUtils.formatElevation(gainM)}',
                ),
              if (avgSlopePct != null && avgSlopePct >= 1.0)
                _InfoRow(
                  icon: Icons.show_chart_rounded,
                  label: 'Pente moyenne',
                  value: '${avgSlopePct.round()} %',
                ),
              if (lift.points.isNotEmpty)
                _InfoRow(
                  icon: Icons.my_location_rounded,
                  label: 'Gare départ',
                  value: GeoUtils.formatCoordinates(
                    lift.points.first.latitude,
                    lift.points.first.longitude,
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

final class _ElevationRangeValue extends StatelessWidget {
  const _ElevationRangeValue({
    required this.fromElevM,
    required this.toElevM,
    required this.primaryText,
    required this.secondaryText,
  });

  final double fromElevM;
  final double toElevM;
  final Color primaryText;
  final Color secondaryText;

  @override
  Widget build(BuildContext context) {
    final style = TextStyle(
      fontSize: 14.5,
      fontWeight: FontWeight.w600,
      fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
      color: primaryText,
    );
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(GeoUtils.formatElevation(fromElevM), style: style),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6),
          child: Icon(
            Icons.arrow_forward_rounded,
            size: 15,
            color: secondaryText,
          ),
        ),
        Text(GeoUtils.formatElevation(toElevM), style: style),
      ],
    );
  }
}

final class _InfoRow extends StatelessWidget {
  const _InfoRow({
    required this.icon,
    required this.label,
    this.value,
    this.valueWidget,
  });

  final IconData icon;
  final String label;
  final String? value;
  final Widget? valueWidget;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryText = AppColors.primaryText(isDark);
    final secondaryText = AppColors.secondaryText(isDark);

    return Row(
      children: <Widget>[
        Icon(icon, size: 18, color: secondaryText),
        const SizedBox(width: 10),
        Text(
          label,
          style: TextStyle(fontSize: 14.5, color: secondaryText),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Align(
            alignment: Alignment.centerRight,
            child: valueWidget ??
                Text(
                  value ?? '',
                  textAlign: TextAlign.end,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w600,
                    color: primaryText,
                  ),
                ),
          ),
        ),
      ],
    );
  }
}

final class _LiftGlyphPainter extends CustomPainter {
  const _LiftGlyphPainter({required this.type, required this.color});

  final SkiLiftType type;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.7
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..isAntiAlias = true;
    final fill = Paint()
      ..color = color
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;

    canvas.drawLine(
      Offset(w * 0.08, h * 0.26),
      Offset(w * 0.92, h * 0.12),
      stroke,
    );

    switch (type) {
      case SkiLiftType.cableCar:
      case SkiLiftType.gondola:
        canvas.drawLine(
          Offset(w * 0.50, h * 0.19),
          Offset(w * 0.50, h * 0.42),
          stroke,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(w * 0.22, h * 0.42, w * 0.56, h * 0.46),
            const Radius.circular(3.5),
          ),
          stroke,
        );
      case SkiLiftType.chairLift:
        canvas.drawLine(
          Offset(w * 0.42, h * 0.20),
          Offset(w * 0.42, h * 0.72),
          stroke,
        );
        canvas.drawLine(
          Offset(w * 0.42, h * 0.72),
          Offset(w * 0.78, h * 0.72),
          stroke,
        );
        canvas.drawLine(
          Offset(w * 0.78, h * 0.72),
          Offset(w * 0.78, h * 0.88),
          stroke,
        );
        canvas.drawCircle(Offset(w * 0.58, h * 0.46), w * 0.09, fill);
      case SkiLiftType.dragLift:
      case SkiLiftType.other:
        canvas.drawLine(
          Offset(w * 0.50, h * 0.19),
          Offset(w * 0.50, h * 0.82),
          stroke,
        );
        canvas.drawLine(
          Offset(w * 0.24, h * 0.82),
          Offset(w * 0.76, h * 0.82),
          stroke,
        );
    }
  }

  @override
  bool shouldRepaint(_LiftGlyphPainter oldDelegate) =>
      oldDelegate.type != type || oldDelegate.color != color;
}
