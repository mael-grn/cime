import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';
import 'package:cime/controllers/app_scope.dart';
import 'package:cime/core/config/french_ski_resorts.dart';
import 'package:cime/core/config/ign_config.dart';
import 'package:cime/core/config/meteo_france_config.dart';
import 'package:cime/core/provider/cached_ign_tile_provider.dart';
import 'package:cime/core/theme/app_animations.dart';
import 'package:cime/core/theme/app_colors.dart';
import 'package:cime/dialogs/offline_day_picker_dialog.dart';
import 'package:cime/enums/layer_type.dart';
import 'package:cime/utils/cime_haptics.dart';
import 'package:cime/views/offline/offline_mode_overlays.dart';
import 'package:cime/views/offline/offline_mode_panels.dart';
import 'package:cime/views/offline/offline_selection_mode.dart';
import 'package:cime/widgets/cime_close_button.dart';
import 'package:cime/widgets/cime_pill_button.dart';
import 'package:cime/widgets/cime_press_darken.dart';
import 'package:cime/widgets/frosted_glass_surface.dart';

/// Page dédiée présentant de façon interactive et animée les 10 approches
/// de sélection / téléchargement hors-ligne d'une zone de montagne.
final class OfflineDownloadPage extends StatefulWidget {
  const OfflineDownloadPage({super.key, required this.initialDay});

  final OfflineDownloadDay initialDay;

  static Future<void> push(
    BuildContext context, {
    OfflineDownloadDay initialDay = OfflineDownloadDay.today,
  }) {
    return Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => OfflineDownloadPage(initialDay: initialDay),
      ),
    );
  }

  @override
  State<OfflineDownloadPage> createState() => _OfflineDownloadPageState();
}

final class _OfflineDownloadPageState extends State<OfflineDownloadPage> {
  final MapController _mapCtrl = MapController();

  OfflineSelectionMode _mode = OfflineSelectionMode.viewport;
  late OfflineDownloadDay _day = widget.initialDay;

  // États interactifs des différents modes
  int _massifId = MeteoFranceConfig.massifs[2].id; // Mont-Blanc
  String _resortName = FrenchSkiResorts.all.first.name;
  double _radiusKm = 6.0;
  double _corridorKm = 2.0;
  int _assistantTier = 1;
  int _smartPackIdx = 0;
  Rect _dragRect = const Rect.fromLTWH(56, 170, 260, 240);
  List<Offset> _lassoPoints = const <Offset>[];
  final List<LatLng> _pins = <LatLng>[
    const LatLng(45.9237, 6.8694),
    const LatLng(45.9560, 6.9120),
  ];

  // Corridor d'exemple autour de Chamonix / Aiguilles Rouges
  static const List<LatLng> _demoRoute = <LatLng>[
    LatLng(45.9237, 6.8694),
    LatLng(45.9390, 6.8850),
    LatLng(45.9585, 6.8980),
    LatLng(45.9740, 6.8860),
  ];

  @override
  void dispose() {
    _mapCtrl.dispose();
    super.dispose();
  }

  void _flyTo(double lat, double lng, double zoom) {
    _mapCtrl.move(LatLng(lat, lng), zoom);
  }

