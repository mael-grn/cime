import 'package:material_ui/material_ui.dart';
import 'package:sqflite/sqflite.dart';
import 'package:cime/core/provider/local_database.dart';
import 'package:cime/enums/app_color_palette.dart';
import 'package:cime/enums/coordinate_format.dart';
import 'package:cime/enums/gps_accuracy_mode.dart';
import 'package:cime/enums/layer_type.dart';
import 'package:cime/enums/unit_system.dart';
import 'package:cime/models/snow_algorithm_config.dart';
import 'package:cime/utils/cime_haptics.dart';
import 'package:cime/utils/geo_utils.dart';

/// Contrôleur central des préférences utilisateur, persistées localement dans
/// SQLite (`app_settings`) sans jamais bloquer le démarrage hors-ligne.
final class SettingsController extends ChangeNotifier {
  SettingsController({LocalDatabase? database})
      : _db = database ?? LocalDatabase.instance;

  final LocalDatabase _db;

  static const List<int> cacheLimitOptionsMb = <int>[150, 300, 500, 1024];

  UnitSystem _unitSystem = UnitSystem.metric;
  CoordinateFormat _coordinateFormat = CoordinateFormat.decimalDegrees;
  bool _hapticsEnabled = true;
  bool _autoPauseEnabled = true;
  bool _speedHapticsEnabled = true;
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

  UnitSystem get unitSystem => _unitSystem;
  CoordinateFormat get coordinateFormat => _coordinateFormat;
  bool get hapticsEnabled => _hapticsEnabled;
  bool get autoPauseEnabled => _autoPauseEnabled;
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

  /// Déclenche un retour haptique uniquement si l'utilisateur l'a activé.
  void triggerHaptic() => CimeHaptics.selection();

  /// Charge toutes les préférences persistées depuis SQLite.
  Future<void> load() async {
    try {
      final db = await _db.database;
      final rows = await db.query('app_settings');
      final map = <String, String>{
        for (final row in rows)
          if (row['key'] is String && row['value'] is String)
            row['key'] as String: row['value'] as String,
      };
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
      _autoPauseEnabled = _parseBool(map['autoPauseEnabled'], true);
      _speedHapticsEnabled = _parseBool(map['speedHapticsEnabled'], true);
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
      _defaultBaseLayer =
          parsedLayer.isOverlay ? LayerType.planIgn : parsedLayer;
      _defaultSlopesOpacity =
          (double.tryParse(map['defaultSlopesOpacity'] ?? '') ?? 0.55)
              .clamp(0.2, 1.0);
      _northLockByDefault = _parseBool(map['northLockByDefault'], false);
      final parsedLimit = int.tryParse(map['cacheLimitMb'] ?? '') ?? 300;
      _cacheLimitMb = cacheLimitOptionsMb.contains(parsedLimit)
          ? parsedLimit
          : 300;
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

      _syncGeoUtils();
      notifyListeners();
    } catch (_) {
      // Hors-ligne / tests unitaires sans SQLite : valeurs par défaut conservées.
    }
  }

  void setUnitSystem(UnitSystem value) {
    if (_unitSystem == value) return;
    _unitSystem = value;
    _syncGeoUtils();
    _persist('unitSystem', value.name);
    notifyListeners();
  }

  void setCoordinateFormat(CoordinateFormat value) {
    if (_coordinateFormat == value) return;
    _coordinateFormat = value;
    _syncGeoUtils();
    _persist('coordinateFormat', value.name);
    notifyListeners();
  }

  void setHapticsEnabled(bool value) {
    if (_hapticsEnabled == value) return;
    _hapticsEnabled = value;
    CimeHaptics.enabled = value;
    _persist('hapticsEnabled', value.toString());
    notifyListeners();
  }

  void setAutoPauseEnabled(bool value) {
    if (_autoPauseEnabled == value) return;
    _autoPauseEnabled = value;
    _persist('autoPauseEnabled', value.toString());
    notifyListeners();
  }

  void setSpeedHapticsEnabled(bool value) {
    if (_speedHapticsEnabled == value) return;
    _speedHapticsEnabled = value;
    _persist('speedHapticsEnabled', value.toString());
    if (value && _gForceHapticsEnabled) {
      _gForceHapticsEnabled = false;
      _persist('gForceHapticsEnabled', 'false');
    }
    notifyListeners();
  }

