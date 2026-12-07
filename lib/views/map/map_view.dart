import 'dart:async';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';
import 'package:cime/controllers/app_scope.dart';
import 'package:cime/controllers/offline_grid_controller.dart';
import 'package:cime/core/config/ign_config.dart';
import 'package:cime/core/provider/cached_ign_tile_provider.dart';
import 'package:cime/core/theme/app_colors.dart';
import 'package:cime/core/theme/app_dimensions.dart';
import 'package:cime/enums/layer_type.dart';
import 'package:cime/exceptions/cime_exception.dart';
import 'package:cime/models/elevation_point.dart';
import 'package:cime/models/grid_sector.dart';
import 'package:cime/models/search_place.dart';
import 'package:cime/utils/map_camera_animator.dart';
import 'package:cime/widgets/floating_layers_dock.dart';
import 'package:cime/widgets/map_control_button.dart';
import 'package:cime/widgets/map_search_bar.dart';
import 'package:cime/widgets/offline_tile_grid_overlay.dart';
import 'package:cime/widgets/user_location_marker.dart';

/// Écran carte plein écran 100 % offline-first (premier onglet de la barre pilule).
final class MapView extends StatefulWidget {
  const MapView({super.key});

  @override
  State<MapView> createState() => _MapViewState();
}

final class _MapViewState extends State<MapView> with TickerProviderStateMixin {
  final MapController _flutterMapController = MapController();
  final OfflineGridController _offlineGridController = OfflineGridController();
  late final MapCameraAnimator _cameraAnimator;
  final Map<(LayerType, bool), CachedIgnTileProvider> _providerCache =
      <(LayerType, bool), CachedIgnTileProvider>{};

  StreamSubscription<ElevationPoint>? _gpsSub;
  StreamSubscription<double>? _compassSub;
  Timer? _interactionSettleTimer;
  int _lastHandledFocusSeq = 0;
  bool _followUser = false;
  bool _compassFollow = false;
  bool _isDownloadMode = false;

