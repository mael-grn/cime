import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';
import 'package:cime/controllers/app_scope.dart';
import 'package:cime/core/config/ign_config.dart';
import 'package:cime/core/provider/cached_ign_tile_provider.dart';
import 'package:cime/core/theme/app_colors.dart';
import 'package:cime/core/theme/app_dimensions.dart';
import 'package:cime/dialogs/download_zone_sheet.dart';
import 'package:cime/dialogs/layer_selector_sheet.dart';
import 'package:cime/dialogs/safety_warning_dialog.dart';
import 'package:cime/enums/layer_type.dart';
import 'package:cime/widgets/map_control_button.dart';
import 'package:cime/widgets/slope_legend_bar.dart';

/// Écran carte plein écran 100 % offline-first (premier onglet de la barre pilule).
final class MapView extends StatefulWidget {
  const MapView({super.key});

  @override
  State<MapView> createState() => _MapViewState();
}

final class _MapViewState extends State<MapView> {
  final MapController _flutterMapController = MapController();
  final Map<(LayerType, bool), CachedIgnTileProvider> _providerCache =
      <(LayerType, bool), CachedIgnTileProvider>{};
  String? _lastCenteredTrackId;

  CachedIgnTileProvider _providerFor(
    AppScope scope,
    LayerType layer,
    bool offlineOnly,
  ) {
    return _providerCache.putIfAbsent(
      (layer, offlineOnly),
      () => CachedIgnTileProvider(
        layer: layer,
        cacheService: scope.tileCacheService,
        httpClient: scope.httpTileClient,
        offlineOnly: offlineOnly,
      ),
    );
  }

  @override
  void dispose() {
    _flutterMapController.dispose();
    super.dispose();
  }

