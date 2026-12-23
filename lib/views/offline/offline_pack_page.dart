import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';
import 'package:cime/controllers/app_scope.dart';
import 'package:cime/core/config/ign_config.dart';
import 'package:cime/core/config/meteo_france_config.dart';
import 'package:cime/core/config/open_meteo_config.dart';
import 'package:cime/core/config/ski_resorts_catalog.dart';
import 'package:cime/core/provider/cached_ign_tile_provider.dart';
import 'package:cime/core/theme/app_colors.dart';
import 'package:cime/dialogs/cancel_download_dialog.dart';
import 'package:cime/dialogs/offline_day_picker_dialog.dart';
import 'package:cime/enums/layer_type.dart';
import 'package:cime/models/grid_sector.dart';
import 'package:cime/models/track.dart';
import 'package:cime/services/download_notification_service.dart';
import 'package:cime/services/meteo_france_service.dart';
import 'package:cime/services/open_meteo_service.dart';
import 'package:cime/services/snow_algorithm.dart';
import 'package:cime/services/snow_table_4d_store.dart';
import 'package:cime/utils/cime_haptics.dart';
import 'package:cime/views/offline/offline_zone_grid_picker.dart';
import 'package:cime/widgets/cime_pill_button.dart';
import 'package:cime/widgets/cime_sub_page.dart';
import 'package:cime/widgets/expressive_wavy_progress_bar.dart';

