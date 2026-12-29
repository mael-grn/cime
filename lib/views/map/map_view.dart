// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'dart:async';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';
import 'package:cime/controllers/app_scope.dart';
import 'package:cime/controllers/navigation_controller.dart';
import 'package:cime/core/config/ign_config.dart';
import 'package:cime/core/provider/avalanche_risk_tile_provider.dart';
import 'package:cime/core/provider/cached_ign_tile_provider.dart';
import 'package:cime/core/provider/snow_overlay_tile_provider.dart';
import 'package:cime/core/theme/app_animations.dart';
import 'package:cime/core/theme/app_colors.dart';
import 'package:cime/core/theme/app_dimensions.dart';
import 'package:cime/dialogs/delete_track_dialog.dart';
import 'package:cime/dialogs/offline_notice_dialog.dart';
import 'package:cime/dialogs/out_of_france_dialog.dart';
import 'package:cime/dialogs/save_point_dialog.dart';
import 'package:cime/dialogs/ski_feature_info_sheet.dart';
import 'package:cime/dialogs/track_map_info_sheet.dart';
import 'package:cime/enums/layer_type.dart';
import 'package:cime/exceptions/cime_exception.dart';
import 'package:cime/models/elevation_point.dart';
import 'package:cime/models/search_place.dart';
import 'package:cime/models/snow_profile.dart';
import 'package:cime/models/track.dart';
import 'package:cime/services/dem_tile_service.dart';
import 'package:cime/services/ski_resort_service.dart';
import 'package:cime/utils/map_camera_animator.dart';
import 'package:cime/utils/ski_hit_test.dart';
import 'package:cime/utils/ski_resort_utils.dart';
import 'package:cime/utils/track_hit_test.dart';
import 'package:cime/views/map/puff_compass_page.dart';
import 'package:cime/views/map/risk_evaluation_page.dart';
import 'package:cime/views/map/snow_analysis_page.dart';
import 'package:cime/views/tracks/track_detail_page.dart';
import 'package:cime/widgets/generic/cime_loader.dart';
import 'package:cime/widgets/generic/cime_toast.dart';
import 'package:cime/widgets/specific/map/elevated_track_overlay.dart';
import 'package:cime/widgets/specific/map/map_control_button.dart';
import 'package:cime/widgets/specific/map/map_empty_backdrop.dart';
import 'package:cime/widgets/specific/map/map_search_bar.dart';
import 'package:cime/widgets/specific/map/radial_propagation_layer.dart';
import 'package:cime/widgets/specific/map/saved_point_pin.dart';
import 'package:cime/widgets/specific/map/ski_resort_bubbles_layer.dart';
import 'package:cime/widgets/specific/map/ski_resort_vector_layer.dart';
import 'package:cime/widgets/specific/snow/snow_point_bubble.dart';
import 'package:cime/widgets/specific/map/user_location_marker.dart';
import 'package:cime/utils/cime_haptics.dart';

/// Écran carte plein écran 100 % offline-first (premier onglet de la barre pilule).
final class MapView extends StatefulWidget {
  const MapView({super.key});

  @override
  State<MapView> createState() => _MapViewState();
}

final class _MapViewState extends State<MapView> with TickerProviderStateMixin {
  final MapController _flutterMapController = MapController();
  late final MapCameraAnimator _cameraAnimator;
  final Map<LayerType, CachedIgnTileProvider> _providerCache =
      <LayerType, CachedIgnTileProvider>{};
  SnowOverlayTileProvider? _snowProvider;
  AvalancheRiskTileProvider? _riskProvider;

  StreamSubscription<ElevationPoint>? _gpsSub;
  StreamSubscription<double>? _compassSub;
  NavigationController? _navController;
  Timer? _interactionSettleTimer;
  int _lastHandledFocusSeq = 0;
  bool _followUser = false;
  bool _compassFollow = false;
  bool _wasNorthLocked = false;
  bool _wasOutsideFrance = false;
  bool _isOutOfFranceDialogOpen = false;
  bool _orthoFullyOpaque = false;
  LatLng? _lastSnowBubblePoint;
  Track? _inspectedSavedPoint;
  final SkiResortService _skiResortService = SkiResortService();
  SkiResortIndex _skiResortIndex =
      SkiResortService.cachedIndex ?? SkiResortIndex.empty;
  bool _skiResortsLoading = false;
  DateTime? _lastBubblePointerDown;
  int _lastHandledOfflineErrorSeq = 0;
  Timer? _skiPreloadTimer;
  SkiHitResult? _highlightedSkiHit;
  Offset? _skiPointerDownPos;
  DateTime? _skiPointerDownAt;
  bool _skiSheetOpen = false;
  Timer? _skiHighlightReleaseTimer;
  Track? _highlightedTrack;
  Offset? _trackPointerDownPos;
  DateTime? _trackPointerDownAt;
  bool _trackSheetOpen = false;
  Timer? _trackHighlightReleaseTimer;
  final Map<String, _CachedTrackPoints> _trackPointsCache =
      <String, _CachedTrackPoints>{};