  ({double km2, int mb, int reqs}) _estimateStats() {
    return switch (_mode) {
      OfflineSelectionMode.massif => (km2: 240, mb: 42, reqs: 610),
      OfflineSelectionMode.rectangle => (
          km2: ((_dragRect.width * _dragRect.height) / 1600).clamp(4, 180),
          mb: ((_dragRect.width * _dragRect.height) / 5200).round().clamp(4, 48),
          reqs: ((_dragRect.width * _dragRect.height) / 180).round().clamp(60, 720),
        ),
      OfflineSelectionMode.viewport => (km2: 64, mb: 18, reqs: 280),
      OfflineSelectionMode.lasso => (
          km2: _lassoPoints.length > 5 ? 38 : 0,
          mb: _lassoPoints.length > 5 ? 11 : 0,
          reqs: _lassoPoints.length > 5 ? 185 : 0,
        ),
      OfflineSelectionMode.corridor => (
          km2: _corridorKm * 18.0,
          mb: (_corridorKm * 5.2).round(),
          reqs: (_corridorKm * 72).round(),
        ),
      OfflineSelectionMode.radius => (
          km2: 3.14 * _radiusKm * _radiusKm,
          mb: (3.14 * _radiusKm * _radiusKm * 0.24).round().clamp(4, 80),
          reqs: (3.14 * _radiusKm * _radiusKm * 3.8).round().clamp(40, 950),
        ),
      OfflineSelectionMode.resort => (km2: 36, mb: 14, reqs: 210),
      OfflineSelectionMode.assistant => switch (_assistantTier) {
          0 => (km2: 45, mb: 8, reqs: 120),
          1 => (km2: 45, mb: 24, reqs: 290),
          _ => (km2: 45, mb: 28, reqs: 297),
        },
      OfflineSelectionMode.pins => (
          km2: _pins.length * 14.0,
          mb: _pins.length * 6,
          reqs: _pins.length * 95,
        ),
      OfflineSelectionMode.smartPacks => (km2: 24, mb: 12, reqs: 180),
    };
  }

  void _onSimulateDownload() {
    CimeHaptics.medium();
    final stats = _estimateStats();
    final dayLabel = _day == OfflineDownloadDay.tomorrow ? 'Demain' : "Aujourd'hui";
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Mode « ${_mode.title} » ($dayLabel) · ~${stats.mb} Mo · ~${stats.reqs} req.',
        ),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryText = AppColors.primaryText(isDark);
    final mutedText = AppColors.secondaryText(isDark);
    final topPad = MediaQuery.paddingOf(context).top;
    final bottomPad = MediaQuery.paddingOf(context).bottom;
    final stats = _estimateStats();
    final tomorrowOk = OfflineDayPickerDialog.tomorrowBeraAvailable();

    final tileProvider = CachedIgnTileProvider(
      layer: LayerType.planIgn,
      cacheService: scope.tileCacheService,
      httpClient: scope.httpTileClient,
    );

