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
import 'package:mijnkabelberekening/screens/boom_screen.dart';
import 'package:mijnkabelberekening/screens/home_screen.dart';
import 'package:mijnkabelberekening/screens/privacy_screen.dart';
import 'package:mijnkabelberekening/state/berekening_provider.dart';
import 'package:mijnkabelberekening/state/boom_provider.dart';
import 'package:mijnkabelberekening/state/custom_catalogus_provider.dart';
import 'package:mijnkabelberekening/state/gebruikers_provider.dart';
import 'package:mijnkabelberekening/state/language_provider.dart';
import 'package:mijnkabelberekening/state/projecten_provider.dart';
import 'package:mijnkabelberekening/state/theme_provider.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:provider/provider.dart';

void main() {
  for (final (naam, maat) in [
    ('desktop', const Size(1400, 900)),
    ('telefoon', const Size(390, 844)),
    ('kleine telefoon', const Size(320, 568)),
  ]) {
    testWidgets('hoofdscherm toont het versienummer ($naam)', (tester) async {
      PackageInfo.setMockInitialValues(
        appName: 'MijnKabelberekening',
        packageName: 'test',
        version: '9.8.7',
        buildNumber: '42',
        buildSignature: '',
      );
      tester.view.physicalSize = maat;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final projecten = ProjectenProvider();
      final berekening = BerekeningProvider();
      await tester.pumpWidget(MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: berekening),
          ChangeNotifierProvider.value(value: projecten),
          ChangeNotifierProvider(create: (_) => CustomCatalogusProvider()),
          ChangeNotifierProvider(create: (_) => LanguageProvider()),
          ChangeNotifierProvider(create: (_) => ThemeProvider()),
          ChangeNotifierProvider(create: (_) => BoomProvider()),
          ChangeNotifierProvider(
              create: (_) => GebruikersProvider(projecten, berekening)),
        ],
        child: const MaterialApp(home: HomeScreen()),
      ));
      await tester.pumpAndSettle();

      final versie = find.text('v9.8.7 (42)');
      expect(versie, findsOneWidget);
      final vlak = tester.getRect(versie);
      expect(vlak.width, greaterThan(20));
      expect((Offset.zero & maat).contains(vlak.center), isTrue);

      if (maat.width < 720) {
        final meer = find.byTooltip('Meer');
        expect(tester.getRect(meer).right, lessThanOrEqualTo(maat.width));
        await tester.tap(meer);
        await tester.pumpAndSettle();
        final privacy = find.widgetWithIcon(ListTile, Icons.privacy_tip_outlined);
        await tester.ensureVisible(privacy);
        await tester.pumpAndSettle();
        await tester.tap(privacy);
        await tester.pumpAndSettle();
        expect(find.byType(PrivacyScreen), findsOneWidget);

        await tester.pageBack();
        await tester.pumpAndSettle();
        await tester.tap(meer);
        await tester.pumpAndSettle();
        await tester.tap(
            find.widgetWithIcon(ListTile, Icons.account_tree_outlined));
        await tester.pumpAndSettle();
        expect(find.byType(BoomScreen), findsOneWidget);
      }
    });
  }
}
