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
import '../data/catalogus.dart';
import '../data/materiaal_data.dart';
import '../models/enums.dart';
import '../models/invoer.dart';
import 'kortsluit.dart';
import 'ontwerper.dart';

/// Standaard toegekende stromen In [A] voor beveiligingstoestellen
/// (NEN-EN-IEC 60898-1 / NEN-HD-IEC 60269-2).
const List<double> standaardInWaarden = [
  2, 4, 6, 10, 13, 16, 20, 25, 32, 40, 50, 63, 80, 100, 125, 160, 200, 250,
  315, 400, 500, 630, 800, 1000, 1250,
];

/// Overeengekomen aanspreekstroom I2 [A] van een beveiligingstoestel.
///
/// - Installatieautomaat (NEN-EN-IEC 60898-1): I2 = 1,45 × In
/// - gG-smeltpatroon (NEN-HD-IEC 60269-2): I2 = 2,1 × In (In ≤ 4 A),
///   1,9 × In (4 A < In < 16 A), 1,6 × In (In ≥ 16 A)
/// - Handmatig: [i2Handmatig] (standaard 1,45 × In)
double overeengekomenAanspreekstroom(
  BeveiligingType type,
  double inA, {
  double? i2Handmatig,
}) {
  if (type == BeveiligingType.handmatig) {
    return (i2Handmatig != null && i2Handmatig > 0) ? i2Handmatig : 1.45 * inA;
  }
  if (type.isGg) {
    if (inA <= 4) return 2.1 * inA;
    if (inA < 16) return 1.9 * inA;
    return 1.6 * inA;
  }
  return 1.45 * inA;
}

/// Grootste afstand O–P2 [m] als het deel O–P2 niet door P1 tegen kortsluiting
/// is beveiligd (433.2.2 b / 434.2.1).
const double maxAfstandP2M = 3.0;

/// Eigen beveiligingstoestel P2 voor het verjongde deel S2.
class P2Invoer {
  final bool toegepast;
  final BeveiligingType type;

  /// Toegekende stroom In van P2 [A]; 0 = nog niet ingevuld.
  final double inA;

  /// Afstand van het verjongingspunt O tot P2 [m].
  final double afstandM;

  /// Gebruiker bevestigt: geen aftakkingen of contactdozen tussen O en P2.
  final bool voorwaardenBevestigd;

  /// Gebruiker bevestigt: O–P2 kortsluitvast en niet nabij brandbaar
  /// materiaal. Alleen vereist als de 3 m-grens geldt.
  final bool kortsluitvastBevestigd;

  /// Gebruiker bevestigt I²t van P2 ≤ k²S² van S2 (fabrikantgegevens).
  final bool i2tBevestigd;

  /// Bewust afwijken van de 3 m-grens; telt alleen met een [motivering].
  final bool afwijking;
  final String motivering;

  const P2Invoer({
    this.toegepast = false,
    this.type = BeveiligingType.mcbC,
    this.inA = 0,
    this.afstandM = 0,
    this.voorwaardenBevestigd = false,
    this.kortsluitvastBevestigd = false,
    this.i2tBevestigd = false,
    this.afwijking = false,
    this.motivering = '',
  });

  P2Invoer copyWith({
    bool? toegepast,
    BeveiligingType? type,
    double? inA,
    double? afstandM,
    bool? voorwaardenBevestigd,
    bool? kortsluitvastBevestigd,
    bool? i2tBevestigd,
    bool? afwijking,
    String? motivering,
  }) =>
      P2Invoer(
        toegepast: toegepast ?? this.toegepast,
        type: type ?? this.type,
        inA: inA ?? this.inA,
        afstandM: afstandM ?? this.afstandM,
        voorwaardenBevestigd: voorwaardenBevestigd ?? this.voorwaardenBevestigd,
        kortsluitvastBevestigd:
            kortsluitvastBevestigd ?? this.kortsluitvastBevestigd,
        i2tBevestigd: i2tBevestigd ?? this.i2tBevestigd,
        afwijking: afwijking ?? this.afwijking,
        motivering: motivering ?? this.motivering,
      );
}

/// Toetsing van P2.
class P2Resultaat {
  final double i2A;
  final double iaA;
  final double ikEindA;

  /// IB ≤ In, en als P1 niet tegen overbelasting beveiligt ook 43.B voor S2.
  final bool okBelasting;

  /// Ik,min aan het einde van S2 ≥ Ia van P2.
  final bool okKortsluit;

  /// P2 ligt op S2 (afstand ≤ lengte S2).
  final bool okPositie;

