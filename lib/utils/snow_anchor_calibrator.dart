import 'package:cime/models/snow_profile.dart';
import 'package:cime/models/weather_hour.dart';
import 'package:cime/services/snow_algorithm.dart';

/// Façade de compatibilité déléguant le recalage multi-altitudes PAVA à [SnowAlgorithm].
abstract final class SnowAnchorCalibrator {
  static List<SnowProfile> calibrate({
    required List<SnowProfile> rawProfiles,
    required List<SnowAnchorPoint> anchors,
    double bareSnowThresholdCm = 5.0,
  }) {
    return SnowAlgorithm.calibrateAnchors(
      rawProfiles: rawProfiles,
      anchors: anchors,
      bareSnowThresholdCm: bareSnowThresholdCm,
    );
  }
}
