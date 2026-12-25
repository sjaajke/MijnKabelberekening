// Copyright (C) 2026 Jay Smeekes
//
// This file is part of MijnKabelberekening.
//
// MijnKabelberekening is free software: you can redistribute it and/or modify
// it under the terms of the GNU General Public License as published by
// the Free Software Foundation, either version 3 of the License, or
// (at your option) any later version.
//
// MijnKabelberekening is distributed in the hope that it will be useful,
// but WITHOUT ANY WARRANTY; without even the implied warranty of
// MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE. See the
// GNU General Public License for more details.
//
// You should have received a copy of the GNU General Public License
// along with MijnKabelberekening. If not, see <https://www.gnu.org/licenses/>.

import 'dart:typed_data';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import '../l10n/app_localizations.dart';
import '../models/invoer.dart';
import '../models/kabel_boom.dart';
import '../models/resultaten.dart';
import 'rapport.dart';
import 'verjonging.dart';

/// Breedte (in tekens) van de eerste kolom in de PDF; ruimer dan in de
/// kopieertekst en Excel-export.
const _pdfKolom1 = 35;

/// Lettergrootte van de gewone rapporttekst.
const _pdfTekst = 8.0;

/// Een sectiekop komt op een nieuwe pagina als er minder ruimte (in punten)
/// over is dan voor de kop plus enkele regels inhoud.
const _ruimteOnderKop = 70.0;

/// Breedte van de labelkolom in punten; een teken in NotoSansMono is 0,6 em.
const _pdfKolom1Breedte = _pdfKolom1 * 0.6 * _pdfTekst;

Future<Uint8List> berekeningRapportPdf(
    Invoer inv, Resultaten r, AppLocalizations l10n,
    {VerjongingInvoer? verjonging}) async {
  // NotoSans heeft volledige Unicode-ondersteuning (φ, Ω, Δ, √, ─, ═, enz.)
  // NotoSansRegular dient als fallback voor wiskundige symbolen die
  // NotoSansMono niet bevat (bijv. √ U+221A).
  final fontRegular = await PdfGoogleFonts.notoSansRegular();
  final fontBold = await PdfGoogleFonts.notoSansBold();
  final fontMono = await PdfGoogleFonts.notoSansMonoRegular();

  final doc = pw.Document();

  final tekst = berekeningRapportTekst(inv, r, l10n,
      verjonging: verjonging, kolom1: _pdfKolom1);
  final regels = tekst.split('\n');

  // Figuur 43.D.2 vóór de conclusie van de verjongingssectie.
  pw.Widget? figuur;
  var figuurIndex = -1;
  if (verjonging != null) {
    final v = verjonging.metBasis(inv);
    final f = Figuur43D2.van(v, Verjonging.bereken(v));
    final start = regels.indexOf(l10n.rapportVerjonging);
    if (f != null && start >= 0) {
      figuurIndex = regels.indexWhere((x) => x == l10n.sectVerjConclusie, start);
      figuur = _figuur43D2Pdf(f, l10n.rapportFiguur43D2, fontRegular, fontBold);
    }
  }

  doc.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.symmetric(horizontal: 32, vertical: 40),
      build: (context) {
        final widgets = <pw.Widget>[];

        for (var i = 0; i < regels.length; i++) {
          final regel = regels[i];
          if (i == figuurIndex && figuur != null) {
            widgets.add(figuur);
            widgets.add(pw.SizedBox(height: 6));
          }

          if (i + 1 < regels.length && _isSectieKop(regels, i + 1)) {
            widgets.add(pw.NewPage(freeSpace: _ruimteOnderKop));
          }
          if (regel.startsWith('═') || regel.startsWith('─')) {
            widgets.add(
              pw.Container(
                margin: const pw.EdgeInsets.symmetric(vertical: 2),
                height: 0.5,
                color: PdfColors.grey600,
              ),
            );
          } else if (regel.isEmpty) {
            widgets.add(pw.SizedBox(height: 5));
          } else {
            final isHoofdTitel = i == 0;
            final isSectieKop =
                i > 0 && _isSectieKop(regels, i);

            widgets.add(
              _tekstRegel(
                regel,
                pw.TextStyle(
                  font: isSectieKop || isHoofdTitel ? fontBold : fontMono,
                  fontFallback: [fontRegular, fontBold],
                  fontSize: isHoofdTitel ? 11 : (isSectieKop ? 9 : _pdfTekst),
                ),
                inKolommen: !isSectieKop && !isHoofdTitel,
              ),
            );
          }
        }

        return widgets;
      },
    ),
  );

  return doc.save();
}