  /// false als P1 het deel O–P2 tegen kortsluiting beveiligt
  /// (433.2.2 a / 434.2.2): de afstand is dan niet tot 3 m beperkt.
  final bool grensGeldt;
  final bool okAfstand;
  final bool okVoorwaarden;

  /// null = niet van toepassing (S2 is al thermisch kortsluitvast).
  final bool? okI2t;

  /// Gemotiveerde afwijking van de 3 m-grens (alleen als die is overschreden).
  final bool afwijkingGeldig;

  const P2Resultaat({
    required this.i2A,
    required this.iaA,
    required this.ikEindA,
    required this.okBelasting,
    required this.okKortsluit,
    required this.okPositie,
    required this.grensGeldt,
    required this.okAfstand,
    required this.okVoorwaarden,
    required this.okI2t,
    required this.afwijkingGeldig,
  });

  /// Alle eisen behalve de 3 m-grens.
  bool get okOverig =>
      okBelasting && okKortsluit && okPositie && okVoorwaarden && okI2t != false;
}

/// Invoer voor de verjongingstoets.
///
/// Situatie (NEN 1010 figuur 43.C.1 / 43.D.2):
///
///   P1 ──── S1 (lengte AO) ──── O ──── S2 (lengte L2) ──── belasting
///
/// P1 = beveiligingstoestel aan het begin van de hoofdleiding,
/// O  = verjongingspunt (overgang naar kleinere doorsnede S2).
class VerjongingInvoer {
  /// Invoer van de hoofdleiding: systeem, spanning, materiaal, omgeving,
  /// bronimpedantie en kortsluitgegevens worden hieruit overgenomen.
  final Invoer basis;

  /// Doorsnede S1 van de hoofdleiding [mm²].
  final double doorsnedeHoofdmm2;

  /// Lengte AO van de hoofdleiding tussen P1 en het verjongingspunt [m].
  final double lengteHoofdM;

  /// Doorsnede S2 van het verjongde leidingdeel [mm²].
  final double doorsnedeVerjongdmm2;

  /// Lengte van het verjongde leidingdeel [m].
  final double lengteVerjongdM;

  /// Aantal parallelle kabels van het verjongde deel (alleen AC).
  final int nParallelVerjongd;

  /// Rekenwaarde van [nParallelVerjongd]: bij DC altijd 1.
  int get nParallel2 =>
      basis.systeem.isAC && nParallelVerjongd > 1 ? nParallelVerjongd : 1;

  /// Ontwerpstroom IB door het verjongde leidingdeel [A] (totaal).
  final double ibA;

  /// Leggingswijze van het verjongde deel (null = gelijk aan hoofdleiding).
  final Leggingswijze? leggingVerjongd;

  /// Soort beveiligingstoestel P1.
  final BeveiligingType beveiligingType;

  /// Toegekende (of ingestelde) stroom In van P1 [A].
  final double inA;

  /// Alleen bij [BeveiligingType.handmatig]: I2 [A] van P1.
  final double? i2HandmatigA;

  /// Alleen bij [BeveiligingType.handmatig]: aanspreekstroom Ia [A]
  /// die binnen de vereiste tijd uitschakeling veroorzaakt.
  final double? iaHandmatigA;

  /// Eigen beveiligingstoestel P2 voor S2.
  final P2Invoer p2;

  const VerjongingInvoer({
    required this.basis,
    required this.doorsnedeHoofdmm2,
    required this.lengteHoofdM,
    required this.doorsnedeVerjongdmm2,
    required this.lengteVerjongdM,
    required this.ibA,
    required this.beveiligingType,
    required this.inA,
    this.leggingVerjongd,
    this.i2HandmatigA,
    this.iaHandmatigA,
    this.p2 = const P2Invoer(),
    this.nParallelVerjongd = 1,
  });

