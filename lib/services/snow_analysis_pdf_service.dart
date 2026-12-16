import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';
import 'package:cime/models/snow_analysis_report.dart';
import 'package:cime/models/snow_timeline_event.dart';

/// Générateur PDF 1.4 autonome (sans dépendance réseau ni native)
/// produisant une frise chronologique illustrée de l'évolution de la neige.
abstract final class SnowAnalysisPdfService {
  static const double _pageWidth = 595.0; // A4
  static const double _pageHeight = 842.0;
  static const double _marginX = 44.0;
  static const double _contentW = _pageWidth - 2 * _marginX;
  static const double _bottomMargin = 48.0;

  /// Construit un document PDF 1.4 valide (A4 multi-pages) avec graphiques vectoriels.
  static Uint8List buildPdf(SnowAnalysisReport r) {
    final p = r.finalProfile;
    final bera = r.bera;
    var maxDepth = math.max(20.0, p.depthCm);
    for (final ev in r.timelineEvents) {
      if (ev.depthBeforeCm > maxDepth) maxDepth = ev.depthBeforeCm;
      if (ev.depthAfterCm > maxDepth) maxDepth = ev.depthAfterCm;
    }

    final pages = <StringBuffer>[StringBuffer()];
    var y = _pageHeight - 50.0;

    void newPage() {
      pages.add(StringBuffer());
      y = _pageHeight - 50.0;
    }

    void ensureSpace(double needed) {
      if (y - needed < _bottomMargin) newPage();
    }

    StringBuffer cur() => pages.last;

    void drawText(String text, double x, double baselineY, double size,
        {bool bold = false, double gray = 0.1}) {
      final font = bold ? '/F2' : '/F1';
      final g = gray.toStringAsFixed(2);
      cur().writeln(
        'BT $font ${size.toStringAsFixed(1)} Tf $g $g $g rg '
        '1 0 0 1 ${x.toStringAsFixed(1)} ${baselineY.toStringAsFixed(1)} Tm '
        '(${_pdfEscape(_ascii(text))}) Tj ET',
      );
    }

    // 1. En-tête du rapport
    drawText('CIME - Analyse detaillee de la neige', _marginX, y, 16, bold: true);
    y -= 20;
    final depthLabel = p.depthCm >= r.config.bareSnowThresholdCm
        ? '~${p.depthCm.round()} cm'
        : 'Sol nu';
    drawText(
      '${p.quality.label} ($depthLabel)  |  ${r.elevationM.round()} m  |  '
      'Pente ${r.slopeDeg.round()} deg  |  Expo ${r.aspectCardinal}',
      _marginX,
      y,
      10.5,
      bold: true,
      gray: 0.2,
    );
    y -= 15;
    if (bera != null && bera.riskMax > 0) {
      drawText(
        'BERA ${bera.massifName} : risque ${bera.riskMax}/5'
        '${bera.dangerousAspects.isNotEmpty ? ' (orientations critiques : ${bera.dangerousAspects.join(', ')})' : ''}',
        _marginX,
        y,
        9.5,
        gray: 0.35,
      );
      y -= 15;
    }
    y -= 10;

    // 2. Une section graphique par évolution temporelle
    for (final ev in r.timelineEvents) {
      final reasonLines = _wrap(ev.reason, 86);
      final blockHeight = 20.0 + 52.0 + 10.0 + reasonLines.length * 13.0 + 18.0;
      ensureSpace(blockHeight);

      // Date + titre + épaisseur
      drawText(
        '${ev.formattedDate}  -  ${ev.title}  (${ev.depthEvolutionLabel})',
        _marginX,
        y,
        11,
        bold: true,
        gray: 0.12,
      );
      y -= 10;

      // Illustration vectorielle (carte 507 x 46 pt)
      const boxH = 46.0;
      final boxBottom = y - boxH;
      _drawVectorGraphic(
        buf: cur(),
        x: _marginX,
        y: boxBottom,
        w: _contentW,
        h: boxH,
        event: ev,
        maxDepthCm: maxDepth,
      );
      y = boxBottom - 14.0;

      // Raison expliquée en dessous
      for (final line in reasonLines) {
        drawText(line, _marginX, y, 9.5, gray: 0.30);
        y -= 13.0;
      }
      y -= 12.0;
    }

    // 3. Clause de sécurité
    ensureSpace(34);
    for (final line in _wrap(
      'Avertissement securite : aide a la decision uniquement. Consultez toujours '
      'le BERA officiel, emportez DVA, pelle et sonde, et evaluez le terrain.',
      92,
    )) {
      drawText(line, _marginX, y, 8.5, gray: 0.45);
      y -= 11.5;
    }

    return _assemblePdf(pages.map((b) => b.toString()).toList(growable: false));
  }

