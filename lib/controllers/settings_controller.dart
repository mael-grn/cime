// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'dart:async';
import 'dart:convert';
import 'package:material_ui/material_ui.dart';
import 'package:cime/enums/app_color_palette.dart';
import 'package:cime/enums/coordinate_format.dart';
import 'package:cime/enums/gps_accuracy_mode.dart';
import 'package:cime/enums/layer_type.dart';
import 'package:cime/enums/unit_system.dart';
import 'package:cime/models/snow_algorithm_config.dart';
import 'package:cime/services/bug_report_service.dart';
import 'package:cime/services/settings_store.dart';
import 'package:cime/utils/cime_haptics.dart';
import 'package:cime/utils/geo_utils.dart';

/// Contrôleur central des préférences utilisateur, persistées dans `cime_user.db`
/// via [SettingsStore] (strictement isolé des sorties hors-ligne et des épingles).
final class SettingsController extends ChangeNotifier {
  SettingsController({SettingsStore? store}) : _store = store ?? SettingsStore();

  final SettingsStore _store;

  static const List<int> cacheLimitOptionsMb = <int>[150, 300, 500, 1024];

  UnitSystem _unitSystem = UnitSystem.metric;
  CoordinateFormat _coordinateFormat = CoordinateFormat.decimalDegrees;
  bool _hapticsEnabled = true;
  bool _shakeToReportEnabled = true;
  bool _autoPauseEnabled = true;
  bool _avalancheAlertsEnabled = false;
  bool _avalanchePisteExclusionEnabled = true;
  bool _speedHapticsEnabled = false;
  bool _gForceHapticsEnabled = false;
  double _gForceMaxG = 2.5;
  int _speedHapticLowKmh = 15;
  int _speedHapticMidKmh = 35;
  int _speedHapticHighKmh = 55;
  LayerType _defaultBaseLayer = LayerType.planIgn;
  double _defaultSlopesOpacity = 0.55;
  bool _northLockByDefault = false;
  int _cacheLimitMb = 300;
  ThemeMode _savedThemeMode = ThemeMode.system;
  AppColorPalette _savedColorPalette = AppColorPalette.glacier;
  GpsAccuracyMode _savedAccuracyMode = GpsAccuracyMode.balanced;
  SnowAlgorithmConfig _snowAlgorithmConfig = SnowAlgorithmConfig.defaults;
  final Set<String> _seenTutorialIds = <String>{};

  UnitSystem get unitSystem => _unitSystem;
  CoordinateFormat get coordinateFormat => _coordinateFormat;
  bool get hapticsEnabled => _hapticsEnabled;
  bool get shakeToReportEnabled => _shakeToReportEnabled;
  bool get autoPauseEnabled => _autoPauseEnabled;
  bool get avalancheAlertsEnabled => _avalancheAlertsEnabled;
  bool get avalanchePisteExclusionEnabled => _avalanchePisteExclusionEnabled;
  bool get speedHapticsEnabled => _speedHapticsEnabled;
  bool get gForceHapticsEnabled => _gForceHapticsEnabled;
  double get gForceMaxG => _gForceMaxG;
  int get speedHapticLowKmh => _speedHapticLowKmh;
  int get speedHapticMidKmh => _speedHapticMidKmh;
  int get speedHapticHighKmh => _speedHapticHighKmh;
  LayerType get defaultBaseLayer => _defaultBaseLayer;
  double get defaultSlopesOpacity => _defaultSlopesOpacity;
  bool get northLockByDefault => _northLockByDefault;
  int get cacheLimitMb => _cacheLimitMb;
  ThemeMode get savedThemeMode => _savedThemeMode;
  AppColorPalette get savedColorPalette => _savedColorPalette;
  GpsAccuracyMode get savedAccuracyMode => _savedAccuracyMode;
  SnowAlgorithmConfig get snowAlgorithmConfig => _snowAlgorithmConfig;
  Set<String> get seenTutorialIds => Set<String>.unmodifiable(_seenTutorialIds);

