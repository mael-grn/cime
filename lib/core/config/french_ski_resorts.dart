// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'package:latlong2/latlong.dart';

/// Station de ski répertoriée pour l'affichage en bulle à faible niveau de zoom.
final class SkiResortPoint {
  const SkiResortPoint({
    required this.name,
    required this.lat,
    required this.lng,
    this.priority = 2,
  });

  final String name;
  final double lat;
  final double lng;

  /// Priorité d'affichage en cas de chevauchement écran (1 = domaine majeur, 3 = station locale).
  final int priority;

  LatLng get latLng => LatLng(lat, lng);
}

/// Catalogue embarqué 100 % hors-ligne des principales stations couvertes
/// par `assets/data/ski_resorts.json.gz` (triées par priorité décroissante).
abstract final class FrenchSkiResorts {
  static const List<SkiResortPoint> all = <SkiResortPoint>[
    // ── Alpes du Nord (Domaines majeurs) ────────────────────────────────────
    SkiResortPoint(name: 'Chamonix', lat: 45.9237, lng: 6.8694, priority: 1),
    SkiResortPoint(name: 'Val Thorens', lat: 45.2979, lng: 6.5800, priority: 1),
    SkiResortPoint(name: 'Tignes', lat: 45.4694, lng: 6.9069, priority: 1),
    SkiResortPoint(name: 'Val d’Isère', lat: 45.4480, lng: 6.9797, priority: 1),
    SkiResortPoint(name: 'Les Arcs', lat: 45.5707, lng: 6.8278, priority: 1),
    SkiResortPoint(name: 'La Plagne', lat: 45.5063, lng: 6.6772, priority: 1),
    SkiResortPoint(name: 'Courchevel', lat: 45.4153, lng: 6.6347, priority: 1),
    SkiResortPoint(name: 'Méribel', lat: 45.3967, lng: 6.5656, priority: 1),
    SkiResortPoint(name: 'Alpe d’Huez', lat: 45.0924, lng: 6.0699, priority: 1),
    SkiResortPoint(name: 'Les 2 Alpes', lat: 45.0102, lng: 6.1225, priority: 1),
    SkiResortPoint(name: 'Avoriaz', lat: 46.1919, lng: 6.7745, priority: 1),
    SkiResortPoint(name: 'Flaine', lat: 46.0067, lng: 6.6897, priority: 1),
    SkiResortPoint(name: 'La Clusaz', lat: 45.9042, lng: 6.4231, priority: 1),
    SkiResortPoint(name: 'Megève', lat: 45.8567, lng: 6.6176, priority: 1),
    SkiResortPoint(name: 'Les Menuires', lat: 45.3242, lng: 6.5356, priority: 1),
    SkiResortPoint(name: 'La Rosière', lat: 45.6267, lng: 6.8492, priority: 2),
    SkiResortPoint(name: 'Morzine', lat: 46.1792, lng: 6.7090, priority: 2),
    SkiResortPoint(name: 'Les Gets', lat: 46.1586, lng: 6.6694, priority: 2),
    SkiResortPoint(name: 'Châtel', lat: 46.2669, lng: 6.8414, priority: 2),
    SkiResortPoint(name: 'Les Karellis', lat: 45.2278, lng: 6.4044, priority: 3),
    SkiResortPoint(name: 'Aussois', lat: 45.2286, lng: 6.7417, priority: 3),
    SkiResortPoint(name: 'La Norma', lat: 45.2028, lng: 6.6975, priority: 3),
    SkiResortPoint(name: 'Valfréjus', lat: 45.1742, lng: 6.6639, priority: 3),
    SkiResortPoint(name: 'Orelle', lat: 45.2117, lng: 6.5356, priority: 3),
    SkiResortPoint(name: 'Albiez-Montrond', lat: 45.2194, lng: 6.3408, priority: 3),
    SkiResortPoint(name: 'Samoëns', lat: 46.0836, lng: 6.7272, priority: 2),
    SkiResortPoint(name: 'Les Carroz', lat: 46.0261, lng: 6.6431, priority: 2),
    SkiResortPoint(name: 'Le Grand-Bornand', lat: 45.9419, lng: 6.4275, priority: 2),
    SkiResortPoint(name: 'Saint-Gervais', lat: 45.8925, lng: 6.7131, priority: 2),
    SkiResortPoint(name: 'Les Contamines', lat: 45.8222, lng: 6.7286, priority: 2),
    SkiResortPoint(name: 'Les Houches', lat: 45.8903, lng: 6.7986, priority: 2),
    SkiResortPoint(name: 'Argentière', lat: 45.9833, lng: 6.9258, priority: 2),
    SkiResortPoint(name: 'Les Saisies', lat: 45.7581, lng: 6.5394, priority: 2),
    SkiResortPoint(name: 'Praz-sur-Arly', lat: 45.8375, lng: 6.5706, priority: 3),
    SkiResortPoint(name: 'Combloux', lat: 45.8953, lng: 6.6414, priority: 3),
    SkiResortPoint(name: 'Sainte-Foy', lat: 45.5889, lng: 6.8839, priority: 3),
    SkiResortPoint(name: 'Peisey-Vallandry', lat: 45.5472, lng: 6.7564, priority: 2),
    SkiResortPoint(name: 'Champagny', lat: 45.4547, lng: 6.6939, priority: 3),
    SkiResortPoint(name: 'Valmorel', lat: 45.4606, lng: 6.4439, priority: 2),
    SkiResortPoint(name: 'Saint-François-Longchamp', lat: 45.4094, lng: 6.3483, priority: 2),
    SkiResortPoint(name: 'Les Sybelles', lat: 45.2367, lng: 6.2358, priority: 2),
    SkiResortPoint(name: 'Valloire', lat: 45.1653, lng: 6.4283, priority: 2),
    SkiResortPoint(name: 'Valmeinier', lat: 45.1825, lng: 6.4808, priority: 2),
    SkiResortPoint(name: 'Orelle', lat: 45.2114, lng: 6.5378, priority: 3),
    SkiResortPoint(name: 'Valfréjus', lat: 45.1667, lng: 6.6639, priority: 3),
    SkiResortPoint(name: 'La Norma', lat: 45.2039, lng: 6.6964, priority: 3),
    SkiResortPoint(name: 'Aussois', lat: 45.2286, lng: 6.7417, priority: 3),
    SkiResortPoint(name: 'Val Cenis', lat: 45.2861, lng: 6.8758, priority: 2),
    SkiResortPoint(name: 'Bonneval-sur-Arc', lat: 45.3711, lng: 7.0469, priority: 2),
    SkiResortPoint(name: 'Les 7 Laux', lat: 45.2564, lng: 6.0028, priority: 2),
    SkiResortPoint(name: 'Chamrousse', lat: 45.1117, lng: 5.8756, priority: 2),
    SkiResortPoint(name: 'Villard-de-Lans', lat: 45.0697, lng: 5.5503, priority: 2),
    SkiResortPoint(name: 'La Grave', lat: 45.0461, lng: 6.3061, priority: 2),
    SkiResortPoint(name: 'Vaujany', lat: 45.1567, lng: 6.0772, priority: 3),
    SkiResortPoint(name: 'Oz-en-Oisans', lat: 45.1375, lng: 6.0558, priority: 3),
    SkiResortPoint(name: 'Arêches-Beaufort', lat: 45.6822, lng: 6.5681, priority: 2),
    SkiResortPoint(name: 'Saint-Pierre-de-Chartreuse', lat: 45.3436, lng: 5.8153, priority: 3),

    // ── Alpes du Sud ────────────────────────────────────────────────────────
    SkiResortPoint(name: 'Serre Chevalier', lat: 44.9436, lng: 6.5614, priority: 1),
    SkiResortPoint(name: 'Montgenèvre', lat: 44.9308, lng: 6.7247, priority: 1),
    SkiResortPoint(name: 'Vars', lat: 44.5964, lng: 6.6908, priority: 1),
    SkiResortPoint(name: 'Risoul', lat: 44.6217, lng: 6.6344, priority: 2),
    SkiResortPoint(name: 'Les Orres', lat: 44.4964, lng: 6.5567, priority: 2),
    SkiResortPoint(name: 'Pra Loup', lat: 44.3694, lng: 6.6019, priority: 2),
    SkiResortPoint(name: 'La Foux d’Allos', lat: 44.2944, lng: 6.5653, priority: 2),
    SkiResortPoint(name: 'Isola 2000', lat: 44.1856, lng: 7.1558, priority: 1),
    SkiResortPoint(name: 'Auron', lat: 44.2256, lng: 6.9317, priority: 2),
    SkiResortPoint(name: 'Valberg', lat: 44.0953, lng: 6.9297, priority: 2),
    SkiResortPoint(name: 'Orcières Merlette', lat: 44.6967, lng: 6.3256, priority: 2),
    SkiResortPoint(name: 'SuperDévoluy', lat: 44.6872, lng: 5.9389, priority: 2),
    SkiResortPoint(name: 'Puy-Saint-Vincent', lat: 44.8300, lng: 6.4872, priority: 2),
    SkiResortPoint(name: 'Queyras', lat: 44.7167, lng: 6.8667, priority: 2),
    SkiResortPoint(name: 'Val d’Allos', lat: 44.2400, lng: 6.6283, priority: 3),

    // ── Pyrénées ────────────────────────────────────────────────────────────
    SkiResortPoint(name: 'Grand Tourmalet', lat: 42.9089, lng: 0.1450, priority: 1),
    SkiResortPoint(name: 'Saint-Lary', lat: 42.8161, lng: 0.3228, priority: 1),
    SkiResortPoint(name: 'Peyragudes', lat: 42.7908, lng: 0.4439, priority: 1),
    SkiResortPoint(name: 'Cauterets', lat: 42.8894, lng: -0.1142, priority: 1),
    SkiResortPoint(name: 'Gourette', lat: 42.9594, lng: -0.3328, priority: 1),
    SkiResortPoint(name: 'Font-Romeu', lat: 42.5050, lng: 2.0378, priority: 1),
    SkiResortPoint(name: 'Les Angles', lat: 42.5767, lng: 2.0736, priority: 1),
    SkiResortPoint(name: 'Ax 3 Domaines', lat: 42.7019, lng: 1.8158, priority: 1),
    SkiResortPoint(name: 'Piau-Engaly', lat: 42.7825, lng: 0.1603, priority: 2),
    SkiResortPoint(name: 'Luz Ardiden', lat: 42.8744, lng: -0.0650, priority: 2),
    SkiResortPoint(name: 'Luchon-Superbagnères', lat: 42.7703, lng: 0.5789, priority: 2),
    SkiResortPoint(name: 'La Pierre Saint-Martin', lat: 42.9767, lng: -0.7444, priority: 2),
    SkiResortPoint(name: 'Gavarnie-Gèdre', lat: 42.7311, lng: -0.0156, priority: 2),
    SkiResortPoint(name: 'Val Louron', lat: 42.7969, lng: 0.3822, priority: 3),
    SkiResortPoint(name: 'Guzet', lat: 42.7839, lng: 1.2981, priority: 2),
    SkiResortPoint(name: 'Formiguères', lat: 42.6164, lng: 2.0558, priority: 3),
    SkiResortPoint(name: 'Porté-Puymorens', lat: 42.5489, lng: 1.8325, priority: 2),
    SkiResortPoint(name: 'Grandvalira', lat: 42.5417, lng: 1.7336, priority: 1),
    SkiResortPoint(name: 'Baqueira Beret', lat: 42.6994, lng: 0.9336, priority: 1),

    // ── Massif Central ──────────────────────────────────────────────────────
    SkiResortPoint(name: 'Super-Besse', lat: 45.5106, lng: 2.8511, priority: 1),
    SkiResortPoint(name: 'Le Mont-Dore', lat: 45.5425, lng: 2.8128, priority: 1),
    SkiResortPoint(name: 'Le Lioran', lat: 45.0844, lng: 2.7503, priority: 1),

    // ── Jura & Vosges ───────────────────────────────────────────────────────
    SkiResortPoint(name: 'Les Rousses', lat: 46.4864, lng: 6.0619, priority: 1),
    SkiResortPoint(name: 'Métabief', lat: 46.7736, lng: 6.3519, priority: 1),
    SkiResortPoint(name: 'Monts Jura', lat: 46.3106, lng: 5.9953, priority: 2),
    SkiResortPoint(name: 'La Bresse-Hohneck', lat: 48.0278, lng: 6.9708, priority: 1),
    SkiResortPoint(name: 'Gérardmer', lat: 48.0575, lng: 6.8903, priority: 1),
    SkiResortPoint(name: 'Le Markstein', lat: 47.9261, lng: 7.0308, priority: 2),
    SkiResortPoint(name: 'Le Lac Blanc', lat: 48.1286, lng: 7.0928, priority: 2),

    // ── Frontaliers couverts par l'asset ────────────────────────────────────
    SkiResortPoint(name: 'Verbier', lat: 46.0961, lng: 7.2286, priority: 1),
    SkiResortPoint(name: 'Courmayeur', lat: 45.7969, lng: 6.9689, priority: 1),
    SkiResortPoint(name: 'La Thuile', lat: 45.7161, lng: 6.9503, priority: 2),
    SkiResortPoint(name: 'Sestrières', lat: 44.9572, lng: 6.8794, priority: 1),
    SkiResortPoint(name: 'Bardonecchia', lat: 45.0764, lng: 6.7031, priority: 2),
    SkiResortPoint(name: 'Champéry', lat: 46.1783, lng: 6.8694, priority: 2),
  ];
}
