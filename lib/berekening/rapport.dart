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

import 'dart:math';
import '../l10n/app_localizations.dart';
import '../models/enums.dart';
import '../models/invoer.dart';
import '../models/kabel_boom.dart';
import '../models/leiding_node.dart';
import '../models/resultaten.dart';
import '../data/materiaal_data.dart';
import '../data/catalogus.dart' show adersLabel;
import 'verjonging.dart';

/// Bestandsnaam voor een geëxporteerd rapport:
/// `Kabelberekening_Naam_dd-mm-jjjj_uu-mm.extensie`.
/// Tekens die niet in bestandsnamen mogen worden een streepje; zonder [naam]
/// vervalt dat deel.
String rapportBestandsnaam(String naam, String extensie, {DateTime? moment}) {
  final t = moment ?? DateTime.now();
  String twee(int v) => v.toString().padLeft(2, '0');
  final veilig =
      naam.replaceAll(RegExp(r'[\\/:*?"<>|\x00-\x1F]'), '-').trim();
  return [
    'Kabelberekening',
    if (veilig.isNotEmpty) veilig,
    '${twee(t.day)}-${twee(t.month)}-${t.year}',
    '${twee(t.hour)}-${twee(t.minute)}.$extensie',
  ].join('_');
}

/// Standaardbreedte (in tekens) van de labelkolom in de tekstrapporten.
const rapportKolom1 = 26;

/// Reden waarom de verjongingstoets een positief eindoordeel in de weg staat;
/// null als de verjonging is toegestaan.
String? verjongingAfkeurTekst(VerjongingResultaat r, AppLocalizations l10n) {
  final beveiliging =
      switch (r.conclusie) {
        VerjongingConclusie.toegestaanZonderBeveiliging ||
        VerjongingConclusie.toegestaanMetP2 =>
          null,
        VerjongingConclusie.afwijkingDrieMeter => l10n.verjConclAfwijking,
        VerjongingConclusie.kortsluitbeveiligingNodig => l10n.verjConclKortsluit,
        VerjongingConclusie.overbelastingbeveiligingNodig =>
          l10n.verjConclOverbelasting,
        VerjongingConclusie.nietVolledigGetoetst => l10n.verjConclOnvolledig,
        VerjongingConclusie.ongeldig => l10n.verjConclOngeldig,
      };
  final redenen = [
    ?beveiliging,
    if (r.okSpanningsval == false) l10n.verjSpanningTeHoog,
  ];
  return redenen.isEmpty ? null : redenen.join('; ');
}

/// Toelichting op de herkomst van L1 = AB.
String l1BronTekst(L1Bron b, AppLocalizations l10n) => switch (b) {
      L1Bron.kabelberekening => l10n.verjL1Kabel,
      L1Bron.afwijkendeS1P1 => l10n.verjL1Afwijkend,
      L1Bron.toetsUit => l10n.verjL1ToetsUit,
    };