  bool hasSeenTutorial(String tutorialId) =>
      _seenTutorialIds.contains(tutorialId);

  void triggerHaptic() => CimeHaptics.selection();

  Future<void> load() async {
    final map = await _store.loadAll();
    if (map.isEmpty) return;

    _unitSystem = _enumByName(
      UnitSystem.values,
      map['unitSystem'],
      UnitSystem.metric,
    );
    _coordinateFormat = _enumByName(
      CoordinateFormat.values,
      map['coordinateFormat'],
      CoordinateFormat.decimalDegrees,
    );
    _hapticsEnabled = _parseBool(map['hapticsEnabled'], true);
    _shakeToReportEnabled = _parseBool(map['shakeToReportEnabled'], true);
    _autoPauseEnabled = _parseBool(map['autoPauseEnabled'], true);
    _avalancheAlertsEnabled = _parseBool(map['avalancheAlertsEnabled'], false);
    _avalanchePisteExclusionEnabled =
        _parseBool(map['avalanchePisteExclusionEnabled'], true);
    _speedHapticsEnabled = _parseBool(map['speedHapticsEnabled'], false);
    _gForceHapticsEnabled = _parseBool(map['gForceHapticsEnabled'], false);
    if (_gForceHapticsEnabled) _speedHapticsEnabled = false;
    _gForceMaxG =
        (double.tryParse(map['gForceMaxG'] ?? '') ?? 2.5).clamp(1.5, 4.0);
    _speedHapticLowKmh =
        (int.tryParse(map['speedHapticLowKmh'] ?? '') ?? 15).clamp(5, 45);
    _speedHapticMidKmh =
        (int.tryParse(map['speedHapticMidKmh'] ?? '') ?? 35)
            .clamp(_speedHapticLowKmh + 5, 75);
    _speedHapticHighKmh =
        (int.tryParse(map['speedHapticHighKmh'] ?? '') ?? 55)
            .clamp(_speedHapticMidKmh + 5, 110);
    final parsedLayer = _enumByName(
      LayerType.values,
      map['defaultBaseLayer'],
      LayerType.planIgn,
    );
    _defaultBaseLayer = parsedLayer.isOverlay ? LayerType.planIgn : parsedLayer;
    _defaultSlopesOpacity =
        (double.tryParse(map['defaultSlopesOpacity'] ?? '') ?? 0.55)
            .clamp(0.2, 1.0);
    _northLockByDefault = _parseBool(map['northLockByDefault'], false);
    final parsedLimit = int.tryParse(map['cacheLimitMb'] ?? '') ?? 300;
    _cacheLimitMb =
        cacheLimitOptionsMb.contains(parsedLimit) ? parsedLimit : 300;
    _savedThemeMode = _enumByName(
      ThemeMode.values,
      map['themeMode'],
      ThemeMode.system,
    );
    _savedColorPalette = _enumByName(
      AppColorPalette.values,
      map['colorPalette'],
      AppColorPalette.glacier,
    );
    _savedAccuracyMode = _enumByName(
      GpsAccuracyMode.values,
      map['accuracyMode'],
      GpsAccuracyMode.balanced,
    );
    _snowAlgorithmConfig = SnowAlgorithmConfig.fromJsonString(
      map['snowAlgorithmConfig'],
    );
    _seenTutorialIds
      ..clear()
      ..addAll(_parseStringList(map['seenTutorials']));

    _syncGeoUtils();
    notifyListeners();
  }

  void setUnitSystem(UnitSystem value) {
    if (_unitSystem == value) return;
    _unitSystem = value;
    _syncGeoUtils();
    unawaited(_store.set('unitSystem', value.name));
    notifyListeners();
  }

  void setCoordinateFormat(CoordinateFormat value) {
    if (_coordinateFormat == value) return;
    _coordinateFormat = value;
    _syncGeoUtils();
    unawaited(_store.set('coordinateFormat', value.name));
    notifyListeners();
  }