  /// Standaardwaarden afgeleid uit de hoofdberekening [inv]:
  /// S1 = gekozen kabel, AO = kabellengte, IB = belastingstroom,
  /// P1 = beveiliging uit de max-lengtetoets (anders MCB C ≥ IB),
  /// S2 = eerstvolgende kleinere doorsnede, L = 10 m.
  factory VerjongingInvoer.standaard(Invoer inv) {
    final doorsnedes = standaardDoorsnedes(inv.geleider);
    var s1 = KabelOntwerper(inv).bereken().kabel?.doorsnedemm2 ??
        inv.forceerDoorsnedemm2 ??
        doorsnedes[doorsnedes.length ~/ 2];
    if (!doorsnedes.contains(s1)) s1 = doorsnedes.last;
    final kleiner = doorsnedes.where((s) => s < s1).toList();
    final ib = inv.effectieveStroom > 0 ? inv.effectieveStroom : 16.0;

    var type = BeveiligingType.mcbC;
    var inA = standaardInWaarden.firstWhere((v) => v >= ib,
        orElse: () => standaardInWaarden.last);
    double? ia;
    final t = inv.beveiligingType;
    final w = inv.beveiligingWaarde;
    if (t != null && w != null && w > 0) {
      if (t == BeveiligingType.handmatig) {
        type = t;
        ia = w; // bij handmatig is de waarde in de hoofdinvoer Ia
      } else {
        type = t;
        inA = w;
      }
    }
    return VerjongingInvoer(
      basis: inv,
      doorsnedeHoofdmm2: s1,
      lengteHoofdM: inv.lengteM,
      doorsnedeVerjongdmm2: kleiner.isNotEmpty ? kleiner.last : doorsnedes.first,
      lengteVerjongdM: 10,
      ibA: ib,
      beveiligingType: type,
      inA: inA,
      leggingVerjongd: inv.legging,
      i2HandmatigA: 1.45 * inA,
      iaHandmatigA: ia,
    );
  }

  /// Past de parameters aan een gewijzigde hoofdberekening [nieuw] aan.
  ///
  /// Waarden die de gebruiker niet heeft gewijzigd (gelijk aan de standaard
  /// van de oude hoofdberekening) volgen de nieuwe hoofdberekening;
  /// zelf ingevoerde waarden blijven behouden. S2 blijft altijd < S1.
  VerjongingInvoer volgBasis(Invoer nieuw) {
    if (identical(nieuw, basis)) return this;
    final oud = VerjongingInvoer.standaard(basis);
    final std = VerjongingInvoer.standaard(nieuw);
    T kies<T>(T huidig, T oudStd, T nieuwStd) =>
        huidig == oudStd ? nieuwStd : huidig;

    final s1 = kies(doorsnedeHoofdmm2, oud.doorsnedeHoofdmm2, std.doorsnedeHoofdmm2);
    var s2 = kies(doorsnedeVerjongdmm2, oud.doorsnedeVerjongdmm2,
        s1 == std.doorsnedeHoofdmm2 ? std.doorsnedeVerjongdmm2 : doorsnedeVerjongdmm2);
    final doorsnedes = standaardDoorsnedes(nieuw.geleider);
    final kleiner = doorsnedes.where((s) => s < s1).toList();
    if (kleiner.isNotEmpty && !kleiner.contains(s2)) s2 = kleiner.last;

    final p1Ongewijzigd =
        beveiligingType == oud.beveiligingType && inA == oud.inA;
    final type = p1Ongewijzigd ? std.beveiligingType : beveiligingType;
    final inNieuw = p1Ongewijzigd ? std.inA : inA;

    return VerjongingInvoer(
      basis: nieuw,
      doorsnedeHoofdmm2: s1,
      lengteHoofdM: kies(lengteHoofdM, oud.lengteHoofdM, std.lengteHoofdM),
      doorsnedeVerjongdmm2: s2,
      lengteVerjongdM: lengteVerjongdM,
      ibA: kies(ibA, oud.ibA, std.ibA),
      beveiligingType: type,
      inA: inNieuw,
      leggingVerjongd: kies(leggingVerjongd ?? basis.legging, basis.legging, nieuw.legging),
      i2HandmatigA: kies(i2HandmatigA, oud.i2HandmatigA, 1.45 * inNieuw),
      iaHandmatigA: kies(iaHandmatigA, oud.iaHandmatigA, std.iaHandmatigA),
      p2: p2,
      nParallelVerjongd: nParallelVerjongd,
    );
  }

  /// Zelfde verjongingsparameters, maar met een (bijgewerkte) hoofdleiding-invoer.
  VerjongingInvoer metBasis(Invoer nieuweBasis) => VerjongingInvoer(
        basis: nieuweBasis,
        doorsnedeHoofdmm2: doorsnedeHoofdmm2,
        lengteHoofdM: lengteHoofdM,
        doorsnedeVerjongdmm2: doorsnedeVerjongdmm2,
        lengteVerjongdM: lengteVerjongdM,
        ibA: ibA,
        beveiligingType: beveiligingType,
        inA: inA,
        leggingVerjongd: leggingVerjongd,
        i2HandmatigA: i2HandmatigA,
        iaHandmatigA: iaHandmatigA,
        p2: p2,
        nParallelVerjongd: nParallelVerjongd,
      );
}

