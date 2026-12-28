// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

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
import 'package:cime/core/provider/cache_database.dart';
import 'package:cime/core/provider/http_tile_client.dart';
import 'package:cime/core/provider/legacy_database_migrator.dart';
import 'package:cime/core/provider/user_database.dart';
import 'package:cime/core/router/app_router.dart';
import 'package:cime/core/router/app_routes.dart';
import 'package:cime/core/theme/app_color_palettes.dart';
import 'package:cime/core/theme/app_theme.dart';
import 'package:cime/services/avalanche_zone_monitor.dart';
import 'package:cime/services/bug_report_service.dart';
import 'package:cime/services/compass_service.dart';
import 'package:cime/services/dem_tile_service.dart';
import 'package:cime/services/dynamic_color_service.dart';
import 'package:cime/services/gps_service.dart';
import 'package:cime/services/gpx_service.dart';
import 'package:cime/services/meteo_france_service.dart';
import 'package:cime/services/open_meteo_service.dart';
import 'package:cime/services/settings_store.dart';
import 'package:cime/services/snow_render_worker.dart';
import 'package:cime/services/storage_manager_service.dart';
import 'package:cime/services/tile_cache_service.dart';
import 'package:cime/widgets/generic/theme_reveal_overlay.dart';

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
  await LegacyDatabaseMigrator.migrateIfNeeded();
  final settingsController = SettingsController(
    store: SettingsStore(database: UserDatabase.instance),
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
  late final MeteoFranceService _meteoFranceService;
  late final StorageManagerService _storageManagerService;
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
      database: CacheDatabase.instance,
      httpClient: _httpTileClient,
    );
    _demTileService = DemTileService(
      cacheService: _tileCacheService,
      httpClient: _httpTileClient,
    );
    _openMeteoService = OpenMeteoService(database: CacheDatabase.instance);
    _meteoFranceService = MeteoFranceService(database: CacheDatabase.instance);
    _storageManagerService = StorageManagerService(
      cacheDatabase: CacheDatabase.instance,
      userDatabase: UserDatabase.instance,
      tileCacheService: _tileCacheService,
      openMeteoService: _openMeteoService,
      meteoFranceService: _meteoFranceService,
    );
    _gpsService = const GpsService();
    _navigationController = NavigationController();
    _settingsController = widget.initialSettings ??
        SettingsController(store: SettingsStore(database: UserDatabase.instance));
    _themeController = ThemeController()
      ..updateDynamicPalette(widget.initialDynamicPalette)
      ..setThemeMode(_settingsController.savedThemeMode)
      ..setColorPalette(_settingsController.savedColorPalette);
    _mapController = MapStateController(
      initialBaseLayer: _settingsController.defaultBaseLayer,
      initialNorthLocked: _settingsController.northLockByDefault,
    )..setSlopesOpacity(_settingsController.defaultSlopesOpacity);
    _offlineController = OfflineController(
      cacheService: _tileCacheService,
      storageManager: _storageManagerService,
      weatherService: _openMeteoService,
      meteoFranceService: _meteoFranceService,
    );
    _snowController = SnowController(
      weatherService: _openMeteoService,
      demService: _demTileService,
      meteoFranceService: _meteoFranceService,
      offlineOutingFinder: _offlineController.findReadyOutingCovering,
    )..updateAlgorithmConfig(_settingsController.snowAlgorithmConfig);
    _trackController = TrackController(
      gpxService: const GpxService(),
      gpsService: _gpsService,
      avalancheMonitor: AvalancheZoneMonitor.fromServices(
        demService: _demTileService,
        meteoFranceService: _meteoFranceService,
      ),
      onTracksDeleted: (trackIds) async {
        await _offlineController.deleteOutingsForTracks(trackIds);
        _snowController.clearPointCaches();
        _mapController.bumpTileRefresh();
      },
    )
      ..setAccuracyMode(_settingsController.savedAccuracyMode)
      ..setAutoPauseEnabled(_settingsController.autoPauseEnabled)
      ..setAvalancheAlertsEnabled(_settingsController.avalancheAlertsEnabled)
      ..setAvalanchePisteExclusionEnabled(
        _settingsController.avalanchePisteExclusionEnabled,
      )
      ..setSpeedHapticsEnabled(_settingsController.speedHapticsEnabled)
      ..setGForceHapticsEnabled(_settingsController.gForceHapticsEnabled)
      ..setGForceMaxG(_settingsController.gForceMaxG)
      ..setSpeedHapticThresholds(
        low: _settingsController.speedHapticLowKmh,
        mid: _settingsController.speedHapticMidKmh,
        high: _settingsController.speedHapticHighKmh,
      );
    _offlineController.refresh();
    _trackController.loadPersisted();
    BugReportService.instance.setShakeDetectionEnabled(
      _settingsController.shakeToReportEnabled,
    );
    _themeController.addListener(_onThemeChanged);
    _trackController.addListener(_onTrackSettingsChanged);
    if (widget.initialSettings == null) {
      _hydratePersistedSettings();
    } else {
      _tileCacheService.scheduleDeferredPrune(_settingsController.cacheLimitMb);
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
    _trackController.setAvalancheAlertsEnabled(
      _settingsController.avalancheAlertsEnabled,
    );
    _trackController.setAvalanchePisteExclusionEnabled(
      _settingsController.avalanchePisteExclusionEnabled,
    );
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
    _tileCacheService.scheduleDeferredPrune(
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
      storageManagerService: _storageManagerService,
      demTileService: _demTileService,
      httpTileClient: _httpTileClient,
      gpsService: _gpsService,
      compassService: const CompassService(),
      child: ListenableBuilder(
        listenable: _themeController,
        builder: (context, _) {
          return MaterialApp(
            title: 'Cime',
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
