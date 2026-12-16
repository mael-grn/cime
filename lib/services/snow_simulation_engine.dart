import 'package:cime/models/snow_lookup_table.dart';
import 'package:cime/services/snow_algorithm.dart';

export 'package:cime/services/snow_algorithm.dart' show SnowSimulationInput;

/// Façade de compatibilité déléguant intégralement vers l'algorithme isolé
/// [SnowAlgorithm].
abstract final class SnowSimulationEngine {
  static SnowLookupTable simulate(SnowSimulationInput input) =>
      SnowAlgorithm.simulate(input);

  static double wetBulbTempC(double tempC, double relativeHumidityPct) =>
      SnowAlgorithm.wetBulbTempC(tempC, relativeHumidityPct);
}