/// Eindconclusie van de verjongingstoets.
enum VerjongingConclusie {
  /// P1 beveiligt S2 tegen overbelasting én kortsluiting:
  /// geen extra beveiligingstoestel nodig (433.3.1 a + 434.2.2).
  toegestaanZonderBeveiliging,

  /// P1 beveiligt S2 tegen overbelasting, maar niet tegen kortsluiting
  /// over de volle lengte: kortsluitbeveiliging P2 nodig (434.2 / 434.2.1).
  kortsluitbeveiligingNodig,

  /// Niet voldaan aan 43.B: beveiliging tegen overbelasting P2 nodig op het
  /// verjongingspunt (433.2.1) of verderop volgens 433.2.2.
  overbelastingbeveiligingNodig,

  /// P1 alleen volstaat niet, maar het toegepaste P2 voldoet aan alle eisen.
  toegestaanMetP2,

  /// Als [toegestaanMetP2], maar P2 ligt gemotiveerd verder dan 3 m van O.
  afwijkingDrieMeter,

  /// Geen afkeur gevonden, maar Ia is onbekend: de maximale lengte van S2
  /// (434.2.2) is niet getoetst.
  nietVolledigGetoetst,

  /// Ongeldige invoer (zie [VerjongingResultaat.fouten]).
  ongeldig,
}

/// Herkomst van L1 = AB, de maximale lengte van S1.
enum L1Bron {
  /// Overgenomen: 'maximale leidinglengte' uit de kabelberekening.
  kabelberekening,

  /// S1 of P1 wijkt af van de kabelberekening; met dezelfde formule
  /// berekend voor de gekozen S1 en P1.
  afwijkendeS1P1,

  /// De maximale-lengtetoets staat uit in de kabelberekening; hier berekend.
  toetsUit,
}

/// Resultaat van de verjongingstoets.
class VerjongingResultaat {
  // ── Overbelasting (Bijlage 43.B / 433.1) ──────────────────────────────────
  final double ibA;
  final double inA;
  final double i2A;
  final double iz2A;           // gecorrigeerde Iz van S2 (alle kabels samen)
  final int nParallel1;        // aantal parallelle kabels S1
  final int nParallel2;        // aantal parallelle kabels S2
  final double iz2RefA;        // Iz0 van S2 (tabelwaarde, per kabel)
  final double fTotaal2;       // correctiefactor S2
  final double grens145A;      // 1,45 × Iz2
  final bool okIbIn;           // IB ≤ In
  final bool okInIz;           // In ≤ Iz
  final bool okI2;             // I2 ≤ 1,45 × Iz
  bool get okOverbelasting => okIbIn && okInIz && okI2;

  /// Grootste standaard-In voor een eigen beveiliging P2 (zelfde soort als P1)
  /// die voldoet aan 43.B voor S2; null = geen enkele.
  final double? maxInP2A;

  /// Kleinste doorsnede S2 waarbij P1 het verjongde deel tegen overbelasting
  /// beveiligt; null = geen enkele uit de catalogus.
  final double? minDoorsnedeZonderP2mm2;

  // ── Kortsluiting (434.2.2 / Bijlage 43.D, driehoeksregel) ────────────────
  final double? iaA;              // aanspreekstroom P1
  final double? zsLusOhm;         // stroomopwaartse lusimpedantie (0 = onbekend)
  final double? l1MaxM;           // AB: max lengte S1 beveiligd door P1
  final L1Bron? l1Bron;           // herkomst van L1
  final double? l2MaxM;           // AM: max lengte S2 beveiligd door P1
  final double? onMaxM;           // ON: max lengte S2 vanaf O
  final double? ikEindA;          // kleinste Ik aan einde S2
  final bool? okKortsluitLengte;  // L2 ≤ ON

  // ── Thermische kortsluitvastheid S2 (434.5.2: k²S² ≥ I²t) ─────────────────
  final double? sMinThermischmm2;
  final bool? okThermisch;

  // ── Spanningsval P1 → einde S2 ────────────────────────────────────────────
  final double? iS1A;             // stroom door S1
  final double? deltaUS1V;        // over AO; null = niet te berekenen
  final double? deltaUS2V;        // over het verjongde deel
  final double? deltaUTotaalPct;
  final bool? okSpanningsval;     // totaal ≤ max. spanningsval

