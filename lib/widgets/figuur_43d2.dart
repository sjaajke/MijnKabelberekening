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

import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import '../berekening/verjonging.dart';

/// Schematische weergave van NEN 1010 figuur 43.D.2 (driehoeksregel)
/// met de berekende lengtes L1, L2, AO, ON en de werkelijke lengte van S2.
class Figuur43D2Widget extends StatelessWidget {
  final Figuur43D2 figuur;
  final String titel;

  const Figuur43D2Widget({super.key, required this.figuur, required this.titel});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AspectRatio(
          aspectRatio: 1.9,
          child: CustomPaint(
            painter: _Painter(
              figuur,
              lijn: theme.colorScheme.onSurface,
              accent: theme.colorScheme.primary,
              grijs: theme.colorScheme.outline,
              ok: Colors.green.shade600,
              fout: Colors.red.shade600,
              tekst: theme.textTheme.bodySmall ?? const TextStyle(fontSize: 12),
            ),
          ),
        ),
        const SizedBox(height: 4),
        Text(titel,
            style: theme.textTheme.bodySmall
                ?.copyWith(fontStyle: FontStyle.italic, color: theme.colorScheme.outline)),
      ],
    );
  }
}

class _Painter extends CustomPainter {
  final Figuur43D2 f;
  final Color lijn, accent, grijs, ok, fout;
  final TextStyle tekst;

  _Painter(this.f,
      {required this.lijn,
      required this.accent,
      required this.grijs,
      required this.ok,
      required this.fout,
      required this.tekst});

  static const _links = 90.0, _rechts = 90.0, _boven = 44.0, _onder = 22.0;

  @override
  void paint(Canvas canvas, Size size) {
    final b = size.width - _links - _rechts;
    final h = (size.height - _boven - _onder) / 1.15;
    Offset p(double x, double y) => Offset(_links + x * b, _boven + y * h);

    final a = p(0, 0), bb = p(1, 0), o = p(f.xO, 0), m = p(0, 1), n = p(f.xO, f.yN);

    // Toelaatbaar gebied: driehoek BON.
    canvas.drawPath(
      Path()..moveTo(o.dx, o.dy)..lineTo(bb.dx, bb.dy)..lineTo(n.dx, n.dy)..close(),
      Paint()..color = accent.withValues(alpha: 0.12),
    );

    final dun = Paint()
      ..color = grijs
      ..strokeWidth = 1;
    final dik = Paint()
      ..color = lijn
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    final schuin = Paint()
      ..color = accent
      ..strokeWidth = 1.5;

    // AM (L2) en hypotenusa BM.
    canvas.drawLine(a, m, dun);
    canvas.drawLine(bb, m, schuin);
    // Hoofdleiding S1: A → O (dik), O → B (dun, max. bereik L1).
    canvas.drawLine(a, o, dik);
    canvas.drawLine(o, bb, dun);
    // ON gestippeld.
    _stippel(canvas, o, n, schuin);

    // Werkelijke S2, iets rechts van ON.
    final kleur = f.ok ? ok : fout;
    final s2Begin = o.translate(7, 0);
    final s2Eind = p(f.xO, f.yS2).translate(7, 0);
    canvas.drawLine(
        s2Begin,
        s2Eind,
        Paint()
          ..color = kleur
          ..strokeWidth = 3
          ..strokeCap = StrokeCap.round);
    if (f.s2Afgekapt) {
      _tekst(canvas, '…', s2Eind.translate(0, 2), kleur: kleur, uitlijning: _U.boven);
    }

    // Punten.
    for (final pt in [a, o, bb, m, n]) {
      canvas.drawCircle(pt, 3, Paint()..color = lijn);
    }
    // P1 bij A.
    canvas.drawRect(Rect.fromCenter(center: a.translate(-16, 0), width: 14, height: 10),
        Paint()..color = lijn);
    canvas.drawLine(a.translate(-9, 0), a, dik);

    // Letters.
    _tekst(canvas, 'P1', a.translate(-16, -8), uitlijning: _U.onder);
    _tekst(canvas, 'A', a.translate(0, -6), uitlijning: _U.onder, vet: true);
    // O niet over A of B heen als de punten (bijna) samenvallen.
    final xO = o.dx < a.dx + 12
        ? a.dx + 12
        : (o.dx > bb.dx - 12 ? bb.dx - 12 : o.dx);
    _tekst(canvas, 'O', Offset(xO, o.dy - 6), uitlijning: _U.onder, vet: true);
    _tekst(canvas, 'B', bb.translate(0, -6), uitlijning: _U.onder, vet: true);
    _tekst(canvas, 'M', m.translate(-6, 0), uitlijning: _U.links, vet: true);
    _tekst(canvas, 'N', n.translate(14, 4), uitlijning: _U.rechtsBoven, vet: true);

    // Maten.
    _tekst(canvas, 'S1:  AO = ${_m(f.aoM)}', a.translate(-4, -40),
        uitlijning: _U.rechtsBoven);
    _tekst(canvas, 'L1 = ${_m(f.l1M)}', bb.translate(10, -14), uitlijning: _U.rechts);
    _tekst(canvas, 'L2 = ${_m(f.l2M)}', Offset(a.dx - 6, (a.dy + m.dy) / 2),
        uitlijning: _U.links);
    _tekst(canvas, 'ON = ${_m(f.onM)}', n.translate(28, 4),
        uitlijning: _U.rechtsBoven, kleur: accent);
    final yOn = n.dy + 12;
    var yS2 = (s2Begin.dy + s2Eind.dy) / 2;
    if ((yS2 - yOn).abs() < 17) yS2 = yOn + 17;
    _tekst(canvas, 'S2 = ${_m(f.lS2M)}', Offset(s2Eind.dx + 6, yS2),
        uitlijning: _U.rechts, kleur: kleur, vet: true);
  }

  void _stippel(Canvas c, Offset van, Offset naar, Paint paint) {
    final d = naar - van;
    final lengte = d.distance;
    if (lengte <= 0) return;
    final r = d / lengte;
    for (var s = 0.0; s < lengte; s += 8) {
      final e = (s + 4).clamp(0.0, lengte);
      c.drawLine(van + r * s, van + r * e, paint);
    }
  }

  void _tekst(Canvas c, String t, Offset pos,
      {_U uitlijning = _U.boven, Color? kleur, bool vet = false}) {
    final tp = TextPainter(
      text: TextSpan(
          text: t,
          style: tekst.copyWith(
              color: kleur ?? lijn, fontWeight: vet ? FontWeight.bold : null)),
      textDirection: ui.TextDirection.ltr,
    )..layout();
    final o = switch (uitlijning) {
      _U.boven => Offset(pos.dx - tp.width / 2, pos.dy),
      _U.onder => Offset(pos.dx - tp.width / 2, pos.dy - tp.height),
      _U.links => Offset(pos.dx - tp.width, pos.dy - tp.height / 2),
      _U.rechts => Offset(pos.dx, pos.dy - tp.height / 2),
      _U.rechtsBoven => Offset(pos.dx, pos.dy),
    };
    tp.paint(c, o);
  }

  static String _m(double v) => '${v.toStringAsFixed(1)} m';

  @override
  bool shouldRepaint(covariant _Painter old) =>
      old.f.l1M != f.l1M ||
      old.f.l2M != f.l2M ||
      old.f.aoM != f.aoM ||
      old.f.lS2M != f.lS2M ||
      old.lijn != lijn;
}

enum _U { boven, onder, links, rechts, rechtsBoven }
