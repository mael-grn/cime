// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'dart:async';
import 'dart:io';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';
import 'package:cime/controllers/app_scope.dart';
import 'package:cime/core/config/french_ski_resorts.dart';
import 'package:cime/core/config/ign_config.dart';
import 'package:cime/core/provider/cached_ign_tile_provider.dart';
import 'package:cime/core/theme/app_colors.dart';
import 'package:cime/dialogs/offline_day_picker_dialog.dart';
import 'package:cime/dialogs/offline_notice_dialog.dart';
import 'package:cime/enums/layer_type.dart';
import 'package:cime/models/grid_sector.dart';
import 'package:cime/models/track.dart';
import 'package:cime/utils/cime_haptics.dart';
import 'package:cime/views/offline/offline_zone_grid_picker.dart';
import 'package:cime/widgets/generic/cime_pill_button.dart';
import 'package:cime/widgets/generic/cime_sub_page.dart';

/// Page de préparation d'une sortie hors-ligne :
/// - Date de la sortie (Aujourd'hui / Demain si BERA publié ~16h)
/// - Encadré carte IGN avec élément affiché et tuiles pré-sélectionnées
/// - Lance le téléchargement en arrière-plan dans [OfflineController] puis revient
///   sur la fiche de l'élément (où la sortie apparaît avec sa progression en direct).
final class OfflinePackPage extends StatefulWidget {
  const OfflinePackPage({
    super.key,
    this.initialDay = OfflineDownloadDay.today,
    this.track,
  });

  final OfflineDownloadDay initialDay;
  final Track? track;

  static Future<void> push(
    BuildContext context, {
    OfflineDownloadDay initialDay = OfflineDownloadDay.today,
    Track? track,
  }) {
    return CimeSubPage.push<void>(
      context,
      builder: (_) => OfflinePackPage(
        initialDay: initialDay,
        track: track,
      ),
    );
  }

  @override
  State<OfflinePackPage> createState() => _OfflinePackPageState();
}

final class _OfflinePackPageState extends State<OfflinePackPage> {
  final Set<GridSector> _selected = <GridSector>{};

  late OfflineDownloadDay _selectedDay;
  late final bool _isTomorrowAvailable;
  late final LatLng _initialCenter;
  late final bool _isSkiResort;

  @override
  void initState() {
    super.initState();
    _isTomorrowAvailable = OfflineDayPickerDialog.tomorrowBeraAvailable();
    _selectedDay = widget.initialDay == OfflineDownloadDay.tomorrow &&
            _isTomorrowAvailable
        ? OfflineDownloadDay.tomorrow
        : OfflineDownloadDay.today;

    final track = widget.track;
    if (track != null && track.points.isNotEmpty) {
      _isSkiResort = _isSkiResortTrack(track);
      _initialCenter = _centerOfTrack(track);
      _selected.addAll(_preselectSectorsForTrack(track));
    } else {
      _isSkiResort = false;
      _initialCenter = const LatLng(IgnConfig.defaultLat, IgnConfig.defaultLng);
    }
  }

  static LatLng _centerOfTrack(Track track) {
    var minLat = 90.0;
    var maxLat = -90.0;
    var minLng = 180.0;
    var maxLng = -180.0;
    for (final p in track.points) {
      if (p.lat < minLat) minLat = p.lat;
      if (p.lat > maxLat) maxLat = p.lat;
      if (p.lng < minLng) minLng = p.lng;
      if (p.lng > maxLng) maxLng = p.lng;
    }
    return LatLng((minLat + maxLat) * 0.5, (minLng + maxLng) * 0.5);
  }

  static bool _isSkiResortTrack(Track track) {
    if (!track.isPoint || track.points.isEmpty) return false;
    final pt = track.points.first;
    final normTitle =
        (track.massif.isNotEmpty ? track.massif : track.name).toLowerCase();
    for (final resort in FrenchSkiResorts.all) {
      if (resort.name.toLowerCase() == normTitle) return true;
      if ((pt.lat - resort.lat).abs() < 0.015 &&
          (pt.lng - resort.lng).abs() < 0.015) {
        return true;
      }
    }
    return false;
  }

  static Set<GridSector> _preselectSectorsForTrack(Track track) {
    final sectors = <GridSector>{};
    if (track.points.isEmpty) return sectors;

    if (_isSkiResortTrack(track)) {
      final center = GridSector.fromLatLng(
        LatLng(track.points.first.lat, track.points.first.lng),
      );
      for (var dx = -1; dx <= 1; dx++) {
        for (var dy = -1; dy <= 1; dy++) {
          sectors.add(GridSector(x: center.x + dx, y: center.y + dy));
        }
      }
      return sectors;
    }

    if (track.isPoint) {
      final pt = track.points.first;
      const dLat = 0.014;
      const dLng = 0.020;
      for (final latOff in const <double>[-dLat, 0.0, dLat]) {
        for (final lngOff in const <double>[-dLng, 0.0, dLng]) {
          sectors.add(
            GridSector.fromLatLng(LatLng(pt.lat + latOff, pt.lng + lngOff)),
          );
        }
      }
      return sectors;
    }

    const dLat = 0.012;
    const dLng = 0.018;
    for (final pt in track.points) {
      sectors.add(GridSector.fromLatLng(LatLng(pt.lat, pt.lng)));
      sectors.add(GridSector.fromLatLng(LatLng(pt.lat + dLat, pt.lng)));
      sectors.add(GridSector.fromLatLng(LatLng(pt.lat - dLat, pt.lng)));
      sectors.add(GridSector.fromLatLng(LatLng(pt.lat, pt.lng + dLng)));
      sectors.add(GridSector.fromLatLng(LatLng(pt.lat, pt.lng - dLng)));
    }
    return sectors;
  }