  void setHapticsEnabled(bool value) {
    if (_hapticsEnabled == value) return;
    _hapticsEnabled = value;
    CimeHaptics.enabled = value;
    unawaited(_store.set('hapticsEnabled', value.toString()));
    notifyListeners();
  }

  void setShakeToReportEnabled(bool value) {
    if (_shakeToReportEnabled == value) return;
    _shakeToReportEnabled = value;
    unawaited(_store.set('shakeToReportEnabled', value.toString()));
    unawaited(BugReportService.instance.setShakeDetectionEnabled(value));
    notifyListeners();
  }

  void setAutoPauseEnabled(bool value) {
    if (_autoPauseEnabled == value) return;
    _autoPauseEnabled = value;
    unawaited(_store.set('autoPauseEnabled', value.toString()));
    notifyListeners();
  }

  void setAvalancheAlertsEnabled(bool value) {
    if (_avalancheAlertsEnabled == value) return;
    _avalancheAlertsEnabled = value;
    unawaited(_store.set('avalancheAlertsEnabled', value.toString()));
    notifyListeners();
  }

  void setAvalanchePisteExclusionEnabled(bool value) {
    if (_avalanchePisteExclusionEnabled == value) return;
    _avalanchePisteExclusionEnabled = value;
    unawaited(
      _store.set('avalanchePisteExclusionEnabled', value.toString()),
    );
    notifyListeners();
  }

  void setSpeedHapticsEnabled(bool value) {
    if (_speedHapticsEnabled == value) return;
    _speedHapticsEnabled = value;
    unawaited(_store.set('speedHapticsEnabled', value.toString()));
    if (value && _gForceHapticsEnabled) {
      _gForceHapticsEnabled = false;
      unawaited(_store.set('gForceHapticsEnabled', 'false'));
    }
    notifyListeners();
  }

  void setGForceHapticsEnabled(bool value) {
    if (_gForceHapticsEnabled == value) return;
    _gForceHapticsEnabled = value;
    unawaited(_store.set('gForceHapticsEnabled', value.toString()));
    if (value && _speedHapticsEnabled) {
      _speedHapticsEnabled = false;
      unawaited(_store.set('speedHapticsEnabled', 'false'));
    }
    notifyListeners();
  }

  void setGForceMaxG(double value) {
    final next = ((value * 10).round() / 10.0).clamp(1.5, 4.0);
    if ((next - _gForceMaxG).abs() < 0.01) return;
    _gForceMaxG = next;
    unawaited(_store.set('gForceMaxG', next.toStringAsFixed(1)));
    notifyListeners();
  }

  void setSpeedHapticThresholds({int? low, int? mid, int? high}) {
    final nextLow = (low ?? _speedHapticLowKmh).clamp(5, 45);
    final nextHigh = (high ?? _speedHapticHighKmh).clamp(nextLow + 5, 110);
    final nextMid = (mid ?? _speedHapticMidKmh).clamp(nextLow, nextHigh);
    if (nextLow == _speedHapticLowKmh &&
        nextMid == _speedHapticMidKmh &&
        nextHigh == _speedHapticHighKmh) {
      return;
    }
    _speedHapticLowKmh = nextLow;
    _speedHapticMidKmh = nextMid;
    _speedHapticHighKmh = nextHigh;
    unawaited(_store.set('speedHapticLowKmh', nextLow.toString()));
    unawaited(_store.set('speedHapticMidKmh', nextMid.toString()));
    unawaited(_store.set('speedHapticHighKmh', nextHigh.toString()));
    notifyListeners();
  }

  void setDefaultBaseLayer(LayerType value) {
    if (value.isOverlay || _defaultBaseLayer == value) return;
    _defaultBaseLayer = value;
    unawaited(_store.set('defaultBaseLayer', value.name));
    notifyListeners();
  }

  void setDefaultSlopesOpacity(double value) {
    final clamped = value.clamp(0.2, 1.0);
    if ((_defaultSlopesOpacity - clamped).abs() < 0.005) return;
    _defaultSlopesOpacity = clamped;
    unawaited(_store.set('defaultSlopesOpacity', clamped.toStringAsFixed(2)));
    notifyListeners();
  }

