// SPDX-License-Identifier: MPL-2.0
// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'dart:math' as math;
import 'package:xml/xml.dart';
import 'package:cime/models/weather_hour.dart';

/// Hauteur de neige officielle BERA par tranche d'altitude et versant (Nord / Sud).
final class BeraSnowLevel {
  const BeraSnowLevel({
    required this.elevationM,
    required this.northDepthCm,
    required this.southDepthCm,
  });

  final double elevationM;
  final double northDepthCm;
  final double southDepthCm;

  /// Interpole la hauteur BERA selon l'orientation de la pente (0° = Nord, 180° = Sud).
  double depthForAspect(double aspectDeg) {
    final northWeight =
        0.5 * (1.0 + math.cos(aspectDeg * math.pi / 180.0));
    return southDepthCm + (northDepthCm - southDepthCm) * northWeight;
  }
}

/// Bulletin d'Estimation du Risque d'Avalanche (BERA officiel Météo-France DPBRA).
final class BeraBulletin {
  const BeraBulletin({
    required this.massifId,
    required this.massifName,
    required this.publishedAtUtc,
    required this.riskMax,
    required this.riskLow,
    required this.riskHigh,
    this.altitudeLimitM,
    this.dangerousAspects = const <String>[],
    this.riskComment = '',
    this.stabilitySummary = '',
    this.snowpackSummary = '',
    this.snowLevels = const <BeraSnowLevel>[],
    this.recentFreshSnow24hCm,
  });

  final int massifId;
  final String massifName;
  final DateTime publishedAtUtc;
  final int riskMax; // 1..5
  final int riskLow;
  final int riskHigh;
  final int? altitudeLimitM;
  final List<String> dangerousAspects;
  final String riskComment;
  final String stabilitySummary;
  final String snowpackSummary;
  final List<BeraSnowLevel> snowLevels;
  final double? recentFreshSnow24hCm;

  /// Convertit `<ENNEIGEMENT>` en points d'ancrage PAVA adaptés à l'orientation de la pente.
  List<SnowAnchorPoint> anchorsForAspect(double aspectDeg) {
    if (snowLevels.isEmpty) return const <SnowAnchorPoint>[];
    return snowLevels
        .map(
          (lvl) => SnowAnchorPoint(
            elevationM: lvl.elevationM,
            depthCm: lvl.depthForAspect(aspectDeg),
          ),
        )
        .toList(growable: false);
  }

  String get riskLabel => switch (riskMax) {
        1 => '1 — Faible',
        2 => '2 — Limité',
        3 => '3 — Marqué',
        4 => '4 — Fort',
        5 => '5 — Très fort',
        _ => 'Non publié',
      };

  /// Indice de risque (1..5) applicable à l'altitude du point inspecté.
  int riskForElevation(double elevationM) {
    final limit = altitudeLimitM;
    if (limit != null && riskLow > 0 && riskHigh > 0) {
      return elevationM >= limit ? riskHigh : riskLow;
    }
    return riskMax;
  }

  /// Parseur XML pur d'un bulletin officiel Météo-France (`DPBRA/v1/massif/BRA?format=xml`).
  static BeraBulletin? parseXml(
    String xmlBody, {
    required int massifId,
    required String massifName,
  }) {
    try {
      final doc = XmlDocument.parse(xmlBody);
      final root = doc.rootElement;
      final dateStr = root.getAttribute('DATEBULLETIN') ?? '';
      final published = DateTime.tryParse(dateStr)?.toUtc() ?? DateTime.now().toUtc();

      final risquesEl = root.findAllElements('RISQUE').firstOrNull;
      final riskMax = int.tryParse(risquesEl?.getAttribute('RISQUEMAXI') ?? '') ?? 0;
      final risk1 = int.tryParse(risquesEl?.getAttribute('RISQUE1') ?? '') ?? riskMax;
      final risk2 = int.tryParse(risquesEl?.getAttribute('RISQUE2') ?? '') ?? riskMax;
      final altLim = int.tryParse(risquesEl?.getAttribute('ALTITUDE') ?? '');
      final comment = (risquesEl?.getAttribute('COMMENTAIRE') ?? '').trim();

      final pentesEl = root.findAllElements('PENTE').firstOrNull;
      const dirs = <String>['N', 'NE', 'E', 'SE', 'S', 'SW', 'W', 'NW'];
      const frDirs = <String>['N', 'NE', 'E', 'SE', 'S', 'SO', 'O', 'NO'];
      final dangerous = <String>[];
      if (pentesEl != null) {
        for (var i = 0; i < dirs.length; i++) {
          final v = (pentesEl.getAttribute(dirs[i]) ?? '').toLowerCase();
          if (v == 'true' || v == '1') {
            dangerous.add(frDirs[i]);
          }
        }
      }

      final stability = _extractText(root, 'STABILITE');
      final snowpack = _extractText(root, 'QUALITE');
      final snowLevels = _extractSnowLevels(root);
      final fresh24h = _extractRecentFreshSnow24hCm(root);

      return BeraBulletin(
        massifId: massifId,
        massifName: massifName,
        publishedAtUtc: published,
        riskMax: riskMax.clamp(0, 5),
        riskLow: risk1.clamp(0, 5),
        riskHigh: risk2.clamp(0, 5),
        altitudeLimitM: altLim,
        dangerousAspects: dangerous,
        riskComment: comment,
        stabilitySummary: stability,
        snowpackSummary: snowpack,
        snowLevels: snowLevels,
        recentFreshSnow24hCm: fresh24h,
      );
    } catch (_) {
      return null;
    }
  }

  static List<BeraSnowLevel> _extractSnowLevels(XmlElement root) {
    final levels = <BeraSnowLevel>[];
    for (final el in root.findAllElements('NIVEAU')) {
      final alti = double.tryParse(el.getAttribute('ALTI') ?? '');
      final n = double.tryParse(el.getAttribute('N') ?? '');
      final s = double.tryParse(el.getAttribute('S') ?? '');
      if (alti == null || !alti.isFinite) continue;
      if (n == null && s == null) continue;
      final north = (n ?? s ?? 0.0).clamp(0.0, 800.0);
      final south = (s ?? n ?? 0.0).clamp(0.0, 800.0);
      levels.add(
        BeraSnowLevel(
          elevationM: alti,
          northDepthCm: north,
          southDepthCm: south,
        ),
      );
    }
    levels.sort((a, b) => a.elevationM.compareTo(b.elevationM));
    return List<BeraSnowLevel>.unmodifiable(levels);
  }

  static double? _extractRecentFreshSnow24hCm(XmlElement root) {
    double? latest;
    for (final el in root.findAllElements('NEIGE24H')) {
      final raw = el.getAttribute('SS241') ??
          el.getAttribute('SS242') ??
          el.getAttribute('VAL');
      final parsed = double.tryParse(raw ?? '');
      if (parsed != null && parsed.isFinite && parsed >= 0.0) {
        latest = parsed;
      }
    }
    return latest;
  }

  static String _extractText(XmlElement root, String tagName) {
    final el = root.findAllElements(tagName).firstOrNull;
    if (el == null) return '';
    final textEl = el.findAllElements('TEXTE').firstOrNull;
    return (textEl?.innerText ?? el.innerText).replaceAll(RegExp(r'\s+'), ' ').trim();
  }
}