  double? get deltaUTotaalV => deltaUS1V == null || deltaUS2V == null
      ? null
      : deltaUS1V! + deltaUS2V!;

  /// Toetsing van P2; null als P2 niet is toegepast of niet nodig is.
  final P2Resultaat? p2;

  final VerjongingConclusie conclusie;
  final List<String> fouten;

  const VerjongingResultaat({
    required this.ibA,
    required this.inA,
    required this.i2A,
    required this.iz2A,
    required this.iz2RefA,
    required this.fTotaal2,
    required this.grens145A,
    required this.okIbIn,
    required this.okInIz,
    required this.okI2,
    required this.conclusie,
    this.nParallel1 = 1,
    this.nParallel2 = 1,
    this.maxInP2A,
    this.minDoorsnedeZonderP2mm2,
    this.iaA,
    this.zsLusOhm,
    this.l1MaxM,
    this.l1Bron,
    this.l2MaxM,
    this.onMaxM,
    this.ikEindA,
    this.okKortsluitLengte,
    this.sMinThermischmm2,
    this.okThermisch,
    this.iS1A,
    this.deltaUS1V,
    this.deltaUS2V,
    this.deltaUTotaalPct,
    this.okSpanningsval,
    this.p2,
    this.fouten = const [],
  });

  factory VerjongingResultaat.ongeldig(List<String> fouten) =>
      VerjongingResultaat(
        ibA: 0, inA: 0, i2A: 0, iz2A: 0, iz2RefA: 0, fTotaal2: 0,
        grens145A: 0, okIbIn: false, okInIz: false, okI2: false,
        conclusie: VerjongingConclusie.ongeldig,
        fouten: fouten,
      );
}

/// Toetst het verjongen (verkleinen van de doorsnede) van een leiding
/// volgens NEN 1010:2020+C1:2024:
///
/// 1. Overbelasting — 433.1 / Bijlage 43.B:
///      IB ≤ In ≤ IZ          (43.B.1)
///      I2 ≤ 1,45 × IZ        (43.B.2)
///    met IZ de gecorrigeerde toelaatbare stroom van het verjongde deel S2.
///    Voldoet P1 hieraan, dan beveiligt P1 ook S2 tegen overbelasting
///    (433.3.1 a). Zo niet, dan is een beveiligingstoestel P2 nodig op het
///    verjongingspunt (433.2.1), of verderop onder de voorwaarden van 433.2.2.
///
/// 2. Kortsluiting — 434.2 / 434.2.2 / Bijlage 43.D (driehoeksregel):
///      ON = (L1 – AO) × (L2/L1)
///    met L1 resp. L2 de maximale lengte van S1 resp. S2 die door P1 tegen
///    kortsluiting wordt beveiligd. Is L(S2) > ON, dan is een
///    kortsluitbeveiliging P2 nodig, binnen 3 m van O (434.2.1).
class Verjonging {
  Verjonging._();

  /// Lusweerstand per meter [Ω/m] (fase + retour) bij de gemiddelde
  /// fouttemperatuur, gelijk aan de methode van de max-lengtetoets.
  static double lusWeerstandPerM(
    Geleidermateriaal g,
    Isolatiemateriaal i,
    double doorsnedemm2, {
    int nParallel = 1,
  }) {
    final gProp = geleiderEigenschappen[g]!;
    final iProp = isolatieEigenschappen[i]!;
    final tGem = (iProp.maxTempContinu + iProp.maxTempKortsluit) / 2;
    final tempFactor = 1 + gProp.alpha20 * (tGem - 20);
    final s = doorsnedemm2;
    final reactFactor = s >= 300 ? 1.30
        : s >= 240 ? 1.25
        : s >= 185 ? 1.20
        : s >= 150 ? 1.15
        : 1.00;
    final n = nParallel < 1 ? 1 : nParallel;
    return 2 * iec60228R20PerM(g, s) * tempFactor * reactFactor / n;
  }

  /// Gecorrigeerde Iz van [nParallel] kabels samen (en tabelwaarde per kabel,
  /// factor, spanningsval) van een doorsnede onder de omstandigheden van [basis].
  static ({double iz, double iz0, double f, double deltaUV})? _izVoor(
    Invoer basis,
    double doorsnedemm2,
    double ibA,
    double lengteM,
    Leggingswijze legging,
    int nParallel,
  ) {
    final inv = basis.copyWith(
      stroomA: ibA,
      clearVermogen: true,
      lengteM: lengteM > 0 ? lengteM : 1,
      legging: legging,
      forceerDoorsnedemm2: doorsnedemm2,
      nParallel: nParallel,
      kortsluitstroomA: 0,
      clearBeveiligingType: true,
      clearBeveiligingWaarde: true,
    );
    final res = KabelOntwerper(inv).bereken();
    if (res.kabel == null || res.iz <= 0) return null;
    return (
      iz: res.iz * nParallel,
      iz0: res.iz0,
      f: res.fTotaal,
      deltaUV: res.deltaUV,
    );
  }

