import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:cime/controllers/app_scope.dart';
import 'package:cime/controllers/map_state_controller.dart';
import 'package:cime/controllers/navigation_controller.dart';
import 'package:cime/controllers/offline_controller.dart';
import 'package:cime/controllers/settings_controller.dart';
import 'package:cime/controllers/snow_controller.dart';
import 'package:cime/controllers/theme_controller.dart';
import 'package:cime/controllers/track_controller.dart';
import 'package:cime/core/provider/http_tile_client.dart';
import 'package:cime/core/provider/local_database.dart';
import 'package:cime/core/router/app_router.dart';
import 'package:cime/core/router/app_routes.dart';
import 'package:cime/core/theme/app_color_palettes.dart';
import 'package:cime/core/theme/app_theme.dart';
import 'package:cime/services/compass_service.dart';
import 'package:cime/services/dem_tile_service.dart';
import 'package:cime/services/dynamic_color_service.dart';
import 'package:cime/services/gps_service.dart';
import 'package:cime/services/gpx_service.dart';
import 'package:cime/services/open_meteo_service.dart';
import 'package:cime/services/snow_render_worker.dart';
import 'package:cime/services/tile_cache_service.dart';
import 'package:cime/widgets/theme_reveal_overlay.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations(
    const <DeviceOrientation>[DeviceOrientation.portraitUp],
  );
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
    ),
  );
  final settingsController = SettingsController(
    database: LocalDatabase.instance,
  );
  final results = await Future.wait<Object?>(<Future<Object?>>[
    settingsController.load(),
    const DynamicColorService().loadSystemPalette(),
  ]);
  final dynamicSpec = results[1] as AppPaletteSpec?;
  runApp(
    CimeApp(
      initialSettings: settingsController,
      initialDynamicPalette: dynamicSpec,
    ),
  );
}

/// Point d'entrée minimaliste de l'application CIME.
final class CimeApp extends StatefulWidget {
  const CimeApp({
    super.key,
    this.initialSettings,
    this.initialDynamicPalette,
  });

  final SettingsController? initialSettings;
  final AppPaletteSpec? initialDynamicPalette;

  @override
  State<CimeApp> createState() => _CimeAppState();
}

final class _CimeAppState extends State<CimeApp> {
  late final HttpTileClient _httpTileClient;
  late final TileCacheService _tileCacheService;
  late final DemTileService _demTileService;
  late final OpenMeteoService _openMeteoService;
  late final GpsService _gpsService;
  late final NavigationController _navigationController;
  late final MapStateController _mapController;
  late final TrackController _trackController;
  late final OfflineController _offlineController;
  late final SnowController _snowController;
  late final ThemeController _themeController;
  late final SettingsController _settingsController;

  @override
  void initState() {
    super.initState();
    _httpTileClient = HttpTileClient();
    _tileCacheService = TileCacheService(
      database: LocalDatabase.instance,
      httpClient: _httpTileClient,
    );
    _demTileService = DemTileService(
      cacheService: _tileCacheService,
      httpClient: _httpTileClient,
    );
    _openMeteoService = OpenMeteoService(database: LocalDatabase.instance);
    _gpsService = const GpsService();
    _navigationController = NavigationController();
    _settingsController = widget.initialSettings ??
        SettingsController(database: LocalDatabase.instance);
    _themeController = ThemeController()
      ..updateDynamicPalette(widget.initialDynamicPalette)
      ..setThemeMode(_settingsController.savedThemeMode)
      ..setColorPalette(_settingsController.savedColorPalette);
    _mapController = MapStateController(
      initialBaseLayer: _settingsController.defaultBaseLayer,
      initialNorthLocked: _settingsController.northLockByDefault,
    )..setSlopesOpacity(_settingsController.defaultSlopesOpacity);
    _trackController = TrackController(
      gpxService: const GpxService(),
      gpsService: _gpsService,
    )
      ..setAccuracyMode(_settingsController.savedAccuracyMode)
      ..setAutoPauseEnabled(_settingsController.autoPauseEnabled)
      ..setSpeedHapticsEnabled(_settingsController.speedHapticsEnabled)
      ..setGForceHapticsEnabled(_settingsController.gForceHapticsEnabled)
      ..setGForceMaxG(_settingsController.gForceMaxG)
      ..setSpeedHapticThresholds(
        low: _settingsController.speedHapticLowKmh,
        mid: _settingsController.speedHapticMidKmh,
        high: _settingsController.speedHapticHighKmh,
      );
    _offlineController = OfflineController(cacheService: _tileCacheService);
    _offlineController.refresh();
    _trackController.loadPinnedIds();
    _snowController = SnowController(
      weatherService: _openMeteoService,
      demService: _demTileService,
    )..updateAlgorithmConfig(_settingsController.snowAlgorithmConfig);
    _themeController.addListener(_onThemeChanged);
    _trackController.addListener(_onTrackSettingsChanged);
    if (widget.initialSettings == null) {
      _hydratePersistedSettings();
    } else {
      _tileCacheService.pruneTemporaryCacheToLimit(
        _settingsController.cacheLimitMb,
      );
    }
  }

