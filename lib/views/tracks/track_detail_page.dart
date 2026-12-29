// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:cime/controllers/app_scope.dart';
import 'package:cime/controllers/map_state_controller.dart';
import 'package:cime/controllers/navigation_controller.dart';
import 'package:cime/core/theme/app_colors.dart';
import 'package:cime/dialogs/rename_track_dialog.dart';
import 'package:cime/models/snow_profile.dart';
import 'package:cime/models/snow_route_sample.dart';
import 'package:cime/models/track.dart';
import 'package:cime/services/ski_resort_service.dart';
import 'package:cime/utils/cime_haptics.dart';
import 'package:cime/utils/geo_utils.dart';
import 'package:cime/utils/ski_resort_utils.dart';
import 'package:cime/views/map/puff_compass_page.dart';
import 'package:cime/views/map/snow_analysis_page.dart';
import 'package:cime/views/offline/offline_outing_detail_page.dart';
import 'package:cime/views/offline/offline_pack_page.dart';
import 'package:cime/widgets/specific/tracks/carnet_point_conditions_section.dart';
import 'package:cime/widgets/generic/cime_grouped_column.dart';
import 'package:cime/widgets/generic/cime_sub_page.dart';
import 'package:cime/widgets/specific/tracks/elevation_profile_chart.dart';
import 'package:cime/widgets/form/modern_toggle.dart';
import 'package:cime/widgets/specific/tracks/track_map_preview.dart';

/// Sous-page affichant le détail complet d'une trace, activité ou point sauvegardé :
/// aperçu IGN, qualité de neige & risque (pour un point), statistiques,
/// bouton « Voir sur la carte », toggle « Afficher sur la carte », Renommer / Supprimer.
final class TrackDetailPage extends StatefulWidget {
  const TrackDetailPage({
    super.key,
    required this.track,
    required this.mapController,
    required this.onOpenOnMap,
    required this.onDelete,
    this.initialEstimate,
  });

  final Track track;
  final MapStateController mapController;
  final VoidCallback onOpenOnMap;
  final Future<bool> Function() onDelete;
  final SnowPointEstimate? initialEstimate;

  static Future<void> push(
    BuildContext context, {
    required Track track,
    required MapStateController mapController,
    required VoidCallback onOpenOnMap,
    required Future<bool> Function() onDelete,
    SnowPointEstimate? initialEstimate,
  }) {
    return CimeSubPage.push<void>(
      context,
      builder: (_) => TrackDetailPage(
        track: track,
        mapController: mapController,
        onOpenOnMap: onOpenOnMap,
        onDelete: onDelete,
        initialEstimate: initialEstimate,
      ),
    );
  }

  @override
  State<TrackDetailPage> createState() => _TrackDetailPageState();
}

final class _TrackDetailPageState extends State<TrackDetailPage> {
  SnowPointEstimate? _estimate;
  bool _isLoadingConditions = false;
  bool _conditionsRequested = false;
  List<double> _trackProfileElevs = const <double>[];
  List<double>? _trackProfileSlopes;
  bool _trackDemRequested = false;

  @override
  void initState() {
    super.initState();
    _estimate = widget.initialEstimate;
    if (_estimate == null && widget.track.points.isNotEmpty) {
      _isLoadingConditions = true;
    }
    if (!widget.track.isPoint) {
      _trackProfileElevs =
          ElevationProfileChart.fromElevationPoints(widget.track.points);
    } else if (SkiResortUtils.isSkiResortTrack(widget.track) &&
        SkiResortService.cachedIndex == null) {
      unawaited(SkiResortService().loadIndex());
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_conditionsRequested &&
        _estimate == null &&
        widget.track.points.isNotEmpty) {
      _conditionsRequested = true;
      _loadPointConditions();
    }
    if (!_trackDemRequested && !widget.track.isPoint) {
      _trackDemRequested = true;
      _loadTrackDemProfile();
    }
  }