/// Page dédiée de téléchargement d'un pack hors-ligne :
/// - Carte intégrée dans un encadré arrondi avec sélection par carrés réactifs
/// - Indépendante des zones déjà téléchargées (pas de synchronisation/suppression croisée)
/// - Barre de progression Material 3 Expressive ondulée pendant le téléchargement
/// - Notification Android simplifiée persistante même hors de l'écran.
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
  final TextEditingController _nameCtrl = TextEditingController();

  late OfflineDownloadDay _selectedDay;
  late final bool _isTomorrowAvailable;
  late final LatLng _initialCenter;

  bool _isDownloading = false;
  bool _cancelRequested = false;
  double _progress = 0.0;
  String _status = '';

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
      final label = track.massif.isNotEmpty ? track.massif : track.name;
      _nameCtrl.text = label;
      _initialCenter = _centerOfTrack(track);
      _selected.addAll(_preselectSectorsForTrack(track));
    } else {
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
    for (final resort in SkiResortsCatalog.resorts) {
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

    // 1. Station de ski : grille 3×3 couvrant l'ensemble du domaine (~10 × 10 km).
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

    // 2. Point isolé : secteur du point + voisins dans une marge ~1,5 km.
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

    // 3. Tracé / Activité : tous les secteurs le long de la trace avec marge ~1,3 km.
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

  @override
  void dispose() {
    _nameCtrl.dispose();
    super.dispose();
  }

  void _toggleSector(GridSector sector) {
    if (_isDownloading) return;
    setState(() {
      if (!_selected.remove(sector)) {
        _selected.add(sector);
      }
    });
  }

  ({double minLat, double maxLat, double minLng, double maxLng})
      _boundsOfSelection() {
    var minLat = 90.0;
    var maxLat = -90.0;
    var minLng = 180.0;
    var maxLng = -180.0;
    for (final s in _selected) {
      final b = s.bounds;
      minLat = math.min(minLat, b.minLat);
      maxLat = math.max(maxLat, b.maxLat);
      minLng = math.min(minLng, b.minLng);
      maxLng = math.max(maxLng, b.maxLng);
    }
    return (minLat: minLat, maxLat: maxLat, minLng: minLng, maxLng: maxLng);
  }

  Future<void> _confirmCancel() async {
    if (!_isDownloading) {
      Navigator.of(context).pop();
      return;
    }
    final ok = await CancelDownloadDialog.show(context);
    if (!ok || !mounted) return;
    _cancelRequested = true;
    await DownloadNotificationService.cancel();
    setState(() {
      _isDownloading = false;
      _progress = 0.0;
      _status = '';
    });
  }

  Future<void> _startDownload() async {
    if (_selected.isEmpty || _isDownloading) return;
    CimeHaptics.medium();

    final scope = AppScope.of(context);
    final includeTomorrow = _selectedDay == OfflineDownloadDay.tomorrow;
    final bounds = _boundsOfSelection();
    final centerLat = (bounds.minLat + bounds.maxLat) * 0.5;
    final centerLng = (bounds.minLng + bounds.maxLng) * 0.5;
    final rawName = _nameCtrl.text.trim();
    final regionName = rawName.isNotEmpty
        ? rawName
        : 'Zone ${DateTime.now().day}/${DateTime.now().month}';

    setState(() {
      _isDownloading = true;
      _cancelRequested = false;
      _progress = 0.02;
      _status = 'Cartes & calques…';
    });

    await DownloadNotificationService.showProgress(
      title: 'Téléchargement · $regionName',
      subtitle: 'Cartes & calques',
      progress: 0,
    );

    const layers = <LayerType>[
      LayerType.planIgn,
      LayerType.ortho,
      LayerType.slopes,
      LayerType.winterRoutes,
      LayerType.skiResorts,
    ];

    var tileNet = 0;
    var lastNotifPct = -1;

    try {
      await scope.offlineController.downloadRegion(
        name: regionName,
        minLat: bounds.minLat,
        maxLat: bounds.maxLat,
        minLng: bounds.minLng,
        maxLng: bounds.maxLng,
        minZoom: 12,
        maxZoom: 16,
        layers: layers,
        includeDem: true,
        isCancelled: () => _cancelRequested,
        onRequestStats: (netReqs, _) => tileNet += netReqs,
        onByteProgress: (completed, total, _) {
          if (_cancelRequested || !mounted) return;
          final ratio = total <= 0 ? 1.0 : (completed / total).clamp(0.0, 1.0);
          final next = math.max(_progress, ratio * 0.82);
          setState(() {
            _progress = next;
            _status = 'Cartes & calques ($completed/$total)';
          });
          final pct = (next * 100).round();
          if (pct >= lastNotifPct + 5) {
            lastNotifPct = pct;
            DownloadNotificationService.showProgress(
              title: 'Téléchargement · $regionName',
              subtitle: '$pct %',
              progress: pct,
            );
          }
        },
      );
      if (_cancelRequested) return;

      final weather = OpenMeteoService();
      final mf = MeteoFranceService();
      final store4D = SnowTable4DStore();
      final sec = OpenMeteoConfig.sectorFor(centerLat, centerLng);

      if (MeteoFranceConfig.hasDpbraKey) {
        if (mounted) {
          setState(() {
            _progress = math.max(_progress, 0.85);
            _status = 'Bulletin BERA…';
          });
        }
        await DownloadNotificationService.showProgress(
          title: 'Téléchargement · $regionName',
          subtitle: 'BERA',
          progress: 85,
        );
        await mf.fetchBera(lat: centerLat, lng: centerLng);
      }
      if (_cancelRequested) return;

      if (mounted) {
        setState(() {
          _progress = math.max(_progress, 0.89);
          _status = 'Prévisions météo & table 4D…';
        });
      }
      await DownloadNotificationService.showProgress(
        title: 'Téléchargement · $regionName',
        subtitle: 'Météo & neige',
        progress: 90,
      );

      final hours = await weather.fetchSeasonHours(lat: sec.lat, lng: sec.lng);
      await weather.fetchSnowAnchors(lat: sec.lat, lng: sec.lng);
      if (MeteoFranceConfig.hasDpobsKey) {
        await mf.fetchNivoseAnchors(lat: centerLat, lng: centerLng);
      }
      if (_cancelRequested) return;

      final table4D = await compute(
        SnowAlgorithm.simulate4D,
        SnowTable4DInput(
          sectorKey: sec.key,
          centerLat: sec.lat,
          centerLng: sec.lng,
          hours: hours,
          includeTomorrow: includeTomorrow,
          config: scope.snowController.algorithmConfig,
        ),
      );
      await store4D.save(table4D);

      if (_cancelRequested) return;
      await scope.offlineController.refresh();
      await DownloadNotificationService.showComplete(
        title: '$regionName prêt',
        subtitle: '$tileNet tuiles téléchargées',
      );
      debugPrint(
        'OfflinePackPage done: name="$regionName", tilesNet=$tileNet, sector=${sec.key}',
      );

      if (!mounted) return;
      setState(() {
        _progress = 1.0;
        _status = 'Terminé';
      });
      await Future<void>.delayed(const Duration(milliseconds: 350));
      if (!mounted) return;
      Navigator.of(context).pop();
    } catch (_) {
      await DownloadNotificationService.cancel();
      if (!mounted) return;
      setState(() {
        _isDownloading = false;
        _status = 'Échec du téléchargement.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryText = AppColors.primaryText(isDark);
    final mutedText = AppColors.secondaryText(isDark);
    final topInset = MediaQuery.paddingOf(context).top;
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    final cardBg = isDark
        ? AppColors.pureWhite.withAlpha(0x0E)
        : AppColors.inkBlack.withAlpha(0x05);

    final tileProvider = CachedIgnTileProvider(
      layer: LayerType.planIgn,
      cacheService: scope.tileCacheService,
      httpClient: scope.httpTileClient,
    );

    final estimatedMb = (_selected.length * 14).round();
    final estimatedReqs = _selected.isEmpty ? 0 : _selected.length * 240 + 7;

    return PopScope(
      canPop: !_isDownloading,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _isDownloading) {
          _confirmCancel();
        }
      },
      child: CimeSubPage(
        title: 'Préparer une sortie',
        pinnedTitle: true,
        body: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(16, topInset + 68, 16, bottomInset + 22),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              // 1. Formulaire : choix de la date (Aujourd'hui / Demain)
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: cardBg,
                  borderRadius: BorderRadius.circular(22),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      'Date de la sortie',
                      style: TextStyle(
                        fontSize: 13.5,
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
                            onPressed: _isDownloading
                                ? null
                                : () {
                                    CimeHaptics.selection();
                                    setState(
                                      () => _selectedDay =
                                          OfflineDownloadDay.today,
                                    );
                                  },
                            child: const Text("Aujourd'hui"),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Opacity(
                            opacity: _isTomorrowAvailable ? 1.0 : 0.45,
                            child: CimePillButton(
                              variant:
                                  _selectedDay == OfflineDownloadDay.tomorrow
                                      ? CimeButtonVariant.primary
                                      : CimeButtonVariant.secondary,
                              height: 44,
                              onPressed:
                                  (_isDownloading || !_isTomorrowAvailable)
                                      ? null
                                      : () {
                                          CimeHaptics.selection();
                                          setState(
                                            () => _selectedDay =
                                                OfflineDownloadDay.tomorrow,
                                          );
                                        },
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
                  ],
                ),
              ),
              const SizedBox(height: 14),
              // 2. Encadré arrondi avec carte IGN et tuiles pré-sélectionnées
              SizedBox(
                height: 320,
                child: OfflineZoneGridPicker(
                  tileProvider: tileProvider,
                  initialCenter: _initialCenter,
                  selectedSectors: _selected,
                  onToggleSector: _toggleSector,
                  enabled: !_isDownloading,
                ),
              ),
              const SizedBox(height: 14),
              // 3. Panneau d'informations et d'action en dessous de la carte
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: cardBg,
                  borderRadius: BorderRadius.circular(24),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Text(
                      _selected.isEmpty
                          ? 'Touche les carrés à télécharger'
                          : '${_selected.length} zone(s) sélectionnée(s)',
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w600,
                        color: primaryText,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _selected.isEmpty
                          ? 'IGN, satellite, calques, BERA et prévisions neige.'
                          : '~$estimatedMb Mo · ~$estimatedReqs req. max',
                      style: TextStyle(fontSize: 12.5, color: mutedText),
                    ),
                    const SizedBox(height: 12),
                    AnimatedSwitcher(
                      duration: const Duration(milliseconds: 260),
                      child: _isDownloading
                          ? Column(
                              key: const ValueKey<String>('downloading'),
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: <Widget>[
                                ExpressiveWavyProgressBar(
                                  progress: _progress,
                                  activeColor: primaryText,
                                  trackColor: isDark
                                      ? AppColors.pureWhite.withAlpha(0x22)
                                      : AppColors.inkBlack.withAlpha(0x14),
                                  height: 14,
                                ),
                                const SizedBox(height: 10),
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: <Widget>[
                                    Expanded(
                                      child: Text(
                                        _status,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w500,
                                          color: primaryText,
                                        ),
                                      ),
                                    ),
                                    Text(
                                      '${(_progress * 100).round()} %',
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w600,
                                        color: primaryText,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 12),
                                CimePillButton(
                                  variant: CimeButtonVariant.secondary,
                                  height: 44,
                                  onPressed: _confirmCancel,
                                  child: const Text('Annuler'),
                                ),
                              ],
                            )
                          : Column(
                              key: const ValueKey<String>('idle'),
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: <Widget>[
                                TextField(
                                  controller: _nameCtrl,
                                  textInputAction: TextInputAction.done,
                                  style: TextStyle(
                                    fontSize: 14,
                                    color: primaryText,
                                  ),
                                  decoration: InputDecoration(
                                    hintText: 'Nom de la zone (optionnel)',
                                    hintStyle: TextStyle(
                                      fontSize: 13.5,
                                      color: mutedText,
                                    ),
                                    filled: true,
                                    fillColor: isDark
                                        ? AppColors.pureWhite.withAlpha(0x10)
                                        : AppColors.pureWhite,
                                    contentPadding: const EdgeInsets.symmetric(
                                      horizontal: 14,
                                      vertical: 11,
                                    ),
                                    border: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(14),
                                      borderSide: BorderSide.none,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 12),
                                CimePillButton(
                                  variant: CimeButtonVariant.primary,
                                  height: 48,
                                  onPressed: _selected.isNotEmpty
                                      ? _startDownload
                                      : null,
                                  child: const Text('Télécharger'),
                                ),
                              ],
                            ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
