import 'package:xml/xml.dart';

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
      );
    } catch (_) {
      return null;
    }
  }

  static String _extractText(XmlElement root, String tagName) {
    final el = root.findAllElements(tagName).firstOrNull;
    if (el == null) return '';
    final textEl = el.findAllElements('TEXTE').firstOrNull;
    return (textEl?.innerText ?? el.innerText).replaceAll(RegExp(r'\s+'), ' ').trim();
  }
}