  Future<void> _loadTrackDemProfile() async {
    final dem = AppScope.of(context).demTileService;
    final res = await ElevationProfileChart.sampleDemProfile(
      widget.track.points,
      dem,
    );
    if (!mounted || res == null) return;
    setState(() {
      _trackProfileElevs = res.elevationsM;
      _trackProfileSlopes = res.slopesDeg;
    });
  }

  Future<void> _loadPointConditions() async {
    final pts = widget.track.points;
    if (pts.isEmpty) {
      if (mounted) setState(() => _isLoadingConditions = false);
      return;
    }
    // Pour un tracé GPX ou une activité, on cible le point le plus haut
    // (le plus représentatif des conditions d'enneigement en altitude).
    var target = pts.first;
    for (final p in pts) {
      if ((p.elevationM ?? -1e9) > (target.elevationM ?? -1e9)) target = p;
    }

    final scope = AppScope.of(context);
    final result = await scope.snowController.estimatePoint(
      lat: target.lat,
      lng: target.lng,
    );
    if (!mounted) return;
    setState(() {
      _estimate = result;
      _isLoadingConditions = false;
    });
  }

  Future<void> _openStationSnowAnalysis(Track current) async {
    final pt = current.points.firstOrNull;
    if (pt == null) return;
    final index =
        SkiResortService.cachedIndex ?? await SkiResortService().loadIndex();
    if (!mounted) return;
    final samples = SkiResortUtils.extractStationSnowSamples(
      index: index,
      stationLat: pt.lat,
      stationLng: pt.lng,
      stationElevM: pt.elevationM ?? _estimate?.elevationM,
    );
    if (samples.length == 3) {
      unawaited(SnowAnalysisPage.pushForRoute(context, samples: samples));
      return;
    }
    final est = _estimate;
    if (est != null) {
      unawaited(SnowAnalysisPage.push(context, estimate: est));
    }
  }

  Future<void> _editTitle(BuildContext context, Track current) async {
    final currentTitle =
        current.massif.isNotEmpty ? current.massif : current.name;
    final nextTitle = await RenameTrackDialog.show(
      context,
      initialTitle: currentTitle,
    );
    if (nextTitle == null || !context.mounted) return;
    AppScope.of(context).trackController.renameTrack(current.id, nextTitle);
  }

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryText = AppColors.primaryText(isDark);

