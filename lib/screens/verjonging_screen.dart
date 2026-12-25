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

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../berekening/rapport.dart';
import '../berekening/verjonging.dart';
import '../data/catalogus.dart';
import '../l10n/app_localizations.dart';
import '../models/enums.dart';
import '../models/invoer.dart';
import '../state/berekening_provider.dart';
import '../widgets/invoer_rij.dart';
import '../widgets/figuur_43d2.dart';
import '../widgets/sectie_card.dart';

/// Toets voor het verjongen (verkleinen van de kerndoorsnede) van een leiding
/// volgens NEN 1010:2020+C1:2024 433.1/433.2/434.2 en bijlagen 43.B, 43.C, 43.D.
///
/// De omgevings- en kabelgegevens worden overgenomen uit de huidige invoer
/// van [BerekeningProvider]; de gebruiker geeft P1, S1, S2 en de lengtes op.
class VerjongingScreen extends StatefulWidget {
  const VerjongingScreen({super.key});

  @override
  State<VerjongingScreen> createState() => _VerjongingScreenState();
}

class _VerjongingScreenState extends State<VerjongingScreen> {
  late BeveiligingType _type;
  late double _in;
  double _i2Handmatig = 0;
  double _iaHandmatig = 0;
  late double _s1;
  late double _ao;
  late double _s2;
  double _l2 = 10;
  late double _ib;
  late Leggingswijze _legging2;
  bool _inRapport = true;
  P2Invoer _p2 = const P2Invoer();
  int _n2 = 1;

  VerjongingInvoer _huidigeInvoer(BerekeningProvider prov) => VerjongingInvoer(
        basis: prov.invoer,
        doorsnedeHoofdmm2: _s1,
        lengteHoofdM: _ao,
        doorsnedeVerjongdmm2: _s2,
        lengteVerjongdM: _l2,
        ibA: _ib,
        beveiligingType: _type,
        inA: _in,
        leggingVerjongd: _legging2,
        i2HandmatigA: _i2Handmatig,
        iaHandmatigA: _iaHandmatig > 0 ? _iaHandmatig : null,
        p2: _p2,
        nParallelVerjongd: _n2,
      );

  /// Past de state aan en bewaart de parameters in de provider, zodat de
  /// toets in de rapporten (kopie, PDF, Excel) kan worden opgenomen.
  void _wijzig(VoidCallback f) {
    setState(f);
    _bewaar();
  }

  void _bewaar() {
    final prov = context.read<BerekeningProvider>();
    prov.setVerjonging(_huidigeInvoer(prov), inRapport: _inRapport);
  }

  /// De hoofdinvoer waarmee de state laatst is gesynchroniseerd.
  Invoer? _basisGezien;

  void _laad(VerjongingInvoer v, bool inRapport) {
    _type = v.beveiligingType;
    _in = v.inA;
    _i2Handmatig = v.i2HandmatigA ?? 1.45 * v.inA;
    _iaHandmatig = v.iaHandmatigA ?? 0;
    _s1 = v.doorsnedeHoofdmm2;
    _ao = v.lengteHoofdM;
    _s2 = v.doorsnedeVerjongdmm2;
    _l2 = v.lengteVerjongdM;
    _ib = v.ibA;
    _legging2 = v.leggingVerjongd ?? v.basis.legging;
    _inRapport = inRapport;
    _p2 = v.p2;
    _n2 = v.nParallelVerjongd;
  }

  /// Wordt aangeroepen bij openen én bij elke notificatie van de provider.
  /// Is de hoofdinvoer gewijzigd, dan wordt de state opnieuw geladen uit de
  /// (bijgewerkte) verjonging in de provider.
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final prov = context.read<BerekeningProvider>();
    if (identical(prov.invoer, _basisGezien)) return;
    _basisGezien = prov.invoer;

