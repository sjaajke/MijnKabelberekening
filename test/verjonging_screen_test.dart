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
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:mijnkabelberekening/berekening/verjonging.dart';
import 'package:mijnkabelberekening/l10n/app_localizations.dart';
import 'package:mijnkabelberekening/models/enums.dart';
import 'package:mijnkabelberekening/screens/verjonging_screen.dart';
import 'package:mijnkabelberekening/state/berekening_provider.dart';
import 'package:mijnkabelberekening/state/language_provider.dart';
import 'package:mijnkabelberekening/widgets/invoer_rij.dart';
import 'package:mijnkabelberekening/widgets/sectie_card.dart';

String _tekst(WidgetTester t) => t
    .widgetList<Text>(find.byType(Text))
    .map((w) => w.data ?? w.textSpan?.toPlainText() ?? '')
    .join(' | ');

String? _on(WidgetTester t) =>
    RegExp(r'ON = \(\d[^|]*? m').firstMatch(_tekst(t))?.group(0);

void main() {
  late BerekeningProvider prov;
  late Widget app;

  setUp(() {
    prov = BerekeningProvider();
    prov.berekenMet(prov.invoer); // 32 A, 25 m → hoofdkabel
    app = MultiProvider(providers: [
      ChangeNotifierProvider.value(value: prov),
      ChangeNotifierProvider(create: (_) => LanguageProvider()),
    ], child: const MaterialApp(home: VerjongingScreen()));
  });

  Future<void> open(WidgetTester t) async {
    await t.binding.setSurfaceSize(const Size(1400, 3000));
    await t.pumpWidget(app);
    await t.pumpAndSettle();
  }

  Future<void> sluit(WidgetTester t) => t.pumpWidget(const SizedBox());

  testWidgets('wijziging op het scherm ververst de resultaten', (t) async {
    await open(t);
    final voor = _on(t);
    await t.enterText(
        find.widgetWithText(TextFormField,
            'AO = lengte stroomketen met kerndoorsnede S1'),
        '5');
    await t.pumpAndSettle();
    expect(_on(t), isNot(voor));
    expect(_on(t), contains('– 5.0)'));
    expect(prov.verjonging!.lengteHoofdM, 5);
  });

  testWidgets('kaart S2 toont L2 = AM met de definitie', (t) async {
    const nl = AppLocalizations(Locale('nl'));
    await open(t);
    final kaart = find.widgetWithText(SectieCard, nl.sectVerjDeel);
    final l2 = Verjonging.bereken(prov.verjonging!).l2MaxM!;
    Finder inKaart(String s) =>
        find.descendant(of: kaart, matching: find.text(s));
    expect(inKaart(nl.lblVerjL2max), findsOneWidget);
    expect(inKaart('${l2.toStringAsFixed(1)} m'), findsOneWidget);
    expect(inKaart(nl.verjL2Uitleg), findsOneWidget);
  });

  testWidgets('niet-gewijzigde velden volgen de hoofdberekening', (t) async {
    await open(t);
    final s1Oud = prov.verjonging!.doorsnedeHoofdmm2;
    await sluit(t);

    prov.berekenMet(prov.invoer.copyWith(stroomA: 60, lengteM: 12));
    final s1Nieuw = prov.resultaten!.kabel!.doorsnedemm2;
    expect(s1Nieuw, isNot(s1Oud));

    final v = prov.verjonging!;
    expect(v.doorsnedeHoofdmm2, s1Nieuw);
    expect(v.lengteHoofdM, 12);
    expect(v.ibA, 60);
    expect(v.doorsnedeVerjongdmm2, lessThan(s1Nieuw));

    await open(t);
    expect(_on(t), contains('– 12.0)'));
  });

  testWidgets('zelf ingevoerde waarden blijven behouden', (t) async {
    await open(t);
    await t.enterText(
        find.widgetWithText(TextFormField,
            'AO = lengte stroomketen met kerndoorsnede S1'),
        '7');
    await t.enterText(
        find.widgetWithText(TextFormField, 'Ontwerpstroom IB'), '9');
    await t.pumpAndSettle();
    await sluit(t);

    prov.berekenMet(prov.invoer.copyWith(stroomA: 60, lengteM: 12));
    final v = prov.verjonging!;
    expect(v.lengteHoofdM, 7);
    expect(v.ibA, 9);
    expect(v.doorsnedeHoofdmm2, prov.resultaten!.kabel!.doorsnedemm2);
  });

  testWidgets('P2 verder dan 3 m: afwijking met motivering', (t) async {
    const nl = AppLocalizations(Locale('nl'));
    prov.setVerjonging(
        VerjongingInvoer(
          basis: prov.invoer,
          doorsnedeHoofdmm2: 10,
          lengteHoofdM: 170,
          doorsnedeVerjongdmm2: 2.5,
          lengteVerjongdM: 10,
          ibA: 10,
          beveiligingType: BeveiligingType.mcbB,
          inA: 63,
        ),
        inRapport: true);
    await open(t);
    Future<void> schakel(String label) async {
      await t.tap(find.descendant(
          of: find.widgetWithText(SchakelaarRij, label),
          matching: find.byType(Switch)));
      await t.pumpAndSettle();
    }

    await schakel(nl.lblVerjP2Toepassen);
    expect(prov.verjonging!.p2.inA, 20); // grootste passende In
    await schakel(nl.verjP2VoorwaardenVrij);
    // Direct op het verjongingspunt geldt de 3 m-voorwaarde niet.
    expect(find.text(nl.verjConclMetP2), findsOneWidget);

    await t.enterText(
        find.widgetWithText(TextFormField, nl.lblVerjP2Afstand), '3');
    await t.pumpAndSettle();
    expect(find.text(nl.verjConclOverbelasting), findsOneWidget);
    await schakel(nl.verjP2Kortsluitvast);
    expect(find.text(nl.verjConclMetP2), findsOneWidget);
    expect(find.text(nl.lblVerjP2Afwijking), findsNothing);

    await t.enterText(
        find.widgetWithText(TextFormField, nl.lblVerjP2Afstand), '5');
    await t.pumpAndSettle();
    expect(find.text(nl.verjConclOverbelasting), findsOneWidget);

    await schakel(nl.lblVerjP2Afwijking);
    expect(find.text(nl.verjP2MotiveringLeeg), findsOneWidget);
    await t.enterText(
        find.widgetWithText(TextFormField, nl.lblVerjP2Motivering),
        'Stalen buis');
    await t.pumpAndSettle();
    expect(find.text(nl.verjConclAfwijking), findsOneWidget);
  });

  test('volgBasis: S2 blijft kleiner dan S1', () {
    prov.berekenMet(prov.invoer.copyWith(stroomA: 100));
    final v = VerjongingInvoer.standaard(prov.invoer);
    prov.setVerjonging(v, inRapport: true);
    prov.berekenMet(prov.invoer.copyWith(stroomA: 25));
    final n = prov.verjonging!;
    expect(n.doorsnedeVerjongdmm2, lessThan(n.doorsnedeHoofdmm2));
  });
}
