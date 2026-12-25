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

import 'dart:math' as math;
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/widgets.dart';
import 'package:mijnkabelberekening/berekening/ontwerper.dart';
import 'package:mijnkabelberekening/berekening/rapport.dart';
import 'package:mijnkabelberekening/berekening/verjonging.dart';
import 'package:mijnkabelberekening/l10n/app_localizations.dart';
import 'package:mijnkabelberekening/models/enums.dart';
import 'package:mijnkabelberekening/models/invoer.dart';

void main() {
  final basis = Invoer.standaard(); // 3-fase 400 V, Cu PVC 5-aderig, C, 30 °C

  VerjongingInvoer maak({
    double s1 = 10,
    double ao = 20,
    double s2 = 2.5,
    double l2 = 10,
    double ib = 10,
    BeveiligingType type = BeveiligingType.mcbB,
    double inA = 16,
    P2Invoer p2 = const P2Invoer(),
    int n2 = 1,
    Invoer? hoofd,
  }) =>
      VerjongingInvoer(
        basis: hoofd ?? basis,
        nParallelVerjongd: n2,
        doorsnedeHoofdmm2: s1,
        lengteHoofdM: ao,
        doorsnedeVerjongdmm2: s2,
        lengteVerjongdM: l2,
        ibA: ib,
        beveiligingType: type,
        inA: inA,
        p2: p2,
      );

  const nl = AppLocalizations(Locale('nl'));

  group('I2 (overeengekomen aanspreekstroom)', () {
    test('MCB: 1,45 × In', () {
      expect(overeengekomenAanspreekstroom(BeveiligingType.mcbC, 16),
          closeTo(23.2, 1e-9));
    });
    test('gG: 2,1 / 1,9 / 1,6 × In', () {
      expect(overeengekomenAanspreekstroom(BeveiligingType.gg5, 4), 8.4);
      expect(overeengekomenAanspreekstroom(BeveiligingType.gg5, 10), 19);
      expect(overeengekomenAanspreekstroom(BeveiligingType.gg5, 25), 40);
    });
  });

  group('Bijlage 43.B — overbelasting', () {
    test('kleine P1 beveiligt verjongd deel (43.B.1 en 43.B.2)', () {
      final r = Verjonging.bereken(maak());
      expect(r.conclusie, isNot(VerjongingConclusie.ongeldig));
      expect(r.okIbIn, isTrue);
      expect(r.okInIz, r.inA <= r.iz2A);
      expect(r.okI2, r.i2A <= 1.45 * r.iz2A);
      expect(r.okOverbelasting, isTrue);
    });

    test('te grote P1 → overbelastingsbeveiliging P2 nodig', () {
      final r = Verjonging.bereken(maak(s1: 35, inA: 63, ib: 10));
      expect(r.okInIz, isFalse);
      expect(r.conclusie, VerjongingConclusie.overbelastingbeveiligingNodig);
      // Geadviseerde P2 voldoet zelf aan 43.B.
      expect(r.maxInP2A, isNotNull);
      expect(r.maxInP2A! >= r.ibA, isTrue);
      expect(r.maxInP2A! <= r.iz2A, isTrue);
      expect(1.45 * r.maxInP2A! <= 1.45 * r.iz2A, isTrue);
      // Kleinste S2 zonder P2 is groter dan de gekozen 2,5 mm².
      expect(r.minDoorsnedeZonderP2mm2, greaterThan(2.5));
    });

    test('gG 1,6 × In: I2-voorwaarde kan maatgevend zijn', () {
      // In = Iz grens: voor gG geldt I2 = 1,6 In ≤ 1,45 Iz ⇔ In ≤ 0,906 Iz
      final ref = Verjonging.bereken(maak(type: BeveiligingType.gg5));
      final inGrens = ref.iz2A; // In = Iz → 43.B.1 net OK, 43.B.2 faalt
      final r = Verjonging.bereken(
          maak(type: BeveiligingType.gg5, inA: inGrens));
      expect(r.okInIz, isTrue);
      expect(r.okI2, isFalse);
    });

    test('S2 ≥ S1 is ongeldig', () {
      final r = Verjonging.bereken(maak(s1: 2.5, s2: 2.5));
      expect(r.conclusie, VerjongingConclusie.ongeldig);
    });
  });

  group('Bijlage 43.D — driehoeksregel', () {
    test('ON = (L1 – AO) × (L2/L1)', () {
      final r = Verjonging.bereken(maak());
      final on = (r.l1MaxM! - 20) * r.l2MaxM! / r.l1MaxM!;
      expect(r.onMaxM, closeTo(math.max(0, on), 1e-9));
      // L1 / L2 verhouden zich als de lusweerstanden (≈ S1 / S2).
      expect(r.l1MaxM! / r.l2MaxM!, closeTo(10 / 2.5, 0.5));
    });

    test('te lang verjongd deel → kortsluitbeveiliging nodig', () {
      final r = Verjonging.bereken(maak(l2: 500));
      expect(r.okOverbelasting, isTrue);
      expect(r.okKortsluitLengte, isFalse);
      expect(r.conclusie, VerjongingConclusie.kortsluitbeveiligingNodig);
    });

    test('AO ≥ L1 → ON = 0', () {
      final r = Verjonging.bereken(maak(ao: 5000));
      expect(r.onMaxM, 0);
      expect(r.okKortsluitLengte, isFalse);
    });

    test('kort verjongd deel met kleine P1 → toegestaan', () {
      final r = Verjonging.bereken(maak(l2: 5, ao: 10));
      expect(r.conclusie, VerjongingConclusie.toegestaanZonderBeveiliging);
    });
  });

  group('L1 = AB uit de kabelberekening', () {
    for (final (naam, inv) in [
      ('zonder bronimpedantie', basis),
      ('met bronimpedantie', basis.copyWith(bronimpedantieActief: true)),
      ('parallelle kabels', basis.copyWith(nParallel: 2, stroomA: 100)),
    ]) {
      test('gelijk aan maximale leidinglengte: $naam', () {
        final b = inv.copyWith(
            beveiligingType: BeveiligingType.mcbB, beveiligingWaarde: 32);
        final hoofd = KabelOntwerper(b).bereken();
        final r = Verjonging.bereken(VerjongingInvoer.standaard(b));
        expect(hoofd.maxLengteM, greaterThan(0));
        expect(r.l1MaxM, hoofd.maxLengteM);
        expect(r.l1Bron, L1Bron.kabelberekening);
        // L1 en L2 horen bij dezelfde beschikbare lusimpedantie.
        final r1 = Verjonging.lusWeerstandPerM(b.geleider, b.isolatie,
            hoofd.kabel!.doorsnedemm2, nParallel: hoofd.nParallel);
        final r2 = Verjonging.lusWeerstandPerM(b.geleider, b.isolatie,
            VerjongingInvoer.standaard(b).doorsnedeVerjongdmm2);
        expect(r.l1MaxM! * r1, closeTo(r.l2MaxM! * r2, 1e-6));
      });
    }

    test('andere P1 of toets uit: zelf berekend en zo gemeld', () {
      final b = basis.copyWith(
          beveiligingType: BeveiligingType.mcbB, beveiligingWaarde: 32);
      final std = VerjongingInvoer.standaard(b);
      final anders = VerjongingInvoer(
          basis: b,
          doorsnedeHoofdmm2: std.doorsnedeHoofdmm2,
          lengteHoofdM: 5,
          doorsnedeVerjongdmm2: std.doorsnedeVerjongdmm2,
          lengteVerjongdM: 5,
          ibA: 10,
          beveiligingType: BeveiligingType.mcbB,
          inA: 16);
      expect(Verjonging.bereken(anders).l1Bron, L1Bron.afwijkendeS1P1);
      expect(Verjonging.bereken(maak()).l1Bron, L1Bron.toetsUit);
    });
  });

  test('L2 = AM: P1 op positie A spreekt aan het einde van L2 nog net aan', () {
    for (final hoofd in [basis, basis.copyWith(bronimpedantieActief: true)]) {
      final l2 = Verjonging.bereken(maak(hoofd: hoofd)).l2MaxM!;
      // S2 rechtstreeks vanaf A (AO = 0) met lengte L2.
      final r = Verjonging.bereken(maak(hoofd: hoofd, ao: 0, l2: l2));
      expect(r.onMaxM, closeTo(l2, 1e-6));
      expect(r.ikEindA, closeTo(r.iaA!, 1e-6));
    }
  });

  group('Totale spanningsval', () {
    test('S1 + S2 is gelijk aan twee losse kabelberekeningen', () {
      double dU(double s, double i, double l) => KabelOntwerper(basis.copyWith(
              forceerDoorsnedemm2: s, stroomA: i, lengteM: l))
          .bereken()
          .deltaUV;
      final r = Verjonging.bereken(maak(ao: 20, l2: 10));
      expect(r.deltaUS1V, closeTo(dU(10, 32, 20), 1e-9));
      expect(r.deltaUS2V, closeTo(dU(2.5, 10, 10), 1e-9));
      expect(r.deltaUTotaalPct,
          closeTo((dU(10, 32, 20) + dU(2.5, 10, 10)) / 400 * 100, 1e-9));
      expect(r.okSpanningsval, isTrue);
    });

    test('AO = 0: alleen S2; twee kabels S2: halve ΔU', () {
      final r = Verjonging.bereken(maak(ao: 0));
      expect(r.deltaUS1V, 0);
      expect(Verjonging.bereken(maak(ao: 0, n2: 2)).deltaUS2V,
          closeTo(r.deltaUS2V! / 2, 1e-9));
    });

    test('te hoog: eindoordeel gefaald, ook als de beveiliging klopt', () {
      final v = maak(l2: 100);
      final r = Verjonging.bereken(v);
      expect(r.conclusie, VerjongingConclusie.toegestaanZonderBeveiliging);
      expect(r.okSpanningsval, isFalse);
      final t = berekeningRapportTekst(
          basis, KabelOntwerper(basis).bereken(), nl, verjonging: v);
      expect(t, contains(nl.rapportEindGefaald));
      expect(t, contains('${nl.verjEindLabel}: ${nl.verjSpanningTeHoog}'));
    });
  });

  group('S2 parallel', () {
    test('IZ en L2 verdubbelen bij 2 kabels, tabelwaarde niet', () {
      final een = Verjonging.bereken(maak());
      final twee = Verjonging.bereken(maak(n2: 2));
      expect(twee.iz2A, closeTo(2 * een.iz2A, 1e-9));
      expect(twee.iz2RefA, een.iz2RefA);
      expect(twee.l2MaxM, closeTo(2 * een.l2MaxM!, 1e-9));
      expect(twee.onMaxM, closeTo(2 * een.onMaxM!, 1e-9));
      expect(twee.l1MaxM, een.l1MaxM);
    });

    test('In 32 A: 1 × 2,5 mm² afgekeurd, 2 × 2,5 mm² toegestaan', () {
      expect(Verjonging.bereken(maak(inA: 32)).okOverbelasting, isFalse);
      expect(Verjonging.bereken(maak(inA: 32, n2: 2)).conclusie,
          VerjongingConclusie.toegestaanZonderBeveiliging);
    });

    test('kortsluitvastheid blijft per kabel', () {
      final ks = basis.copyWith(kortsluitstroomA: 3000, kortsluitduurMs: 100);
      final een = Verjonging.bereken(maak(hoofd: ks));
      expect(een.okThermisch, isFalse);
      expect(Verjonging.bereken(maak(hoofd: ks, n2: 2)).sMinThermischmm2,
          een.sMinThermischmm2);
    });

    test('blijft behouden bij wijziging van de hoofdberekening', () {
      final v = maak(n2: 3).volgBasis(basis.copyWith(stroomA: 40));
      expect(v.nParallelVerjongd, 3);
      expect(v.metBasis(basis).nParallelVerjongd, 3);
    });

    test('rapport toont beide aantallen', () {
      final hoofd = basis.copyWith(nParallel: 2);
      final regels =
          verjongingRapportTekst(maak(hoofd: hoofd, n2: 3), nl).split('\n');
      expect(regels, contains('${nl.lblVerjN1.padRight(rapportKolom1)}2'));
      expect(regels, contains('${nl.lblVerjN2.padRight(rapportKolom1)}3'));
    });
  });

  group('P2 en de 3 m-grens (433.2.2 b / 434.2.1)', () {
    // P1 = 63 A en AO = 170 m: P1 beveiligt S2 niet (ON = 0), P2 is nodig.
    const goed = P2Invoer(
        toegepast: true,
        type: BeveiligingType.mcbB,
        inA: 16,
        afstandM: 3,
        voorwaardenBevestigd: true,
        kortsluitvastBevestigd: true);
    VerjongingResultaat toets(P2Invoer p2, {double ao = 170, double l2 = 10}) =>
        Verjonging.bereken(maak(inA: 63, ao: ao, l2: l2, p2: p2));

    test('uitgangspunt: grens geldt en zonder P2 afgekeurd', () {
      final r = toets(const P2Invoer());
      expect(r.onMaxM, 0);
      expect(r.p2, isNull);
      expect(r.conclusie, VerjongingConclusie.overbelastingbeveiligingNodig);
    });

    test('precies 3 m mag, 3,01 m niet', () {
      expect(toets(goed).p2!.grensGeldt, isTrue);
      expect(toets(goed).conclusie, VerjongingConclusie.toegestaanMetP2);
      expect(toets(goed.copyWith(afstandM: 3.01)).conclusie,
          VerjongingConclusie.overbelastingbeveiligingNodig);
    });

    test('voorwaarden, In, Ia en positie worden geëist', () {
      for (final p2 in [
        goed.copyWith(voorwaardenBevestigd: false),
        goed.copyWith(kortsluitvastBevestigd: false),
        goed.copyWith(inA: 32), // In > IZ
        goed.copyWith(inA: 6), // IB > In
        goed.copyWith(type: BeveiligingType.mcbD), // Ik,min < Ia
      ]) {
        expect(toets(p2).conclusie,
            VerjongingConclusie.overbelastingbeveiligingNodig);
      }
      expect(toets(goed, l2: 2).p2!.okPositie, isFalse);
      expect(toets(goed, l2: 2).conclusie,
          VerjongingConclusie.overbelastingbeveiligingNodig);
    });

    test('afwijken kan alleen met motivering en heft andere eisen niet op', () {
      final ver = goed.copyWith(afstandM: 5, afwijking: true);
      expect(toets(ver.copyWith(motivering: '  ')).conclusie,
          VerjongingConclusie.overbelastingbeveiligingNodig);
      final m = ver.copyWith(motivering: 'Stalen buis, geen brandlast');
      expect(toets(m).conclusie, VerjongingConclusie.afwijkingDrieMeter);
      expect(toets(m.copyWith(inA: 32)).conclusie,
          VerjongingConclusie.overbelastingbeveiligingNodig);
    });

    test('geen 3 m-grens als P1 O–P2 tegen kortsluiting beveiligt', () {
      final r = toets(
          goed.copyWith(afstandM: 8, kortsluitvastBevestigd: false), ao: 5);
      expect(r.p2!.grensGeldt, isFalse);
      expect(r.conclusie, VerjongingConclusie.toegestaanMetP2);
    });

    test('rapport: afwijking geeft geen VOLDOET en toont de motivering', () {
      // Ruime spanningsvalgrens: hier gaat het om de beveiliging.
      final ruim = basis.copyWith(maxSpanningsvalPct: 10);
      final hoofd = KabelOntwerper(ruim).bereken();
      for (final loc in ['nl', 'en']) {
        final l = AppLocalizations(Locale(loc));
        String rapport(P2Invoer p2) => berekeningRapportTekst(ruim, hoofd, l,
            verjonging: maak(inA: 63, ao: 170, p2: p2));
        expect(rapport(goed), contains(l.rapportEindVoldoet));
        final t = rapport(goed.copyWith(
            afstandM: 5, afwijking: true, motivering: 'Stalen buis'));
        expect(t, isNot(contains(l.rapportEindVoldoet)));
        expect(t, contains(l.rapportEindAfwijking));
        expect(t, contains('Stalen buis'));
      }
    });
  });

  group('Rapport', () {
    final r = KabelOntwerper(basis).bereken();

    test('zonder verjonging geen verjongingssectie', () {
      final tekst = berekeningRapportTekst(basis, r, nl);
      expect(tekst.contains(nl.rapportVerjonging), isFalse);
    });

    test('met verjonging: sectie met 43.B-voorwaarden en conclusie', () {
      final tekst = berekeningRapportTekst(basis, r, nl, verjonging: maak());
      expect(tekst.contains(nl.rapportVerjonging), isTrue);
      expect(tekst.contains('IB ≤ In ≤ IZ (43.B.1)'), isTrue);
      expect(tekst.contains('I2 ≤ 1,45×IZ (43.B.2)'), isTrue);
      expect(tekst.contains('ON = (L1–AO)×(L2/L1)'), isTrue);
      expect(tekst.contains(nl.verjOnToelichting.substring(0, 30)), isTrue);
      expect(tekst.contains(nl.verjConclToegestaan), isTrue);
      // Verjongingssectie staat vóór het eindoordeel.
      expect(tekst.indexOf(nl.rapportVerjonging),
          lessThan(tekst.indexOf(r.voldoet ? nl.rapportEindVoldoet : nl.rapportEindGefaald)));
    });

    test('eindoordeel hangt mede af van de verjongingstoets', () {
      expect(r.voldoet, isTrue);
      String rapport(VerjongingInvoer? v) =>
          berekeningRapportTekst(basis, r, nl, verjonging: v);

      for (final v in [null, maak()]) {
        expect(rapport(v).contains(nl.rapportEindVoldoet), isTrue);
        expect(rapport(v).contains(nl.rapportEindGefaald), isFalse);
      }

      for (final (v, conclusie, reden) in [
        (maak(l2: 500), VerjongingConclusie.kortsluitbeveiligingNodig,
            nl.verjConclKortsluit),
        (maak(inA: 63), VerjongingConclusie.overbelastingbeveiligingNodig,
            nl.verjConclOverbelasting),
        (maak(s1: 2.5, s2: 10), VerjongingConclusie.ongeldig,
            nl.verjConclOngeldig),
      ]) {
        expect(Verjonging.bereken(v).conclusie, conclusie);
        final tekst = rapport(v);
        expect(tekst.contains(nl.rapportEindVoldoet), isFalse);
        expect(tekst.contains(nl.rapportEindGefaald), isTrue);
        expect(tekst.contains('${nl.verjEindLabel}: $reden'), isTrue);
      }
    });

    test('onbekende Ia: niet volledig getoetst, geen positief eindoordeel', () {
      final v = maak(type: BeveiligingType.handmatig);
      expect(Verjonging.bereken(v).conclusie,
          VerjongingConclusie.nietVolledigGetoetst);
      final tekst = berekeningRapportTekst(basis, r, nl, verjonging: v);
      expect(tekst.contains(nl.verjConclToegestaan), isFalse);
      expect(tekst.contains(nl.rapportEindVoldoet), isFalse);
      expect(tekst.contains(nl.rapportEindOnvolledig), isTrue);
    });

    test('Excel splitst label/waarde correct (zelfde regex als excel_rapport)', () {
      final splits = RegExp(r'^(.{1,30}?) {2,}(.+)$');
      for (final loc in [const Locale('nl'), const Locale('en')]) {
        final l10n = AppLocalizations(loc);
        final regels = verjongingRapportTekst(maak(), l10n).split('\n');
        for (final regel in regels) {
          if (regel == l10n.rapportVerjonging) continue; // sectiekop: hele regel
          final m = splits.firstMatch(regel);
          if (m == null) continue;
          // Label mag geen deel van een formule of waarde bevatten en
          // waarde mag niet met een haakje of formuledeel beginnen.
          expect(m.group(2)!.startsWith('('), isFalse, reason: regel);
        }
        // Rijen met een waarde worden in label + waarde gesplitst.
        final ib = regels.firstWhere((r) => r.startsWith('IB ≤ In ≤ IZ'));
        expect(splits.firstMatch(ib)!.group(1)!.trim(), 'IB ≤ In ≤ IZ (43.B.1)');
      }
    });
  });

  group('Figuur 43.D.2 — geometrie', () {
    test('N ligt op BM: ON/L2 = 1 − AO/L1', () {
      final v = maak(ao: 40, l2: 20, inA: 16);
      final r = Verjonging.bereken(v);
      final f = Figuur43D2.van(v, r)!;
      expect(f.xO, closeTo(40 / r.l1MaxM!, 1e-9));
      expect(f.yN * f.l2M, closeTo(r.onMaxM!, 1e-9));
      expect(f.ok, isTrue);
    });
    test('S2 langer dan tekening wordt afgekapt', () {
      final v = maak(l2: 1000);
      final f = Figuur43D2.van(v, Verjonging.bereken(v))!;
      expect(f.yS2, 1.15);
      expect(f.s2Afgekapt, isTrue);
      expect(f.ok, isFalse);
    });
    test('zonder Ia geen figuur', () {
      final v = VerjongingInvoer(
        basis: basis, doorsnedeHoofdmm2: 10, lengteHoofdM: 20,
        doorsnedeVerjongdmm2: 2.5, lengteVerjongdM: 10, ibA: 10,
        beveiligingType: BeveiligingType.handmatig, inA: 16,
      );
      expect(Figuur43D2.van(v, Verjonging.bereken(v)), isNull);
    });
  });
}
