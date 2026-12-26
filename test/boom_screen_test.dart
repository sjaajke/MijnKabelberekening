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
import 'package:mijnkabelberekening/models/invoer.dart';
import 'package:mijnkabelberekening/screens/boom_screen.dart';
import 'package:mijnkabelberekening/screens/invoer_screen.dart';
import 'package:mijnkabelberekening/screens/resultaten_screen.dart';
import 'package:mijnkabelberekening/state/berekening_provider.dart';
import 'package:mijnkabelberekening/state/boom_provider.dart';
import 'package:mijnkabelberekening/state/custom_catalogus_provider.dart';
import 'package:mijnkabelberekening/state/gebruikers_provider.dart';
import 'package:mijnkabelberekening/state/language_provider.dart';
import 'package:mijnkabelberekening/state/projecten_provider.dart';
import 'package:mijnkabelberekening/state/theme_provider.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late BoomProvider boomP;
  late BerekeningProvider berP;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    boomP = BoomProvider();
    berP = BerekeningProvider();
  });

  Future<void> open(WidgetTester tester, Size maat) async {
    tester.view.physicalSize = maat;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final projecten = ProjectenProvider();
    await tester.pumpWidget(MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: berP),
        ChangeNotifierProvider.value(value: boomP),
        ChangeNotifierProvider.value(value: projecten),
        ChangeNotifierProvider(create: (_) => CustomCatalogusProvider()),
        ChangeNotifierProvider(create: (_) => LanguageProvider()),
        ChangeNotifierProvider(create: (_) => ThemeProvider()),
        ChangeNotifierProvider(
            create: (_) => GebruikersProvider(projecten, berP)),
      ],
      child: MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => Navigator.push(context,
                MaterialPageRoute(builder: (_) => const BoomScreen())),
            child: const Text('open'),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  /// Boom met vijf leidingen onder elkaar; geeft de id's terug.
  Future<List<String>> maakBoom() async {
    await boomP.maakNieuweBoom('Kabelnet met een behoorlijk lange naam');
    final ids = <String>[];
    for (var i = 0; i < 5; i++) {
      ids.add(await boomP.voegNodeToe(
          parentId: ids.lastOrNull, naam: 'Leiding $i'));
      await Future<void>.delayed(const Duration(milliseconds: 1));
    }
    await boomP.herberekenAlles();
    boomP.setActiefNode(null);
    return ids;
  }

  for (final maat in const [Size(320, 568), Size(390, 844), Size(820, 1180)]) {
    testWidgets('smal ${maat.width}: boom, leiding en terug', (tester) async {
      await tester.runAsync(maakBoom);
      await open(tester, maat);
      expect(find.byType(InvoerScreen), findsNothing);

      Future<void> kies(String naam) async {
        await tester.ensureVisible(find.text(naam));
        await tester.pumpAndSettle();
        await tester.tap(find.text(naam));
        await tester.pumpAndSettle();
      }

      await kies('Leiding 1');
      expect(find.byType(InvoerScreen), findsOneWidget);
      expect(find.widgetWithText(AppBar, 'Leiding 1'), findsOneWidget);

      await tester.tap(find.byIcon(Icons.assessment));
      await tester.pumpAndSettle();
      expect(find.byType(ResultatenScreen), findsOneWidget);

      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.byType(BoomScreen), findsOneWidget);
      expect(find.byType(ResultatenScreen), findsNothing);

      // Een volgende leiding begint weer op Invoer.
      await kies('Leiding 0');
      expect(find.byType(InvoerScreen), findsOneWidget);

      await tester.pageBack();
      await tester.pumpAndSettle();
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.byType(BoomScreen), findsNothing);
    });

    testWidgets('smal ${maat.width}: menu\'s en overzicht', (tester) async {
      await tester.runAsync(maakBoom);
      await open(tester, maat);

      await tester.tap(find.byIcon(Icons.stacked_bar_chart));
      await tester.pumpAndSettle();
      expect(find.byType(Dialog), findsOneWidget);
      await tester.tap(find.byIcon(Icons.close));
      await tester.pumpAndSettle();

      final appBarMenu = find.descendant(
          of: find.byType(AppBar), matching: find.byIcon(Icons.more_vert));
      expect(tester.getRect(appBarMenu).right, lessThanOrEqualTo(maat.width));
      await tester.tap(appBarMenu);
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithIcon(ListTile, Icons.edit_outlined));
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsOneWidget);
      Navigator.pop(tester.element(find.byType(AlertDialog)));
      await tester.pumpAndSettle();

      final nodeMenu = find.descendant(
          of: find.widgetWithText(ListTile, 'Leiding 4'),
          matching: find.byIcon(Icons.more_vert));
      await tester.ensureVisible(nodeMenu);
      await tester.pumpAndSettle();
      await tester.tap(nodeMenu);
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithIcon(ListTile, Icons.delete_outline));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Verwijderen'));
      await tester.pumpAndSettle();
      expect(find.text('Leiding 4'), findsNothing);
    });
  }

  testWidgets('breed: boom, invoer en resultaten naast elkaar', (tester) async {
    await tester.runAsync(maakBoom);
    await open(tester, const Size(1400, 900));
    await tester.tap(find.text('Leiding 0'));
    await tester.pumpAndSettle();
    expect(find.text('Leiding 1'), findsOneWidget);
    expect(find.byType(InvoerScreen), findsOneWidget);
    expect(find.byType(ResultatenScreen), findsOneWidget);
  });

  testWidgets('heropenen overschrijft de gekozen leiding niet', (tester) async {
    final ids = (await tester.runAsync(maakBoom))!;
    boomP.setActiefNode(ids.first);
    final lengte = boomP.nodeById(ids.first)!.invoer.lengteM;
    // Ondertussen een losse berekening op het hoofdscherm.
    berP.berekenMet(Invoer.standaard().copyWith(lengteM: lengte + 77));
    await open(tester, const Size(1400, 900));
    expect(boomP.nodeById(ids.first)!.invoer.lengteM, lengte);
  });
}