/// Een sectiekop volgt op een lege regel plus scheidingslijn; de regel ná de
/// lijn ónder de kop is gewone inhoud.
bool _isSectieKop(List<String> regels, int index) {
  if (index <= 0) return false;
  if (index >= 2 && regels[index - 2].isNotEmpty) return false;
  final vorige = regels[index - 1];
  return vorige.startsWith('─') || vorige.startsWith('═');
}

/// Zet één rapportregel om naar tekst. Label/waarde-regels krijgen de waarde op
/// een vaste positie: [_sanitizeVoorPdf] maakt labels langer (φ → phi), waardoor
/// uitvullen met spaties de waarde zou laten verspringen.
pw.Widget _tekstRegel(String regel, pw.TextStyle stijl,
    {required bool inKolommen}) {
  if (inKolommen &&
      regel.length > _pdfKolom1 &&
      regel.substring(_pdfKolom1 - 2, _pdfKolom1) == '  ') {
    return pw.Row(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.SizedBox(
          width: _pdfKolom1Breedte,
          child: pw.Text(
              _sanitizeVoorPdf(regel.substring(0, _pdfKolom1).trimRight()),
              style: stijl),
        ),
        pw.Expanded(
          child: pw.Text(_sanitizeVoorPdf(regel.substring(_pdfKolom1)),
              style: stijl),
        ),
      ],
    );
  }
  return pw.Text(_sanitizeVoorPdf(regel), style: stijl);
}

/// Vervangt Unicode-symbolen die NotoSansMono niet bevat door ASCII-equivalenten.
String _sanitizeVoorPdf(String s) => s
    .replaceAll('.ΔU', '.dU') // tabelkop: zelfde lengte houden
    .replaceAll('Ω', 'Ohm')
    .replaceAll('²', '^2')
    .replaceAll('³', '^3')
    .replaceAll('√', 'sqrt')
    .replaceAll('≤', '<=')
    .replaceAll('≥', '>=')
    .replaceAll('≠', '!=')
    .replaceAll('Δ', 'Delta')
    .replaceAll('θ', 'theta')
    .replaceAll('λ', 'lambda')
    .replaceAll('μ', 'u')
    .replaceAll('ξ', 'xi')
    .replaceAll('π', 'pi')
    .replaceAll('φ', 'phi')
    .replaceAll('°', 'deg')
    .replaceAll('×', 'x')
    .replaceAll('·', '.')
    .replaceAll('→', '->')
    .replaceAll('−', '-')
    .replaceAll('–', '-')
    .replaceAll('—', '-')
    .replaceAll('☀', '(zon)')
    .replaceAll('✓', 'OK')
    .replaceAll('✗', 'NIET OK')
    .replaceAll('↑', '^')
    .replaceAll('↓', 'v');