    return Scaffold(
      backgroundColor: AppColors.scaffoldBg(isDark),
      body: Stack(
        children: <Widget>[
          FlutterMap(
            mapController: _mapCtrl,
            options: MapOptions(
              initialCenter: const LatLng(
                IgnConfig.defaultLat,
                IgnConfig.defaultLng,
              ),
              initialZoom: 11.2,
              minZoom: 7,
              maxZoom: 16,
              onTap: (_, latLng) {
                if (_mode == OfflineSelectionMode.pins) {
                  CimeHaptics.selection();
                  setState(() {
                    if (_pins.length >= 4) _pins.removeAt(0);
                    _pins.add(latLng);
                  });
                }
              },
            ),
            children: <Widget>[
              TileLayer(
                tileProvider: tileProvider,
                maxNativeZoom: 17,
              ),
              if (_mode == OfflineSelectionMode.radius)
                CircleLayer(
                  circles: <CircleMarker>[
                    CircleMarker(
                      point: const LatLng(
                        IgnConfig.defaultLat,
                        IgnConfig.defaultLng,
                      ),
                      radius: _radiusKm * 1000.0,
                      useRadiusInMeter: true,
                      color: AppColors.deepMidnightBlue.withAlpha(0x28),
                      borderColor: AppColors.pureWhite,
                      borderStrokeWidth: 2.5,
                    ),
                  ],
                ),
              if (_mode == OfflineSelectionMode.corridor)
                PolylineLayer(
                  polylines: <Polyline>[
                    Polyline(
                      points: _demoRoute,
                      strokeWidth: (_corridorKm * 14.0).clamp(18.0, 96.0),
                      color: AppColors.deepMidnightBlue.withAlpha(0x32),
                    ),
                    Polyline(
                      points: _demoRoute,
                      strokeWidth: 3.5,
                      color: AppColors.pureWhite,
                    ),
                  ],
                ),
              if (_mode == OfflineSelectionMode.pins && _pins.isNotEmpty) ...<Widget>[
                CircleLayer(
                  circles: _pins
                      .map(
                        (p) => CircleMarker(
                          point: p,
                          radius: 2600,
                          useRadiusInMeter: true,
                          color: AppColors.deepMidnightBlue.withAlpha(0x24),
                          borderColor: AppColors.pureWhite,
                          borderStrokeWidth: 2,
                        ),
                      )
                      .toList(growable: false),
                ),
                MarkerLayer(
                  markers: _pins
                      .map(
                        (p) => Marker(
                          point: p,
                          width: 24,
                          height: 24,
                          child: Container(
                            decoration: BoxDecoration(
                              color: AppColors.inkBlack,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: AppColors.pureWhite,
                                width: 3,
                              ),
                            ),
                          ),
                        ),
                      )
                      .toList(growable: false),
                ),
              ],
            ],
          ),
          // Overlays spatiaux animés
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 260),
            switchInCurve: AppAnimations.appleCurve,
            child: switch (_mode) {
              OfflineSelectionMode.viewport => ViewportFrameOverlay(
                  key: const ValueKey<String>('viewport'),
                  isDark: isDark,
                ),
              OfflineSelectionMode.rectangle => ResizableRectOverlay(
                  key: const ValueKey<String>('rect'),
                  rect: _dragRect,
                  onChanged: (r) => setState(() => _dragRect = r),
                ),
              OfflineSelectionMode.lasso => LassoDrawOverlay(
                  key: const ValueKey<String>('lasso'),
                  points: _lassoPoints,
                  onStart: (p) => setState(() => _lassoPoints = <Offset>[p]),
                  onUpdate: (p) => setState(
                    () => _lassoPoints = <Offset>[..._lassoPoints, p],
                  ),
                  onEnd: () {},
                ),
              _ => const SizedBox.shrink(key: ValueKey<String>('none')),
            },
          ),
          // Barre supérieure + carrousel des 10 modes
          Positioned(
            top: topPad + 10,
            left: 14,
            right: 14,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    CimeCloseButton(
                      size: 38,
                      onTap: () => Navigator.of(context).pop(),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: FrostedGlassSurface(
                        borderRadius: BorderRadius.circular(999),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 8,
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: <Widget>[
                            Text(
                              'Zones hors-ligne',
                              style: TextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w600,
                                color: primaryText,
                              ),
                            ),
                            CimePressable(
                              onTap: tomorrowOk
                                  ? () {
                                      CimeHaptics.selection();
                                      setState(() {
                                        _day = _day == OfflineDownloadDay.today
                                            ? OfflineDownloadDay.tomorrow
                                            : OfflineDownloadDay.today;
                                      });
                                    }
                                  : null,
                              child: Text(
                                _day == OfflineDownloadDay.tomorrow
                                    ? 'Demain'
                                    : "Aujourd'hui",
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                  color: mutedText,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                SizedBox(
                  height: 36,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: OfflineSelectionMode.values.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 8),
                    itemBuilder: (context, index) {
                      final m = OfflineSelectionMode.values[index];
                      final active = m == _mode;
                      return CimePressable(
                        onTap: () {
                          CimeHaptics.selection();
                          setState(() => _mode = m);
                        },
                        child: FrostedGlassSurface(
                          borderRadius: BorderRadius.circular(999),
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: <Widget>[
                              Icon(
                                m.icon,
                                size: 15,
                                color: active ? primaryText : mutedText,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                '${index + 1}. ${m.shortLabel}',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: active
                                      ? FontWeight.w700
                                      : FontWeight.w500,
                                  color: active ? primaryText : mutedText,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
          // Panneau inférieur verre dépoli animé
          Positioned(
            left: 14,
            right: 14,
            bottom: bottomPad + 14,
            child: FrostedGlassSurface(
              borderRadius: BorderRadius.circular(26),
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Icon(_mode.icon, size: 18, color: primaryText),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _mode.title,
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: primaryText,
                          ),
                        ),
                      ),
                      Text(
                        '${stats.km2.round()} km² · ~${stats.mb} Mo',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: mutedText,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    _mode.subtitle,
                    style: TextStyle(fontSize: 12, color: mutedText),
                  ),
                  const SizedBox(height: 10),
                  AnimatedSize(
                    duration: const Duration(milliseconds: 220),
                    curve: AppAnimations.appleCurve,
                    child: _buildModeControl(primaryText, mutedText),
                  ),
                  const SizedBox(height: 12),
                  CimePillButton(
                    variant: CimeButtonVariant.primary,
                    height: 46,
                    onPressed: stats.mb > 0 ? _onSimulateDownload : null,
                    child: Text(
                      stats.mb > 0
                          ? 'Télécharger (~${stats.reqs} req.)'
                          : 'Dessine une zone sur la carte',
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildModeControl(Color primary, Color muted) {
    return switch (_mode) {
      OfflineSelectionMode.massif => MassifSelectorStrip(
          selectedId: _massifId,
          onSelect: (m) {
            setState(() => _massifId = m.id);
            _flyTo(m.lat, m.lng, 10.2);
          },
        ),
      OfflineSelectionMode.resort => ResortSelectorStrip(
          selectedName: _resortName,
          onSelect: (r) {
            setState(() => _resortName = r.name);
            _flyTo(r.lat, r.lng, 12.2);
          },
        ),
      OfflineSelectionMode.radius => Row(
          children: <Widget>[
            Text('Rayon', style: TextStyle(fontSize: 12.5, color: muted)),
            Expanded(
              child: Slider(
                value: _radiusKm,
                min: 2,
                max: 15,
                divisions: 13,
                onChanged: (v) => setState(() => _radiusKm = v),
              ),
            ),
            Text(
              '${_radiusKm.round()} km',
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: primary,
              ),
            ),
          ],
        ),
      OfflineSelectionMode.corridor => Row(
          children: <Widget>[
            Text('Marge', style: TextStyle(fontSize: 12.5, color: muted)),
            Expanded(
              child: Slider(
                value: _corridorKm,
                min: 1,
                max: 5,
                divisions: 8,
                onChanged: (v) => setState(() => _corridorKm = v),
              ),
            ),
            Text(
              '±${_corridorKm.toStringAsFixed(1)} km',
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: primary,
              ),
            ),
          ],
        ),
      OfflineSelectionMode.assistant => AssistantTierStrip(
          selectedIndex: _assistantTier,
          onSelect: (i) => setState(() => _assistantTier = i),
        ),
      OfflineSelectionMode.smartPacks => SmartPacksStrip(
          selectedIndex: _smartPackIdx,
          onSelect: (i) => setState(() => _smartPackIdx = i),
        ),
      OfflineSelectionMode.pins => Text(
          '${_pins.length} épingle(s) posée(s) — touche la carte pour ajouter/déplacer.',
          style: TextStyle(fontSize: 12, color: muted),
        ),
      OfflineSelectionMode.lasso => Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: <Widget>[
            Text(
              _lassoPoints.length > 5
                  ? 'Zone tracée (${_lassoPoints.length} pts)'
                  : 'Glisse ton doigt pour entourer la zone',
              style: TextStyle(fontSize: 12, color: muted),
            ),
            if (_lassoPoints.isNotEmpty)
              CimePressable(
                onTap: () => setState(() => _lassoPoints = const <Offset>[]),
                child: Text(
                  'Effacer',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: primary,
                  ),
                ),
              ),
          ],
        ),
      _ => const SizedBox.shrink(),
    };
  }
}