String berekeningRapportTekst(Invoer inv, Resultaten r, AppLocalizations l10n,
    {VerjongingInvoer? verjonging, int kolom1 = rapportKolom1}) {
  final buf = StringBuffer();
  final nu = DateTime.now();
  final datum =
      '${nu.day.toString().padLeft(2, '0')}-${nu.month.toString().padLeft(2, '0')}-${nu.year}'
      '  ${nu.hour.toString().padLeft(2, '0')}:${nu.minute.toString().padLeft(2, '0')}';

  void lijn([int n = 64]) => buf.writeln('─' * n);
  void titel(String t) { buf.writeln(); lijn(); buf.writeln(t); lijn(); }
  void rij(String label, String waarde) =>
      buf.writeln('${label.padRight(kolom1)}$waarde');

  buf.writeln(l10n.rapportTitel);
  buf.writeln(l10n.rapportNorm);
  buf.writeln('${l10n.rapportDatum}: $datum');
  buf.writeln('=' * 64);

  // ── 1. INVOER ──────────────────────────────────────────────────
  titel(l10n.rapportInvoer);
  rij('Systeemtype', inv.systeem.label);
  rij('Spanning', '${inv.spanningV.toStringAsFixed(0)} V');
  if (inv.vermogenW != null && inv.vermogenW! > 0) {
    rij('Vermogen', '${inv.vermogenW!.toStringAsFixed(0)} W');
    rij('Eff. stroom (berekend)', '${inv.effectieveStroom.toStringAsFixed(2)} A');
  } else {
    rij('Stroom', '${inv.stroomA.toStringAsFixed(2)} A');
  }
  if (inv.systeem.isAC) rij('Cos φ', inv.cosPhi.toStringAsFixed(3));
  rij('Kabellengte', '${inv.lengteM.toStringAsFixed(1)} m');
  rij('Geleider', inv.geleider.label);
  rij('Isolatie', inv.isolatie.label);
  rij('Aantal aders', adersLabel(inv.aantalAders));
  if (inv.aantalAders == 1 && inv.systeem.isAC) {
    final gpkR = inv.geleidersPerKring;
    final is3F = inv.systeem == Systeemtype.ac3Fase;
    final gpkLabel = is3F
        ? switch (gpkR) {
            3 => '$gpkR  (L1 + L2 + L3)',
            4 => '$gpkR  (L1 + L2 + L3 + N)',
            _ => '$gpkR  (L1 + L2 + L3 + N + PE)',
          }
        : (gpkR == 2 ? '$gpkR  (L + N)' : '$gpkR  (L + N + PE)');
    rij('Geleiders per kring', gpkLabel);
  }
  rij('Leggingswijze', inv.legging.label);
  if (inv.isGrondkabel) {
    rij('Legdiepte', '${inv.diepteM.toStringAsFixed(2)} m');
    rij('Grondtemperatuur', '${inv.grondtempC.toStringAsFixed(0)} °C');
    rij('Bodemweerstand λ', '${inv.lambdaGrond.toStringAsFixed(2)} K·m/W');
    if (inv.cyclischProfiel != null) {
      rij('Cyclisch profiel', l10n.rapportCyclischIngeschakeld(
          inv.cyclischNKringen, inv.cyclischAanliggend));
    }
  } else {
    rij('Omgevingstemperatuur', '${inv.omgevingstempC.toStringAsFixed(0)} °C');
    if (inv.pvLaagActief) {
      const laagNamen = {
        PvLaagPositie.topLaag:    'bovenste laag',
        PvLaagPositie.tweedeLaag: '2e laag',
        PvLaagPositie.middenLaag: 'middenlaag',
        PvLaagPositie.onderLaag:  'onderste laag',
      };
      rij('PV-laagpositie ΔT_zon',
          '+${inv.deltaTZonPvLaag.toStringAsFixed(0)} K'
          '  (${laagNamen[inv.pvLaagPositie]}  — IEC 60364-5-52)');
    } else if (inv.zonlichtToeslagK > 0) {
      rij('Zonlichttoeslag', '+${inv.zonlichtToeslagK.toStringAsFixed(0)} K  (NEN 1010)');
    }
    if (inv.windkoelingActief) {
      final dtW = inv.deltaTWindKoeling;
      rij('Windkoeling ΔT_wind',
          '${dtW >= 0 ? "+" : ""}${dtW.toStringAsFixed(1)} K'
          '  (${inv.windsnelheid.label}'
          '${inv.gootMetDeksel ? ", met deksel" : ""})');
    }
  }
  if (inv.nParallel > 1) {
    rij('Parallel kabels', '${inv.nParallel} ${l10n.rapportParallelKabels}');
  }
  rij('Max. spanningsval', '${inv.maxSpanningsvalPct.toStringAsFixed(1)} %');
  if (inv.kortsluitstroomA > 0) {
    rij('Kortsluitstroom I_k', '${inv.kortsluitstroomA.toStringAsFixed(0)} A');
    rij('Kortsluitduur', '${inv.kortsluitduurMs.toStringAsFixed(0)} ms');
  } else {
    rij('Kortsluittoets', l10n.rapportKortsluitNiet);
  }
  if (inv.harmonischenActief) {
    final iN = 3.0 * (inv.derdeHarmonischePct / 100.0) * inv.effectieveStroom;
    rij('3e harmonische', '${inv.derdeHarmonischePct.toStringAsFixed(0)} %  van fasestroom');
    rij('Nulpuntsstroom I_N', '${iN.toStringAsFixed(1)} A'
        '  = 3 × ${(inv.derdeHarmonischePct / 100).toStringAsFixed(2)} × ${inv.effectieveStroom.toStringAsFixed(1)} A');
  }
  if (inv.forceerDoorsnedemm2 != null) {
    rij('Geforceerde doorsnede', '${inv.forceerDoorsnedemm2} mm²');
  }
  if (inv.bundel != null) {
    rij('Bundeling', '${inv.bundel!.nHorizontaal} naast × ${inv.bundel!.nVerticaal} hoog'
        '  (${inv.bundel!.totaalKabels} kabels)');
  }

  if (r.kabel == null) {
    titel('RESULTAAT');
    buf.writeln(l10n.rapportGeenKabel);
  } else {
    final k = r.kabel!;
    final ip = isolatieEigenschappen[k.isolatie]!;

    titel(l10n.rapportKabel);
    rij('Type', k.naam);
    rij('Doorsnede', '${k.doorsnedemm2} mm²');
    rij('Geleider', k.geleider.label);
    rij('Isolatie', '${k.isolatie.label}'
        '  (max. ${ip.maxTempContinu.toInt()} °C continu'
        ', ${ip.maxTempKortsluit.toInt()} °C KS)');
    rij('Aantal aders', '${k.aantalAders}×');
    if (inv.aantalAders == 1 && inv.systeem.isAC) {
      final gpkK = inv.geleidersPerKring;
      final totaalK = r.nParallel * gpkK;
      final is3FK = inv.systeem == Systeemtype.ac3Fase;
      final gpkLabelK = is3FK
          ? switch (gpkK) {
              3 => '$gpkK geleiders per kring  (L1 + L2 + L3)',
              4 => '$gpkK geleiders per kring  (L1 + L2 + L3 + N)',
              _ => '$gpkK geleiders per kring  (L1 + L2 + L3 + N + PE)',
            }
          : (gpkK == 2 ? '$gpkK geleiders per kring  (L + N)' : '$gpkK geleiders per kring  (L + N + PE)');
      rij('Singel-configuratie', gpkLabelK);
      rij('Totaal singels',
          '$totaalK stuks${r.nParallel > 1 ? "  (${r.nParallel}× parallel × $gpkK)" : ""}');
    }
    rij('Buitendiameter', '${k.buitendiameter.toStringAsFixed(1)} mm');
    rij('R_AC @ 20°C', '${k.rAcPerKm20C.toStringAsFixed(4)} Ω/km');
    rij('X @ 50 Hz', '${k.xAcPerKm.toStringAsFixed(4)} Ω/km');

    titel(l10n.rapportCF);
    final tMax = ip.maxTempContinu;
    final tRef = ip.refTempTabel;
    // θ_eff opbouw: toon uitsplitsing als zon of wind actief is
    if (!inv.isGrondkabel && (inv.pvLaagActief || inv.zonlichtToeslagK > 0 || inv.windkoelingActief)) {
      final tBase = inv.omgevingstempC;
      final dtZonR = inv.pvLaagActief ? inv.deltaTZonPvLaag : inv.zonlichtToeslagK;
      final dtWindR = inv.windkoelingActief ? inv.deltaTWindKoeling : 0.0;
      final delen = <String>['${tBase.toStringAsFixed(1)} °C'];
      if (dtZonR > 0) delen.add('+${dtZonR.toStringAsFixed(1)} K (zon)');
      if (dtWindR != 0) delen.add('${dtWindR >= 0 ? "+" : ""}${dtWindR.toStringAsFixed(1)} K (wind)');
      rij('θ_eff (omgeving)', '${r.tEffectief.toStringAsFixed(1)} °C  = ${delen.join(" ")}');
    } else {
      rij('θ_eff (omgeving)', '${r.tEffectief.toStringAsFixed(1)} °C');
    }
    rij('f_T  (temperatuur)', '${r.fT.toStringAsFixed(4)}'
        '  = sqrt[(${tMax.toInt()}-${r.tEffectief.toStringAsFixed(1)})/(${tMax.toInt()}-${tRef.toInt()})]');
    if (r.bundelPositieWorst != null) {
      rij('f_bundel', '${r.fBundel.toStringAsFixed(4)}  = f_h × f_v');
      rij('  f_h (horizontaal)', '${r.fHorizontaal.toStringAsFixed(4)}  (IEC tabel B.52.20)');
      rij('  f_v (stapeling)', '${r.fVerticaal.toStringAsFixed(4)}  (IEC tabel B.52.21)');
      rij('  Maatg. positie', '(${r.bundelPositieWorst!.$1}, ${r.bundelPositieWorst!.$2})  — centrum bundel');
    } else {
      rij('f_bundel', '${r.fBundel.toStringAsFixed(4)}  [geen bundeling]');
    }
    rij('f_grond', '${r.fGrond.toStringAsFixed(4)}'
        '${inv.isGrondkabel ? "  (λ=${inv.lambdaGrond.toStringAsFixed(2)} K·m/W)" : "  [bovengronds]"}');
    if (r.fCyclisch != 1.0) {
      rij('M  (cyclisch)', '${r.fCyclisch.toStringAsFixed(4)}  (NEN IEC 60583-1:2002)');
    }
    if (r.iNeutraal > 0) {
      rij('f_harm  (harmonischen)', '${r.fHarmonisch.toStringAsFixed(4)}  (NEN 1010 Bijlage 52.E.1)');
      rij('  Grondslag', r.harmonischOpNul
          ? '${l10n.rapportNulpuntsstroom}${r.iNeutraal.toStringAsFixed(1)} A'
          : l10n.rapportFasestroom);
    }
    final fTotaalFormule = [
      'f_T × f_bundel × f_grond',
      if (r.fCyclisch != 1.0) ' × M',
      if (r.iNeutraal > 0) ' × f_harm',
    ].join();
    rij('f_TOTAAL', '${r.fTotaal.toStringAsFixed(4)}  = $fTotaalFormule');

    final int sOffset = (inv.cyclischProfiel != null ? 1 : 0) +
        (inv.harmonischenActief ? 1 : 0);

    if (inv.cyclischProfiel != null) {
      titel(l10n.rapportCyclischNr(4));
      buf.writeln('Formule: M = 1 / sqrt( sum Yi*dthR(i)  +  mu*(1 - thR(6)) )');
      rij('Aantal kringen N', '${inv.cyclischNKringen}');
      rij('Ligging kringen', inv.cyclischAanliggend
          ? 'Aanliggend (touching)'
          : 'Gespreid (spaced)');
      if (inv.cyclischNKringen > 1 && inv.cyclischHartOpHartMm > 0) {
        rij('Hart-op-hart', '${inv.cyclischHartOpHartMm.toStringAsFixed(0)} mm');
      } else if (inv.cyclischNKringen > 1) {
        rij('Hart-op-hart', l10n.rapportAanliggendKabeldiameter);
      }
      rij('Legdiepte L', '${inv.diepteM.toStringAsFixed(2)} m');
      rij('Grondtemperatuur Tgr', '${inv.grondtempC.toStringAsFixed(0)} °C');
      rij('Thermische weerstand ξ', '${inv.lambdaGrond.toStringAsFixed(2)} K·m/W');
      buf.writeln();
      buf.writeln('Belastingsprofiel I/Imax per uur:');
      final p = inv.cyclischProfiel!;
      for (int rw = 0; rw < 4; rw++) {
        final start = rw * 6;
        final label = '  Uur ${start.toString().padLeft(2)}–${(start + 5).toString().padLeft(2)}';
        final vals = List.generate(6, (c) {
          final v = p[start + c];
          return v.toStringAsFixed(2).padLeft(5);
        }).join('  ');
        buf.writeln('$label:  $vals');
      }
      buf.writeln();
      final mu = p.fold(0.0, (s, v) => s + v * v) / 24;
      final maxI = p.reduce((a, b) => a > b ? a : b);
      rij('μ  (gem. Yi = (I/Imax)²)', mu.toStringAsFixed(4));
      rij('Piekwaarde I/Imax', maxI.toStringAsFixed(2));
      rij('Cyclische factor M', r.fCyclisch.toStringAsFixed(4));
      rij('Toelichting', l10n.rapportMHogerBelasting);
    }

    if (inv.harmonischenActief) {
      final sHarm = (inv.cyclischProfiel != null ? 5 : 4);
      titel(l10n.rapportHarmNr(sHarm));
      buf.writeln('Tabel E.52.1: correctiefactoren voor 4- of 5-aderige 3-fase kabels');
      buf.writeln('  h3 (%)    Grondslag        f_harm');
      buf.writeln('  0–15      fasestroom        1,00');
      buf.writeln('  15–33     fasestroom        0,86');
      buf.writeln('  33–45     nulpuntsstroom    0,86');
      buf.writeln('  > 45      nulpuntsstroom    1,00');
      buf.writeln();
      rij('3e harmonische h3', '${inv.derdeHarmonischePct.toStringAsFixed(0)} %');
      rij('f_harm', r.fHarmonisch.toStringAsFixed(4));
      rij('I_N = 3 × h3 × I_fase', '${r.iNeutraal.toStringAsFixed(1)} A');
      rij('Grondslag kabelkeuze', r.harmonischOpNul
          ? 'nulpuntsstroom  (h3 > 33%)'
          : 'fasestroom  (h3 ≤ 33%)');
    }

    titel(l10n.rapportBelNrVan(4 + sOffset, ''));
    if (r.nParallel > 1) {
      rij('Configuratie', '${r.nParallel} kabels parallel per fase');
      rij('I_totaal', '${r.iGevraagd.toStringAsFixed(2)} A');
      rij('I per kabel', '${r.iPerKabel.toStringAsFixed(2)} A'
          '  = ${r.iGevraagd.toStringAsFixed(2)} / ${r.nParallel}');
    }
    final methode = inv.legging.isVrijeLucht ? 'E (vrije lucht)' : 'C (in buis/wand)';
    rij('I_z0  (tabel, 30°C)', '${r.iz0.toStringAsFixed(1)} A  per kabel  [methode $methode]');
    rij('I_z  (gecorrigeerd)', '${r.iz.toStringAsFixed(1)} A  = ${r.iz0.toStringAsFixed(1)} × ${r.fTotaal.toStringAsFixed(4)}');
    final iGrondslag = r.harmonischOpNul ? r.iNeutraal : r.iPerKabel;
    final grondslagLabel = r.harmonischOpNul ? 'I_N  (maatgevend)' : 'I_gevraagd';
    rij(grondslagLabel, '${iGrondslag.toStringAsFixed(2)} A  per kabel');
    if (r.harmonischOpNul) {
      rij('I_fase', '${r.iPerKabel.toStringAsFixed(2)} A  per kabel');
    }
    rij('Veiligheidsmarge', '${r.margeStroomPct >= 0 ? "+" : ""}${r.margeStroomPct.toStringAsFixed(1)} %'
        '  = (${r.iz.toStringAsFixed(1)}/${iGrondslag.toStringAsFixed(2)} − 1) × 100');

    // Bundel positievergelijking
    if (r.bundelPositieWorst != null) {
      titel('BUNDEL: POSITIEVERGELIJKING');
      if (r.bundelZonGesplitst) {
        // 4 kolommen: centrum (geen zon) | bov.laag centrum ☀ | bov.laag hoek ☀ | lag.lagen hoek
        String k(String s) => s.padLeft(13);
        buf.writeln('${''.padRight(kolom1)}${k("Cent.bundel")}${k("Bov.laag ctr")}${k("Bov.laag hoek")}${k("Lag.lag.hoek")}');
        buf.writeln('${''.padRight(kolom1)}${k("(geen zon)")}${k("(volle zon)")}${k("(volle zon)")}${k("(geen zon)")}');
        buf.writeln('─' * 64);
        buf.writeln('${"f_bundel".padRight(kolom1)}${k(r.fBundel.toStringAsFixed(3))}${k(r.fBundelBovensteC!.toStringAsFixed(3))}${k(r.fBundelRand.toStringAsFixed(3))}${k(r.fBundelRand.toStringAsFixed(3))}');
        buf.writeln('${"I_z (A)".padRight(kolom1)}${k(r.iz.toStringAsFixed(1))}${k(r.izBovensteC!.toStringAsFixed(1))}${k(r.izRand.toStringAsFixed(1))}${k(r.izLagereHoek!.toStringAsFixed(1))}');
        buf.writeln('${"Marge (%)".padRight(kolom1)}${k("${r.margeStroomPct >= 0 ? "+" : ""}${r.margeStroomPct.toStringAsFixed(1)} %")}${k("${r.margeBovensteC! >= 0 ? "+" : ""}${r.margeBovensteC!.toStringAsFixed(1)} %")}${k("${r.margeStroomPctRand >= 0 ? "+" : ""}${r.margeStroomPctRand.toStringAsFixed(1)} %")}${k("${r.margeLagereHoek! >= 0 ? "+" : ""}${r.margeLagereHoek!.toStringAsFixed(1)} %")}');
        buf.writeln('${"T geleider (°C)".padRight(kolom1)}${k(r.geleiderTempCWarm.toStringAsFixed(1))}${k(r.geleiderTempBovensteC!.toStringAsFixed(1))}${k(r.geleiderTempCKoud.toStringAsFixed(1))}${k(r.geleiderTempLagereHoek!.toStringAsFixed(1))}');
        buf.writeln();
        buf.writeln('Zon uitsluitend op bovenste laag; lagere lagen afgeschermd.');
        buf.writeln('fV_top = fV(2): bovenste laag heeft alleen laag direct eronder als thermische buur.');
      } else {
        // 2 kolommen: centrum | hoek
        String k(String s) => s.padLeft(16);
        buf.writeln('${"".padRight(kolom1)}${k("Centrum")}${k("Hoek")}');
        buf.writeln('─' * 64);
        buf.writeln('${"f_bundel".padRight(kolom1)}${k(r.fBundel.toStringAsFixed(3))}${k(r.fBundelRand.toStringAsFixed(3))}');
        buf.writeln('${"I_z (A)".padRight(kolom1)}${k(r.iz.toStringAsFixed(1))}${k(r.izRand.toStringAsFixed(1))}');
        buf.writeln('${"Marge (%)".padRight(kolom1)}${k("${r.margeStroomPct >= 0 ? "+" : ""}${r.margeStroomPct.toStringAsFixed(1)} %")}${k("${r.margeStroomPctRand >= 0 ? "+" : ""}${r.margeStroomPctRand.toStringAsFixed(1)} %")}');
        buf.writeln('${"T geleider (°C)".padRight(kolom1)}${k(r.geleiderTempCWarm.toStringAsFixed(1))}${k(r.geleiderTempCKoud.toStringAsFixed(1))}');
      }
    }

    titel(l10n.rapportSVNr(5 + sOffset));
    final gelProp = geleiderEigenschappen[k.geleider]!;
    final rAt = k.rAcPerKm20C * (1 + gelProp.alpha20 * (tMax - 20)) / 1000;
    final xM = k.xAcPerKm / 1000;
    switch (inv.systeem) {
      case Systeemtype.ac1Fase:
        final sinPhi = sqrt(max(0.0, 1 - inv.cosPhi * inv.cosPhi));
        buf.writeln('Formule:  ΔU = 2 · I · L · (R·cosφ + X·sinφ)');
        rij('R_AC @ ${tMax.toInt()}°C', '${rAt.toStringAsFixed(6)} Ω/m');
        rij('X', '${xM.toStringAsFixed(6)} Ω/m');
        rij('sin φ', sinPhi.toStringAsFixed(4));
        buf.writeln('ΔU = 2 × ${r.iPerKabel.toStringAsFixed(2)} × ${inv.lengteM.toStringAsFixed(1)}'
            ' × (${rAt.toStringAsFixed(6)}×${inv.cosPhi.toStringAsFixed(3)} + ${xM.toStringAsFixed(6)}×${sinPhi.toStringAsFixed(4)})');
      case Systeemtype.ac3Fase:
        final sinPhi = sqrt(max(0.0, 1 - inv.cosPhi * inv.cosPhi));
        buf.writeln('Formule:  dU = sqrt(3) * I * L * (R*cos(phi) + X*sin(phi))');
        rij('R_AC @ ${tMax.toInt()}°C', '${rAt.toStringAsFixed(6)} Ω/m');
        rij('X', '${xM.toStringAsFixed(6)} Ω/m');
        rij('sin φ', sinPhi.toStringAsFixed(4));
        buf.writeln('dU = sqrt(3) * ${r.iPerKabel.toStringAsFixed(2)} * ${inv.lengteM.toStringAsFixed(1)}'
            ' * (${rAt.toStringAsFixed(6)}*${inv.cosPhi.toStringAsFixed(3)} + ${xM.toStringAsFixed(6)}*${sinPhi.toStringAsFixed(4)})');
      case Systeemtype.dc2Draad:
        final rDc = gelProp.rDc(k.doorsnedemm2, 1.0, t: tMax);
        buf.writeln('Formule:  ΔU = 2 · I · R_DC · L');
        rij('R_DC @ ${tMax.toInt()}°C', '${rDc.toStringAsFixed(6)} Ω/m');
        buf.writeln('ΔU = 2 × ${r.iPerKabel.toStringAsFixed(2)} × ${rDc.toStringAsFixed(6)} × ${inv.lengteM.toStringAsFixed(1)}');
      case Systeemtype.dcAarde:
        final rDc = gelProp.rDc(k.doorsnedemm2, 1.0, t: tMax);
        buf.writeln('Formule:  ΔU = I · R_DC · L  (aardretour)');
        rij('R_DC @ ${tMax.toInt()}°C', '${rDc.toStringAsFixed(6)} Ω/m');
        buf.writeln('ΔU = ${r.iPerKabel.toStringAsFixed(2)} × ${rDc.toStringAsFixed(6)} × ${inv.lengteM.toStringAsFixed(1)}');
    }
    rij('ΔU (absoluut)', '${r.deltaUV.toStringAsFixed(4)} V');
    rij('ΔU (procent)', '${r.deltaUPct.toStringAsFixed(3)} %');
    rij('Max. toegestaan', '${inv.maxSpanningsvalPct.toStringAsFixed(1)} %');
    rij('Status', r.okSpanning ? l10n.rapportVoldoet : l10n.rapportOverschreden);

    titel(l10n.rapportTempNr(6 + sOffset));
    final rDcM = gelProp.rDc(k.doorsnedemm2, 1.0, t: tMax);
    rij('R_DC @ ${tMax.toInt()}°C', '${rDcM.toStringAsFixed(6)} Ω/m');
    rij('I²R-verlies', '${r.i2rVerliesWPerM.toStringAsFixed(4)} W/m');
    if (inv.isGrondkabel) {
      buf.writeln('Formule:  ΔT = P · (λ/2π) · ln(4u/d)  [IEC 60287-2-1]');
      rij('Diepte', '${inv.diepteM.toStringAsFixed(2)} m');
      rij('Buitendiameter', '${k.buitendiameter.toStringAsFixed(1)} mm');
    } else {
      buf.writeln('Formule:  ΔT = P / (π · D · h_conv)  [h_conv = 10 W/(m²·K)]');
      rij('Buitendiameter', '${k.buitendiameter.toStringAsFixed(1)} mm');
    }
    rij('Temperatuurstijging ΔT', '${r.tempStijgingK.toStringAsFixed(2)} K');
    rij('Omgevingstemperatuur', '${r.tEffectief.toStringAsFixed(1)} °C');
    rij('Geleidertemperatuur', '${r.geleiderTempC.toStringAsFixed(1)} °C');
    rij('Maximum toegestaan', '${r.maxTempC.toStringAsFixed(0)} °C');
    rij('Marge', '${(r.maxTempC - r.geleiderTempC) >= 0 ? "+" : ""}${(r.maxTempC - r.geleiderTempC).toStringAsFixed(1)} K');
    rij('Status', r.okTemp ? l10n.rapportVoldoet : l10n.rapportWaarschuwingTemp);

    if (r.okKortsluit != null) {
      titel(l10n.rapportKSNr(7 + sOffset));
      final kVal = kWaarden[(k.geleider, k.isolatie)] ?? 0.0;
      final tS = inv.kortsluitduurMs / 1000.0;
      final ikPK = inv.kortsluitstroomA / r.nParallel;
      buf.writeln('Formule min. doorsnede:  A_min = I_k * sqrt(t) / k');
      rij('I_k (per kabel)', '${ikPK.toStringAsFixed(0)} A'
          '${r.nParallel > 1 ? "  = ${inv.kortsluitstroomA.toStringAsFixed(0)}/${r.nParallel}" : ""}');
      rij('t (kortsluitduur)', '${tS.toStringAsFixed(3)} s  (${inv.kortsluitduurMs.toStringAsFixed(0)} ms)');
      rij('k (materiaalconstante)', '$kVal  [${k.geleider.label} ${k.isolatie.label}]');
      rij('A_min', '${r.doorsnedeMinKortsluit.toStringAsFixed(2)} mm²');
      rij('Toegepaste doorsnede', '${k.doorsnedemm2} mm²');
      buf.writeln();
      buf.writeln('Formule eindtemperatuur:  ΔT = (I_k/A)² · t / c  →  T_eind = T_max + ΔT');
      rij('Temperatuurstijging ΔT', '${r.deltaTKortsluitK.toStringAsFixed(1)} K');
      rij('Starttemperatuur (T_max)', '${ip.maxTempContinu.toInt()} °C');
      rij('Eindtemperatuur', '${r.eindtempKortsluitC.toStringAsFixed(1)} °C');
      rij('Max. toegestaan', '${ip.maxTempKortsluit.toInt()} °C');
      rij('Status', r.okKortsluit! ? l10n.rapportVoldoet : l10n.rapportFaalt);
    }

    if (r.okMaxLengte != null) {
      titel(l10n.rapportMaxLengte);
      final ia = inv.beveiligingIa;
      if (inv.beveiligingType != null) {
        rij('Beveiligingstype', inv.beveiligingType!.label);
      }
      if (ia != null) rij('Activeringsstroom I_a', '${ia.toStringAsFixed(1)} A');
      rij('Maximale leidinglengte', '${r.maxLengteM!.toStringAsFixed(1)} m');
      if (r.ikEind != null) rij('I_k aan kabeluiteinde', '${r.ikEind!.toStringAsFixed(0)} A');
      rij('Opgegeven lengte', '${inv.lengteM.toStringAsFixed(1)} m');
      rij('Status', r.okMaxLengte! ? l10n.rapportVoldoet : l10n.rapportFaalt);
    }
  }

  // Een meegenomen verjonging telt mee in het eindoordeel.
  VerjongingConclusie? conclusie;
  var spanningOk = true;
  String? verjongingAfkeur;
  if (verjonging != null) {
    final v = verjonging.metBasis(inv);
    buf.write(verjongingRapportTekst(v, l10n, kolom1: kolom1));
    final rv = Verjonging.bereken(v);
    conclusie = rv.conclusie;
    spanningOk = rv.okSpanningsval != false;
    verjongingAfkeur = verjongingAfkeurTekst(rv, l10n);
  }

  buf.writeln();
  buf.writeln('=' * 64);
  buf.writeln(r.voldoet && verjongingAfkeur == null
      ? l10n.rapportEindVoldoet
      : r.voldoet && spanningOk && conclusie == VerjongingConclusie.nietVolledigGetoetst
          ? l10n.rapportEindOnvolledig
          : r.voldoet && spanningOk && conclusie == VerjongingConclusie.afwijkingDrieMeter
              ? l10n.rapportEindAfwijking
              : l10n.rapportEindGefaald);
  if (verjongingAfkeur != null) {
    buf.writeln('${l10n.verjEindLabel}: $verjongingAfkeur');
  }
  buf.writeln('=' * 64);
  if (r.fouten.isNotEmpty) {
    buf.writeln('\n${l10n.rapportFouten}');
    for (final f in r.fouten) { buf.writeln('  - $f'); }
  }
  if (r.waarschuwingen.isNotEmpty) {
    buf.writeln('\n${l10n.rapportWaarschuwingen}');
    for (final w in r.waarschuwingen) { buf.writeln('  [!] $w'); }
  }
  buf.writeln('\n${l10n.rapportFooter}');
  return buf.toString();
}