  static bool _voldoet43B(double ib, double inA, double i2, double iz) =>
      ib <= inA && inA <= iz && i2 <= 1.45 * iz;

  static VerjongingResultaat bereken(VerjongingInvoer v) {
    final fouten = <String>[];
    final b = v.basis;
    if (v.ibA <= 0) fouten.add('Ontwerpstroom IB moet > 0 A zijn.');
    if (v.inA <= 0) fouten.add('Toegekende stroom In moet > 0 A zijn.');
    if (v.lengteVerjongdM <= 0) {
      fouten.add('Lengte van het verjongde deel moet > 0 m zijn.');
    }
    if (v.lengteHoofdM < 0) fouten.add('Lengte AO mag niet negatief zijn.');
    if (v.doorsnedeVerjongdmm2 >= v.doorsnedeHoofdmm2) {
      fouten.add('Doorsnede S2 moet kleiner zijn dan S1 '
          '(${_mm2(v.doorsnedeHoofdmm2)} mm²).');
    }
    if (fouten.isNotEmpty) return VerjongingResultaat.ongeldig(fouten);

    final legging2 = v.leggingVerjongd ?? b.legging;
    final n2 = v.nParallel2;
    final iz2 = _izVoor(
        b, v.doorsnedeVerjongdmm2, v.ibA, v.lengteVerjongdM, legging2, n2);
    if (iz2 == null) {
      return VerjongingResultaat.ongeldig([
        'Doorsnede ${_mm2(v.doorsnedeVerjongdmm2)} mm² niet beschikbaar voor '
            '${b.geleider.label} ${b.isolatie.label} ${b.aantalAders}-aderig.',
      ]);
    }

    // ── 1. Overbelasting (43.B) ─────────────────────────────────────────────
    final i2 = overeengekomenAanspreekstroom(
        v.beveiligingType, v.inA, i2Handmatig: v.i2HandmatigA);
    final okIbIn = v.ibA <= v.inA;
    final okInIz = v.inA <= iz2.iz;
    final okI2 = i2 <= 1.45 * iz2.iz;

    // Grootste standaard-In voor P2 (zelfde soort toestel als P1).
    double? maxInP2;
    for (final inP2 in standaardInWaarden.reversed) {
      final i2P2 = overeengekomenAanspreekstroom(v.beveiligingType, inP2,
          i2Handmatig: v.beveiligingType == BeveiligingType.handmatig &&
                  v.i2HandmatigA != null
              ? v.i2HandmatigA! / v.inA * inP2
              : null);
      if (_voldoet43B(v.ibA, inP2, i2P2, iz2.iz)) {
        maxInP2 = inP2;
        break;
      }
    }

    // Kleinste doorsnede waarvoor P1 volstaat (geen P2 voor overbelasting).
    double? minS;
    for (final s in standaardDoorsnedes(b.geleider)) {
      if (s > v.doorsnedeHoofdmm2) break;
      final r = _izVoor(b, s, v.ibA, v.lengteVerjongdM, legging2, n2);
      if (r == null) continue;
      if (_voldoet43B(v.ibA, v.inA, i2, r.iz)) {
        minS = s;
        break;
      }
    }

    // ── 2. Kortsluiting (434.2.2 / 43.D driehoeksregel) ─────────────────────
    final ia = v.beveiligingType == BeveiligingType.handmatig
        ? v.iaHandmatigA
        : v.beveiligingType.berekenIa(v.inA);
    final uc = b.systeem == Systeemtype.ac3Fase
        ? b.spanningV / math.sqrt(3)
        : b.spanningV;
    final ikBron = b.bronimpedantieActief ? b.ikBronBerekendA : 0.0;
    final zsBron = ikBron > 0 ? uc / ikBron : 0.0;
    // L1 = AB is de maximale leidinglengte uit de kabelberekening, zolang S1
    // en P1 daarmee overeenkomen.
    final hoofd = KabelOntwerper(b).bereken();
    final iaHoofd = b.beveiligingIa;
    final l1Hoofd = hoofd.maxLengteM;
    final zelfdeS1 = hoofd.kabel?.doorsnedemm2 == v.doorsnedeHoofdmm2;
    final l1Overnemen = l1Hoofd != null &&
        zelfdeS1 &&
        ia != null &&
        iaHoofd != null &&
        (ia - iaHoofd).abs() < 1e-6;
    final r1 = lusWeerstandPerM(b.geleider, b.isolatie, v.doorsnedeHoofdmm2,
        nParallel: b.nParallel);
    final r2 =
        lusWeerstandPerM(b.geleider, b.isolatie, v.doorsnedeVerjongdmm2,
            nParallel: n2);
    final ikEindS2 =
        uc / (zsBron + r1 * v.lengteHoofdM + r2 * v.lengteVerjongdM);
    double? zsLus, l1Max, l2Max, onMax, ikEind;
    bool? okLengte;
    L1Bron? l1Bron;
    if (ia != null && ia > 0) {
      zsLus = zsBron;
      // Beschikbare lusimpedantie waarbij P1 nog aanspreekt: Uc/Ia − Zs.
      final zBeschikbaar = math.max(0.0, uc / ia - zsLus);
      l1Max = l1Overnemen ? l1Hoofd : zBeschikbaar / r1;
      l1Bron = l1Overnemen
          ? L1Bron.kabelberekening
          : l1Hoofd != null
              ? L1Bron.afwijkendeS1P1
              : L1Bron.toetsUit;
      l2Max = zBeschikbaar / r2;
      // ON = (L1 – AO) × (L2/L1)   (Bijlage 43.D, opmerking bij fig. 43.D.2),
      // waarin AO is de lengte van de stroomketen met kerndoorsnede S1.
      onMax = l1Max > 0
          ? math.max(0.0, (l1Max - v.lengteHoofdM) * l2Max / l1Max)
          : 0.0;
      okLengte = v.lengteVerjongdM <= onMax;
      ikEind = ikEindS2;
    }

    // ── 3. Thermische kortsluitvastheid S2 ──────────────────────────────────
    // Per kabel: bij een fout in één kabel kan daar de volle Ik doorheen.
    double? sMin;
    bool? okThermisch;
    final ik = b.effectieveKortsluitstroomA;
    if (ik > 0 && b.kortsluitduurMs > 0) {
      sMin = Kortsluit.minDoorsnede(
          ik, b.kortsluitduurMs / 1000.0, b.geleider, b.isolatie);
      okThermisch = v.doorsnedeVerjongdmm2 >= sMin;
    }

    final okOverbelasting = okIbIn && okInIz && okI2;
    var conclusie = !okOverbelasting
        ? VerjongingConclusie.overbelastingbeveiligingNodig
        : (okLengte == false || okThermisch == false)
            ? VerjongingConclusie.kortsluitbeveiligingNodig
            : okLengte == null
                ? VerjongingConclusie.nietVolledigGetoetst
                : VerjongingConclusie.toegestaanZonderBeveiliging;

    // ── 4. Eigen beveiliging P2 (433.2.1/433.2.2, 434.2/434.2.1) ────────────
    P2Resultaat? p2Res;
    final p2 = v.p2;
    if (p2.toegepast &&
        conclusie != VerjongingConclusie.toegestaanZonderBeveiliging) {
      final i2P2 = overeengekomenAanspreekstroom(p2.type, p2.inA);
      final iaP2 = p2.type.berekenIa(p2.inA);
      final beschermdTotP2 =
          onMax != null && p2.afstandM <= onMax && okThermisch != false;
      final okAfstand = beschermdTotP2 || p2.afstandM <= maxAfstandP2M;
      p2Res = P2Resultaat(
        i2A: i2P2,
        iaA: iaP2,
        ikEindA: ikEindS2,
        okBelasting: p2.inA > 0 &&
            (okOverbelasting
                ? v.ibA <= p2.inA
                : _voldoet43B(v.ibA, p2.inA, i2P2, iz2.iz)),
        okKortsluit: iaP2 > 0 && ikEindS2 >= iaP2,
        okPositie: p2.afstandM >= 0 && p2.afstandM <= v.lengteVerjongdM,
        grensGeldt: !beschermdTotP2,
        okAfstand: okAfstand,
        okVoorwaarden: p2.voorwaardenBevestigd &&
            (beschermdTotP2 || p2.kortsluitvastBevestigd),
        okI2t: okThermisch == false ? p2.i2tBevestigd : null,
        afwijkingGeldig:
            !okAfstand && p2.afwijking && p2.motivering.trim().isNotEmpty,
      );
      if (p2Res.okOverig) {
        if (okAfstand) {
          conclusie = VerjongingConclusie.toegestaanMetP2;
        } else if (p2Res.afwijkingGeldig) {
          conclusie = VerjongingConclusie.afwijkingDrieMeter;
        }
      }
    }

    // ── 5. Totale spanningsval: S1 over AO + S2 over de volle lengte ────────
    // S1 voert de stroom van de hoofdberekening, en minimaal die van S2.
    final iS1 = math.max(b.effectieveStroom, v.ibA);
    final dU1 = v.lengteHoofdM <= 0
        ? 0.0
        : _izVoor(b, v.doorsnedeHoofdmm2, iS1, v.lengteHoofdM, b.legging,
                b.nParallel < 1 ? 1 : b.nParallel)
            ?.deltaUV;
    final dUPct = dU1 == null || b.spanningV <= 0
        ? null
        : 100 * (dU1 + iz2.deltaUV) / b.spanningV;

    return VerjongingResultaat(
      ibA: v.ibA,
      inA: v.inA,
      i2A: i2,
      iz2A: iz2.iz,
      iz2RefA: iz2.iz0,
      nParallel1: b.nParallel < 1 ? 1 : b.nParallel,
      nParallel2: n2,
      fTotaal2: iz2.f,
      grens145A: 1.45 * iz2.iz,
      okIbIn: okIbIn,
      okInIz: okInIz,
      okI2: okI2,
      maxInP2A: maxInP2,
      minDoorsnedeZonderP2mm2: minS,
      iaA: ia,
      zsLusOhm: zsLus,
      l1MaxM: l1Max,
      l1Bron: l1Bron,
      l2MaxM: l2Max,
      onMaxM: onMax,
      ikEindA: ikEind,
      okKortsluitLengte: okLengte,
      sMinThermischmm2: sMin,
      okThermisch: okThermisch,
      iS1A: iS1,
      deltaUS1V: dU1,
      deltaUS2V: iz2.deltaUV,
      deltaUTotaalPct: dUPct,
      okSpanningsval: dUPct == null ? null : dUPct <= b.maxSpanningsvalPct,
      p2: p2Res,
      conclusie: conclusie,
    );
  }