  List<LatLng> _latLngsForTrack(String id, List<ElevationPoint> points) {
    final last = points.isEmpty ? null : points.last;
    final cached = _trackPointsCache[id];
    if (cached != null &&
        cached.length == points.length &&
        cached.lastLat == last?.lat &&
        cached.lastLng == last?.lng) {
      return cached.latLngs;
    }
    final converted = points
        .map((p) => LatLng(p.lat, p.lng))
        .toList(growable: false);
    _trackPointsCache[id] = _CachedTrackPoints(
      length: points.length,
      lastLat: last?.lat,
      lastLng: last?.lng,
      latLngs: converted,
    );
    return converted;
  }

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
        if (_skiResortIndex.isEmpty) {
          _skiPreloadTimer = Timer(
            const Duration(milliseconds: 450),
            _ensureSkiResortsLoaded,
          );
        }
      }
    });
  }

  CachedIgnTileProvider _providerFor(AppScope scope, LayerType layer) {
    return _providerCache.putIfAbsent(
      layer,
      () => CachedIgnTileProvider(
        layer: layer,
        cacheService: scope.tileCacheService,
        httpClient: scope.httpTileClient,
      ),
    );
  }

  SnowOverlayTileProvider _snowProviderFor(AppScope scope) {
    return _snowProvider ??= SnowOverlayTileProvider(
      demService: scope.demTileService,
      curveGetter: () => scope.snowController.currentDepthCurve,
    );
  }

  AvalancheRiskTileProvider _riskProviderFor(AppScope scope) {
    return _riskProvider ??= AvalancheRiskTileProvider(
      demService: scope.demTileService,
      beraGetter: () => scope.snowController.currentBera,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final nav = AppScope.of(context).navigationController;
    if (_navController != nav) {
      _navController?.removeListener(_syncSensorPauseState);
      _navController = nav;
      nav.addListener(_syncSensorPauseState);
      _syncSensorPauseState();
    }
  }

  /// Met en pause les flux GPS / boussole d'affichage de la carte lorsque
  /// l'utilisateur navigue sur un autre onglet (l'enregistrement d'activité
  /// dans `TrackController` reste indépendant et actif).
  void _syncSensorPauseState() {
    final nav = _navController;
    final isOnMap = nav?.currentTab == AppTab.map;
    final gps = _gpsSub;
    if (gps != null) {
      if (isOnMap && gps.isPaused) {
        gps.resume();
      } else if (!isOnMap && !gps.isPaused) {
        gps.pause();
      }
    }
    final compass = _compassSub;
    if (compass != null) {
      if (isOnMap && compass.isPaused) {
        compass.resume();
      } else if (!isOnMap && !compass.isPaused) {
        compass.pause();
      }
    }
  }

  @override
  void dispose() {
    _navController?.removeListener(_syncSensorPauseState);
    _interactionSettleTimer?.cancel();
    _skiPreloadTimer?.cancel();
    _skiHighlightReleaseTimer?.cancel();
    _compassSub?.cancel();
    _gpsSub?.cancel();
    _cameraAnimator.dispose();
    _flutterMapController.dispose();
    super.dispose();
  }

  void _toggleCompassFollow(BuildContext context) {
    if (AppScope.of(context).mapController.northLocked) return;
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

  Future<void> _ensureSkiResortsLoaded() async {
    if (!_skiResortIndex.isEmpty || _skiResortsLoading) return;
    if (mounted) {
      setState(() => _skiResortsLoading = true);
    } else {
      _skiResortsLoading = true;
    }
    final loaded = await _skiResortService.loadIndex();
    if (!mounted) return;
    setState(() {
      _skiResortsLoading = false;
      _skiResortIndex = loaded;
    });
  }

  void _openSkiFeatureSheet(AppScope scope, SkiHitResult hit) {
    if (_skiSheetOpen) return;
    _skiHighlightReleaseTimer?.cancel();
    _skiSheetOpen = true;
    if (_highlightedSkiHit != hit) {
      setState(() => _highlightedSkiHit = hit);
    }
    CimeHaptics.selection();
    SkiFeatureInfoSheet.show(
      context,
      hit: hit,
      demService: scope.demTileService,
      fetchBera: scope.snowController.fetchBeraForLocation,
    ).whenComplete(() {
      if (!mounted) return;
      _skiSheetOpen = false;
      setState(() => _highlightedSkiHit = null);
    });
  }

  void _openTrackInfoSheet(AppScope scope, Track track) {
    if (_trackSheetOpen) return;
    _trackSheetOpen = true;
    if (_highlightedTrack?.id != track.id) {
      setState(() => _highlightedTrack = track);
    }
    CimeHaptics.selection();
    TrackMapInfoSheet.show(
      context,
      track: track,
      onOpenInCarnet: () => _openSavedPointInCarnet(context, track, null),
    ).whenComplete(() {
      if (!mounted) return;
      _trackSheetOpen = false;
      setState(() => _highlightedTrack = null);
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
    final scope = AppScope.of(context);
    final center = _flutterMapController.camera.center;
    scope.mapController.updateCameraCenter(center.latitude, center.longitude);
    final nav = scope.navigationController;
    nav.setMapInteracting(true);
    _interactionSettleTimer?.cancel();
    _interactionSettleTimer = Timer(const Duration(milliseconds: 500), () {
      if (mounted) {
        nav.setMapInteracting(false);
        final scope = AppScope.of(context);
        final center = _flutterMapController.camera.center;
        if (scope.snowController.isVisible &&
            _flutterMapController.camera.zoom >= 11.0) {
          scope.snowController.ensureSectorLoaded(
            lat: center.latitude,
            lng: center.longitude,
          );
        }
        if (scope.snowController.isRiskVisible &&
            _flutterMapController.camera.zoom >= 11.0) {
          scope.snowController.ensureBeraLoaded(
            lat: center.latitude,
            lng: center.longitude,
          );
        }
        _checkFranceBounds(center.latitude, center.longitude);
      }
    });
  }

  Future<void> _checkFranceBounds(
    double lat,
    double lng, {
    bool forcePrompt = false,
  }) async {
    if (IgnConfig.isInFrance(lat, lng)) {
      _wasOutsideFrance = false;
      return;
    }
    if (!forcePrompt && _wasOutsideFrance) return;
    if (_isOutOfFranceDialogOpen || !mounted) return;

    _wasOutsideFrance = true;
    _isOutOfFranceDialogOpen = true;
    final shouldReturn = await OutOfFranceDialog.show(context);
    _isOutOfFranceDialogOpen = false;

    if (shouldReturn && mounted) {
      _returnToDefaultChamonix();
    }
  }

  void _returnToDefaultChamonix() {
    if (_followUser) {
      setState(() => _followUser = false);
    }
    _wasOutsideFrance = false;
    AppScope.of(context).mapController.updateCameraCenter(
          IgnConfig.defaultLat,
          IgnConfig.defaultLng,
        );
    _cameraAnimator.animateTo(
      const LatLng(IgnConfig.defaultLat, IgnConfig.defaultLng),
      zoom: IgnConfig.defaultZoom,
    );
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
          if (IgnConfig.isInFrance(lastKnown.lat, lastKnown.lng)) {
            _cameraAnimator.animateTo(
              LatLng(lastKnown.lat, lastKnown.lng),
              zoom: 14.0,
            );
          } else {
            unawaited(_checkFranceBounds(lastKnown.lat, lastKnown.lng));
          }
        }
      }

      final fresh = await scope.gpsService.getCurrentPoint();
      if (!mounted) return;
      scope.mapController.updatePosition(fresh);
      if (flyOnFirstFix && lastKnown == null) {
        if (IgnConfig.isInFrance(fresh.lat, fresh.lng)) {
          _cameraAnimator.animateTo(LatLng(fresh.lat, fresh.lng), zoom: 14.0);
        } else {
          unawaited(_checkFranceBounds(fresh.lat, fresh.lng));
        }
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
        if (IgnConfig.isInFrance(existing.lat, existing.lng)) {
          _cameraAnimator.animateTo(
            LatLng(existing.lat, existing.lng),
            zoom: 14.5,
          );
        } else {
          setState(() => _followUser = false);
          unawaited(
            _checkFranceBounds(existing.lat, existing.lng, forcePrompt: true),
          );
          return;
        }
      }

      final fresh = await scope.gpsService.getCurrentPoint();
      if (!context.mounted) return;
      scope.mapController.updatePosition(fresh);
      if (_followUser) {
        if (IgnConfig.isInFrance(fresh.lat, fresh.lng)) {
          _cameraAnimator.animateTo(LatLng(fresh.lat, fresh.lng), zoom: 14.5);
        } else {
          setState(() => _followUser = false);
          unawaited(
            _checkFranceBounds(fresh.lat, fresh.lng, forcePrompt: true),
          );
        }
      }
    } on GpsPermissionException catch (e) {
      if (mounted) setState(() => _followUser = false);
      if (!context.mounted) return;
      CimeToast.show(
        context,
        e.message,
        actionLabel: 'RÉGLAGES',
        onAction: scope.gpsService.openLocationSettings,
      );
    } catch (_) {
      if (mounted) setState(() => _followUser = false);
      if (!context.mounted) return;
      CimeToast.show(context, 'Position GPS indisponible');
    }
  }

  Future<void> _saveInspectedPoint(
    BuildContext context,
    double lat,
    double lng,
  ) async {
    final scope = AppScope.of(context);
    final existingNames = <String>{
      for (final t in scope.trackController.tracks) ...<String>[
        t.name,
        if (t.massif.isNotEmpty) t.massif,
      ],
    };
    final draft = await SavePointDialog.show(
      context,
      initialLat: lat,
      initialLng: lng,
      existingNames: existingNames,
    );
    if (draft == null || !mounted) return;

    // 1. Laisse la popup se refermer en douceur
    await Future<void>.delayed(const Duration(milliseconds: 220));
    if (!mounted) return;

    // 2. Fait disparaître la bulle d'appui long avec son animation de repli
    if (_inspectedSavedPoint != null) {
      setState(() => _inspectedSavedPoint = null);
    }
    scope.snowController.clearInspectedPoint();

    // 3. Fait surgir le point enregistré de la terre juste après le repli de la bulle
    await Future<void>.delayed(const Duration(milliseconds: 200));
    if (!mounted) return;

    CimeHaptics.light();
    final saved = scope.trackController.addPoint(
      name: draft.name,
      lat: draft.lat,
      lng: draft.lng,
    );
    scope.mapController.toggleTrackVisibility(saved);
  }

  LatLng _cameraCenterForBottomQuarter(LatLng latLng) {
    final camera = _flutterMapController.camera;
    final ptScreen = camera.latLngToScreenOffset(latLng);
    return camera.screenOffsetToLatLng(
      Offset(
        ptScreen.dx,
        ptScreen.dy - camera.nonRotatedSize.height * 0.25,
      ),
    );
  }

  void _inspectSavedPoint(BuildContext context, Track point) {
    final pt = point.points.firstOrNull;
    if (pt == null) return;
    CimeHaptics.selection();
    if (_followUser) {
      setState(() => _followUser = false);
    }
    setState(() => _inspectedSavedPoint = point);
    _cameraAnimator.animateTo(
      _cameraCenterForBottomQuarter(LatLng(pt.lat, pt.lng)),
    );
    AppScope.of(context).snowController.inspectPoint(
          lat: pt.lat,
          lng: pt.lng,
          zoom: _flutterMapController.camera.zoom.round(),
        );
  }

  Future<void> _openInspectedSnowAnalysis(
    BuildContext context,
    SnowPointEstimate estimate,
  ) async {
    final saved = _inspectedSavedPoint;
    if (saved != null && SkiResortUtils.isSkiResortTrack(saved)) {
      final index = _skiResortIndex.isEmpty
          ? (SkiResortService.cachedIndex ??
              await _skiResortService.loadIndex())
          : _skiResortIndex;
      if (!context.mounted) return;
      final pt = saved.points.firstOrNull;
      final samples = SkiResortUtils.extractStationSnowSamples(
        index: index,
        stationLat: pt?.lat ?? estimate.lat,
        stationLng: pt?.lng ?? estimate.lng,
        stationElevM: estimate.elevationM,
      );
      if (samples.length == 3) {
        unawaited(SnowAnalysisPage.pushForRoute(context, samples: samples));
        return;
      }
    }
    if (!context.mounted) return;
    unawaited(SnowAnalysisPage.push(context, estimate: estimate));
  }

  void _openSavedPointInCarnet(
    BuildContext context,
    Track savedPoint,
    SnowPointEstimate? estimate,
  ) {
    final scope = AppScope.of(context);
    setState(() => _inspectedSavedPoint = null);
    scope.snowController.clearInspectedPoint();
    scope.navigationController.selectTab(AppTab.tracks);
    TrackDetailPage.push(
      context,
      track: savedPoint,
      mapController: scope.mapController,
      initialEstimate: estimate,
      onOpenOnMap: () {
        scope.mapController.focusOnTrack(savedPoint);
        scope.navigationController.selectTab(AppTab.map);
      },
      onDelete: () async {
        final confirmed = await DeleteTrackDialog.show(
          context,
          track: savedPoint,
        );
        if (!confirmed) return false;
        scope.mapController.hideTrack(savedPoint.id);
        scope.trackController.removeTrack(savedPoint.id);
        return true;
      },
    );
  }

  void _flyToPlace(SearchPlace place) {
    if (_followUser) {
      setState(() => _followUser = false);
    }
    _cameraAnimator.animateTo(LatLng(place.lat, place.lng), zoom: 14.0);
    unawaited(_checkFranceBounds(place.lat, place.lng, forcePrompt: true));
  }

  void _saveSearchedPlace(SearchPlace place) {
    final scope = AppScope.of(context);
    scope.trackController.addPoint(
      name: place.name,
      lat: place.lat,
      lng: place.lng,
      placeType: _formatPlaceType(place.kind),
    );
  }

  void _removeSearchedPlace(String trackId) {
    final scope = AppScope.of(context);
    scope.mapController.hideTrack(trackId);
    if (_inspectedSavedPoint?.id == trackId) {
      setState(() => _inspectedSavedPoint = null);
    }
    scope.trackController.removeTrack(trackId);
  }

  static String? _formatPlaceType(String? rawKind) {
    final trimmed = rawKind?.trim();
    if (trimmed == null || trimmed.isEmpty) return null;
    final lower = trimmed.toLowerCase();
    if (lower.contains('station')) return 'Station';
    if (lower == 'commune') return 'Ville';
    if (lower.startsWith('lieu-dit')) return 'Lieu-dit';
    return trimmed[0].toUpperCase() + trimmed.substring(1);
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
    final snowState = scope.snowController;

    return ColoredBox(
      color: AppColors.obsidianBlack,
      child: ListenableBuilder(
        listenable: Listenable.merge(<Listenable>[
          mapState,
          snowState,
          scope.trackController,
          scope.themeController,
        ]),
        builder: (context, _) {
          _syncCameraToFocusedTrack(scope);
          if (mapState.northLocked && !_wasNorthLocked) {
            _wasNorthLocked = true;
            if (_compassFollow) {
              _compassSub?.cancel();
              _compassSub = null;
              _compassFollow = false;
            }
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted) _cameraAnimator.animateRotationTo(0);
            });
          } else if (!mapState.northLocked) {
            _wasNorthLocked = false;
          }
          final visibleTracks = scope.trackController.tracks
              .where(
                (t) =>
                    mapState.isTrackVisible(t.id) &&
                    !t.isPoint &&
                    t.points.length >= 2,
              )
              .toList(growable: false);
          final visiblePoints = scope.trackController.tracks
              .where(
                (t) =>
                    mapState.isTrackVisible(t.id) &&
                    t.isPoint &&
                    t.points.isNotEmpty,
              )
              .toList(growable: false);
          final livePoints = scope.trackController.recordingPoints;
          if (snowState.offlineErrorSeq != _lastHandledOfflineErrorSeq) {
            _lastHandledOfflineErrorSeq = snowState.offlineErrorSeq;
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted) OfflineNoticeDialog.show(context);
            });
          }
          final currentPos = mapState.currentPosition;
          final snowDepthCurve = snowState.currentDepthCurve;
          final inspectedSnow = snowState.inspectedPoint;
          final pendingSnowLoc = snowState.pendingInspectLocation;
          if (inspectedSnow != null) {
            _lastSnowBubblePoint = LatLng(inspectedSnow.lat, inspectedSnow.lng);
          } else if (pendingSnowLoc != null) {
            _lastSnowBubblePoint =
                LatLng(pendingSnowLoc.lat, pendingSnowLoc.lng);
          }
          final bubbleAnchor = _lastSnowBubblePoint;
          final hasOpenBubble =
              inspectedSnow != null || pendingSnowLoc != null;

          if (mapState.skiResortsLayer.isVisible &&
              _skiResortIndex.isEmpty &&
              !_skiResortsLoading) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted) _ensureSkiResortsLoaded();
            });
          }

          return Stack(
            children: <Widget>[
              RepaintBoundary(
                child: Listener(
                  behavior: HitTestBehavior.translucent,
                  onPointerDown: (event) {
                    if (hasOpenBubble) return;
                    final cam = _flutterMapController.camera;
                    final ll = cam.screenOffsetToLatLng(event.localPosition);

                    // 1. Priorité aux tracés GPX / activités visibles (0 ms de latence)
                    if (!_trackSheetOpen && visibleTracks.isNotEmpty) {
                      final hitTrack = hitTestVisibleTrack(
                        tracks: visibleTracks,
                        camera: cam,
                        tapLatLng: ll,
                      );
                      if (hitTrack != null) {
                        _trackHighlightReleaseTimer?.cancel();
                        _trackPointerDownPos = event.localPosition;
                        _trackPointerDownAt = DateTime.now();
                        setState(() => _highlightedTrack = hitTrack);
                        return;
                      }
                    }

                    // 2. Pistes & remontées mécaniques
                    if (_skiSheetOpen ||
                        !mapState.skiResortsLayer.isVisible ||
                        _skiResortIndex.isEmpty ||
                        cam.zoom < SkiResortVectorLayer.minDetailZoom) {
                      return;
                    }
                    _skiHighlightReleaseTimer?.cancel();
                    _skiPointerDownPos = event.localPosition;
                    _skiPointerDownAt = DateTime.now();
                    final hit = hitTestSkiFeature(
                      index: _skiResortIndex,
                      camera: cam,
                      tapLatLng: ll,
                    );
                    if (hit != null) {
                      setState(() => _highlightedSkiHit = hit);
                    }
                  },
                  onPointerMove: (event) {
                    final trackStart = _trackPointerDownPos;
                    if (!_trackSheetOpen &&
                        _highlightedTrack != null &&
                        trackStart != null &&
                        (event.localPosition - trackStart).distance > 10.0) {
                      setState(() => _highlightedTrack = null);
                    }
                    final start = _skiPointerDownPos;
                    if (!_skiSheetOpen &&
                        _highlightedSkiHit != null &&
                        start != null &&
                        (event.localPosition - start).distance > 10.0) {
                      setState(() => _highlightedSkiHit = null);
                    }
                  },
                  onPointerUp: (event) {
                    final hitTrack = _highlightedTrack;
                    final trackStart = _trackPointerDownPos;
                    final trackDownAt = _trackPointerDownAt;
                    _trackPointerDownPos = null;
                    _trackPointerDownAt = null;
                    if (hitTrack != null && !_trackSheetOpen) {
                      final moved = trackStart == null
                          ? 999.0
                          : (event.localPosition - trackStart).distance;
                      final heldMs = trackDownAt == null
                          ? 999
                          : DateTime.now().difference(trackDownAt).inMilliseconds;
                      if (moved <= 10.0 && heldMs < 380) {
                        if (_inspectedSavedPoint != null) {
                          setState(() => _inspectedSavedPoint = null);
                        }
                        snowState.clearInspectedPoint();
                        _openTrackInfoSheet(scope, hitTrack);
                      } else {
                        _trackHighlightReleaseTimer?.cancel();
                        _trackHighlightReleaseTimer = Timer(
                          const Duration(milliseconds: 120),
                          () {
                            if (mounted && !_trackSheetOpen) {
                              setState(() => _highlightedTrack = null);
                            }
                          },
                        );
                      }
                      return;
                    }

                    final hit = _highlightedSkiHit;
                    final start = _skiPointerDownPos;
                    final downAt = _skiPointerDownAt;
                    _skiPointerDownPos = null;
                    _skiPointerDownAt = null;
                    if (hit == null || _skiSheetOpen) return;
                    final moved =
                        start == null ? 999.0 : (event.localPosition - start).distance;
                    final heldMs = downAt == null
                        ? 999
                        : DateTime.now().difference(downAt).inMilliseconds;
                    if (moved <= 10.0 && heldMs < 380) {
                      if (_inspectedSavedPoint != null) {
                        setState(() => _inspectedSavedPoint = null);
                      }
                      snowState.clearInspectedPoint();
                      _openSkiFeatureSheet(scope, hit);
                    } else {
                      _skiHighlightReleaseTimer?.cancel();
                      _skiHighlightReleaseTimer = Timer(
                        const Duration(milliseconds: 120),
                        () {
                          if (mounted && !_skiSheetOpen) {
                            setState(() => _highlightedSkiHit = null);
                          }
                        },
                      );
                    }
                  },
                  onPointerCancel: (_) {
                    _trackPointerDownPos = null;
                    _trackPointerDownAt = null;
                    if (!_trackSheetOpen && _highlightedTrack != null) {
                      setState(() => _highlightedTrack = null);
                    }
                    _skiPointerDownPos = null;
                    _skiPointerDownAt = null;
                    if (!_skiSheetOpen && _highlightedSkiHit != null) {
                      setState(() => _highlightedSkiHit = null);
                    }
                  },
                  child: FlutterMap(
                mapController: _flutterMapController,
                options: MapOptions(
                  backgroundColor: Colors.transparent,
                  initialCenter: const LatLng(
                    IgnConfig.defaultLat,
                    IgnConfig.defaultLng,
                  ),
                  initialZoom: IgnConfig.defaultZoom,
                  minZoom: IgnConfig.minZoom,
                  maxZoom: IgnConfig.maxZoom,
                  onMapEvent: _handleMapEvent,
                  onTap: (_, latLng) {
                    final lastBubbleTap = _lastBubblePointerDown;
                    if (lastBubbleTap != null &&
                        DateTime.now().difference(lastBubbleTap) <
                            const Duration(milliseconds: 600)) {
                      return;
                    }
                    if (hasOpenBubble) {
                      if (_inspectedSavedPoint != null) {
                        setState(() => _inspectedSavedPoint = null);
                      }
                      snowState.clearInspectedPoint();
                      return;
                    }
                    if (!_trackSheetOpen && visibleTracks.isNotEmpty) {
                      final hitTrack = hitTestVisibleTrack(
                        tracks: visibleTracks,
                        camera: _flutterMapController.camera,
                        tapLatLng: latLng,
                      );
                      if (hitTrack != null) {
                        _openTrackInfoSheet(scope, hitTrack);
                        return;
                      }
                    }
                    if (!_skiSheetOpen &&
                        mapState.skiResortsLayer.isVisible &&
                        !_skiResortIndex.isEmpty &&
                        _flutterMapController.camera.zoom >=
                            SkiResortVectorLayer.minDetailZoom) {
                      final hit = _highlightedSkiHit ??
                          hitTestSkiFeature(
                            index: _skiResortIndex,
                            camera: _flutterMapController.camera,
                            tapLatLng: latLng,
                          );
                      if (hit != null) {
                        _openSkiFeatureSheet(scope, hit);
                      }
                    }
                  },
                  onLongPress: (_, latLng) {
                    CimeHaptics.selection();
                    if (_followUser || _inspectedSavedPoint != null) {
                      setState(() {
                        _followUser = false;
                        _inspectedSavedPoint = null;
                      });
                    }
                    _cameraAnimator.animateTo(
                      _cameraCenterForBottomQuarter(latLng),
                    );
                    snowState.inspectPoint(
                      lat: latLng.latitude,
                      lng: latLng.longitude,
                      zoom: _flutterMapController.camera.zoom.round(),
                    );
                  },
                  interactionOptions: InteractionOptions(
                    flags: mapState.northLocked
                        ? (InteractiveFlag.all & ~InteractiveFlag.rotate)
                        : InteractiveFlag.all,
                  ),
                ),
                children: <Widget>[
                  MapEmptyBackdrop(
                    activeLayer: mapState.baseLayer == LayerType.ortho &&
                            _orthoFullyOpaque
                        ? LayerType.ortho
                        : LayerType.planIgn,
                  ),
                  if (mapState.baseLayer != LayerType.ortho ||
                      !_orthoFullyOpaque)
                    TileLayer(
                      key: ValueKey<String>(
                        'plan_ign_${mapState.tileRefreshSeq}',
                      ),
                      tileProvider: _providerFor(scope, LayerType.planIgn),
                      maxNativeZoom: 17,
                      panBuffer: 0,
                      keepBuffer: 4,
                      tileDisplay: const TileDisplay.fadeIn(
                        duration: Duration(milliseconds: 100),
                      ),
                      evictErrorTileStrategy: EvictErrorTileStrategy.notVisible,
                    ),
                  RadialPropagationLayer(
                    visible: mapState.baseLayer == LayerType.ortho,
                    targetOpacity: 1.0,
                    onFullyOpaqueChanged: (opaque) {
                      if (!mounted || _orthoFullyOpaque == opaque) return;
                      WidgetsBinding.instance.addPostFrameCallback((_) {
                        if (mounted && _orthoFullyOpaque != opaque) {
                          setState(() => _orthoFullyOpaque = opaque);
                        }
                      });
                    },
                    child: TileLayer(
                      key: ValueKey<String>('ortho_${mapState.tileRefreshSeq}'),
                      tileProvider: _providerFor(scope, LayerType.ortho),
                      maxNativeZoom: 17,
                      panBuffer: 0,
                      keepBuffer: 3,
                      tileDisplay: const TileDisplay.fadeIn(
                        duration: Duration(milliseconds: 100),
                      ),
                      evictErrorTileStrategy: EvictErrorTileStrategy.notVisible,
                    ),
                  ),
                  Builder(
                    builder: (context) {
                      final zoomOk = MapCamera.of(context).zoom >= 11.0;
                      return RadialPropagationLayer(
                        visible: snowState.isVisible &&
                            snowDepthCurve != null &&
                            zoomOk,
                        targetOpacity: snowState.opacity,
                        child: snowDepthCurve == null
                            ? const SizedBox.shrink()
                            : TileLayer(
                                key: ValueKey<String>(
                                  'snow_depth_${mapState.tileRefreshSeq}',
                                ),
                                tileProvider: _snowProviderFor(scope),
                                minNativeZoom: DemTileService.minDemZoom,
                                maxNativeZoom: DemTileService.maxDemZoom,
                                panBuffer: 0,
                                keepBuffer: 2,
                                tileDisplay: const TileDisplay.fadeIn(
                                  duration: Duration(milliseconds: 120),
                                ),
                                evictErrorTileStrategy:
                                    EvictErrorTileStrategy.notVisible,
                              ),
                      );
                    },
                  ),
                  Builder(
                    builder: (context) {
                      final zoomOk = MapCamera.of(context).zoom >= 11.0;
                      return RadialPropagationLayer(
                        visible: snowState.isRiskVisible &&
                            snowState.currentBera != null &&
                            zoomOk,
                        targetOpacity: snowState.riskOpacity,
                        child: snowState.currentBera == null
                            ? const SizedBox.shrink()
                            : TileLayer(
                                key: ValueKey<String>(
                                  'risk_${snowState.currentBera?.massifId}_${snowState.currentBera?.riskMax}_${mapState.tileRefreshSeq}',
                                ),
                                tileProvider: _riskProviderFor(scope),
                                minNativeZoom: DemTileService.minDemZoom,
                                maxNativeZoom: DemTileService.maxDemZoom,
                                panBuffer: 0,
                                keepBuffer: 2,
                                tileDisplay: const TileDisplay.fadeIn(
                                  duration: Duration(milliseconds: 120),
                                ),
                                evictErrorTileStrategy:
                                    EvictErrorTileStrategy.notVisible,
                              ),
                      );
                    },
                  ),
                  Builder(
                    builder: (context) {
                      final zoomOk = MapCamera.of(context).zoom >= 11.0;
                      return RadialPropagationLayer(
                        visible: mapState.slopesLayer.isVisible && zoomOk,
                        targetOpacity: mapState.slopesLayer.opacity,
                        child: TileLayer(
                          key: ValueKey<String>(
                            'slopes_${mapState.tileRefreshSeq}',
                          ),
                          tileProvider: _providerFor(scope, LayerType.slopes),
                          minNativeZoom: 11,
                          maxNativeZoom: 16,
                          panBuffer: 0,
                          keepBuffer: 2,
                          tileDisplay: const TileDisplay.instantaneous(),
                          evictErrorTileStrategy:
                              EvictErrorTileStrategy.notVisible,
                        ),
                      );
                    },
                  ),
                  Builder(
                    builder: (context) {
                      final zoomOk = MapCamera.of(context).zoom >= 11.0;
                      return RadialPropagationLayer(
                        visible: mapState.winterRoutesLayer.isVisible && zoomOk,
                        targetOpacity: mapState.winterRoutesLayer.opacity,
                        child: TileLayer(
                          key: ValueKey<String>(
                            'winter_${mapState.tileRefreshSeq}',
                          ),
                          tileProvider:
                              _providerFor(scope, LayerType.winterRoutes),
                          minNativeZoom: 11,
                          maxNativeZoom: 16,
                          panBuffer: 0,
                          keepBuffer: 1,
                          tileDisplay: const TileDisplay.instantaneous(),
                          evictErrorTileStrategy:
                              EvictErrorTileStrategy.notVisible,
                        ),
                      );
                    },
                  ),
                  SkiResortVectorLayer(
                    visible: mapState.skiResortsLayer.isVisible,
                    opacity: mapState.skiResortsLayer.opacity,
                    index: _skiResortIndex,
                    highlightedHit: _highlightedSkiHit,
                  ),
                  SkiResortBubblesLayer(
                    visible: mapState.skiResortsLayer.isVisible,
                    maxZoomExclusive: SkiResortVectorLayer.minDetailZoom,
                    onResortSelected: (target) {
                      if (_followUser) {
                        setState(() => _followUser = false);
                      }
                      _cameraAnimator.animateTo(
                        target,
                        zoom: SkiResortVectorLayer.fullDetailZoom + 0.2,
                      );
                    },
                  ),
                  if (visibleTracks.isNotEmpty)
                    PolylineLayer(
                      polylines: <Polyline>[
                        for (final track in visibleTracks)
                          if (track.id != _highlightedTrack?.id) ...<Polyline>[
                            Polyline(
                              points: _latLngsForTrack(track.id, track.points),
                              color: track.isActivity
                                  ? AppColors.deepMidnightBlue
                                  : AppColors.electricCobalt,
                              strokeWidth: 5.5,
                            ),
                            Polyline(
                              points: _latLngsForTrack(track.id, track.points),
                              color: AppColors.pureWhite.withAlpha(235),
                              strokeWidth: 2.0,
                              pattern: StrokePattern.dashed(
                                segments: const <double>[5.0, 6.0],
                              ),
                            ),
                          ],
                      ],
                    ),
                  ElevatedTrackOverlay(highlightedTrack: _highlightedTrack),
                  if (visiblePoints.isNotEmpty)
                    MarkerLayer(
                      markers: <Marker>[
                        for (final pt in visiblePoints)
                          Marker(
                            point: LatLng(
                              pt.points.first.lat,
                              pt.points.first.lng,
                            ),
                            width: 146,
                            height: 44,
                            alignment: Alignment.topCenter,
                            rotate: true,
                            child: _SavedPointMarker(
                              key: ValueKey<String>('pt_marker_${pt.id}'),
                              label: pt.name,
                              isMorphedToBubble:
                                  _inspectedSavedPoint?.id == pt.id,
                              onTap: () => _inspectSavedPoint(context, pt),
                            ),
                          ),
                      ],
                    ),
                  if (livePoints.length >= 2)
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
                  if (currentPos != null)
                    MarkerLayer(
                      markers: <Marker>[
                        Marker(
                          point: LatLng(currentPos.lat, currentPos.lng),
                          width: 44,
                          height: 44,
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: () {
                              CimeHaptics.selection();
                              if (_inspectedSavedPoint != null) {
                                setState(() => _inspectedSavedPoint = null);
                              }
                              unawaited(
                                snowState.inspectPoint(
                                  lat: currentPos.lat,
                                  lng: currentPos.lng,
                                  zoom: _flutterMapController.camera.zoom
                                      .round()
                                      .clamp(12, 15),
                                ),
                              );
                            },
                            child: const UserLocationMarker(),
                          ),
                        ),
                      ],
                    ),
                  if (bubbleAnchor != null)
                    MarkerLayer(
                      markers: <Marker>[
                        Marker(
                          point: bubbleAnchor,
                          width: SnowPointBubble.markerWidth,
                          height: SnowPointBubble.markerHeight,
                          rotate: true,
                          child: Listener(
                            behavior: HitTestBehavior.translucent,
                            onPointerDown: (_) =>
                                _lastBubblePointerDown = DateTime.now(),
                            onPointerUp: (_) =>
                                _lastBubblePointerDown = DateTime.now(),
                            child: SnowPointBubble(
                            key: const ValueKey<String>('snow_point_bubble'),
                            estimate: inspectedSnow,
                            loadingLocation: pendingSnowLoc,
                            isDepthLoading: snowState.isInspectedDepthLoading,
                            showAnchorDot: currentPos == null ||
                                (bubbleAnchor.latitude - currentPos.lat).abs() >
                                    1e-5 ||
                                (bubbleAnchor.longitude - currentPos.lng)
                                        .abs() >
                                    1e-5,
                            pointTitle: _inspectedSavedPoint?.name,
                            onOpenAnalysis: inspectedSnow != null
                                ? () => _openInspectedSnowAnalysis(
                                      context,
                                      inspectedSnow,
                                    )
                                : null,
                            onOpenRiskEvaluation: inspectedSnow != null
                                ? () => RiskEvaluationPage.push(
                                      context,
                                      estimate: inspectedSnow,
                                    )
                                : null,
                            onOpenInCarnet: _inspectedSavedPoint != null
                                ? () {
                                    final saved = _inspectedSavedPoint;
                                    if (saved == null) return;
                                    _openSavedPointInCarnet(
                                      context,
                                      saved,
                                      inspectedSnow,
                                    );
                                  }
                                : null,
                            onSavePoint: inspectedSnow != null &&
                                    _inspectedSavedPoint == null
                                ? () => _saveInspectedPoint(
                                      context,
                                      inspectedSnow.lat,
                                      inspectedSnow.lng,
                                    )
                                : null,
                            onDismiss: () {
                              if (_inspectedSavedPoint != null) {
                                setState(() => _inspectedSavedPoint = null);
                              }
                              snowState.clearInspectedPoint();
                            },
                          ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                ),
              ),
              SafeArea(
                maintainBottomViewPadding: true,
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
                            key: const ValueKey<String>('map_search_bar_slot'),
                            alignment: Alignment.topRight,
                            child: MapSearchBar(
                              localTracks: scope.trackController.tracks,
                              isActive: searchActive,
                              onActiveChanged: nav.setSearchActive,
                              onPlaceSelected: _flyToPlace,
                              onPlaceSave: _saveSearchedPlace,
                              onPlaceRemove: _removeSearchedPlace,
                            ),
                          ),
                          Align(
                            alignment: Alignment.bottomLeft,
                            child: IgnorePointer(
                              child: Text(
                                mapState.skiResortsLayer.isVisible
                                    ? '${IgnConfig.attribution} · © OpenStreetMap'
                                    : IgnConfig.attribution,
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w500,
                                  color: AppColors.inkBlack.withAlpha(0x99),
                                ),
                              ),
                            ),
                          ),
                          Align(
                            key: const ValueKey<String>('map_controls_slot'),
                            alignment: Alignment.topRight,
                            child: Padding(
                              padding: const EdgeInsets.only(top: 68),
                              child: RepaintBoundary(
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: <Widget>[
                                    if (!mapState.northLocked) ...<Widget>[
                                      MapControlButton(
                                        icon: Icons.navigation_rounded,
                                        isActive: _compassFollow,
                                        onTap: () =>
                                            _toggleCompassFollow(context),
                                      ),
                                      const SizedBox(height: 10),
                                    ],
                                    MapControlButton(
                                      icon: Icons.my_location_rounded,
                                      isActive: _followUser,
                                      onTap: () => _toggleFollowGps(context),
                                    ),
                                    const SizedBox(height: 10),
                                    MapControlButton(
                                      icon: Icons.explore_rounded,
                                      isActive: false,
                                      onTap: () {
                                        final pos = mapState.currentPosition;
                                        final fallback =
                                            _flutterMapController.camera.center;
                                        PuffCompassPage.push(
                                          context,
                                          originLat:
                                              pos?.lat ?? fallback.latitude,
                                          originLng:
                                              pos?.lng ?? fallback.longitude,
                                          originTitle: 'Ma position',
                                          followLiveGps: true,
                                        );
                                      },
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          if (mapState.skiResortsLayer.isVisible &&
                              _skiResortsLoading)
                            Align(
                              alignment: Alignment.topCenter,
                              child: Padding(
                                padding: const EdgeInsets.only(top: 12),
                                child: Builder(
                                  builder: (ctx) {
                                    final dark = Theme.of(ctx).brightness ==
                                        Brightness.dark;
                                    return Container(
                                      width: 40,
                                      height: 40,
                                      alignment: Alignment.center,
                                      decoration: BoxDecoration(
                                        color: dark
                                            ? AppColors.darkPillIdle
                                            : AppColors.pillIdleLight,
                                        shape: BoxShape.circle,
                                      ),
                                      child: CimeLoader(
                                        size: 20,
                                        color: AppColors.primaryText(dark),
                                      ),
                                    );
                                  },
                                ),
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

/// Marqueur carte qui surgit de la terre et se morphose dans la bulle au clic.
final class _SavedPointMarker extends StatefulWidget {
  const _SavedPointMarker({
    super.key,
    required this.label,
    required this.isMorphedToBubble,
    required this.onTap,
  });

  final String label;
  final bool isMorphedToBubble;
  final VoidCallback onTap;

  @override
  State<_SavedPointMarker> createState() => _SavedPointMarkerState();
}

final class _SavedPointMarkerState extends State<_SavedPointMarker>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _rise;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 520),
    )..forward();
    _rise = CurvedAnimation(
      parent: _controller,
      curve: AppAnimations.appleCurve,
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: widget.isMorphedToBubble ? null : widget.onTap,
      behavior: HitTestBehavior.opaque,
      child: TweenAnimationBuilder<double>(
        tween: Tween<double>(end: widget.isMorphedToBubble ? 1.0 : 0.0),
        duration: const Duration(milliseconds: 280),
        curve: AppAnimations.appleCurve,
        builder: (context, morph, _) {
          final morphOpacity = (1.0 - morph * 1.35).clamp(0.0, 1.0);
          final morphScaleX = 1.0 + morph * 0.55;
          final morphScaleY = (1.0 - morph * 0.45).clamp(0.4, 1.0);
          final morphLiftY = -morph * 16.0;

          return AnimatedBuilder(
            animation: _rise,
            builder: (context, _) {
              final t = _rise.value.clamp(0.0, 1.0);
              final pinScale = (t * 1.15).clamp(0.0, 1.0);
              final pinLiftY = (1.0 - t) * 14.0;
              final rippleT = (t / 0.85).clamp(0.0, 1.0);
              final rippleOpacity = (1.0 - rippleT) * 0.55 * morphOpacity;

              return Stack(
                alignment: Alignment.bottomCenter,
                clipBehavior: Clip.none,
                children: <Widget>[
                  if (rippleOpacity > 0.01)
                    Positioned(
                      bottom: -6,
                      child: Opacity(
                        opacity: rippleOpacity,
                        child: Transform.scale(
                          scale: 0.4 + rippleT * 1.9,
                          child: Container(
                            width: 16,
                            height: 16,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: AppColors.electricCobalt,
                                width: 1.6,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  Opacity(
                    opacity: morphOpacity,
                    child: Transform.translate(
                      offset: Offset(0, pinLiftY + morphLiftY),
                      child: Transform(
                        alignment: Alignment.bottomCenter,
                        transform: Matrix4.diagonal3Values(
                          pinScale * morphScaleX,
                          pinScale * morphScaleY,
                          1.0,
                        ),
                        child: SavedPointPin(label: widget.label),
                      ),
                    ),
                  ),
                ],
              );
            },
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
      curve: AppAnimations.appleCurve,
      onEnd: () {
        if (!widget.visible && mounted) {
          setState(() => _mountedLayer = false);
        }
      },
      child: widget.child,
    );
  }
}

final class _CachedTrackPoints {
  const _CachedTrackPoints({
    required this.length,
    required this.lastLat,
    required this.lastLng,
    required this.latLngs,
  });

  final int length;
  final double? lastLat;
  final double? lastLng;
  final List<LatLng> latLngs;
}
