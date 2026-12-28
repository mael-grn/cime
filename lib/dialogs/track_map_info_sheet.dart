// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'package:material_ui/material_ui.dart';
import 'package:cime/controllers/app_scope.dart';
import 'package:cime/core/theme/app_colors.dart';
import 'package:cime/dialogs/cime_bottom_sheet.dart';
import 'package:cime/models/snow_route_sample.dart';
import 'package:cime/models/track.dart';
import 'package:cime/utils/cime_haptics.dart';
import 'package:cime/utils/geo_utils.dart';
import 'package:cime/views/map/snow_analysis_page.dart';
import 'package:cime/widgets/generic/cime_close_button.dart';
import 'package:cime/widgets/generic/cime_grouped_column.dart';
import 'package:cime/widgets/specific/tracks/elevation_profile_chart.dart';

/// Popup affichée au clic sur un tracé GPX ou une activité sur la carte,
/// avec son profil altimétrique/pente MNT, ses statistiques clés et un bouton vers le Carnet.
final class TrackMapInfoSheet extends StatefulWidget {
  const TrackMapInfoSheet({
    super.key,
    required this.track,
    required this.onOpenInCarnet,
  });

  final Track track;
  final VoidCallback onOpenInCarnet;

  static Future<void> show(
    BuildContext context, {
    required Track track,
    required VoidCallback onOpenInCarnet,
  }) {
    return CimeBottomSheet.show<void>(
      context,
      transitionDuration: const Duration(milliseconds: 260),
      reverseTransitionDuration: const Duration(milliseconds: 200),
      builder: (_) => TrackMapInfoSheet(
        track: track,
        onOpenInCarnet: onOpenInCarnet,
      ),
    );
  }

  @override
  State<TrackMapInfoSheet> createState() => _TrackMapInfoSheetState();
}

final class _TrackMapInfoSheetState extends State<TrackMapInfoSheet> {
  List<double> _elevs = const <double>[];
  List<double>? _slopes;
  bool _demRequested = false;

  @override
  void initState() {
    super.initState();
    _elevs = ElevationProfileChart.fromElevationPoints(widget.track.points);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_demRequested) {
      _demRequested = true;
      _loadDemSlopes();
    }
  }

  Future<void> _loadDemSlopes() async {
    final dem = AppScope.of(context).demTileService;
    final res = await ElevationProfileChart.sampleDemProfile(
      widget.track.points,
      dem,
    );
    if (!mounted || res == null) return;
    setState(() {
      _elevs = res.elevationsM;
      _slopes = res.slopesDeg;
    });
  }

  void _openSnowAnalysis() {
    if (widget.track.points.isEmpty) return;
    CimeHaptics.selection();
    final samples = SnowRouteSample.fromElevationPoints(widget.track.points);
    final nav = Navigator.of(context);
    nav.pop();
    SnowAnalysisPage.pushForRoute(nav.context, samples: samples);
  }

  @override
  Widget build(BuildContext context) {
    final track = widget.track;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryText = AppColors.primaryText(isDark);
    final secondaryText = AppColors.secondaryText(isDark);
    final tileBg = isDark ? AppColors.darkPillIdle : AppColors.pillIdleLight;

    final title = track.massif.isNotEmpty ? track.massif : track.name;
    final dur = track.duration;
    final formattedDuration = dur != null ? GeoUtils.formatDuration(dur) : null;
    final avgSpeedKmh =
        (dur != null && dur.inSeconds > 0 && track.distanceMeters > 0)
            ? (track.distanceMeters / 1000.0) / (dur.inSeconds / 3600.0)
            : null;
    final trackColor = track.isActivity
        ? AppColors.deepMidnightBlue
        : AppColors.electricCobalt;

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 22),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(
                track.isActivity
                    ? Icons.directions_run_rounded
                    : Icons.route_rounded,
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
          if (_elevs.length >= 2) ...<Widget>[
            ElevationProfileChart(
              elevationsM: _elevs,
              slopesDeg: _slopes,
              totalDistanceMeters: track.distanceMeters,
              accentColor: trackColor,
              descending: false,
              backgroundColor: tileBg,
            ),
            const SizedBox(height: 12),
          ],
          CimeGroupedColumn(
            tileColor: tileBg,
            outerRadius: 22,
            innerRadius: 6,
            itemSpacing: 3.5,
            itemPadding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 14,
            ),
            children: <Widget>[
              _TrackInfoRow(
                icon: Icons.label_outline_rounded,
                label: 'Type',
                value: track.isActivity ? 'Activité' : 'Tracé GPX',
              ),
              _TrackInfoRow(
                icon: Icons.calendar_today_rounded,
                label: 'Date',
                value: GeoUtils.formatDateShort(track.createdAt),
              ),
              _TrackInfoRow(
                icon: Icons.straighten_rounded,
                label: 'Distance',
                value: GeoUtils.formatDistance(track.distanceMeters),
              ),
              _TrackInfoRow(
                icon: Icons.north_east_rounded,
                label: 'Dénivelé +',
                value: GeoUtils.formatElevation(track.elevationGainMeters),
              ),
              if (formattedDuration != null)
                _TrackInfoRow(
                  icon: Icons.timer_outlined,
                  label: 'Durée',
                  value: formattedDuration,
                ),
              if (avgSpeedKmh != null)
                _TrackInfoRow(
                  icon: Icons.speed_rounded,
                  label: 'Vitesse moy.',
                  value: '${avgSpeedKmh.toStringAsFixed(1)} km/h',
                ),
            ],
          ),
          const SizedBox(height: 12),
          CimeGroupedColumn(
            tileColor: tileBg,
            outerRadius: 22,
            innerRadius: 6,
            itemPadding: EdgeInsets.zero,
            children: <Widget>[
              if (track.points.isNotEmpty)
                CimeGroupedTapTile(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 14,
                  ),
                  onTap: _openSnowAnalysis,
                  child: Row(
                    children: <Widget>[
                      Icon(
                        Icons.ac_unit_rounded,
                        size: 19,
                        color: primaryText,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Analyse neige',
                          style: TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w600,
                            color: primaryText,
                          ),
                        ),
                      ),
                      Icon(
                        Icons.chevron_right_rounded,
                        size: 19,
                        color: secondaryText,
                      ),
                    ],
                  ),
                ),
              CimeGroupedTapTile(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 14,
                ),
                onTap: () {
                  CimeHaptics.selection();
                  Navigator.of(context).pop();
                  widget.onOpenInCarnet();
                },
                child: Row(
                  children: <Widget>[
                    Icon(
                      Icons.folder_rounded,
                      size: 19,
                      color: primaryText,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Voir dans la bibliothèque',
                        style: TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w600,
                          color: primaryText,
                        ),
                      ),
                    ),
                    Icon(
                      Icons.chevron_right_rounded,
                      size: 19,
                      color: secondaryText,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

final class _TrackInfoRow extends StatelessWidget {
  const _TrackInfoRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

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
          child: Text(
            value,
            textAlign: TextAlign.end,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 14.5,
              fontWeight: FontWeight.w600,
              color: primaryText,
            ),
          ),
        ),
      ],
    );
  }
}
