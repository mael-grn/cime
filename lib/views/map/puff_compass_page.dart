// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:cime/controllers/app_scope.dart';
import 'package:cime/core/config/app_tutorials.dart';
import 'package:cime/core/theme/app_colors.dart';
import 'package:cime/dialogs/tutorial_overlay.dart';
import 'package:cime/enums/snow_quality.dart';
import 'package:cime/models/bera_bulletin.dart';
import 'package:cime/models/elevation_point.dart';
import 'package:cime/models/snow_lookup_table.dart';
import 'package:cime/models/snow_profile.dart';
import 'package:cime/utils/avalanche_risk_utils.dart';
import 'package:cime/utils/cime_haptics.dart';
import 'package:cime/utils/geo_utils.dart';
import 'package:cime/widgets/generic/cime_loader.dart';
import 'package:cime/widgets/generic/cime_pill_button.dart';
import 'package:cime/widgets/specific/snow/puff_snow_wave_backdrop.dart';

typedef _TerrainSample = ({
  double elevationM,
  double slopeDeg,
  double aspectDeg,
});

typedef _ZoneHit = ({
  double startDistM,
  double spanM,
  SnowQuality quality,
  int highRiskLevel,
});

/// Boussole à puff minimaliste plein écran :
/// - Une forme organique bruitée Material 3 Expressive qui indique la direction
///   et la taille de la zone de neige, et se déplace en haut lorsqu'un
///   changement est détecté à moins de 5 km
/// - Texte centré unique + bouton fermer.
final class PuffCompassPage extends StatefulWidget {
  const PuffCompassPage({
    super.key,
    required this.originLat,
    required this.originLng,
    required this.originTitle,
    this.followLiveGps = false,
  });

  final double originLat;
  final double originLng;
  final String originTitle;
  final bool followLiveGps;

  static Future<void> push(
    BuildContext context, {
    required double originLat,
    required double originLng,
    required String originTitle,
    bool followLiveGps = false,
  }) {
    return Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => PuffCompassPage(
          originLat: originLat,
          originLng: originLng,
          originTitle: originTitle,
          followLiveGps: followLiveGps,
        ),
      ),
    );
  }

  @override
  State<PuffCompassPage> createState() => _PuffCompassPageState();
}

final class _PuffCompassPageState extends State<PuffCompassPage> {
  static const double _maxRangeM = 5000.0;
  static const List<double> _scanDistancesM = <double>[
    100,
    200,
    350,
    500,
    700,
    950,
    1250,
    1600,
    2000,
    2500,
    3000,
    3600,
    4300,
    5000,
  ];
  static const List<double> _guideScanDistancesM = <double>[
    400,
    1100,
    2200,
    3500,
    5000,
  ];
  static const List<double> _guideBearingsDeg = <double>[
    0,
    45,
    90,
    135,
    180,
    225,
    270,
    315,
  ];

  late double _originLat;
  late double _originLng;

  StreamSubscription<double>? _compassSub;
  StreamSubscription<ElevationPoint>? _gpsSub;
  Timer? _sampleDebounce;

  SnowLookupTable? _lookupTable;
  BeraBulletin? _bera;
  int _dangerousAspectMask = 0;
  bool _isLoading = true;
  bool _hasInit = false;

  double _unwrappedHeadingDeg = 0.0;
  double _detectedDistanceM = _maxRangeM;
  double _detectedZoneSpanM = 0.0;
  bool _foundDifferentZone = false;
  int _highRiskLevel = 0;
  SnowQuality? _detectedQuality;
  SnowQuality? _lastHapticQuality;

  // Direction & taille de la zone différente la plus proche autour du point
  // d'origine (pour guider la forme quand l'axe courant n'a pas de changement).
  double? _nearestAroundBearingDeg;
  double _nearestAroundSpanM = 0.0;
  SnowQuality? _nearestAroundQuality;

  int _sampleSeq = 0;
  final Map<String, _TerrainSample> _terrainCache = <String, _TerrainSample>{};

  double get _normalizedHeadingDeg =>
      ((_unwrappedHeadingDeg % 360.0) + 360.0) % 360.0;

  double _normalizeZoneSpan(double spanM) =>
      ((spanM - 150.0) / 3200.0).clamp(0.0, 1.0);

  double? get _guideRelativeAngleRad {
    final targetBearing = _nearestAroundBearingDeg;
    if (targetBearing == null) return null;
    final diffDeg =
        ((targetBearing - _normalizedHeadingDeg + 540.0) % 360.0) - 180.0;
    return diffDeg * math.pi / 180.0;
  }