  void setNorthLockByDefault(bool value) {
    if (_northLockByDefault == value) return;
    _northLockByDefault = value;
    unawaited(_store.set('northLockByDefault', value.toString()));
    notifyListeners();
  }

  void setCacheLimitMb(int value) {
    if (_cacheLimitMb == value) return;
    _cacheLimitMb = value;
    unawaited(_store.set('cacheLimitMb', value.toString()));
    notifyListeners();
  }

  void persistThemeMode(ThemeMode mode) {
    _savedThemeMode = mode;
    unawaited(_store.set('themeMode', mode.name));
  }

  void persistColorPalette(AppColorPalette palette) {
    _savedColorPalette = palette;
    unawaited(_store.set('colorPalette', palette.name));
  }

  void persistAccuracyMode(GpsAccuracyMode mode) {
    _savedAccuracyMode = mode;
    unawaited(_store.set('accuracyMode', mode.name));
  }

  void setSnowAlgorithmConfig(SnowAlgorithmConfig config) {
    if (_snowAlgorithmConfig == config) return;
    _snowAlgorithmConfig = config;
    unawaited(_store.set('snowAlgorithmConfig', config.toJsonString()));
    notifyListeners();
  }

  void resetSnowAlgorithmConfig() {
    setSnowAlgorithmConfig(SnowAlgorithmConfig.defaults);
  }

  void markTutorialSeen(String tutorialId) {
    if (!_seenTutorialIds.add(tutorialId)) return;
    unawaited(
      _store.set('seenTutorials', jsonEncode(_seenTutorialIds.toList())),
    );
    notifyListeners();
  }

  Future<void> resetTutorials() async {
    _seenTutorialIds.clear();
    await _store.set('seenTutorials', '[]');
    notifyListeners();
  }

  Future<void> resetToDefaults() async {
    _unitSystem = UnitSystem.metric;
    _coordinateFormat = CoordinateFormat.decimalDegrees;
    _hapticsEnabled = true;
    _shakeToReportEnabled = true;
    _autoPauseEnabled = true;
    _avalancheAlertsEnabled = false;
    _avalanchePisteExclusionEnabled = true;
    _speedHapticsEnabled = false;
    _gForceHapticsEnabled = false;
    _gForceMaxG = 2.5;
    _speedHapticLowKmh = 15;
    _speedHapticMidKmh = 35;
    _speedHapticHighKmh = 55;
    _defaultBaseLayer = LayerType.planIgn;
    _defaultSlopesOpacity = 0.55;
    _northLockByDefault = false;
    _cacheLimitMb = 300;
    _savedThemeMode = ThemeMode.system;
    _savedColorPalette = AppColorPalette.glacier;
    _savedAccuracyMode = GpsAccuracyMode.balanced;
    _snowAlgorithmConfig = SnowAlgorithmConfig.defaults;
    _seenTutorialIds.clear();
    _syncGeoUtils();
    await _store.clearAll();
    notifyListeners();
  }

  void _syncGeoUtils() {
    GeoUtils.unitSystem = _unitSystem;
    GeoUtils.coordinateFormat = _coordinateFormat;
    CimeHaptics.enabled = _hapticsEnabled;
    unawaited(
      BugReportService.instance.setShakeDetectionEnabled(_shakeToReportEnabled),
    );
  }

  static List<String> _parseStringList(String? raw) {
    if (raw == null || raw.isEmpty) return const <String>[];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is List<Object?>) {
        return <String>[
          for (final item in decoded)
            if (item is String && item.isNotEmpty) item,
        ];
      }
    } catch (_) {}
    return const <String>[];
  }

  static bool _parseBool(String? raw, bool fallback) {
    if (raw == 'true') return true;
    if (raw == 'false') return false;
    return fallback;
  }

  static T _enumByName<T extends Enum>(
    List<T> values,
    String? name,
    T fallback,
  ) {
    if (name == null) return fallback;
    for (final v in values) {
      if (v.name == name) return v;
    }
    return fallback;
  }
}