Future<Uint8List> boomRapportPdf(
    KabelBoom boom, AppLocalizations l10n) async {
  final fontRegular = await PdfGoogleFonts.notoSansRegular();
  final fontBold = await PdfGoogleFonts.notoSansBold();
  final fontMono = await PdfGoogleFonts.notoSansMonoRegular();

  final doc = pw.Document();

  // ── Pagina 1+: kabelnet-overzicht ─────────────────────────────────────────
  _voegTekstPaginaToe(doc, boomRapportTekst(boom, l10n, kolom1: _pdfKolom1),
      fontRegular: fontRegular, fontBold: fontBold, fontMono: fontMono);

  // ── Vervolg: volledige kabelberekeningsrapport per berekende leiding ───────
  // Diepte-eerst volgorde (zelfde als boomRapportTekst).
  void voegLeidingToe(String? parentId) {
    for (final node in boom.nodes.where((n) => n.parentId == parentId)) {
      final r = node.resultaten;
      if (r != null) {
        try {
          final tekst = berekeningRapportTekst(node.invoer, r, l10n,
              kolom1: _pdfKolom1);
          _voegTekstPaginaToe(
            doc,
            'LEIDING: ${node.naam}\n$tekst',
            fontRegular: fontRegular,
            fontBold: fontBold,
            fontMono: fontMono,
          );
        } catch (_) {
          // Sla over als rapport voor deze leiding niet gegenereerd kan worden
        }
      }
      voegLeidingToe(node.id);
    }
  }
  voegLeidingToe(null);

  return doc.save();
}

void _voegTekstPaginaToe(
  pw.Document doc,
  String tekst, {
  required pw.Font fontRegular,
  required pw.Font fontBold,
  required pw.Font fontMono,
}) {
  final regels = tekst.split('\n');
  doc.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.symmetric(horizontal: 32, vertical: 40),
      build: (context) {
        final widgets = <pw.Widget>[];
        for (var i = 0; i < regels.length; i++) {
          final regel = regels[i];
          if (i + 1 < regels.length && _isSectieKop(regels, i + 1)) {
            widgets.add(pw.NewPage(freeSpace: _ruimteOnderKop));
          }
          if (regel.startsWith('═') || regel.startsWith('─')) {
            widgets.add(pw.Container(
              margin: const pw.EdgeInsets.symmetric(vertical: 2),
              height: 0.5,
              color: PdfColors.grey600,
            ));
          } else if (regel.isEmpty) {
            widgets.add(pw.SizedBox(height: 5));
          } else {
            final isHoofdTitel = i == 0;
            final isSectieKop = i > 0 && _isSectieKop(regels, i);
            widgets.add(_tekstRegel(
                regel,
                pw.TextStyle(
                  font: isSectieKop || isHoofdTitel ? fontBold : fontMono,
                  fontFallback: [fontRegular, fontBold],
                  fontSize: isHoofdTitel ? 11 : (isSectieKop ? 9 : _pdfTekst),
                ),
                inKolommen: !isSectieKop && !isHoofdTitel,
              ));
          }
        }
        return widgets;
      },
    ),
  );
}