  void _toggleSector(GridSector sector) {
    setState(() {
      if (!_selected.remove(sector)) {
        _selected.add(sector);
      }
    });
  }

  Future<bool> _hasNetwork() async {
    try {
      final res = await InternetAddress.lookup('data.geopf.fr')
          .timeout(const Duration(seconds: 2));
      return res.isNotEmpty && res.first.rawAddress.isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  Future<void> _startDownload() async {
    if (_selected.isEmpty) return;
    CimeHaptics.medium();

    final online = await _hasNetwork();
    if (!mounted) return;
    if (!online) {
      await OfflineNoticeDialog.show(context);
      return;
    }

    final scope = AppScope.of(context);
    final includeTomorrow = _selectedDay == OfflineDownloadDay.tomorrow;
    final track = widget.track;
    final now = DateTime.now();
    final outingDate = includeTomorrow
        ? DateTime(now.year, now.month, now.day + 1)
        : DateTime(now.year, now.month, now.day);
    final trackName = track != null
        ? (track.massif.isNotEmpty ? track.massif : track.name)
        : 'Sortie ${outingDate.day}/${outingDate.month}';
    final trackId = track?.id ?? 'custom_${now.millisecondsSinceEpoch}';

    unawaited(
      scope.offlineController.startOutingDownload(
        trackId: trackId,
        trackName: trackName,
        outingDate: outingDate,
        sectors: _selected.toList(growable: false),
        includeTomorrow: includeTomorrow,
        snowConfig: scope.snowController.algorithmConfig,
      ),
    );
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryText = AppColors.primaryText(isDark);
    final mutedText = AppColors.secondaryText(isDark);
    final topInset = MediaQuery.paddingOf(context).top;
    final bottomInset = MediaQuery.paddingOf(context).bottom;

    final tileProvider = CachedIgnTileProvider(
      layer: LayerType.planIgn,
      cacheService: scope.tileCacheService,
      httpClient: scope.httpTileClient,
    );

    final estimatedMb = (_selected.length * 14).round();
    final downloadLabel = _selected.isEmpty
        ? 'Télécharger'
        : 'Télécharger (~$estimatedMb Mo)';

    return CimeSubPage(
      title: 'Préparer une sortie',
      pinnedTitle: true,
      body: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(16, topInset + 68, 16, bottomInset + 22),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text(
              'Date de la sortie',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: primaryText,
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: <Widget>[
                Expanded(
                  child: CimePillButton(
                    variant: _selectedDay == OfflineDownloadDay.today
                        ? CimeButtonVariant.primary
                        : CimeButtonVariant.secondary,
                    height: 44,
                    onPressed: () {
                      CimeHaptics.selection();
                      setState(() => _selectedDay = OfflineDownloadDay.today);
                    },
                    child: const Text("Aujourd'hui"),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Opacity(
                    opacity: _isTomorrowAvailable ? 1.0 : 0.45,
                    child: CimePillButton(
                      variant: _selectedDay == OfflineDownloadDay.tomorrow
                          ? CimeButtonVariant.primary
                          : CimeButtonVariant.secondary,
                      height: 44,
                      onPressed: _isTomorrowAvailable
                          ? () {
                              CimeHaptics.selection();
                              setState(
                                () =>
                                    _selectedDay = OfflineDownloadDay.tomorrow,
                              );
                            }
                          : null,
                      child: const Text('Demain'),
                    ),
                  ),
                ),
              ],
            ),
            if (!_isTomorrowAvailable) ...<Widget>[
              const SizedBox(height: 8),
              Text(
                "Le BERA de demain n'est pas encore sorti (publié généralement vers 16h).",
                style: TextStyle(fontSize: 12, color: mutedText),
              ),
            ],
            const SizedBox(height: 18),
            SizedBox(
              height: 360,
              child: OfflineZoneGridPicker(
                tileProvider: tileProvider,
                showSkiResorts: _isSkiResort,
                track: widget.track,
                initialCenter: _initialCenter,
                selectedSectors: _selected,
                onToggleSector: _toggleSector,
              ),
            ),
            const SizedBox(height: 18),
            CimePillButton(
              variant: CimeButtonVariant.primary,
              height: 50,
              onPressed: _selected.isNotEmpty ? _startDownload : null,
              child: Text(downloadLabel),
            ),
          ],
        ),
      ),
    );
  }
}