  @override
  void initState() {
    super.initState();
    _cameraAnimator = MapCameraAnimator(
      vsync: this,
      mapController: _flutterMapController,
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _initLocation(flyOnFirstFix: true);
      }
    });
  }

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
    _interactionSettleTimer?.cancel();
    _compassSub?.cancel();
    _gpsSub?.cancel();
    _cameraAnimator.dispose();
    _offlineGridController.dispose();
    _flutterMapController.dispose();
    super.dispose();
  }

  void _toggleDownloadMode() {
    HapticFeedback.selectionClick();
    final entering = !_isDownloadMode;
    setState(() => _isDownloadMode = entering);
    if (entering) {
      final cam = _flutterMapController.camera;
      if (cam.zoom > 12.2) {
        _cameraAnimator.animateTo(cam.center, zoom: 11.5);
      } else if (cam.zoom < 10.2) {
        _cameraAnimator.animateTo(cam.center, zoom: 11.2);
      }
    } else if (!_offlineGridController.isApplying) {
      _offlineGridController.clearPending();
    }
  }

  void _toggleCompassFollow(BuildContext context) {
    if (_compassFollow) {
      _compassSub?.cancel();
      _compassSub = null;
      setState(() => _compassFollow = false);
      _cameraAnimator.animateRotationTo(0);
      return;
    }

    final compass = AppScope.of(context).compassService;
    setState(() => _compassFollow = true);
    _compassSub = compass.headingStream().listen((heading) {
      if (!mounted || !_compassFollow) return;
      _cameraAnimator.animateRotationTo(
        -heading,
        duration: const Duration(milliseconds: 180),
      );
    });
  }

  void _handleMapEvent(MapEvent event) {
    if (event.source == MapEventSource.mapController ||
        event.source == MapEventSource.nonRotatedSizeChange) {
      return;
    }
    if (_followUser &&
        (event.source == MapEventSource.onDrag ||
            event.source == MapEventSource.dragStart ||
            event.source == MapEventSource.flingAnimationController)) {
      setState(() => _followUser = false);
    }
    if (_compassFollow && event is MapEventRotate) {
      _compassSub?.cancel();
      _compassSub = null;
      setState(() => _compassFollow = false);
    }
    final nav = AppScope.of(context).navigationController;
    nav.setMapInteracting(true);
    _interactionSettleTimer?.cancel();
    _interactionSettleTimer = Timer(const Duration(milliseconds: 500), () {
      if (mounted) {
        nav.setMapInteracting(false);
      }
    });
  }

  Future<void> _initLocation({required bool flyOnFirstFix}) async {
    final scope = AppScope.of(context);
    try {
      await scope.gpsService.ensurePermission();
      if (!mounted) return;
      _startGpsStream(scope);

      final lastKnown = await scope.gpsService.getLastKnownPoint();
      if (lastKnown != null && mounted) {
        scope.mapController.updatePosition(lastKnown);
        if (flyOnFirstFix) {
          _cameraAnimator.animateTo(
            LatLng(lastKnown.lat, lastKnown.lng),
            zoom: 14.0,
          );
        }
      }

      final fresh = await scope.gpsService.getCurrentPoint();
      if (!mounted) return;
      scope.mapController.updatePosition(fresh);
      if (flyOnFirstFix && lastKnown == null) {
        _cameraAnimator.animateTo(LatLng(fresh.lat, fresh.lng), zoom: 14.0);
      }
    } catch (_) {
      // Silencieux au démarrage : l'utilisateur peut redemander via le bouton GPS.
    }
  }

  void _startGpsStream(AppScope scope) {
    if (_gpsSub != null) return;
    final mode = scope.trackController.accuracyMode;
    _gpsSub = scope.gpsService.watchPosition(mode).listen((point) {
      if (!mounted) return;
      scope.mapController.updatePosition(point);
      if (_followUser) {
        _cameraAnimator.animateTo(
          LatLng(point.lat, point.lng),
          duration: const Duration(milliseconds: 450),
        );
      }
    });
  }

  Future<void> _toggleFollowGps(BuildContext context) async {
    if (_followUser) {
      setState(() => _followUser = false);
      return;
    }

    final scope = AppScope.of(context);
    setState(() => _followUser = true);
    try {
      await scope.gpsService.ensurePermission();
      if (!context.mounted) return;
      _startGpsStream(scope);

      final existing = scope.mapController.currentPosition;
      if (existing != null) {
        _cameraAnimator.animateTo(
          LatLng(existing.lat, existing.lng),
          zoom: 14.5,
        );
      }

      final fresh = await scope.gpsService.getCurrentPoint();
      if (!context.mounted) return;
      scope.mapController.updatePosition(fresh);
      if (_followUser) {
        _cameraAnimator.animateTo(LatLng(fresh.lat, fresh.lng), zoom: 14.5);
      }
    } on GpsPermissionException catch (e) {
      if (mounted) setState(() => _followUser = false);
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.message),
          action: SnackBarAction(
            label: 'RÉGLAGES',
            onPressed: scope.gpsService.openLocationSettings,
          ),
        ),
      );
    } catch (_) {
      if (mounted) setState(() => _followUser = false);
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Position GPS indisponible')),
      );
    }
  }

  void _flyToPlace(SearchPlace place) {
    if (_followUser) {
      setState(() => _followUser = false);
    }
    _cameraAnimator.animateTo(LatLng(place.lat, place.lng), zoom: 14.0);
  }

  void _syncCameraToFocusedTrack(AppScope scope) {
    final mapState = scope.mapController;
    final seq = mapState.focusRequestSeq;
    final track = mapState.focusTrack;
    if (seq == _lastHandledFocusSeq || track == null || track.points.isEmpty) {
      return;
    }
    _lastHandledFocusSeq = seq;
    final points = track.points
        .map((p) => LatLng(p.lat, p.lng))
        .toList(growable: false);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (_followUser) {
        setState(() => _followUser = false);
      }

      if (points.length >= 2) {
        final bounds = LatLngBounds.fromPoints(points);
        final latSpan = (bounds.north - bounds.south).abs();
        final lngSpan = (bounds.east - bounds.west).abs();
        if (latSpan > 0.00015 || lngSpan > 0.00015) {
          final viewPadding = MediaQuery.viewPaddingOf(context);
          final fitPadding = EdgeInsets.fromLTRB(
            42,
            viewPadding.top + 112,
            42,
            viewPadding.bottom + 204,
          );
          final fitted = CameraFit.bounds(
            bounds: bounds,
            padding: fitPadding,
            maxZoom: 16.5,
          ).fit(_flutterMapController.camera);
          _cameraAnimator.animateTo(
            fitted.center,
            zoom: fitted.zoom.clamp(IgnConfig.minZoom, IgnConfig.maxZoom),
          );
          return;
        }
      }

      _cameraAnimator.animateTo(points.first, zoom: 14.5);
    });
  }

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    final mapState = scope.mapController;

    return ColoredBox(
      color: AppColors.obsidianBlack,
      child: ListenableBuilder(
        listenable: Listenable.merge(<Listenable>[
          mapState,
          scope.trackController,
        ]),
        builder: (context, _) {
          _syncCameraToFocusedTrack(scope);
          final visibleTracks = scope.trackController.tracks
              .where(
                (t) => mapState.isTrackVisible(t.id) && t.points.length >= 2,
              )
              .toList(growable: false);
          final livePoints = scope.trackController.recordingPoints;
          final currentPos = mapState.currentPosition;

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
                  onMapEvent: _handleMapEvent,
                  onTap: _isDownloadMode
                      ? (_, latLng) {
                          HapticFeedback.selectionClick();
                          _offlineGridController
                              .toggleSector(GridSector.fromLatLng(latLng));
                        }
                      : null,
                  interactionOptions: const InteractionOptions(
                    flags: InteractiveFlag.all,
                  ),
                ),
                children: <Widget>[
                  TileLayer(
                    tileProvider: _providerFor(
                      scope,
                      LayerType.planIgn,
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
                  _AnimatedMapLayer(
                    visible:
                        !_isDownloadMode && mapState.baseLayer == LayerType.ortho,
                    targetOpacity: 1.0,
                    child: TileLayer(
                      tileProvider: _providerFor(
                        scope,
                        LayerType.ortho,
                        mapState.offlineOnly,
                      ),
                      maxNativeZoom: 17,
                      panBuffer: 0,
                      keepBuffer: 3,
                      tileDisplay: const TileDisplay.fadeIn(
                        duration: Duration(milliseconds: 100),
                      ),
                      evictErrorTileStrategy: EvictErrorTileStrategy.dispose,
                    ),
                  ),
                  _AnimatedMapLayer(
                    visible: !_isDownloadMode && mapState.slopesLayer.isVisible,
                    targetOpacity: mapState.slopesLayer.opacity,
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
                  _AnimatedMapLayer(
                    visible: !_isDownloadMode &&
                        mapState.winterRoutesLayer.isVisible,
                    targetOpacity: mapState.winterRoutesLayer.opacity,
                    child: TileLayer(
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
                  ),
                  if (!_isDownloadMode && visibleTracks.isNotEmpty)
                    PolylineLayer(
                      polylines: <Polyline>[
                        for (final track in visibleTracks)
                          Polyline(
                            points: track.points
                                .map((p) => LatLng(p.lat, p.lng))
                                .toList(growable: false),
                            color: track.isActivity
                                ? AppColors.deepMidnightBlue
                                : AppColors.electricCobalt,
                            strokeWidth: 4.0,
                          ),
                      ],
                    ),
                  if (!_isDownloadMode && livePoints.length >= 2)
                    PolylineLayer(
                      polylines: <Polyline>[
                        Polyline(
                          points: livePoints
                              .map((p) => LatLng(p.lat, p.lng))
                              .toList(growable: false),
                          color: AppColors.slope40,
                          strokeWidth: 4.0,
                        ),
                      ],
                    ),
                  OfflineTileGridOverlay(
                    controller: _offlineGridController,
                    isVisible: _isDownloadMode,
                  ),
                  if (currentPos != null)
                    MarkerLayer(
                      markers: <Marker>[
                        Marker(
                          point: LatLng(currentPos.lat, currentPos.lng),
                          width: 44,
                          height: 44,
                          child: const UserLocationMarker(),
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
                    86,
                  ),
                  child: ListenableBuilder(
                    listenable: scope.navigationController,
                    builder: (context, _) {
                      final nav = scope.navigationController;
                      final searchActive = nav.isSearchActive;

                      return Stack(
                        children: <Widget>[
                          if (searchActive)
                            Positioned.fill(
                              child: GestureDetector(
                                behavior: HitTestBehavior.translucent,
                                onTap: () {
                                  FocusScope.of(context).unfocus();
                                  nav.setSearchActive(false);
                                },
                              ),
                            ),
                          Align(
                            alignment: Alignment.topRight,
                            child: Padding(
                              padding: const EdgeInsets.only(top: 68),
                              child: IgnorePointer(
                                ignoring: searchActive,
                                child: AnimatedOpacity(
                                  opacity: searchActive ? 0.0 : 1.0,
                                  duration: const Duration(milliseconds: 240),
                                  curve: const Cubic(0.22, 1.0, 0.36, 1.0),
                                  child: AnimatedScale(
                                    scale: searchActive ? 0.88 : 1.0,
                                    duration: const Duration(milliseconds: 240),
                                    curve: const Cubic(0.22, 1.0, 0.36, 1.0),
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: <Widget>[
                                        MapControlButton(
                                          icon: Icons.navigation_rounded,
                                          isActive: _compassFollow,
                                          onTap: () =>
                                              _toggleCompassFollow(context),
                                        ),
                                        const SizedBox(height: 10),
                                        MapControlButton(
                                          icon: Icons.my_location_rounded,
                                          isActive: _followUser,
                                          onTap: () =>
                                              _toggleFollowGps(context),
                                        ),
                                        const SizedBox(height: 10),
                                        MapControlButton(
                                          icon: Icons.download_rounded,
                                          isActive: _isDownloadMode,
                                          onTap: _toggleDownloadMode,
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                          Align(
                            alignment: Alignment.topCenter,
                            child: MapSearchBar(
                              localTracks: scope.trackController.tracks,
                              offlineOnly: mapState.offlineOnly,
                              isActive: searchActive,
                              onActiveChanged: nav.setSearchActive,
                              onPlaceSelected: _flyToPlace,
                            ),
                          ),
                          Align(
                            alignment: Alignment.bottomCenter,
                            child: FloatingLayersDock(
                              controller: mapState,
                              isHidden: nav.isMapInteracting ||
                                  searchActive ||
                                  _isDownloadMode,
                            ),
                          ),
                          if (_isDownloadMode)
                            Align(
                              alignment: Alignment.bottomCenter,
                              child: ListenableBuilder(
                                listenable: _offlineGridController,
                                builder: (context, _) {
                                  final show =
                                      _offlineGridController.hasPendingChanges ||
                                          _offlineGridController.isApplying;
                                  return IgnorePointer(
                                    ignoring: !show,
                                    child: AnimatedOpacity(
                                      opacity: show ? 1.0 : 0.0,
                                      duration:
                                          const Duration(milliseconds: 240),
                                      child: AnimatedScale(
                                        scale: show ? 1.0 : 0.86,
                                        duration:
                                            const Duration(milliseconds: 260),
                                        curve: const Cubic(0.22, 1.0, 0.36, 1.0),
                                        child: _OfflineGridApplyPill(
                                          controller: _offlineGridController,
                                          onApply: () {
                                            HapticFeedback.mediumImpact();
                                            _offlineGridController.applyChanges(
                                              scope.offlineController,
                                            );
                                          },
                                        ),
                                      ),
                                    ),
                                  );
                                },
                              ),
                            ),
                        ],
                      );
                    },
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

/// Anime l'apparition/disparition d'une couche cartographique puis la démonte
/// après le fade-out pour ne déclencher aucune requête réseau lorsqu'elle est off.
final class _AnimatedMapLayer extends StatefulWidget {
  const _AnimatedMapLayer({
    required this.visible,
    required this.targetOpacity,
    required this.child,
  });

  final bool visible;
  final double targetOpacity;
  final Widget child;

  @override
  State<_AnimatedMapLayer> createState() => _AnimatedMapLayerState();
}

final class _AnimatedMapLayerState extends State<_AnimatedMapLayer> {
  late bool _mountedLayer;
  late double _opacity;

  @override
  void initState() {
    super.initState();
    _mountedLayer = widget.visible;
    _opacity = widget.visible ? widget.targetOpacity : 0.0;
  }

  @override
  void didUpdateWidget(covariant _AnimatedMapLayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.visible && !oldWidget.visible) {
      _mountedLayer = true;
      _opacity = 0.0;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && widget.visible) {
          setState(() => _opacity = widget.targetOpacity);
        }
      });
    } else if (!widget.visible && oldWidget.visible) {
      _opacity = 0.0;
    } else if (widget.visible &&
        widget.targetOpacity != oldWidget.targetOpacity) {
      _opacity = widget.targetOpacity;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_mountedLayer) return const SizedBox.shrink();

    return AnimatedOpacity(
      opacity: _opacity,
      duration: const Duration(milliseconds: 280),
      curve: const Cubic(0.22, 1.0, 0.36, 1.0),
      onEnd: () {
        if (!widget.visible && mounted) {
          setState(() => _mountedLayer = false);
        }
      },
      child: widget.child,
    );
  }
}

final class _OfflineGridApplyPill extends StatelessWidget {
  const _OfflineGridApplyPill({
    required this.controller,
    required this.onApply,
  });

  final OfflineGridController controller;
  final VoidCallback onApply;

  @override
  Widget build(BuildContext context) {
    final addCount = controller.pendingAdd.length;
    final removeCount = controller.pendingRemove.length;
    final isApplying = controller.isApplying;

    final String label;
    if (isApplying) {
      label = '${(controller.applyProgress * 100).round()} %';
    } else if (addCount > 0 && removeCount > 0) {
      label = 'Appliquer (+$addCount / -$removeCount)';
    } else if (addCount > 0) {
      label = 'Télécharger ($addCount)';
    } else {
      label = 'Supprimer ($removeCount)';
    }

    final isOnlyRemove = !isApplying && addCount == 0 && removeCount > 0;

    return GestureDetector(
      onTap: isApplying ? null : onApply,
      behavior: HitTestBehavior.opaque,
      child: Container(
        height: 48,
        padding: const EdgeInsets.symmetric(horizontal: 22),
        decoration: BoxDecoration(
          color: isOnlyRemove ? AppColors.slope40 : AppColors.deepMidnightBlue,
          borderRadius: BorderRadius.circular(AppDimensions.pillRadius),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(
              isOnlyRemove
                  ? Icons.delete_outline_rounded
                  : Icons.download_rounded,
              size: 18,
              color: AppColors.pureWhite,
            ),
            const SizedBox(width: 8),
            Text(
              label,
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: AppColors.pureWhite,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