  @override
  void initState() {
    super.initState();
    _originLat = widget.originLat;
    _originLng = widget.originLng;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_hasInit) return;
    _hasInit = true;
    // Ouvre la page instantanément avec le loader centré, puis lance les
    // chargements une fois la transition de route terminée (zéro freeze).
    final routeAnim = ModalRoute.of(context)?.animation;
    if (routeAnim != null && !routeAnim.isCompleted) {
      void onStatus(AnimationStatus status) {
        if (status == AnimationStatus.completed) {
          routeAnim.removeStatusListener(onStatus);
          if (mounted) _beginAfterTransition();
        }
      }

      routeAnim.addStatusListener(onStatus);
    } else {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _beginAfterTransition();
      });
    }
  }

  void _beginAfterTransition() {
    final scope = AppScope.of(context);
    _startCompass(scope);
    if (widget.followLiveGps) {
      _startGpsFollow(scope);
    }
    unawaited(_loadSectorTable(scope));
    unawaited(
      TutorialOverlay.showIfNeeded(
        context,
        tutorialId: AppTutorials.puffCompassId,
        steps: AppTutorials.puffCompassSteps,
      ),
    );
  }

  void _startCompass(AppScope scope) {
    _compassSub =
        scope.compassService.headingStream(minDeltaDegrees: 1.0).listen(
      (heading) {
        if (!mounted) return;
        final currentNorm = _normalizedHeadingDeg;
        final delta = ((heading - currentNorm + 540.0) % 360.0) - 180.0;
        setState(() => _unwrappedHeadingDeg += delta);
        _scheduleScan(immediate: false);
      },
    );
  }

  void _startGpsFollow(AppScope scope) {
    final currentPos = scope.mapController.currentPosition;
    if (currentPos != null) {
      _originLat = currentPos.lat;
      _originLng = currentPos.lng;
    }
    _gpsSub = scope.gpsService
        .watchPosition(scope.trackController.accuracyMode)
        .listen(
      (pos) {
        if (!mounted) return;
        final moved = GeoUtils.distanceMeters(
          _originLat,
          _originLng,
          pos.lat,
          pos.lng,
        );
        if (moved < 20.0) return;
        setState(() {
          _originLat = pos.lat;
          _originLng = pos.lng;
        });
        _scheduleScan(immediate: false);
        unawaited(_refreshNearestAround(scope));
      },
      onError: (_) {},
    );
  }

  Future<void> _loadSectorTable(AppScope scope) async {
    unawaited(_loadBera(scope));
    final table = await scope.snowController.loadSectorLookupTable(
      lat: _originLat,
      lng: _originLng,
    );
    if (!mounted) return;
    setState(() => _lookupTable = table);
    if (table == null) {
      setState(() => _isLoading = false);
      return;
    }
    await _scanNearestDifferentSnow();
    unawaited(_refreshNearestAround(scope));
  }

  Future<void> _loadBera(AppScope scope) async {
    final bera = await scope.snowController.fetchBeraForLocation(
      lat: _originLat,
      lng: _originLng,
    );
    if (!mounted || bera == null) return;
    setState(() {
      _bera = bera;
      _dangerousAspectMask = AvalancheRiskUtils.dangerousAspectMask(
        bera.dangerousAspects,
      );
    });
    if (_lookupTable != null) {
      _scheduleScan(immediate: true);
    }
  }

  /// Retourne 5 ou 4 si le relief + BERA indiquent un risque 4+, sinon 0.
  int _terrainHighRiskLevel(_TerrainSample terrain) {
    final bera = _bera;
    if (bera == null || bera.riskMax <= 0) return 0;
    final beraRisk = bera.riskForElevation(terrain.elevationM);
    final localLevel = AvalancheRiskUtils.riskLevel(
      beraRisk: beraRisk,
      slopeDeg: terrain.slopeDeg,
      aspectDeg: terrain.aspectDeg,
      dangerousMask: _dangerousAspectMask,
    );
    if (beraRisk >= 5 && terrain.slopeDeg >= 25.0) return 5;
    if ((beraRisk >= 4 && terrain.slopeDeg >= 25.0) || localLevel >= 4) {
      return beraRisk >= 5 ? 5 : 4;
    }
    return 0;
  }

  void _scheduleScan({required bool immediate}) {
    _sampleDebounce?.cancel();
    if (immediate) {
      unawaited(_scanNearestDifferentSnow());
      return;
    }
    _sampleDebounce = Timer(const Duration(milliseconds: 120), () {
      unawaited(_scanNearestDifferentSnow());
    });
  }

  SnowQuality _effectiveQuality(SnowProfile profile, SnowLookupTable table) {
    if (profile.depthCm < table.bareSnowThresholdCm) {
      return SnowQuality.bare;
    }
    return profile.quality;
  }

  Future<_TerrainSample?> _sampleTerrainCached(
    AppScope scope,
    double lat,
    double lng,
  ) async {
    final key = '${(lat * 2000).round()}_${(lng * 2000).round()}';
    final cached = _terrainCache[key];
    if (cached != null) return cached;

    final forceOffline =
        scope.snowController.hasOfflineOutingAt(_originLat, _originLng);
    final sampled = await scope.snowController.sampleTerrainPoint(
      lat: lat,
      lng: lng,
      forceOfflineOnly: forceOffline ? true : null,
    );
    if (sampled != null) {
      if (_terrainCache.length >= 400) {
        _terrainCache.remove(_terrainCache.keys.first);
      }
      _terrainCache[key] = sampled;
    }
    return sampled;
  }

  /// Balaye un rayon dans la direction [bearing] jusqu'à 5 km pour trouver la
  /// zone la plus proche de qualité différente ET mesurer son étendue (`spanM`).
  Future<_ZoneHit?> _scanRay({
    required AppScope scope,
    required SnowLookupTable table,
    required SnowQuality originQuality,
    required double bearing,
    List<double> distances = _scanDistancesM,
    int? guardSeq,
  }) async {
    double? startDist;
    double endDist = _maxRangeM;
    SnowQuality? matchedQuality;
    var rayHighRiskLevel = 0;
    var prevDist = 0.0;

    for (final dist in distances) {
      final pt = GeoUtils.destinationPoint(
        lat: _originLat,
        lng: _originLng,
        bearingDeg: bearing,
        distanceMeters: dist,
      );
      final terrain = await _sampleTerrainCached(scope, pt.lat, pt.lng);
      if (!mounted || (guardSeq != null && guardSeq != _sampleSeq)) {
        return null;
      }
      if (terrain == null) {
        prevDist = dist;
        continue;
      }

      rayHighRiskLevel = math.max(
        rayHighRiskLevel,
        _terrainHighRiskLevel(terrain),
      );

      final profile = table.lookup(
        elevationM: terrain.elevationM,
        slopeDeg: terrain.slopeDeg,
        aspectDeg: terrain.aspectDeg,
      );
      final quality = _effectiveQuality(profile, table);

      if (matchedQuality == null) {
        if (quality != originQuality) {
          matchedQuality = quality;
          startDist = dist;
          endDist = dist;

          // Affinage au point milieu pour une distance d'entrée précise.
          if (dist - prevDist >= 150.0) {
            final midDist = (prevDist + dist) * 0.5;
            final midPt = GeoUtils.destinationPoint(
              lat: _originLat,
              lng: _originLng,
              bearingDeg: bearing,
              distanceMeters: midDist,
            );
            final midTerrain = await _sampleTerrainCached(
              scope,
              midPt.lat,
              midPt.lng,
            );
            if (!mounted || (guardSeq != null && guardSeq != _sampleSeq)) {
              return null;
            }
            if (midTerrain != null) {
              rayHighRiskLevel = math.max(
                rayHighRiskLevel,
                _terrainHighRiskLevel(midTerrain),
              );
              final midProfile = table.lookup(
                elevationM: midTerrain.elevationM,
                slopeDeg: midTerrain.slopeDeg,
                aspectDeg: midTerrain.aspectDeg,
              );
              if (_effectiveQuality(midProfile, table) == matchedQuality) {
                startDist = midDist;
              }
            }
          }
        }
      } else {
        // Mesure l'étendue continue de cette zone dans l'axe de visée.
        if (quality == matchedQuality) {
          endDist = dist;
        } else {
          break;
        }
      }

      prevDist = dist;
    }

    if (matchedQuality == null || startDist == null) {
      if (rayHighRiskLevel < 4) return null;
      return (
        startDistM: _maxRangeM,
        spanM: 0.0,
        quality: originQuality,
        highRiskLevel: rayHighRiskLevel,
      );
    }
    final spanM = math.max(200.0, endDist - startDist + 200.0);
    return (
      startDistM: startDist,
      spanM: spanM,
      quality: matchedQuality,
      highRiskLevel: rayHighRiskLevel,
    );
  }

  /// Balaye 8 directions autour de l'origine pour connaître la zone différente
  /// la plus proche et orienter la forme quand aucune zone n'est devant soi.
  Future<void> _refreshNearestAround(AppScope scope) async {
    final table = _lookupTable;
    if (!mounted || table == null) return;
    final originTerrain = await _sampleTerrainCached(
      scope,
      _originLat,
      _originLng,
    );
    if (!mounted || originTerrain == null) return;

    final originProfile = table.lookup(
      elevationM: originTerrain.elevationM,
      slopeDeg: originTerrain.slopeDeg,
      aspectDeg: originTerrain.aspectDeg,
    );
    final originQuality = _effectiveQuality(originProfile, table);

    double? bestBearing;
    _ZoneHit? bestHit;
    for (final b in _guideBearingsDeg) {
      final hit = await _scanRay(
        scope: scope,
        table: table,
        originQuality: originQuality,
        bearing: b,
        distances: _guideScanDistancesM,
      );
      if (!mounted) return;
      if (hit != null &&
          hit.spanM > 0.0 &&
          (bestHit == null || hit.startDistM < bestHit.startDistM)) {
        bestHit = hit;
        bestBearing = b;
      }
    }

    if (!mounted) return;
    setState(() {
      _nearestAroundBearingDeg = bestBearing;
      _nearestAroundSpanM = bestHit?.spanM ?? 0.0;
      _nearestAroundQuality = bestHit?.quality;
    });
  }

  Future<void> _scanNearestDifferentSnow() async {
    final table = _lookupTable;
    if (!mounted || table == null) return;
    final reqId = ++_sampleSeq;
    final scope = AppScope.of(context);
    final bearing = _normalizedHeadingDeg;

    final originTerrain = await _sampleTerrainCached(
      scope,
      _originLat,
      _originLng,
    );
    if (!mounted || reqId != _sampleSeq) return;
    if (originTerrain == null) {
      setState(() {
        _isLoading = false;
        _foundDifferentZone = false;
        _detectedQuality = null;
      });
      return;
    }

    final originProfile = table.lookup(
      elevationM: originTerrain.elevationM,
      slopeDeg: originTerrain.slopeDeg,
      aspectDeg: originTerrain.aspectDeg,
    );
    final originQuality = _effectiveQuality(originProfile, table);

    final hit = await _scanRay(
      scope: scope,
      table: table,
      originQuality: originQuality,
      bearing: bearing,
      guardSeq: reqId,
    );
    if (!mounted || reqId != _sampleSeq) return;

    final hasZoneDiff = hit != null && hit.spanM > 0.0;
    final nextQuality = hasZoneDiff ? hit.quality : null;
    final nextRiskLevel = hit?.highRiskLevel ?? 0;
    if (nextRiskLevel >= 4 && _highRiskLevel < 4 && !_isLoading) {
      CimeHaptics.medium();
    } else if (_lastHapticQuality != nextQuality && !_isLoading) {
      CimeHaptics.selection();
    }
    _lastHapticQuality = nextQuality;

    setState(() {
      _isLoading = false;
      _foundDifferentZone = hasZoneDiff;
      _highRiskLevel = nextRiskLevel;
      _detectedDistanceM = hasZoneDiff ? hit.startDistM : _maxRangeM;
      _detectedZoneSpanM = hasZoneDiff ? hit.spanM : 0.0;
      _detectedQuality = nextQuality;
    });
  }

  void _onHorizontalDragUpdate(DragUpdateDetails details) {
    setState(() => _unwrappedHeadingDeg += details.delta.dx * 0.45);
    _scheduleScan(immediate: false);
  }

  String _formatDistance(double meters) {
    if (meters < 1000.0) {
      return '${(meters / 50.0).round() * 50} m';
    }
    return '${(meters / 1000.0).toStringAsFixed(1)} km';
  }

  @override
  void dispose() {
    _sampleDebounce?.cancel();
    _compassSub?.cancel();
    _gpsSub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryText = AppColors.primaryText(isDark);
    final secondaryText = primaryText.withAlpha(0xB8);

    final activeQuality =
        _foundDifferentZone ? _detectedQuality : _nearestAroundQuality;
    final activeSpanM =
        _foundDifferentZone ? _detectedZoneSpanM : _nearestAroundSpanM;

    return Scaffold(
      backgroundColor: AppColors.scaffoldBg(isDark),
      body: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onHorizontalDragUpdate: _onHorizontalDragUpdate,
        onHorizontalDragEnd: (_) => _scheduleScan(immediate: true),
        child: Stack(
          children: <Widget>[
            if (!_isLoading)
              Positioned.fill(
                child: PuffSnowWaveBackdrop(
                  quality: activeQuality,
                  hasChange: _foundDifferentZone,
                  isHighRisk: _highRiskLevel >= 4,
                  isLoading: false,
                  zoneSize: _normalizeZoneSpan(activeSpanM),
                  guideRelativeAngleRad: _guideRelativeAngleRad,
                ),
              ),
            Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 28),
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 300),
                  switchInCurve: Curves.easeOutCubic,
                  switchOutCurve: Curves.easeInCubic,
                  transitionBuilder: (child, animation) {
                    return FadeTransition(
                      opacity: animation,
                      child: ScaleTransition(
                        scale: Tween<double>(begin: 0.94, end: 1.0)
                            .animate(animation),
                        child: child,
                      ),
                    );
                  },
                  child: _buildCenterContent(
                    primaryText: primaryText,
                    secondaryText: secondaryText,
                    quality: _detectedQuality,
                  ),
                ),
              ),
            ),
            SafeArea(
              child: Align(
                alignment: Alignment.bottomCenter,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      AnimatedSwitcher(
                        duration: const Duration(milliseconds: 260),
                        switchInCurve: Curves.easeOutCubic,
                        switchOutCurve: Curves.easeInCubic,
                        child: !_isLoading && _highRiskLevel >= 4
                            ? Padding(
                                key: ValueKey<int>(_highRiskLevel),
                                padding: const EdgeInsets.only(bottom: 18),
                                child: _HighRiskWarningText(
                                  riskLevel: _highRiskLevel,
                                ),
                              )
                            : const SizedBox.shrink(),
                      ),
                      CimePillButton(
                        height: 56,
                        onPressed: () {
                          CimeHaptics.selection();
                          Navigator.of(context).pop();
                        },
                        child: const Text(
                          'Fermer',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                            color: AppColors.pureWhite,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCenterContent({
    required Color primaryText,
    required Color secondaryText,
    required SnowQuality? quality,
  }) {
    if (_isLoading) {
      return CimeLoader(
        key: const ValueKey<String>('puff_loading'),
        size: 38,
        color: primaryText,
      );
    }

    if (!_foundDifferentZone || quality == null) {
      return Text(
        'Aucun changement de neige\nà moins de 5 km',
        key: const ValueKey<String>('puff_no_change'),
        textAlign: TextAlign.center,
        style: TextStyle(
          fontSize: 30,
          height: 1.18,
          fontWeight: FontWeight.w600,
          letterSpacing: -0.8,
          color: primaryText,
        ),
      );
    }

    final distLabel = _formatDistance(_detectedDistanceM);
    return Column(
      key: ValueKey<String>('puff_${quality.name}_$distLabel'),
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(
          quality.label,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 42,
            height: 1.08,
            fontWeight: FontWeight.w600,
            letterSpacing: -1.2,
            color: primaryText,
          ),
        ),
        const SizedBox(height: 12),
        Text(
          distLabel,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 26,
            height: 1.1,
            fontWeight: FontWeight.w500,
            letterSpacing: -0.6,
            color: secondaryText,
          ),
        ),
      ],
    );
  }
}

/// Avertissement rouge épuré en bas d'écran (sans pilule) affiché uniquement si
/// la direction visée croise une zone à risque d'avalanche 4 ou 5.
final class _HighRiskWarningText extends StatelessWidget {
  const _HighRiskWarningText({
    required this.riskLevel,
  });

  final int riskLevel;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final warningColor = isDark ? AppColors.dangerRedTop : AppColors.dangerRed;

    return Row(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: <Widget>[
        Icon(
          Icons.warning_amber_rounded,
          size: 18,
          color: warningColor,
        ),
        const SizedBox(width: 8),
        Flexible(
          child: Text(
            'Risque avalanche $riskLevel dans la direction',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 14.5,
              fontWeight: FontWeight.w600,
              color: warningColor,
            ),
          ),
        ),
      ],
    );
  }
}
