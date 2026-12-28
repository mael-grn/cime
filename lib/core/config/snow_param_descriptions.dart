// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

/// Descriptions détaillées (physique & impact) de chaque paramètre de
/// l'algorithme d'enneigement, affichées dans la popup d'information.
abstract final class SnowParamDescriptions {
  static const String lapseRate =
      'Baisse de la température de l\'air avec l\'altitude, utilisée pour extrapoler '
      'la météo du modèle vers chaque tranche d\'altitude.\n\n'
      '• Air sec (par défaut 6,6 °C/km) : utilisé par temps sec et dégagé.\n'
      '• Air humide (par défaut 5,8 °C/km) : utilisé lors des précipitations ou forte nébulosité.\n\n'
      'Un gradient plus élevé refroidit davantage la haute altitude (plus de neige, moins de fonte). '
      'Désactivé, la température reste uniforme à toutes les altitudes.';

  static const String wetBulb =
      'Utilise la température de bulbe humide (formule de Stull) plutôt que la température sèche '
      'pour séparer la pluie de la neige.\n\n'
      'En air sec, l\'évaporation refroidit les flocons et permet la neige jusqu\'à +2 °C. '
      'Le curseur règle le point milieu de transition pluie/neige (défaut 0,25 °C, zone mixte ±0,75 °C).\n\n'
      'Désactivé, la séparation se fait directement sur la température de l\'air sec.';

  static const String orographic =
      'Amplification des précipitations avec l\'altitude par soulèvement des masses d\'air '
      'sur les reliefs (défaut +40 % par 1 000 m au-dessus de l\'altitude du modèle).\n\n'
      'Augmenter cette valeur accroît l\'accumulation en haute montagne. '
      'Désactivé, les précipitations sont identiques à toutes les altitudes.';

  static const String slopeHolding =
      'Réduit l\'accumulation de neige sur les pentes raides par purges naturelles et gravité. '
      'Au-delà de l\'angle seuil (défaut 35°), la rétention diminue de 2,5 % par degré supplémentaire '
      '(jusqu\'à un minimum de 30 %).\n\n'
      'Désactivé, 100 % des chutes s\'accumulent quelle que soit l\'inclinaison de la pente.';

  static const String windEffect =
      'Modélise la densification de la neige fraîche et le frittage/cartonnage en surface '
      'lorsque le vent dépasse le seuil réglé (défaut 28 km/h), pondéré par l\'orientation '
      'de la pente face au vent.\n\n'
      'Abaisser le seuil favorise l\'apparition de neige ventée/cartonnée. '
      'Désactivé, le vent n\'a aucun effet sur la densité ni sur la qualité.';

  static const String compaction =
      'Tassement progressif du manteau neigeux sous son propre poids : la densité tend '
      'vers 300 kg/m³ (ou 380 kg/m³ après plusieurs cycles gel/dégel), réduisant la hauteur '
      'sans perte d\'eau.\n\n'
      'Un multiplicateur supérieur à ×1 accélère le tassement. '
      'Désactivé, la neige conserve sa hauteur initiale tant qu\'elle ne fond pas.';

  static const String solarMelt =
      'Composante radiative du modèle Pellicciotti (ETI) : calcule la fonte causée par '
      'le rayonnement solaire direct et diffus reçu sur chaque pente selon son exposition '
      '(Nord vs Sud), son inclinaison et l\'albédo de la neige.\n\n'
      'Augmenter le facteur accélère la fonte des faces ensoleillées. '
      'Désactivé, le soleil n\'induit plus de fonte ni de différence Nord/Sud.';

  static const String thermalMelt =
      'Composante thermique du modèle ETI : fonte liée à la température positive de l\'air '
      'au-dessus de 0 °C (échange turbulent sensible).\n\n'
      'Augmenter le facteur accélère la fonte lors des redoux. '
      'Désactivé, l\'air chaud seul ne fait plus fondre le manteau.';