  void setGForceHapticsEnabled(bool value) {
    if (_gForceHapticsEnabled == value) return;
    _gForceHapticsEnabled = value;
    _persist('gForceHapticsEnabled', value.toString());
    if (value && _speedHapticsEnabled) {
      _speedHapticsEnabled = false;
      _persist('speedHapticsEnabled', 'false');
    }
    notifyListeners();
  }

  void setGForceMaxG(double value) {
    final clamped = (value * 10).round() / 10.0;
    final next = clamped.clamp(1.5, 4.0);
    if ((next - _gForceMaxG).abs() < 0.01) return;
    _gForceMaxG = next;
    _persist('gForceMaxG', next.toStringAsFixed(1));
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
    _persist('speedHapticLowKmh', nextLow.toString());
    _persist('speedHapticMidKmh', nextMid.toString());
    _persist('speedHapticHighKmh', nextHigh.toString());
    notifyListeners();
  }

  void setDefaultBaseLayer(LayerType value) {
    if (value.isOverlay || _defaultBaseLayer == value) return;
    _defaultBaseLayer = value;
    _persist('defaultBaseLayer', value.name);
    notifyListeners();
  }

  void setDefaultSlopesOpacity(double value) {
    final clamped = value.clamp(0.2, 1.0);
    if ((_defaultSlopesOpacity - clamped).abs() < 0.005) return;
    _defaultSlopesOpacity = clamped;
    _persist('defaultSlopesOpacity', clamped.toStringAsFixed(2));
    notifyListeners();
  }

  void setNorthLockByDefault(bool value) {
    if (_northLockByDefault == value) return;
    _northLockByDefault = value;
    _persist('northLockByDefault', value.toString());
    notifyListeners();
  }

  void setCacheLimitMb(int value) {
    if (_cacheLimitMb == value) return;
    _cacheLimitMb = value;
    _persist('cacheLimitMb', value.toString());
    notifyListeners();
  }

  void persistThemeMode(ThemeMode mode) {
    _savedThemeMode = mode;
    _persist('themeMode', mode.name);
  }

  void persistColorPalette(AppColorPalette palette) {
    _savedColorPalette = palette;
    _persist('colorPalette', palette.name);
  }

  void persistAccuracyMode(GpsAccuracyMode mode) {
    _savedAccuracyMode = mode;
    _persist('accuracyMode', mode.name);
  }

  void setSnowAlgorithmConfig(SnowAlgorithmConfig config) {
    if (_snowAlgorithmConfig == config) return;
    _snowAlgorithmConfig = config;
    _persist('snowAlgorithmConfig', config.toJsonString());
    notifyListeners();
  }

  void resetSnowAlgorithmConfig() {
    setSnowAlgorithmConfig(SnowAlgorithmConfig.defaults);
  }

  void resetToDefaults() {
    _unitSystem = UnitSystem.metric;
    _coordinateFormat = CoordinateFormat.decimalDegrees;
    _hapticsEnabled = true;
    _autoPauseEnabled = true;
    _defaultBaseLayer = LayerType.planIgn;
    _defaultSlopesOpacity = 0.55;
    _northLockByDefault = false;
    _cacheLimitMb = 300;
    _savedThemeMode = ThemeMode.system;
    _savedColorPalette = AppColorPalette.glacier;
    _savedAccuracyMode = GpsAccuracyMode.balanced;
    _snowAlgorithmConfig = SnowAlgorithmConfig.defaults;
    _syncGeoUtils();
    _clearPersisted();
    notifyListeners();
  }

  void _syncGeoUtils() {
    GeoUtils.unitSystem = _unitSystem;
    GeoUtils.coordinateFormat = _coordinateFormat;
    CimeHaptics.enabled = _hapticsEnabled;
  }

  Future<void> _persist(String key, String value) async {
    try {
      final db = await _db.database;
      await db.insert(
        'app_settings',
        <String, Object>{'key': key, 'value': value},
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    } catch (_) {}
  }

  Future<void> _clearPersisted() async {
    try {
      final db = await _db.database;
      await db.delete('app_settings');
    } catch (_) {}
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