// ── KABELNET-RAPPORT ──────────────────────────────────────────────────────────

/// Genereert een tekstrapport voor het volledige kabelnet [boom].
/// Leidingen worden in diepte-eerst volgorde weergegeven (bron → aftakkingen).
String boomRapportTekst(KabelBoom boom, AppLocalizations l10n,
    {int kolom1 = rapportKolom1}) {
  final buf = StringBuffer();
  final nu = DateTime.now();
  final datum =
      '${nu.day.toString().padLeft(2, '0')}-${nu.month.toString().padLeft(2, '0')}-${nu.year}'
      '  ${nu.hour.toString().padLeft(2, '0')}:${nu.minute.toString().padLeft(2, '0')}';

  void lijn([int n = 64]) => buf.writeln('─' * n);
  void rij(String label, String waarde, {int indent = 2}) =>
      buf.writeln('${' ' * indent}${label.padRight(kolom1 - indent)}$waarde');

  // ── Koptekst ──────────────────────────────────────────────────────────────
  buf.writeln(l10n.boomRapportTitel);
  buf.writeln(l10n.rapportNorm);
  buf.writeln('${l10n.rapportDatum}: $datum');
  buf.writeln('=' * 64);
  buf.writeln('Kabelnet : ${boom.naam}');

  final zb = boom.zbOhm(400);
  if (boom.zbRxHandmatig) {
    rij('Z_b (R+X handmatig)',
        '${(zb * 1000).toStringAsFixed(2)} mΩ'
        '  (R=${(boom.zbROhm * 1000).toStringAsFixed(2)} mΩ'
        ', X=${(boom.zbXOhm * 1000).toStringAsFixed(2)} mΩ)',
        indent: 0);
  } else {
    rij('Transformator',
        '${boom.transformatorKva.toInt()} kVA'
        '  u_cc = ${boom.transformatorUccPct.toStringAsFixed(1)} %',
        indent: 0);
    if (!boom.skNetOneindig) {
      rij('Sk-net', '${boom.skNetMva.toStringAsFixed(1)} MVA', indent: 0);
    }
    if (zb > 0) {
      rij('Z_b', '${(zb * 1000).toStringAsFixed(2)} mΩ', indent: 0);
    }
  }
  rij('Aardingsstelsel', boom.aardingsstelsel.label, indent: 0);
  if (zb > 0) {
    rij('I_k3f bron',
        '${(boom.ik3fBron(400) / 1000).toStringAsFixed(2)} kA', indent: 0);
  }
  buf.writeln('=' * 64);

  // ── Leidingen in diepte-eerst volgorde ───────────────────────────────────
  final nodes = boom.nodes;

  // Bouw opzoektabel id → node voor snelle ouder-lookup.
  final byId = {for (final n in nodes) n.id: n};

  // Diepte-eerst traversal startend van rootnodes.
  void schrijfNode(LeidingNode node, int depth) {
    final indent = '  ' * depth;
    final r = node.resultaten;
    final ouder = node.parentId != null ? byId[node.parentId]?.naam : null;

    buf.writeln();
    lijn();
    buf.writeln('$indent LEIDING: ${node.naam}');
    if (ouder != null) {
      buf.writeln('$indent   Aftakking van: $ouder');
    } else {
      buf.writeln('$indent   Verbinding: direct aan bron');
    }

    // Status
    final status = r == null
        ? '--  ${l10n.boomRapportNietBerekend}'
        : r.voldoet
            ? '[OK]  ${l10n.rapportEindVoldoet}'
            : '[X]   ${l10n.rapportEindGefaald}';
    buf.writeln('$indent   Status: $status');

    // Invoer samenvatting
    final inv = node.invoer;
    buf.writeln('$indent   Invoer:');
    buf.writeln('$indent     ${inv.systeem.label}  ${inv.spanningV.toStringAsFixed(0)} V'
        '  |  ${adersLabel(inv.aantalAders)}');
    if (inv.vermogenW != null && inv.vermogenW! > 0) {
      buf.writeln('$indent     P = ${inv.vermogenW!.toStringAsFixed(0)} W'
          '  cosφ = ${inv.cosPhi.toStringAsFixed(2)}'
          '  →  I = ${inv.effectieveStroom.toStringAsFixed(1)} A');
    } else {
      buf.writeln('$indent     I = ${inv.stroomA.toStringAsFixed(1)} A');
    }
    buf.writeln('$indent     ${inv.geleider.label} ${inv.isolatie.label}'
        '  |  ${inv.legging.label}'
        '  |  L = ${inv.lengteM.toStringAsFixed(1)} m');
    if (inv.forceerDoorsnedemm2 != null) {
      buf.writeln('$indent     Geforceerde doorsnede: ${inv.forceerDoorsnedemm2} mm²');
    }

    // Resultaten samenvatting
    if (r != null && r.kabel != null) {
      final k = r.kabel!;
      buf.writeln('$indent   Resultaten:');
      buf.writeln('$indent     Doorsnede: ${k.doorsnedemm2} mm²'
          '  |  I_z = ${r.iz.toStringAsFixed(1)} A'
          '  |  marge: ${r.margeStroomPct >= 0 ? "+" : ""}${r.margeStroomPct.toStringAsFixed(1)} %');
      buf.writeln('$indent     ΔU = ${r.deltaUPct.toStringAsFixed(2)} %'
          ' (${r.okSpanning ? "OK" : "OVERSCHREDEN"})'
          '  |  T_geleider = ${r.geleiderTempC.toStringAsFixed(1)} °C');
      if (r.ik1fEindA != null) {
        buf.writeln('$indent     I_k1f eind = ${r.ik1fEindA!.toStringAsFixed(0)} A');
      }
      if (r.maxLengteM != null) {
        buf.writeln('$indent     L_max = ${r.maxLengteM!.toStringAsFixed(1)} m'
            ' (opgegeven: ${inv.lengteM.toStringAsFixed(1)} m'
            ' — ${r.okMaxLengte == true ? "OK" : "OVERSCHREDEN"})');
      }
      if (r.fouten.isNotEmpty) {
        buf.writeln('$indent     ${l10n.rapportFouten}');
        for (final f in r.fouten) {
          buf.writeln('$indent       - $f');
        }
      }
      if (r.waarschuwingen.isNotEmpty) {
        for (final w in r.waarschuwingen) {
          buf.writeln('$indent       [!] $w');
        }
      }
    } else if (r != null && r.fouten.isNotEmpty) {
      buf.writeln('$indent   ${l10n.rapportFouten}');
      for (final f in r.fouten) {
        buf.writeln('$indent     - $f');
      }
    }

    // Recursief kinderen
    final kinderen = nodes.where((n) => n.parentId == node.id).toList();
    for (final kind in kinderen) {
      schrijfNode(kind, depth + 1);
    }
  }

  final roots = nodes.where((n) => n.parentId == null).toList();
  for (final root in roots) {
    schrijfNode(root, 0);
  }

  // ── Spanningsverlies overzicht ────────────────────────────────────────────
  buf.writeln();
  lijn(64);
  buf.writeln(l10n.titSpanningsverliesOverzicht.toUpperCase());
  buf.writeln(l10n.lblMaxSpanningsverliesBoom);
  lijn(64);

  // Kolomkoppen
  final naamBreedte = kolom1 + 4;
  buf.writeln(
    '${'Leiding'.padRight(naamBreedte)}'
    '${'Seg.ΔU'.padLeft(8)}'
    '${'Seg.%'.padLeft(7)}'
    '${'Cum.ΔU'.padLeft(9)}'
    '${'Cum.%'.padLeft(7)}'
    '  Status',
  );
  lijn(64);

  bool eersteGroep = true;

  // Multiplicatieve aanpak: U_rest = U_rest × (1 − ΔU%/100) per segment.
  // Cumulatief verlies = (1 − U_rest) × 100%.
  void schrijfSpanningsrij(LeidingNode node, double cumV, double uRest,
      int depth, bool isNieuweGroep) {
    final r = node.resultaten;
    final nodeURest = uRest * (1.0 - (r?.deltaUPct ?? 0.0) / 100.0);
    final nodeCumV = cumV + (r?.deltaUV ?? 0.0);
    final nodeCumPct = (1.0 - nodeURest) * 100.0;

    if (isNieuweGroep && !eersteGroep) {
      lijn(64);
    }
    eersteGroep = false;

    final prefix = '  ' * depth;
    final naam = '$prefix${node.naam}';
    final naamKolom = naam.length > naamBreedte
        ? '${naam.substring(0, naamBreedte - 2)}..'
        : naam;

    if (r == null) {
      buf.writeln(
        '${naamKolom.padRight(naamBreedte)}'
        '${'—'.padLeft(8)}'
        '${'—'.padLeft(7)}'
        '${'—'.padLeft(9)}'
        '${'—'.padLeft(7)}'
        '  ${l10n.lblNietBerekend}',
      );
    } else {
      final status = nodeCumPct > 5.0
          ? '!!! OVERSCHREDEN'
          : nodeCumPct > 4.0
              ? '[!] Let op'
              : 'OK';
      buf.writeln(
        '${naamKolom.padRight(naamBreedte)}'
        '${'${r.deltaUV.toStringAsFixed(1)} V'.padLeft(8)}'
        '${'${r.deltaUPct.toStringAsFixed(2)}%'.padLeft(7)}'
        '${'${nodeCumV.toStringAsFixed(1)} V'.padLeft(9)}'
        '${'${nodeCumPct.toStringAsFixed(2)}%'.padLeft(7)}'
        '  $status',
      );
    }

    for (final kind in nodes.where((n) => n.parentId == node.id)) {
      schrijfSpanningsrij(kind, nodeCumV, nodeURest, depth + 1, false);
    }
  }

  for (var i = 0; i < roots.length; i++) {
    schrijfSpanningsrij(roots[i], 0.0, 1.0, 0, i > 0);
  }

  lijn(64);

  // Samenvattingsregel
  final alleBerekend = nodes.every((n) => n.resultaten != null);
  if (!alleBerekend) {
    buf.writeln(l10n.lblNietAlleBerekend);
  } else {
    // Overtredingen tellen via dezelfde multiplicatieve methode
    final overtredingen = <String>[];
    void telOvertredingen(LeidingNode node, double uRest) {
      final r = node.resultaten;
      final nodeURest = uRest * (1.0 - (r?.deltaUPct ?? 0.0) / 100.0);
      final nodeCumPct = (1.0 - nodeURest) * 100.0;
      if (r != null && nodeCumPct > 5.0) overtredingen.add(node.naam);
      for (final kind in nodes.where((n) => n.parentId == node.id)) {
        telOvertredingen(kind, nodeURest);
      }
    }
    for (final root in roots) {
      telOvertredingen(root, 1.0);
    }
    if (overtredingen.isEmpty) {
      buf.writeln(l10n.lblAlleLeidingenOk);
    } else {
      buf.writeln('OVERSCHREDEN (>5%): ${overtredingen.join(', ')}');
    }
  }

  buf.writeln();
  buf.writeln('=' * 64);
  buf.writeln('\n${l10n.rapportFooter}');
  return buf.toString();
}