  static String _mm2(double s) =>
      s == s.roundToDouble() ? s.toStringAsFixed(0) : s.toString();
}

/// Geometrie van figuur 43.D.2 (driehoeksregel), genormaliseerd:
///
///   x ∈ [0, 1]  langs de hoofdleiding S1:  A = 0, B = 1 (B ligt op L1)
///   y ∈ [0, …]  verticaal = lengte S2:      0 = lijn AB, 1 = punt M (L2)
///
///   A ──────── O ───────── B        AB = L1, AO = lengte hoofdleiding
///   │          ┆        ╱
///   │          ┆     ╱              driehoek BON = toelaatbaar gebied:
///   │          N  ╱                 ON = (L1 – AO) × (L2/L1)
///   │       ╱
///   M  ╱                            AM = L2
class Figuur43D2 {
  final double l1M;      // AB
  final double l2M;      // AM
  final double aoM;      // AO
  final double onM;      // ON
  final double lS2M;     // werkelijke lengte S2
  final bool ok;         // lS2 ≤ ON

  const Figuur43D2._(
      this.l1M, this.l2M, this.aoM, this.onM, this.lS2M, this.ok);

  /// null als de kortsluittoets niet is uitgevoerd (Ia onbekend) of L1/L2 = 0.
  static Figuur43D2? van(VerjongingInvoer v, VerjongingResultaat r) {
    final l1 = r.l1MaxM, l2 = r.l2MaxM, on = r.onMaxM;
    if (l1 == null || l2 == null || on == null || l1 <= 0 || l2 <= 0) {
      return null;
    }
    return Figuur43D2._(l1, l2, v.lengteHoofdM, on, v.lengteVerjongdM,
        r.okKortsluitLengte == true);
  }

  /// x-positie van O (0 = A, 1 = B), begrensd tot B.
  double get xO => (aoM / l1M).clamp(0.0, 1.0);

  /// y-positie van N (= ON / L2).
  double get yN => 1 - xO;

  /// y-positie van het einde van de werkelijke S2, begrensd voor de tekening.
  double get yS2 => (lS2M / l2M).clamp(0.0, 1.15);

  /// true als de werkelijke S2 buiten de tekening valt (afgekapt).
  bool get s2Afgekapt => lS2M / l2M > 1.15;
}