  Future<void> _hydratePersistedSettings() async {
    final dynamicSpec = await const DynamicColorService().loadSystemPalette();
    await _settingsController.load();
    if (!mounted) return;
    _themeController.updateDynamicPalette(dynamicSpec);
    _themeController.setThemeMode(_settingsController.savedThemeMode);
    _themeController.setColorPalette(_settingsController.savedColorPalette);
    _trackController.setAccuracyMode(_settingsController.savedAccuracyMode);
    _trackController.setAutoPauseEnabled(_settingsController.autoPauseEnabled);
    _trackController.setSpeedHapticsEnabled(
      _settingsController.speedHapticsEnabled,
    );
    _trackController.setGForceHapticsEnabled(
      _settingsController.gForceHapticsEnabled,
    );
    _trackController.setGForceMaxG(_settingsController.gForceMaxG);
    _trackController.setSpeedHapticThresholds(
      low: _settingsController.speedHapticLowKmh,
      mid: _settingsController.speedHapticMidKmh,
      high: _settingsController.speedHapticHighKmh,
    );
    _mapController.setBaseLayer(_settingsController.defaultBaseLayer);
    _mapController.setSlopesOpacity(_settingsController.defaultSlopesOpacity);
    _mapController.setNorthLocked(_settingsController.northLockByDefault);
    _snowController.updateAlgorithmConfig(
      _settingsController.snowAlgorithmConfig,
    );
    _tileCacheService.pruneTemporaryCacheToLimit(
      _settingsController.cacheLimitMb,
    );
  }

  void _onThemeChanged() {
    _settingsController.persistThemeMode(_themeController.themeMode);
    _settingsController.persistColorPalette(_themeController.colorPalette);
  }

  void _onTrackSettingsChanged() {
    _settingsController.persistAccuracyMode(_trackController.accuracyMode);
  }

  @override
  void dispose() {
    _tileCacheService.flushPendingWrites();
    _themeController.removeListener(_onThemeChanged);
    _trackController.removeListener(_onTrackSettingsChanged);
    _navigationController.dispose();
    _mapController.dispose();
    _trackController.dispose();
    _offlineController.dispose();
    _snowController.dispose();
    SnowRenderWorker.instance.dispose();
    _themeController.dispose();
    _settingsController.dispose();
    _openMeteoService.dispose();
    _httpTileClient.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AppScope(
      navigationController: _navigationController,
      mapController: _mapController,
      trackController: _trackController,
      offlineController: _offlineController,
      snowController: _snowController,
      themeController: _themeController,
      settingsController: _settingsController,
      tileCacheService: _tileCacheService,
      demTileService: _demTileService,
      httpTileClient: _httpTileClient,
      gpsService: _gpsService,
      compassService: const CompassService(),
      child: ListenableBuilder(
        listenable: _themeController,
        builder: (context, _) {
          return MaterialApp(
            title: 'Cîme',
            debugShowCheckedModeBanner: false,
            theme: AppTheme.light,
            darkTheme: AppTheme.dark,
            themeMode: _themeController.themeMode,
            builder: (context, child) {
              return ThemeRevealOverlay(
                themeController: _themeController,
                child: child ?? const SizedBox.shrink(),
              );
            },
            initialRoute: AppRoutes.home,
            onGenerateRoute: AppRouter.onGenerateRoute,
          );
        },
      ),
    );
  }
}