    final eerder = prov.verjonging;
    if (eerder != null) {
      _laad(eerder, prov.verjongingInRapport);
      return;
    }
    _laad(VerjongingInvoer.standaard(prov.invoer), _inRapport);
    // Na de eerste frame bewaren (niet tijdens build notificeren).
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _bewaar();
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final inv = context.watch<BerekeningProvider>().invoer;
    final doorsnedes = standaardDoorsnedes(inv.geleider);
    final s2Opties = doorsnedes.where((s) => s < _s1).toList();
    if (s2Opties.isNotEmpty && !s2Opties.contains(_s2)) _s2 = s2Opties.last;

    final res = s2Opties.isEmpty
        ? null
        : Verjonging.bereken(_huidigeInvoer(context.read<BerekeningProvider>()));

    final invoerKolom = [
      _uitleg(context, l10n, inv.geleider.label, inv.isolatie.label,
          inv.aantalAders, inv.legging.code,
          (inv.isGrondkabel ? inv.grondtempC : inv.omgevingstempC)
              .toStringAsFixed(0)),
      SchakelaarRij(
        label: l10n.lblVerjActief,
        waarde: _inRapport,
        onChanged: (v) => _wijzig(() => _inRapport = v),
      ),
      if (_inRapport) ...[
        _beveiligingKaart(l10n),
        _hoofdKaart(l10n, doorsnedes, res),
        _verjongdKaart(l10n, s2Opties, inv.systeem.isAC, res),
        _p2Kaart(l10n, res),
      ],
    ];
    final resultaatKolom = <Widget>[
      if (!_inRapport)
        _melding(context, l10n.verjUitgeschakeld, Colors.grey)
      else if (res == null)
        _melding(context, l10n.verjGeenS2, Colors.orange)
      else if (res.conclusie == VerjongingConclusie.ongeldig)
        ...res.fouten.map((f) => _melding(context, f, Colors.red))
      else ...[
        _conclusieKaart(context, l10n, res),
        _overbelastingKaart(l10n, res),
        _spanningKaart(l10n, res, inv.maxSpanningsvalPct),
        if (res.p2 != null) _p2ToetsKaart(l10n, res, res.p2!),
        _kortsluitKaart(l10n, res, _huidigeInvoer(context.read<BerekeningProvider>())),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Text(l10n.verjOpmerking,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: Theme.of(context).colorScheme.outline)),
        ),
      ],
    ];

    return Scaffold(
      appBar: AppBar(title: Text(l10n.verjongingTitel)),
      body: LayoutBuilder(builder: (context, c) {
        if (c.maxWidth > 900) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 430,
                child: ListView(
                    padding: const EdgeInsets.all(12), children: invoerKolom),
              ),
              const VerticalDivider(width: 1),
              Expanded(
                child: ListView(
                    padding: const EdgeInsets.all(12),
                    children: resultaatKolom),
              ),
            ],
          );
        }
        return ListView(
          padding: const EdgeInsets.all(12),
          children: [...invoerKolom, ...resultaatKolom],
        );
      }),
    );
  }

  // ── INVOER ─────────────────────────────────────────────────────────────────

  Widget _uitleg(BuildContext ctx, AppLocalizations l10n, String gel,
      String iso, int aders, String legging, String temp) {
    final stijl = Theme.of(ctx)
        .textTheme
        .bodySmall
        ?.copyWith(color: Theme.of(ctx).colorScheme.outline);
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(l10n.verjongingUitleg, style: stijl),
          const SizedBox(height: 4),
          Text(
              l10n.verjongingBasisInfo(
                  '$gel/$iso $aders-aderig', legging, temp),
              style: stijl?.copyWith(fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }

  Widget _beveiligingKaart(AppLocalizations l10n) {
    return SectieCard(
      titel: l10n.sectVerjBeveiliging,
      icoon: Icons.electrical_services,
      children: [
        DropdownRij<BeveiligingType>(
          label: l10n.lblBeveiligingType,
          waarde: _type,
          opties: BeveiligingType.values,
          display: (t) => t == BeveiligingType.handmatig
              ? (l10n.isNL ? 'Handmatig  (In, I2 en Ia invoeren)'
                  : 'Manual  (enter In, I2 and Ia)')
              : t.label,
          onChanged: (t) => _wijzig(() => _type = t),
        ),
        GetalVeld(
          label: l10n.lblVerjIn,
          eenheid: 'A',
          waarde: _in,
          min: 0.1,
          decimalen: 0,
          onChanged: (v) => _wijzig(() {
            _in = v;
            if (_type != BeveiligingType.handmatig) _i2Handmatig = 1.45 * v;
          }),
        ),
        if (_type == BeveiligingType.handmatig) ...[
          GetalVeld(
            label: l10n.lblVerjI2Handmatig,
            eenheid: 'A',
            waarde: _i2Handmatig,
            min: 0.1,
            onChanged: (v) => _wijzig(() => _i2Handmatig = v),
          ),
          GetalVeld(
            label: l10n.lblVerjIaHandmatig,
            eenheid: 'A',
            waarde: _iaHandmatig,
            min: 0,
            decimalen: 0,
            onChanged: (v) => _wijzig(() => _iaHandmatig = v),
          ),
        ],
      ],
    );
  }

  Widget _hoofdKaart(AppLocalizations l10n, List<double> doorsnedes,
      VerjongingResultaat? r) {
    return SectieCard(
      titel: l10n.sectVerjHoofd,
      icoon: Icons.horizontal_rule,
      children: [
        DropdownRij<double>(
          label: l10n.lblVerjS1,
          waarde: _s1,
          opties: doorsnedes,
          display: (s) => '${_mm2(s)} mm²',
          onChanged: (s) => _wijzig(() {
            _s1 = s;
            final kleiner = doorsnedes.where((d) => d < s).toList();
            if (kleiner.isNotEmpty && !kleiner.contains(_s2)) {
              _s2 = kleiner.last;
            }
          }),
        ),
        GetalVeld(
          label: l10n.lblVerjAO,
          eenheid: 'm',
          waarde: _ao,
          min: 0,
          onChanged: (v) => _wijzig(() => _ao = v),
        ),
        if (r != null)
          ResultaatRij(label: l10n.lblVerjN1, waarde: '${r.nParallel1}'),
        // L1 = AB is een gegeven uit de kabelberekening, geen invoer.
        if (r?.l1MaxM != null) ...[
          ResultaatRij(
              label: l10n.lblVerjL1,
              waarde: '${r!.l1MaxM!.toStringAsFixed(1)} m',
              vet: true),
          Text(l1BronTekst(r.l1Bron!, l10n),
              style: const TextStyle(fontSize: 12)),
        ],
      ],
    );
  }

  Widget _verjongdKaart(AppLocalizations l10n, List<double> s2Opties,
      bool isAC, VerjongingResultaat? r) {
    return SectieCard(
      titel: l10n.sectVerjDeel,
      icoon: Icons.unfold_less,
      children: [
        if (s2Opties.isNotEmpty)
          DropdownRij<double>(
            label: l10n.lblVerjS2,
            waarde: _s2,
            opties: s2Opties,
            display: (s) => '${_mm2(s)} mm²',
            onChanged: (s) => _wijzig(() => _s2 = s),
          ),
        if (isAC)
          GetalVeld(
            label: l10n.lblVerjN2,
            eenheid: l10n.eenheidStuks,
            waarde: _n2.toDouble(),
            min: 1,
            max: 20,
            decimalen: 0,
            onChanged: (v) => _wijzig(() => _n2 = v.round()),
          ),
        if (isAC && _n2 > 1)
          Text(l10n.verjN2Uitleg, style: const TextStyle(fontSize: 12)),
        GetalVeld(
          label: l10n.lblVerjL2,
          eenheid: 'm',
          waarde: _l2,
          min: 0,
          onChanged: (v) => _wijzig(() => _l2 = v),
        ),
        GetalVeld(
          label: l10n.lblVerjIb,
          eenheid: 'A',
          waarde: _ib,
          min: 0,
          onChanged: (v) => _wijzig(() => _ib = v),
        ),
        DropdownRij<Leggingswijze>(
          label: l10n.lblVerjLegging,
          waarde: _legging2,
          opties: Leggingswijze.values,
          display: (l) => l.label,
          onChanged: (l) => _wijzig(() => _legging2 = l),
        ),
        // L2 = AM en ON zijn berekend, geen invoer.
        if (r?.l2MaxM != null) ...[
          ResultaatRij(
              label: l10n.lblVerjL2max,
              waarde: '${r!.l2MaxM!.toStringAsFixed(1)} m',
              vet: true),
          ResultaatRij(
              label: l10n.lblVerjON,
              waarde: '${r.onMaxM!.toStringAsFixed(1)} m'),
          Text(l10n.verjL2Uitleg, style: const TextStyle(fontSize: 12)),
        ],
      ],
    );
  }

  // ── RESULTATEN ─────────────────────────────────────────────────────────────

  static final _groen = Colors.green.shade700;
  static final _rood = Colors.red.shade700;

  String _status(AppLocalizations l10n, bool ok) =>
      ok ? l10n.statusVoldoetKort : l10n.statusFaalt;

  Widget _conclusieKaart(
      BuildContext ctx, AppLocalizations l10n, VerjongingResultaat r) {
    final (titel, tekst, kleur, icoon) = switch (r.conclusie) {
      VerjongingConclusie.toegestaanZonderBeveiliging => (
          l10n.verjConclToegestaan,
          l10n.verjConclToegestaanTekst,
          _groen,
          Icons.check_circle,
        ),
      VerjongingConclusie.kortsluitbeveiligingNodig => (
          l10n.verjConclKortsluit,
          l10n.verjConclKortsluitTekst(
              r.onMaxM?.toStringAsFixed(1) ?? '—'),
          Colors.orange.shade800,
          Icons.warning_amber,
        ),
      VerjongingConclusie.toegestaanMetP2 => (
          l10n.verjConclMetP2,
          l10n.verjConclMetP2Tekst,
          _groen,
          Icons.check_circle,
        ),
      VerjongingConclusie.afwijkingDrieMeter => (
          l10n.verjConclAfwijking,
          l10n.verjConclAfwijkingTekst,
          Colors.orange.shade800,
          Icons.report_outlined,
        ),
      VerjongingConclusie.nietVolledigGetoetst => (
          l10n.verjConclOnvolledig,
          l10n.verjConclOnvolledigTekst,
          Colors.orange.shade800,
          Icons.help_outline,
        ),
      _ => (
          l10n.verjConclOverbelasting,
          l10n.verjConclOverbelastingTekst(
            r.maxInP2A != null ? r.maxInP2A!.toStringAsFixed(0) : '—',
            r.minDoorsnedeZonderP2mm2 != null
                ? _mm2(r.minDoorsnedeZonderP2mm2!)
                : '—',
          ),
          _rood,
          Icons.cancel,
        ),
    };
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 6),
      color: kleur.withValues(alpha: 0.10),
      shape: RoundedRectangleBorder(
        side: BorderSide(color: kleur, width: 1.5),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              Icon(icoon, color: kleur),
              const SizedBox(width: 8),
              Expanded(
                child: Text(titel,
                    style: TextStyle(
                        color: kleur, fontWeight: FontWeight.bold)),
              ),
            ]),
            const SizedBox(height: 8),
            Text([
              tekst,
              if (r.okKortsluitLengte == null) l10n.verjGeenIa,
              if (r.p2 != null &&
                  r.conclusie != VerjongingConclusie.toegestaanMetP2 &&
                  r.conclusie != VerjongingConclusie.afwijkingDrieMeter)
                l10n.verjP2Onvoldoende,
              if (r.okSpanningsval == false) l10n.verjSpanningTeHoog,
            ].join('\n')),
          ],
        ),
      ),
    );
  }

  Widget _p2Kaart(AppLocalizations l10n, VerjongingResultaat? r) {
    final p = r?.p2;
    void zet(P2Invoer nieuw) => _wijzig(() => _p2 = nieuw);
    return SectieCard(
      titel: l10n.sectVerjP2,
      icoon: Icons.shield_outlined,
      children: [
        SchakelaarRij(
          label: l10n.lblVerjP2Toepassen,
          waarde: _p2.toegepast,
          onChanged: (aan) => zet(aan && _p2.inA <= 0
              // Eerste keer: zelfde soort als P1, grootste passende In.
              ? _p2.copyWith(
                  toegepast: true,
                  type: _type == BeveiligingType.handmatig ? null : _type,
                  inA: r?.maxInP2A ?? _in)
              : _p2.copyWith(toegepast: aan)),
        ),
        if (_p2.toegepast &&
            r?.conclusie == VerjongingConclusie.toegestaanZonderBeveiliging)
          Text(l10n.verjP2NietNodig),
        if (_p2.toegepast) ...[
          DropdownRij<BeveiligingType>(
            label: l10n.lblBeveiligingType,
            waarde: _p2.type,
            opties: BeveiligingType.values
                .where((t) => t != BeveiligingType.handmatig)
                .toList(),
            display: (t) => t.label,
            onChanged: (t) => zet(_p2.copyWith(type: t)),
          ),
          GetalVeld(
            label: '${l10n.lblVerjIn} (P2)',
            eenheid: 'A',
            waarde: _p2.inA,
            min: 0.1,
            decimalen: 0,
            onChanged: (v) => zet(_p2.copyWith(inA: v)),
          ),
          GetalVeld(
            label: l10n.lblVerjP2Afstand,
            eenheid: 'm',
            waarde: _p2.afstandM,
            min: 0,
            decimalen: 2,
            onChanged: (v) => zet(_p2.copyWith(afstandM: v)),
          ),
          SchakelaarRij(
            label: l10n.verjP2VoorwaardenVrij,
            waarde: _p2.voorwaardenBevestigd,
            onChanged: (b) => zet(_p2.copyWith(voorwaardenBevestigd: b)),
          ),
          if (p?.grensGeldt == true)
            SchakelaarRij(
              label: l10n.verjP2Kortsluitvast,
              waarde: _p2.kortsluitvastBevestigd,
              onChanged: (b) => zet(_p2.copyWith(kortsluitvastBevestigd: b)),
            ),
          if (p?.okI2t != null)
            SchakelaarRij(
              label: l10n.lblVerjP2I2t,
              waarde: _p2.i2tBevestigd,
              onChanged: (b) => zet(_p2.copyWith(i2tBevestigd: b)),
            ),
          if (p?.okAfstand == false) ...[
            SchakelaarRij(
              label: l10n.lblVerjP2Afwijking,
              waarde: _p2.afwijking,
              onChanged: (b) => zet(_p2.copyWith(afwijking: b)),
            ),
            if (_p2.afwijking) ...[
              TekstVeld(
                label: l10n.lblVerjP2Motivering,
                waarde: _p2.motivering,
                onChanged: (s) => zet(_p2.copyWith(motivering: s)),
              ),
              if (_p2.motivering.trim().isEmpty)
                Text(l10n.verjP2MotiveringLeeg,
                    style: TextStyle(color: _rood, fontSize: 12)),
            ],
          ],
        ],
      ],
    );
  }

  Widget _spanningKaart(
      AppLocalizations l10n, VerjongingResultaat r, double maxPct) {
    final ok = r.okSpanningsval == true;
    return SectieCard(
      titel: l10n.sectVerjSpanning,
      icoon: Icons.trending_down,
      children: [
        if (r.deltaUTotaalPct == null)
          Text(l10n.verjSpanningOnbekend)
        else ...[
          ResultaatRij(
              label: '${l10n.lblVerjDU1}  —  ${r.iS1A!.toStringAsFixed(1)} A',
              waarde: '${r.deltaUS1V!.toStringAsFixed(2)} V'),
          ResultaatRij(
              label: '${l10n.lblVerjDU2}  —  ${r.ibA.toStringAsFixed(1)} A',
              waarde: '${r.deltaUS2V!.toStringAsFixed(2)} V'),
          ResultaatRij(
              label: l10n.lblVerjDUTotaal,
              waarde: '${r.deltaUTotaalV!.toStringAsFixed(2)} V  =  '
                  '${r.deltaUTotaalPct!.toStringAsFixed(2)} %',
              vet: true),
          ResultaatRij(
              label: l10n.lblMaxSpanningsval,
              waarde: '${maxPct.toStringAsFixed(1)} %'),
          ResultaatRij(
              label: l10n.lblStatus,
              waarde: _status(l10n, ok),
              kleur: ok ? _groen : _rood,
              vet: true),
        ],
      ],
    );
  }

  Widget _p2ToetsKaart(
      AppLocalizations l10n, VerjongingResultaat r, P2Resultaat p) {
    ResultaatRij toets(String label, String waarde, bool ok) => ResultaatRij(
        label: label,
        waarde: '$waarde   ${_status(l10n, ok)}',
        kleur: ok ? _groen : _rood);
    return SectieCard(
      titel: l10n.sectVerjP2,
      icoon: Icons.shield_outlined,
      children: [
        toets(
            l10n.lblVerjP2Belasting,
            r.okOverbelasting
                ? '${r.ibA.toStringAsFixed(1)} ≤ ${_mm2(_p2.inA)}'
                : '${r.ibA.toStringAsFixed(1)} ≤ ${_mm2(_p2.inA)} ≤ '
                    '${r.iz2A.toStringAsFixed(1)};  I2 = ${p.i2A.toStringAsFixed(1)} ≤ '
                    '${r.grens145A.toStringAsFixed(1)}',
            p.okBelasting),
        toets(
            'Ik,min ≥ Ia (P2)',
            '${p.ikEindA.toStringAsFixed(0)} ≥ ${p.iaA.toStringAsFixed(0)} A',
            p.okKortsluit),
        toets(
            l10n.lblVerjP2Afstand,
            p.grensGeldt
                ? '${_p2.afstandM.toStringAsFixed(2)} m (max. 3 m)'
                : '${_p2.afstandM.toStringAsFixed(2)} m',
            p.okPositie && p.okAfstand),
        if (!p.okPositie)
          Text(l10n.verjP2BuitenS2, style: TextStyle(color: _rood))
        else if (!p.grensGeldt && _p2.afstandM > 0)
          Text(l10n.verjP2GrensNvt, style: const TextStyle(fontSize: 12)),
        ResultaatRij(
            label: l10n.lblVerjP2Voorwaarden,
            waarde: p.okVoorwaarden
                ? l10n.verjP2Bevestigd
                : l10n.verjP2NietBevestigd,
            kleur: p.okVoorwaarden ? _groen : _rood),
        if (p.okI2t != null)
          ResultaatRij(
              label: 'I²t P2 ≤ k²S²',
              waarde:
                  p.okI2t! ? l10n.verjP2Bevestigd : l10n.verjP2NietBevestigd,
              kleur: p.okI2t! ? _groen : _rood),
      ],
    );
  }

  Widget _overbelastingKaart(AppLocalizations l10n, VerjongingResultaat r) {
    final ok1 = r.okIbIn && r.okInIz;
    return SectieCard(
      titel: l10n.sectVerjOverbelasting,
      icoon: Icons.speed,
      children: [
        ResultaatRij(
            label: l10n.lblVerjIz0,
            waarde: '${r.nParallel2 > 1 ? '${r.nParallel2} × ' : ''}'
                '${r.iz2RefA.toStringAsFixed(1)} A × '
                '${r.fTotaal2.toStringAsFixed(3)}'),
        ResultaatRij(
            label: l10n.lblVerjIz2,
            waarde: '${r.iz2A.toStringAsFixed(1)} A',
            vet: true),
        ResultaatRij(
            label: l10n.lblVerjI2,
            waarde: '${r.i2A.toStringAsFixed(1)} A'),
        const SizedBox(height: 4),
        ResultaatRij(
            label: l10n.lblVerjVw1,
            waarde: '${r.ibA.toStringAsFixed(1)} ≤ '
                '${r.inA.toStringAsFixed(0)} ≤ ${r.iz2A.toStringAsFixed(1)}'),
        ResultaatRij(
            label: l10n.lblStatus,
            waarde: _status(l10n, ok1),
            kleur: ok1 ? _groen : _rood,
            vet: true),
        const SizedBox(height: 4),
        ResultaatRij(
            label: l10n.lblVerjVw2,
            waarde: '${r.i2A.toStringAsFixed(1)} ≤ '
                '${r.grens145A.toStringAsFixed(1)}'),
        ResultaatRij(
            label: l10n.lblStatus,
            waarde: _status(l10n, r.okI2),
            kleur: r.okI2 ? _groen : _rood,
            vet: true),
        const Divider(height: 16),
        ResultaatRij(
            label: l10n.lblVerjMaxInP2,
            waarde: r.maxInP2A != null
                ? '${r.maxInP2A!.toStringAsFixed(0)} A'
                : l10n.verjGeen),
        ResultaatRij(
            label: l10n.lblVerjMinS,
            waarde: r.minDoorsnedeZonderP2mm2 != null
                ? '${_mm2(r.minDoorsnedeZonderP2mm2!)} mm²'
                : l10n.verjGeen),
      ],
    );
  }

  Widget _kortsluitKaart(
      AppLocalizations l10n, VerjongingResultaat r, VerjongingInvoer v) {
    final figuur = Figuur43D2.van(v, r);
    return SectieCard(
      titel: l10n.sectVerjKortsluit,
      icoon: Icons.flash_on,
      children: [
        if (r.iaA == null)
          Text(l10n.verjGeenIa)
        else ...[
          ResultaatRij(
              label: l10n.lblVerjIa,
              waarde: '${r.iaA!.toStringAsFixed(0)} A'),
          ResultaatRij(
              label: l10n.lblVerjZs,
              waarde: (r.zsLusOhm ?? 0) > 0
                  ? '${(r.zsLusOhm! * 1000).toStringAsFixed(1)} mΩ'
                  : l10n.verjZsOnbekend),
          ResultaatRij(
              label: l10n.lblVerjL1,
              waarde: '${r.l1MaxM!.toStringAsFixed(1)} m'),
          ResultaatRij(
              label: l10n.lblVerjL2max,
              waarde: '${r.l2MaxM!.toStringAsFixed(1)} m'),
          ResultaatRij(
              label: 'AO',
              waarde: '${v.lengteHoofdM.toStringAsFixed(1)} m'),
          ResultaatRij(
              label: l10n.lblVerjON,
              waarde: '${r.onMaxM!.toStringAsFixed(1)} m',
              vet: true),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Text(
              l10n.verjOnIngevuld(
                  r.l1MaxM!.toStringAsFixed(1),
                  v.lengteHoofdM.toStringAsFixed(1),
                  r.l2MaxM!.toStringAsFixed(1),
                  r.onMaxM!.toStringAsFixed(1)),
              style: const TextStyle(fontFamily: 'monospace'),
            ),
          ),
          ResultaatRij(
              label: l10n.lblVerjIkEind,
              waarde: '${r.ikEindA!.toStringAsFixed(0)} A'),
          ResultaatRij(
              label: l10n.lblStatus,
              waarde: _status(l10n, r.okKortsluitLengte == true),
              kleur: r.okKortsluitLengte == true ? _groen : _rood,
              vet: true),
          if (figuur != null) ...[
            const SizedBox(height: 12),
            Figuur43D2Widget(figuur: figuur, titel: l10n.figuur43D2Titel),
          ],
          const SizedBox(height: 8),
          Text(l10n.verjOnToelichting,
              style: const TextStyle(fontSize: 12)),
        ],
        if (r.sMinThermischmm2 != null) ...[
          const Divider(height: 16),
          ResultaatRij(
              label: l10n.lblVerjThermisch,
              waarde: '${r.sMinThermischmm2!.toStringAsFixed(2)} mm²'),
          ResultaatRij(
              label: l10n.lblStatus,
              waarde: _status(l10n, r.okThermisch == true),
              kleur: r.okThermisch == true ? _groen : _rood,
              vet: true),
        ],
      ],
    );
  }

  Widget _melding(BuildContext ctx, String tekst, Color kleur) => Card(
        color: kleur.withValues(alpha: 0.10),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Text(tekst, style: TextStyle(color: kleur)),
        ),
      );

  static String _mm2(double s) =>
      s == s.roundToDouble() ? s.toStringAsFixed(0) : s.toString();
}