  static void _drawVectorGraphic({
    required StringBuffer buf,
    required double x,
    required double y,
    required double w,
    required double h,
    required SnowTimelineEvent event,
    required double maxDepthCm,
  }) {
    final c = event.qualityAfter.color;
    final r = (c.r).toStringAsFixed(3);
    final g = (c.g).toStringAsFixed(3);
    final b = (c.b).toStringAsFixed(3);
    // Version pastel pour le remplissage du manteau
    final pr = (0.72 + 0.28 * c.r).toStringAsFixed(3);
    final pg = (0.72 + 0.28 * c.g).toStringAsFixed(3);
    final pb = (0.72 + 0.28 * c.b).toStringAsFixed(3);

    // Fond clair de la carte graphique
    buf.writeln(
      'q 0.95 0.96 0.98 rg ${x.toStringAsFixed(1)} ${y.toStringAsFixed(1)} '
      '${w.toStringAsFixed(1)} ${h.toStringAsFixed(1)} re f',
    );

    final groundY = y + 6.0;
    final maxPackH = h * 0.62;
    final hBefore =
        (event.depthBeforeCm / maxDepthCm).clamp(0.08, 1.0) * maxPackH;
    final hAfter =
        (event.depthAfterCm / maxDepthCm).clamp(0.08, 1.0) * maxPackH;
    final x0 = x + 10.0;
    final x1 = x + w - 10.0;
    final y0 = groundY + hBefore;
    final y1 = groundY + hAfter;

    // Polygone du manteau neigeux (avant -> après)
    buf.writeln(
      '$pr $pg $pb rg ${x0.toStringAsFixed(1)} ${groundY.toStringAsFixed(1)} m '
      '${x0.toStringAsFixed(1)} ${y0.toStringAsFixed(1)} l '
      '${x1.toStringAsFixed(1)} ${y1.toStringAsFixed(1)} l '
      '${x1.toStringAsFixed(1)} ${groundY.toStringAsFixed(1)} l h f',
    );

    // Ligne supérieure colorée
    final strokeW =
        event.type == SnowTimelineEventType.refreezeCrust ? '2.4' : '1.5';
    buf.writeln(
      '$r $g $b RG $strokeW w ${x0.toStringAsFixed(1)} ${y0.toStringAsFixed(1)} m '
      '${x1.toStringAsFixed(1)} ${y1.toStringAsFixed(1)} l S',
    );

    // Pictogramme vectoriel simple selon le type d'événement
    final iconX = x + w - 28.0;
    final iconY = y + h - 13.0;
    if (event.type == SnowTimelineEventType.snowfall) {
      buf.writeln('$r $g $b rg');
      for (var i = 0; i < 4; i++) {
        final dx = x + 40.0 + i * 34.0;
        final dy = iconY - (i.isEven ? 0.0 : 4.0);
        buf.writeln('${dx.toStringAsFixed(1)} ${dy.toStringAsFixed(1)} 2.5 2.5 re f');
      }
    } else if (event.type == SnowTimelineEventType.windEvent) {
      buf.writeln('0.35 0.42 0.50 RG 1.2 w');
      for (var i = 0; i < 3; i++) {
        final ly = iconY + 3.0 - i * 4.5;
        buf.writeln(
          '${(x + 24 + i * 10).toStringAsFixed(1)} ${ly.toStringAsFixed(1)} m '
          '${(x + 74 + i * 10).toStringAsFixed(1)} ${ly.toStringAsFixed(1)} l S',
        );
      }
    } else if (event.type == SnowTimelineEventType.meltCycle) {
      buf.writeln(
        '0.95 0.62 0.05 rg ${(iconX - 4).toStringAsFixed(1)} ${(iconY - 4).toStringAsFixed(1)} 8 8 re f',
      );
    } else if (event.type == SnowTimelineEventType.rainOnSnow) {
      buf.writeln('0.05 0.52 0.80 RG 1.2 w');
      for (var i = 0; i < 5; i++) {
        final rx = x + 36.0 + i * 26.0;
        buf.writeln(
          '${rx.toStringAsFixed(1)} ${(iconY + 4).toStringAsFixed(1)} m '
          '${(rx - 3).toStringAsFixed(1)} ${(iconY - 4).toStringAsFixed(1)} l S',
        );
      }
    }
    buf.writeln('Q');
  }

