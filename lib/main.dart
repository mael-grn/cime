import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:cime/controllers/app_scope.dart';
import 'package:cime/controllers/map_state_controller.dart';
import 'package:cime/controllers/navigation_controller.dart';
import 'package:cime/controllers/offline_controller.dart';
import 'package:cime/controllers/theme_controller.dart';
import 'package:cime/controllers/track_controller.dart';
import 'package:cime/core/provider/http_tile_client.dart';
import 'package:cime/core/provider/local_database.dart';
import 'package:cime/core/router/app_router.dart';
import 'package:cime/core/router/app_routes.dart';
import 'package:cime/core/theme/app_theme.dart';
import 'package:cime/services/compass_service.dart';
import 'package:cime/services/gps_service.dart';
import 'package:cime/services/gpx_service.dart';
import 'package:cime/services/tile_cache_service.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
    ),
  );
  runApp(const CimeApp());
}

/// Point d'entrée minimaliste de l'application CIME.
final class CimeApp extends StatefulWidget {
  const CimeApp({super.key});

  @override
  State<CimeApp> createState() => _CimeAppState();
}

final class _CimeAppState extends State<CimeApp> {
  late final HttpTileClient _httpTileClient;
  late final TileCacheService _tileCacheService;
  late final GpsService _gpsService;
  late final NavigationController _navigationController;
  late final MapStateController _mapController;
  late final TrackController _trackController;
  late final OfflineController _offlineController;
  late final ThemeController _themeController;

  @override
  void initState() {
    super.initState();
    _httpTileClient = HttpTileClient();
    _tileCacheService = TileCacheService(
      database: LocalDatabase.instance,
      httpClient: _httpTileClient,
    );
    _gpsService = const GpsService();
    _navigationController = NavigationController();
    _mapController = MapStateController();
    _trackController = TrackController(
      gpxService: const GpxService(),
      gpsService: _gpsService,
    );
    _offlineController = OfflineController(cacheService: _tileCacheService);
    _themeController = ThemeController();
  }

  @override
  void dispose() {
    _tileCacheService.flushPendingWrites();
    _navigationController.dispose();
    _mapController.dispose();
    _trackController.dispose();
    _offlineController.dispose();
    _themeController.dispose();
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
      themeController: _themeController,
      tileCacheService: _tileCacheService,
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
            initialRoute: AppRoutes.home,
            onGenerateRoute: AppRouter.onGenerateRoute,
          );
        },
      ),
    );
  }
}