  Future<void> _centerOnGps(BuildContext context) async {
    final scope = AppScope.of(context);
    try {
      final point = await scope.gpsService.getCurrentPoint();
      scope.mapController.updatePosition(point);
      _flutterMapController.move(LatLng(point.lat, point.lng), 14.5);
    } catch (_) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('GPS indisponible')),
      );
    }
  }

  void _openDownloadSheet(BuildContext context) {
    final scope = AppScope.of(context);
    final bounds = _flutterMapController.camera.visibleBounds;
    DownloadZoneSheet.show(
      context,
      controller: scope.offlineController,
      minLat: bounds.south,
      maxLat: bounds.north,
      minLng: bounds.west,
      maxLng: bounds.east,
    );
  }

  void _syncCameraToSelectedTrack(AppScope scope) {
    final track = scope.mapController.activeTrack;
    if (track == null ||
        track.points.isEmpty ||
        track.id == _lastCenteredTrackId) {
      return;
    }
    _lastCenteredTrackId = track.id;
    final first = track.points.first;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _flutterMapController.move(LatLng(first.lat, first.lng), 13.5);
    });
  }

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    final mapState = scope.mapController;

    return ColoredBox(
      color: AppColors.obsidianBlack,
      child: ListenableBuilder(
        listenable: mapState,
        builder: (context, _) {
          _syncCameraToSelectedTrack(scope);
          final activeTrack = mapState.activeTrack;

          return Stack(
            children: <Widget>[
              FlutterMap(
                mapController: _flutterMapController,
                options: MapOptions(
                  initialCenter: const LatLng(
                    IgnConfig.defaultLat,
                    IgnConfig.defaultLng,
                  ),
                  initialZoom: IgnConfig.defaultZoom,
                  minZoom: IgnConfig.minZoom,
                  maxZoom: IgnConfig.maxZoom,
                  interactionOptions: InteractionOptions(
                    flags: mapState.northLocked
                        ? InteractiveFlag.all & ~InteractiveFlag.rotate
                        : InteractiveFlag.all,
                  ),
                ),
                children: <Widget>[
                  TileLayer(
                    key: ValueKey<LayerType>(mapState.baseLayer),
                    tileProvider: _providerFor(
                      scope,
                      mapState.baseLayer,
                      mapState.offlineOnly,
                    ),
                    maxNativeZoom: 17,
                    panBuffer: 0,
                    keepBuffer: 4,
                    tileDisplay: const TileDisplay.fadeIn(
                      duration: Duration(milliseconds: 100),
                    ),
                    evictErrorTileStrategy: EvictErrorTileStrategy.dispose,
                  ),
                  if (mapState.slopesLayer.isVisible)
                    Opacity(
                      opacity: mapState.slopesLayer.opacity,
                      child: TileLayer(
                        tileProvider: _providerFor(
                          scope,
                          LayerType.slopes,
                          mapState.offlineOnly,
                        ),
                        maxNativeZoom: 16,
                        panBuffer: 0,
                        keepBuffer: 2,
                        tileDisplay: const TileDisplay.instantaneous(),
                        evictErrorTileStrategy: EvictErrorTileStrategy.dispose,
                      ),
                    ),
                  if (mapState.winterRoutesLayer.isVisible)
                    TileLayer(
                      tileProvider: _providerFor(
                        scope,
                        LayerType.winterRoutes,
                        mapState.offlineOnly,
                      ),
                      maxNativeZoom: 16,
                      panBuffer: 0,
                      keepBuffer: 2,
                      tileDisplay: const TileDisplay.instantaneous(),
                      evictErrorTileStrategy: EvictErrorTileStrategy.dispose,
                    ),
                  if (activeTrack != null && activeTrack.points.length >= 2)
                    PolylineLayer(
                      polylines: <Polyline>[
                        Polyline(
                          points: activeTrack.points
                              .map((p) => LatLng(p.lat, p.lng))
                              .toList(growable: false),
                          color: AppColors.electricCobalt,
                          strokeWidth: 4.0,
                        ),
                      ],
                    ),
                  if (mapState.currentPosition != null)
                    MarkerLayer(
                      markers: <Marker>[
                        Marker(
                          point: LatLng(
                            mapState.currentPosition?.lat ?? IgnConfig.defaultLat,
                            mapState.currentPosition?.lng ?? IgnConfig.defaultLng,
                          ),
                          width: 18,
                          height: 18,
                          child: Container(
                            decoration: BoxDecoration(
                              color: AppColors.electricCobalt,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: AppColors.pureWhite,
                                width: 3,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                ],
              ),
              SafeArea(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppDimensions.screenMargin,
                    12,
                    AppDimensions.screenMargin,
                    82,
                  ),
                  child: Stack(
                    children: <Widget>[
                      Align(
                        alignment: Alignment.topRight,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            MapControlButton(
                              icon: Icons.layers_rounded,
                              onTap: () => LayerSelectorSheet.show(
                                context,
                                controller: mapState,
                              ),
                            ),
                            const SizedBox(height: 10),
                            MapControlButton(
                              icon: Icons.download_rounded,
                              onTap: () => _openDownloadSheet(context),
                            ),
                            const SizedBox(height: 10),
                            MapControlButton(
                              icon: Icons.explore_rounded,
                              isActive: mapState.northLocked,
                              onTap: () {
                                mapState.toggleNorthLock();
                                if (mapState.northLocked) {
                                  _flutterMapController.rotate(0);
                                }
                              },
                            ),
                            const SizedBox(height: 10),
                            MapControlButton(
                              icon: Icons.my_location_rounded,
                              onTap: () => _centerOnGps(context),
                            ),
                            const SizedBox(height: 10),
                            MapControlButton(
                              icon: Icons.shield_outlined,
                              onTap: () => SafetyWarningDialog.show(context),
                            ),
                          ],
                        ),
                      ),
                      Align(
                        alignment: Alignment.bottomLeft,
                        child: SlopeLegendBar(
                          showSlopes: mapState.slopesLayer.isVisible,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