  static Uint8List _assemblePdf(List<String> pageStreams) {
    final objects = <String>[
      '<< /Type /Catalog /Pages 2 0 R >>',
      '',
      '<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica >>',
      '<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica-Bold >>',
    ];

    final pageIds = <int>[];
    for (final stream in pageStreams) {
      final contentId = objects.length + 1;
      final streamBytes = latin1.encode(stream);
      objects.add(
        '<< /Length ${streamBytes.length} >>\nstream\n$stream\nendstream',
      );
      final pageId = objects.length + 1;
      pageIds.add(pageId);
      objects.add(
        '<< /Type /Page /Parent 2 0 R '
        '/MediaBox [0 0 ${_pageWidth.round()} ${_pageHeight.round()}] '
        '/Resources << /Font << /F1 3 0 R /F2 4 0 R >> >> '
        '/Contents $contentId 0 R >>',
      );
    }

    final kids = pageIds.map((id) => '$id 0 R').join(' ');
    objects[1] = '<< /Type /Pages /Kids [$kids] /Count ${pageIds.length} >>';

    final out = StringBuffer('%PDF-1.4\n');
    final offsets = <int>[0];
    for (var i = 0; i < objects.length; i++) {
      offsets.add(out.length);
      out.write('${i + 1} 0 obj\n${objects[i]}\nendobj\n');
    }

    final xrefPos = out.length;
    out.write('xref\n0 ${objects.length + 1}\n');
    out.write('0000000000 65535 f \n');
    for (var i = 1; i < offsets.length; i++) {
      out.write('${offsets[i].toString().padLeft(10, '0')} 00000 n \n');
    }
    out.write(
      'trailer\n<< /Size ${objects.length + 1} /Root 1 0 R >>\n'
      'startxref\n$xrefPos\n%%EOF\n',
    );
    return Uint8List.fromList(latin1.encode(out.toString()));
  }

  static List<String> _wrap(String text, int maxChars) {
    final words = text.split(RegExp(r'\s+'));
    final lines = <String>[];
    final current = StringBuffer();
    for (final w in words) {
      if (w.isEmpty) continue;
      if (current.isEmpty) {
        current.write(w);
      } else if (current.length + 1 + w.length <= maxChars) {
        current.write(' $w');
      } else {
        lines.add(current.toString());
        current
          ..clear()
          ..write(w);
      }
    }
    if (current.isNotEmpty) lines.add(current.toString());
    return lines;
  }

  static String _ascii(String input) {
    const map = <String, String>{
      'é': 'e', 'è': 'e', 'ê': 'e', 'ë': 'e',
      'à': 'a', 'â': 'a', 'ä': 'a',
      'î': 'i', 'ï': 'i',
      'ô': 'o', 'ö': 'o',
      'ù': 'u', 'û': 'u', 'ü': 'u',
      'ç': 'c', 'É': 'E', 'È': 'E', 'Ê': 'E', 'À': 'A', 'Ç': 'C',
      '°': ' deg', '³': '3', '²': '2',
      '—': '-', '–': '-', '’': "'", '«': '"', '»': '"',
      '≥': '>=', '≤': '<=', '→': '->', '·': '|', '…': '...',
    };
    final sb = StringBuffer();
    for (final rune in input.runes) {
      final ch = String.fromCharCode(rune);
      if (map.containsKey(ch)) {
        sb.write(map[ch]);
      } else if (rune >= 32 && rune <= 126) {
        sb.write(ch);
      } else {
        sb.write(' ');
      }
    }
    return sb.toString();
  }

  static String _pdfEscape(String s) =>
      s.replaceAll(r'\', r'\\').replaceAll('(', r'\(').replaceAll(')', r'\)');
}