/// Schematische figuur 43.D.2 (driehoeksregel) voor het PDF-rapport.
/// Tekent in top-links-coördinaten; de PDF-canvas heeft de oorsprong linksonder.
pw.Widget _figuur43D2Pdf(
    Figuur43D2 f, String bijschrift, pw.Font font, pw.Font fontVet) {
  const breedte = 440.0, hoogte = 200.0;
  const links = 60.0, rechts = 80.0, boven = 34.0, onder = 16.0;
  const b = breedte - links - rechts;
  const h = (hoogte - boven - onder) / 1.15;
  double px(double x) => links + x * b;
  double py(double y) => boven + y * h;

  final kleurS2 = f.ok ? PdfColors.green700 : PdfColors.red700;
  final xO = px(f.xO), xB = px(1), xA = px(0);
  final y0 = py(0), yM = py(1), yN = py(f.yN), yS2 = py(f.yS2);

  void painter(PdfGraphics c, PdfPoint size) {
    double y(double v) => size.y - v; // omzetten naar PDF-coördinaten
    // Driehoek BON
    c
      ..setFillColor(PdfColors.blue50)
      ..moveTo(xO, y(y0))
      ..lineTo(xB, y(y0))
      ..lineTo(xO, y(yN))
      ..closePath()
      ..fillPath();
    // AM dun
    c
      ..setStrokeColor(PdfColors.grey600)
      ..setLineWidth(0.6)
      ..drawLine(xA, y(y0), xA, y(yM))
      ..strokePath();
    // OB dun
    c
      ..drawLine(xO, y(y0), xB, y(y0))
      ..strokePath();
    // BM
    c
      ..setStrokeColor(PdfColors.blue800)
      ..setLineWidth(1)
      ..drawLine(xB, y(y0), xA, y(yM))
      ..strokePath();
    // ON gestippeld
    c
      ..setLineDashPattern([3, 2])
      ..drawLine(xO, y(y0), xO, y(yN))
      ..strokePath()
      ..setLineDashPattern();
    // S1 (A → O) dik
    c
      ..setStrokeColor(PdfColors.black)
      ..setLineWidth(2.2)
      ..drawLine(xA - 8, y(y0), xO, y(y0))
      ..strokePath();
    // Werkelijke S2
    c
      ..setStrokeColor(kleurS2)
      ..setLineWidth(2.2)
      ..drawLine(xO + 5, y(y0), xO + 5, y(yS2))
      ..strokePath();
    // P1
    c
      ..setFillColor(PdfColors.black)
      ..drawRect(xA - 22, y(y0) - 4, 12, 8)
      ..fillPath();
    // Punten
    for (final pt in [(xA, y0), (xO, y0), (xB, y0), (xA, yM), (xO, yN)]) {
      c
        ..drawEllipse(pt.$1, y(pt.$2), 2, 2)
        ..fillPath();
    }
  }

  // Labels uit elkaar houden als punten (bijna) samenvallen.
  final xLetterO = (xO - 2).clamp(xA + 6, xB - 10).toDouble();
  final yLabelOn = yN + 3;
  var yLabelS2 = (y0 + yS2) / 2 - 4;
  if ((yLabelS2 - yLabelOn).abs() < 10) yLabelS2 = yLabelOn + 10;

  String m(double v) => '${v.toStringAsFixed(1)} m';
  pw.Widget label(double x, double yTop, String t,
          {PdfColor kleur = PdfColors.black, bool vet = false}) =>
      pw.Positioned(
        left: x,
        top: yTop,
        child: pw.Text(t,
            style: pw.TextStyle(
                font: vet ? fontVet : font, fontSize: 7, color: kleur)),
      );

  return pw.Column(
    crossAxisAlignment: pw.CrossAxisAlignment.start,
    children: [
      pw.SizedBox(
        width: breedte,
        height: hoogte,
        child: pw.Stack(children: [
          pw.CustomPaint(size: const PdfPoint(breedte, hoogte), painter: painter),
          label(xA - 24, y0 - 15, 'P1', vet: true),
          label(xA - 2, y0 - 15, 'A', vet: true),
          label(xLetterO, y0 - 15, 'O', vet: true),
          label(xB - 2, y0 - 15, 'B', vet: true),
          label(xA - 12, yM - 4, 'M', vet: true),
          label(xO + 10, yLabelOn, 'N', vet: true),
          label(xA - 2, y0 - 28, 'S1:  AO = ${m(f.aoM)}'),
          label(xB + 8, y0 - 15, 'L1 = ${m(f.l1M)}'),
          // L2 links van AM, rechts uitgelijnd tegen de lijn.
          pw.Positioned(
            right: breedte - xA + 5,
            top: (y0 + yM) / 2 - 4,
            child: pw.Text('L2 = ${m(f.l2M)}',
                style: pw.TextStyle(font: font, fontSize: 7)),
          ),
          label(xO + 18, yLabelOn, 'ON = ${m(f.onM)}',
              kleur: PdfColors.blue800),
          label(xO + 10, yLabelS2,
              'S2 = ${m(f.lS2M)}${f.s2Afgekapt ? ' (afgekapt)' : ''}',
              kleur: kleurS2, vet: true),
        ]),
      ),
      pw.Text(_sanitizeVoorPdf(bijschrift),
          style: pw.TextStyle(
              font: font, fontSize: 7, fontStyle: pw.FontStyle.italic)),
    ],
  );
}