    return ListenableBuilder(
      listenable: Listenable.merge(<Listenable>[
        widget.mapController,
        scope.trackController,
        scope.offlineController,
      ]),
      builder: (context, _) {
        final current = scope.trackController.tracks
                .where((t) => t.id == widget.track.id)
                .firstOrNull ??
            widget.track;
        final title = current.massif.isNotEmpty ? current.massif : current.name;
        final formattedDuration = current.duration != null
            ? GeoUtils.formatDuration(current.duration ?? Duration.zero)
            : null;
        final isVisibleOnMap = widget.mapController.isTrackVisible(current.id);
        final secondaryText = AppColors.secondaryText(isDark);
        final infoRows = <(String, String)>[
          ('Type', current.typeLabel),
          ('Date', GeoUtils.formatDateShort(current.createdAt)),
        ];
        if (current.isPoint) {
          final pt = current.points.firstOrNull;
          if (pt != null) {
            infoRows.add((
              'Latitude',
              '${pt.lat.abs().toStringAsFixed(4)}° ${pt.lat >= 0 ? 'N' : 'S'}',
            ));
            infoRows.add((
              'Longitude',
              '${pt.lng.abs().toStringAsFixed(4)}° ${pt.lng >= 0 ? 'E' : 'O'}',
            ));
            final elev = pt.elevationM ?? _estimate?.elevationM;
            if (elev != null) {
              infoRows.add(('Altitude', '${elev.round()} m'));
            }
          }
        } else {
          infoRows.add(
            ('Distance', GeoUtils.formatDistance(current.distanceMeters)),
          );
          infoRows.add((
            'Dénivelé +',
            GeoUtils.formatElevation(current.elevationGainMeters),
          ));
          if (formattedDuration != null) {
            infoRows.add(('Durée', formattedDuration));
          }
          final dur = current.duration;
          if (dur != null && dur.inSeconds > 0 && current.distanceMeters > 0) {
            final kmh = (current.distanceMeters / 1000.0) /
                (dur.inSeconds / 3600.0);
            infoRows.add(('Vitesse moy.', '${kmh.toStringAsFixed(1)} km/h'));
          }
        }

        return CimeSubPage(
          title: title,
          children: <Widget>[
            SizedBox(
              width: double.infinity,
              height: 220,
              child: TrackMapPreview(
                track: current,
                borderRadius: 110,
                aspectRatio: null,
                interactive: true,
              ),
            ),
            if (current.points.isNotEmpty) ...<Widget>[
              const SizedBox(height: 20),
              CarnetPointConditionsSection(
                estimate: _estimate,
                isLoading: _isLoadingConditions,
                onOpenSnowAnalysis: !current.isPoint
                    ? () => SnowAnalysisPage.pushForRoute(
                          context,
                          samples: SnowRouteSample.fromElevationPoints(
                            current.points,
                          ),
                        )
                    : (SkiResortUtils.isSkiResortTrack(current)
                        ? () => _openStationSnowAnalysis(current)
                        : null),
              ),
            ],
            if (scope.offlineController
                .outingsForTrack(current.id)
                .isNotEmpty) ...<Widget>[
              const SizedBox(height: 16),
              CimeGroupedColumn(
                itemPadding: EdgeInsets.zero,
                children: <Widget>[
                  for (final outing
                      in scope.offlineController.outingsForTrack(current.id))
                    CimeGroupedTapTile(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 15,
                      ),
                      onTap: () {
                        CimeHaptics.selection();
                        OfflineOutingDetailPage.push(
                          context,
                          outingId: outing.id,
                          track: current,
                        );
                      },
                      child: Row(
                        children: <Widget>[
                          Icon(
                            Icons.offline_pin_rounded,
                            size: 21,
                            color: primaryText,
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Text(
                              'Sortie du ${GeoUtils.formatDateShort(outing.outingDate)}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 15.5,
                                fontWeight: FontWeight.w600,
                                color: primaryText,
                              ),
                            ),
                          ),
                          if (outing.isDownloading) ...<Widget>[
                            const SizedBox(width: 8),
                            Text(
                              '${(outing.progress * 100).round()} %',
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w600,
                                color: secondaryText,
                              ),
                            ),
                          ],
                          const SizedBox(width: 6),
                          Icon(
                            Icons.chevron_right_rounded,
                            size: 20,
                            color: secondaryText,
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ],
            if (!current.isPoint && _trackProfileElevs.length >= 2) ...<Widget>[
              Padding(
                padding: const EdgeInsets.only(top: 18),
                child: ElevationProfileChart(
                  elevationsM: _trackProfileElevs,
                  slopesDeg: _trackProfileSlopes,
                  totalDistanceMeters: current.distanceMeters,
                  accentColor: current.isActivity
                      ? AppColors.deepMidnightBlue
                      : AppColors.electricCobalt,
                  descending: false,
                  height: 96.0,
                ),
              ),
            ],
            const SizedBox(height: 18),
            CimeGroupedColumn(
              itemPadding: const EdgeInsets.symmetric(
                horizontal: 20,
                vertical: 15,
              ),
              children: <Widget>[
                for (final (label, value) in infoRows)
                  Row(
                    children: <Widget>[
                      Text(
                        label,
                        style: TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w500,
                          color: secondaryText,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          value,
                          textAlign: TextAlign.right,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            fontFeatures: const <FontFeature>[
                              FontFeature.tabularFigures(),
                            ],
                            color: primaryText,
                          ),
                        ),
                      ),
                    ],
                  ),
              ],
            ),
            const SizedBox(height: 20),
            CimeGroupedColumn(
              itemPadding: EdgeInsets.zero,
              children: <Widget>[
                if (current.isPoint && current.points.isNotEmpty)
                  CimeGroupedTapTile(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 15,
                    ),
                    onTap: () {
                      CimeHaptics.selection();
                      final pt = current.points.first;
                      PuffCompassPage.push(
                        context,
                        originLat: pt.lat,
                        originLng: pt.lng,
                        originTitle: title,
                      );
                    },
                    child: Row(
                      children: <Widget>[
                        Icon(
                          Icons.explore_rounded,
                          size: 21,
                          color: primaryText,
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Text(
                            'Boussole à puff',
                            style: TextStyle(
                              fontSize: 15.5,
                              fontWeight: FontWeight.w600,
                              color: primaryText,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Icon(
                          Icons.chevron_right_rounded,
                          size: 20,
                          color: secondaryText,
                        ),
                      ],
                    ),
                  ),
                CimeGroupedTapTile(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 15,
                  ),
                  onTap: () {
                    CimeHaptics.selection();
                    scope.navigationController.selectTab(
                      AppTab.map,
                      instant: true,
                    );
                    scope.mapController.focusOnTrack(current);
                    Navigator.of(context).pop();
                  },
                  child: Row(
                    children: <Widget>[
                      Icon(
                        Icons.map_rounded,
                        size: 21,
                        color: primaryText,
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Text(
                          'Voir sur la carte',
                          style: TextStyle(
                            fontSize: 15.5,
                            fontWeight: FontWeight.w600,
                            color: primaryText,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Icon(
                        Icons.chevron_right_rounded,
                        size: 20,
                        color: secondaryText,
                      ),
                    ],
                  ),
                ),
                if (current.points.isNotEmpty)
                  CimeGroupedTapTile(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 15,
                    ),
                    onTap: () {
                      CimeHaptics.selection();
                      OfflinePackPage.push(context, track: current);
                    },
                    child: Row(
                      children: <Widget>[
                        Icon(
                          Icons.download_for_offline_rounded,
                          size: 21,
                          color: primaryText,
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Text(
                            'Préparer une sortie hors ligne',
                            style: TextStyle(
                              fontSize: 15.5,
                              fontWeight: FontWeight.w600,
                              color: primaryText,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Icon(
                          Icons.chevron_right_rounded,
                          size: 20,
                          color: secondaryText,
                        ),
                      ],
                    ),
                  ),
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 14,
                  ),
                  child: Row(
                    children: <Widget>[
                      Icon(
                        isVisibleOnMap
                            ? Icons.visibility_rounded
                            : Icons.visibility_off_rounded,
                        size: 21,
                        color: primaryText,
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Text(
                          'Afficher sur la carte',
                          style: TextStyle(
                            fontSize: 15.5,
                            fontWeight: FontWeight.w600,
                            color: primaryText,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      ModernToggle(
                        value: isVisibleOnMap,
                        onChanged: (_) =>
                            widget.mapController.toggleTrackVisibility(current),
                      ),
                    ],
                  ),
                ),
                CimeGroupedTapTile(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 15,
                  ),
                  onTap: () {
                    CimeHaptics.selection();
                    _editTitle(context, current);
                  },
                  child: Row(
                    children: <Widget>[
                      Icon(
                        Icons.edit_rounded,
                        size: 21,
                        color: primaryText,
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Text(
                          'Renommer',
                          style: TextStyle(
                            fontSize: 15.5,
                            fontWeight: FontWeight.w600,
                            color: primaryText,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Icon(
                        Icons.chevron_right_rounded,
                        size: 20,
                        color: secondaryText,
                      ),
                    ],
                  ),
                ),
                ColoredBox(
                  color: AppColors.dangerRed.withAlpha(isDark ? 0x28 : 0x16),
                  child: CimeGroupedTapTile(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 15,
                    ),
                    onTap: () async {
                      CimeHaptics.medium();
                      final deleted = await widget.onDelete();
                      if (deleted && context.mounted) {
                        Navigator.of(context).pop();
                      }
                    },
                    child: Row(
                      children: <Widget>[
                        Icon(
                          Icons.delete_rounded,
                          size: 21,
                          color: primaryText,
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Text(
                            'Supprimer',
                            style: TextStyle(
                              fontSize: 15.5,
                              fontWeight: FontWeight.w600,
                              color: primaryText,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Icon(
                          Icons.chevron_right_rounded,
                          size: 20,
                          color: secondaryText,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ],
        );
      },
    );
  }
}
