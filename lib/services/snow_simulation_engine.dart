// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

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