/// Rapportsectie voor de verjongingstoets (NEN 1010 433.1 / bijlage 43.B,
/// 434.2.2 / bijlage 43.D). Begint met een sectiekop zodat PDF en Excel
/// de opmaak herkennen. Labels ≤ 25 tekens i.v.m. de Excel-kolomsplitsing.
String verjongingRapportTekst(VerjongingInvoer v, AppLocalizations l10n,
    {int kolom1 = rapportKolom1}) {
  final buf = StringBuffer();
  final nl = l10n.isNL;
  String t(String a, String b) => nl ? a : b;
  void lijn() => buf.writeln('─' * 64);
  void rij(String label, String waarde) =>
      buf.writeln('${label.padRight(kolom1)}$waarde');
  void kop(String k) { buf.writeln(); buf.writeln(k); }
  String mm2(double s) =>
      s == s.roundToDouble() ? s.toStringAsFixed(0) : s.toString();
  String status(bool ok) => ok ? l10n.rapportVoldoet : l10n.rapportFaalt;
  void alinea(String tekst) {
    var regel = StringBuffer();
    for (final woord in tekst.split(' ')) {
      if (regel.isNotEmpty && regel.length + woord.length + 1 > 64) {
        buf.writeln(regel.toString());
        regel = StringBuffer();
      }
      if (regel.isNotEmpty) regel.write(' ');
      regel.write(woord);
    }
    if (regel.isNotEmpty) buf.writeln(regel.toString());
  }

  final r = Verjonging.bereken(v);

  buf.writeln();
  lijn();
  buf.writeln(l10n.rapportVerjonging);
  lijn();

  // Invoer
  rij(t('Beveiliging P1', 'Protective device P1'), v.beveiligingType.label);
  rij(t('Toegekende stroom In', 'Rated current In'),
      '${v.inA.toStringAsFixed(0)} A');
  rij(t('Hoofdleiding S1', 'Main circuit S1'),
      '${mm2(v.doorsnedeHoofdmm2)} mm²  (AO = ${v.lengteHoofdM.toStringAsFixed(1)} m)');
  rij(l10n.lblVerjN1, '${r.nParallel1}');
  rij(t('Verjongd deel S2', 'Reduced section S2'),
      '${mm2(v.doorsnedeVerjongdmm2)} mm²  (L = ${v.lengteVerjongdM.toStringAsFixed(1)} m)');
  rij(l10n.lblVerjN2, '${v.nParallel2}');
  rij(t('Leggingswijze S2', 'Installation S2'),
      (v.leggingVerjongd ?? v.basis.legging).label);
  rij(t('Ontwerpstroom IB', 'Design current IB'),
      '${v.ibA.toStringAsFixed(1)} A');

  if (r.conclusie == VerjongingConclusie.ongeldig) {
    buf.writeln();
    for (final f in r.fouten) { buf.writeln('  - $f'); }
    return buf.toString();
  }

  // Overbelasting
  kop(t('Overbelasting (433.1 / bijlage 43.B)', 'Overload (433.1 / Annex 43.B)'));
  rij(t('IZ S2 (gecorrigeerd)', 'IZ S2 (corrected)'),
      '${r.iz2A.toStringAsFixed(1)} A  = '
      '${r.nParallel2 > 1 ? '${r.nParallel2} × ' : ''}${r.iz2RefA.toStringAsFixed(1)} A × '
      '${r.fTotaal2.toStringAsFixed(3)}');
  if (r.nParallel2 > 1) alinea(l10n.verjN2Uitleg);
  rij(t('I2 van P1', 'I2 of P1'), '${r.i2A.toStringAsFixed(1)} A');
  rij('IB ≤ In ≤ IZ (43.B.1)',
      '${r.ibA.toStringAsFixed(1)} ≤ ${r.inA.toStringAsFixed(0)} ≤ '
      '${r.iz2A.toStringAsFixed(1)}   ${status(r.okIbIn && r.okInIz)}');
  rij('I2 ≤ 1,45×IZ (43.B.2)',
      '${r.i2A.toStringAsFixed(1)} ≤ ${r.grens145A.toStringAsFixed(1)}   '
      '${status(r.okI2)}');
  rij(t('Max. In eigen P2', 'Max. In own P2'),
      r.maxInP2A != null ? '${r.maxInP2A!.toStringAsFixed(0)} A' : l10n.verjGeen);
  rij(t('Min. S2 zonder P2', 'Min. S2 without P2'),
      r.minDoorsnedeZonderP2mm2 != null
          ? '${mm2(r.minDoorsnedeZonderP2mm2!)} mm²'
          : l10n.verjGeen);

  // Kortsluiting
  kop(t('Kortsluiting (434.2.2 / bijlage 43.D)', 'Short circuit (434.2.2 / Annex 43.D)'));
  if (r.iaA == null) {
    alinea(l10n.verjGeenIa);
  } else {
    rij(t('Aanspreekstroom Ia', 'Operating current Ia'),
        '${r.iaA!.toStringAsFixed(0)} A');
    rij(t('Lusimpedantie bron Zs', 'Source loop imp. Zs'),
        (r.zsLusOhm ?? 0) > 0
            ? '${(r.zsLusOhm! * 1000).toStringAsFixed(1)} mΩ'
            : l10n.verjZsOnbekend);
    rij(t('L1 max. lengte S1 (AB)', 'L1 max. length S1 (AB)'),
        '${r.l1MaxM!.toStringAsFixed(1)} m');
    alinea(l1BronTekst(r.l1Bron!, l10n));
    rij(t('L2 max. lengte S2 (AM)', 'L2 max. length S2 (AM)'),
        '${r.l2MaxM!.toStringAsFixed(1)} m');
    rij(t('AO (lengte S1)', 'AO (length S1)'),
        '${v.lengteHoofdM.toStringAsFixed(1)} m');
    rij('ON = (L1–AO)×(L2/L1)', '${r.onMaxM!.toStringAsFixed(1)} m');
    buf.writeln(l10n.verjOnIngevuld(r.l1MaxM!.toStringAsFixed(1),
        v.lengteHoofdM.toStringAsFixed(1), r.l2MaxM!.toStringAsFixed(1),
        r.onMaxM!.toStringAsFixed(1)));
    rij(t('Ik,min einde S2', 'Ik,min end of S2'),
        '${r.ikEindA!.toStringAsFixed(0)} A');
    rij(t('Lengte S2 ≤ ON', 'Length S2 ≤ ON'),
        '${v.lengteVerjongdM.toStringAsFixed(1)} m   '
        '${status(r.okKortsluitLengte == true)}');
  }
  if (r.iaA != null) {
    buf.writeln();
    alinea(l10n.verjOnToelichting);
  }
  if (r.sMinThermischmm2 != null) {
    rij('S_min = Ik·√t / k',
        '${r.sMinThermischmm2!.toStringAsFixed(2)} mm²   '
        '${status(r.okThermisch == true)}');
  }

  // Totale spanningsval
  kop(l10n.sectVerjSpanning);
  if (r.deltaUTotaalPct == null) {
    alinea(l10n.verjSpanningOnbekend);
  } else {
    rij(l10n.lblVerjDU1,
        '${r.deltaUS1V!.toStringAsFixed(2)} V  = ${r.iS1A!.toStringAsFixed(1)} A, '
        '${v.lengteHoofdM.toStringAsFixed(1)} m');
    rij(l10n.lblVerjDU2,
        '${r.deltaUS2V!.toStringAsFixed(2)} V  = ${r.ibA.toStringAsFixed(1)} A, '
        '${v.lengteVerjongdM.toStringAsFixed(1)} m');
    rij(l10n.lblVerjDUTotaal,
        '${r.deltaUTotaalV!.toStringAsFixed(2)} V  = '
        '${r.deltaUTotaalPct!.toStringAsFixed(2)} % ≤ '
        '${v.basis.maxSpanningsvalPct.toStringAsFixed(1)} %   '
        '${status(r.okSpanningsval!)}');
  }

  // Eigen beveiliging P2
  if (v.p2.toegepast) {
    final p2 = v.p2;
    final p = r.p2;
    kop(l10n.sectVerjP2);
    if (p == null) {
      rij('P2', l10n.verjP2NietNodig);
    } else {
      rij('P2', '${p2.type.label}  In = ${mm2(p2.inA)} A');
      rij(l10n.lblVerjP2Belasting,
          r.okOverbelasting
              ? '${r.ibA.toStringAsFixed(1)} ≤ ${mm2(p2.inA)}   ${status(p.okBelasting)}'
              : '${r.ibA.toStringAsFixed(1)} ≤ ${mm2(p2.inA)} ≤ '
                  '${r.iz2A.toStringAsFixed(1)}, I2 = ${p.i2A.toStringAsFixed(1)} ≤ '
                  '${r.grens145A.toStringAsFixed(1)}   ${status(p.okBelasting)}');
      rij('Ik,min ≥ Ia (P2)',
          '${p.ikEindA.toStringAsFixed(0)} ≥ ${p.iaA.toStringAsFixed(0)} A   '
          '${status(p.okKortsluit)}');
      if (!p.okPositie) {
        rij(l10n.lblVerjP2Afstand,
            '${p2.afstandM.toStringAsFixed(2)} m   ${status(false)}');
        buf.writeln(l10n.verjP2BuitenS2);
      } else if (p.grensGeldt) {
        rij(l10n.lblVerjP2Afstand,
            '${p2.afstandM.toStringAsFixed(2)} m  (max. 3 m)   ${status(p.okAfstand)}');
      } else {
        rij(l10n.lblVerjP2Afstand,
            '${p2.afstandM.toStringAsFixed(2)} m   ${status(true)}');
        if (p2.afstandM > 0) buf.writeln(l10n.verjP2GrensNvt);
      }
      rij(l10n.lblVerjP2Voorwaarden,
          p.okVoorwaarden ? l10n.verjP2Bevestigd : l10n.verjP2NietBevestigd);
      if (p.okVoorwaarden) {
        alinea(l10n.verjP2VoorwaardenVrij);
        if (p.grensGeldt) alinea(l10n.verjP2Kortsluitvast);
      }
      if (p.okI2t != null) {
        rij('I²t P2 ≤ k²S²',
            p.okI2t! ? l10n.verjP2Bevestigd : l10n.verjP2NietBevestigd);
      }
      if (p.afwijkingGeldig) {
        buf.writeln('${l10n.lblVerjP2Afwijking}:');
        alinea(p2.motivering.trim().replaceAll(RegExp(r'\s+'), ' '));
      }
    }
  }

  // Conclusie
  kop(l10n.sectVerjConclusie);
  switch (r.conclusie) {
    case VerjongingConclusie.toegestaanZonderBeveiliging:
      buf.writeln(l10n.verjConclToegestaan);
      alinea(l10n.verjConclToegestaanTekst);
    case VerjongingConclusie.kortsluitbeveiligingNodig:
      buf.writeln(l10n.verjConclKortsluit);
      alinea(l10n.verjConclKortsluitTekst(r.onMaxM?.toStringAsFixed(1) ?? '—'));
    case VerjongingConclusie.toegestaanMetP2:
      buf.writeln(l10n.verjConclMetP2);
      alinea(l10n.verjConclMetP2Tekst);
    case VerjongingConclusie.afwijkingDrieMeter:
      buf.writeln(l10n.verjConclAfwijking);
      alinea(l10n.verjConclAfwijkingTekst);
    case VerjongingConclusie.nietVolledigGetoetst:
      buf.writeln(l10n.verjConclOnvolledig);
      alinea(l10n.verjConclOnvolledigTekst);
    default:
      buf.writeln(l10n.verjConclOverbelasting);
      alinea(l10n.verjConclOverbelastingTekst(
        r.maxInP2A != null ? r.maxInP2A!.toStringAsFixed(0) : '—',
        r.minDoorsnedeZonderP2mm2 != null
            ? mm2(r.minDoorsnedeZonderP2mm2!)
            : '—',
      ));
  }
  if (r.okSpanningsval == false) buf.writeln(l10n.verjSpanningTeHoog);
  if (r.p2 != null &&
      r.conclusie != VerjongingConclusie.toegestaanMetP2 &&
      r.conclusie != VerjongingConclusie.afwijkingDrieMeter) {
    alinea(l10n.verjP2Onvoldoende);
  }
  buf.writeln();
  alinea(l10n.verjOpmerking);
  return buf.toString();
}