  static const String rainMelt =
      'Apport calorifique de la pluie liquide tombant sur le manteau neigeux par température positive.\n\n'
      'Augmenter le facteur accentue la fonte et l\'humidification lors des épisodes de pluie en altitude. '
      'Désactivé, la pluie n\'apporte plus d\'énergie de fonte directe (mais humidifie toujours la surface).';

  static const String longwaveCooling =
      'Perte radiative infrarouge par ciel dégagé la nuit ou à l\'ombre (défaut −2,2 °C à ciel 100 % clair).\n\n'
      'Ce refroidissement favorise le regel nocturne de l\'eau liquide en surface, la formation '
      'de croûte de regel et les cycles gel/dégel (neige de printemps). '
      'Désactivé, la température de surface suit uniquement celle de l\'air.';

  static const String anchorCalibration =
      'Recale la hauteur de neige simulée sur le profil multi-altitudes opérationnel '
      'fourni par Open-Meteo (snow_depth), tout en conservant les variations micro-topographiques '
      '(exposition, pente) et la qualité calculées par le moteur physique.\n\n'
      'Désactivé, les hauteurs affichées proviennent à 100 % de la simulation physique pure.';

  static const String bareSnowThreshold =
      'Hauteur minimale de neige (défaut 5 cm) en dessous de laquelle le terrain est considéré '
      'comme déneigé (sol nu).\n\n'
      'Augmenter ce seuil masque les saupoudrages fins sur la carte.';

  static const String wetLiquidThreshold =
      'Quantité d\'eau liquide en surface (défaut 3,0 mm) à partir de laquelle la neige '
      'est classée comme humide/lourde.\n\n'
      'Un seuil plus bas détecte plus tôt l\'humidification du manteau ; un seuil plus haut '
      'réserve cette classe aux neiges très gorgées d\'eau.';

  static const String windPackedThreshold =
      'Indice de travail du vent (0 à 100 %, défaut 55 %) au-delà duquel la surface est '
      'classée en neige ventée/cartonnée (si non recouverte de neige fraîche).\n\n'
      'Un seuil plus bas rend la détection de neige ventée plus sensible.';

  static const String recentPowderThreshold =
      'Épaisseur de neige fraîche récente (défaut 8 cm) nécessaire pour recouvrir une croûte '
      'ou une surface ventée et reclasser la pente en poudreuse.\n\n'
      'Augmenter ce seuil exige des chutes plus importantes pour retrouver la classe poudreuse.';

  static const String freezingLevelLapse =
      'Ajuste dynamiquement le gradient thermique à partir de l\'altitude réelle de l\'iso-0 °C '
      'fournie par le modèle météo.\n\n'
      'Permet de détecter les inversions thermiques hivernales (vallées froides sous stratus '
      'et sommets doux) qui fausseraient un gradient fixe.';

  static const String windRedistribution =
      'Distingue les versants au vent (érosion et durcissement de la neige) des versants sous '
      'le vent (dépôt, surcharge et formation de plaques à vent) selon le cosinus signé entre '
      'la direction du vent et l\'exposition de la pente.';

  static const String turbulentFluxes =
      'Ajoute les échanges turbulents de chaleur sensible (effet de foehn par vent chaud) et '
      'de chaleur latente (sublimation refroidissante en air sec ou condensation fondante par pluie).';

  static const String liquidDrainage =
      'Constante de temps (défaut 4 h) de percolation gravitaire de l\'eau liquide hors de la '
      'couche active de surface (~20 cm).\n\n'
      'Une valeur courte évacue plus vite l\'eau liquide et accélère le retour vers une neige portante.';

  static const String crustThreshold =
      'Équivalent eau de glace regelée en surface (défaut 0,6 mm) nécessaire pour classer '
      'la pente en croûte de regel ou neige dure.\n\n'
      'Augmenter ce seuil ignore les fines pellicules de regel superficielles.';

  static const String powderMaxDensity =
      'Densité maximale de la couche de surface (défaut 175 kg/m³) pour qu\'une neige sèche '
      'soit encore classée en poudre fraîche plutôt qu\'en neige froide tassée.';
}
