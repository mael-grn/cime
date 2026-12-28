// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

/// Événement immuable émis lors de l'entrée dans une zone à risque d'avalanche
/// estimé 4/5 (Fort) ou 5/5 (Extrême) pendant une activité en cours.
final class AvalancheAlertEvent {
  const AvalancheAlertEvent({
    required this.riskLevel,
    required this.slopeDeg,
    required this.aspectDeg,
    required this.elevationM,
    required this.massifName,
    required this.beraRisk,
    required this.triggeredAt,
  });

  /// Niveau issu de `AvalancheRiskUtils.riskLevel` : 3 = Fort (4/5), 4 = Extrême (5/5).
  final int riskLevel;
  final double slopeDeg;
  final double aspectDeg;
  final double elevationM;
  final String massifName;
  final int beraRisk;
  final DateTime triggeredAt;

  /// Niveau sur l'échelle européenne 1–5 (4 = Fort, 5 = Extrême).
  int get estimatedScale => (riskLevel + 1).clamp(1, 5);

  /// `true` lorsque le risque estimé atteint le palier maximal (5/5 Extrême).
  bool get isExtreme => riskLevel >= 4;

  String get title => "Vous êtes dans une zone à risque d'avalanche";

  String get riskLabel =>
      isExtreme ? 'Risque 5/5 · Extrême' : 'Risque 4/5 · Fort';
}
