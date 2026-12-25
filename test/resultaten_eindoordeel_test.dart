import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:mijnkabelberekening/berekening/verjonging.dart';
import 'package:mijnkabelberekening/l10n/app_localizations.dart';
import 'package:mijnkabelberekening/models/enums.dart';
import 'package:mijnkabelberekening/screens/resultaten_screen.dart';
import 'package:mijnkabelberekening/state/berekening_provider.dart';
import 'package:mijnkabelberekening/state/language_provider.dart';
import 'package:mijnkabelberekening/state/projecten_provider.dart';

void main() {
  const nl = AppLocalizations(Locale('nl'));

  testWidgets('eindoordeel op het scherm volgt de verjongingstoets', (t) async {
    await t.binding.setSurfaceSize(const Size(1400, 4000));
    addTearDown(() => t.binding.setSurfaceSize(null));
    final prov = BerekeningProvider();
    // Ruime spanningsvalgrens: hier gaat het om de beveiliging.
    prov.berekenMet(prov.invoer.copyWith(maxSpanningsvalPct: 50));
    expect(prov.resultaten!.voldoet, isTrue);

    VerjongingInvoer maak(double l2, BeveiligingType type) => VerjongingInvoer(
          basis: prov.invoer,
          doorsnedeHoofdmm2: 10,
          lengteHoofdM: 20,
          doorsnedeVerjongdmm2: 2.5,
          lengteVerjongdM: l2,
          ibA: 10,
          beveiligingType: type,
          inA: 16,
        );

    await t.pumpWidget(MultiProvider(providers: [
      ChangeNotifierProvider.value(value: prov),
      ChangeNotifierProvider(create: (_) => LanguageProvider()),
      ChangeNotifierProvider(create: (_) => ProjectenProvider()),
    ], child: const MaterialApp(home: Scaffold(body: ResultatenScreen()))));
    await t.pumpAndSettle();
    expect(find.text(nl.eindVoldoet), findsOneWidget);

    prov.setVerjonging(maak(500, BeveiligingType.mcbB), inRapport: true);
    await t.pumpAndSettle();
    expect(find.text(nl.eindGefaald), findsOneWidget);
    expect(find.text('${nl.verjEindLabel}: ${nl.verjConclKortsluit}'),
        findsOneWidget);

    prov.setVerjonging(maak(10, BeveiligingType.handmatig), inRapport: true);
    await t.pumpAndSettle();
    expect(find.text(nl.eindOnvolledig), findsOneWidget);

    prov.setVerjonging(maak(10, BeveiligingType.mcbB), inRapport: true);
    await t.pumpAndSettle();
    expect(find.text(nl.eindVoldoet), findsOneWidget);

    // Niet in het rapport opgenomen: telt niet mee.
    prov.setVerjonging(maak(500, BeveiligingType.mcbB), inRapport: false);
    await t.pumpAndSettle();
    expect(find.text(nl.eindVoldoet), findsOneWidget);

    // Schakelaar op het resultatenscherm: aan en weer uit, waarden blijven.
    await t.tap(find.byType(Switch));
    await t.pumpAndSettle();
    expect(find.text(nl.eindGefaald), findsOneWidget);
    await t.tap(find.byType(Switch));
    await t.pumpAndSettle();
    expect(find.text(nl.eindVoldoet), findsOneWidget);
    expect(prov.verjongingVoorRapport, isNull);
    expect(prov.verjonging!.lengteVerjongdM, 500);
  });

  testWidgets('eerste keer aanzetten opent het verjongingsscherm', (t) async {
    await t.binding.setSurfaceSize(const Size(1400, 4000));
    addTearDown(() => t.binding.setSurfaceSize(null));
    final prov = BerekeningProvider();
    prov.berekenMet(prov.invoer);
    await t.pumpWidget(MultiProvider(providers: [
      ChangeNotifierProvider.value(value: prov),
      ChangeNotifierProvider(create: (_) => LanguageProvider()),
      ChangeNotifierProvider(create: (_) => ProjectenProvider()),
    ], child: const MaterialApp(home: Scaffold(body: ResultatenScreen()))));
    await t.pumpAndSettle();
    expect(t.widget<Switch>(find.byType(Switch)).value, isFalse);

    await t.tap(find.byType(Switch));
    await t.pumpAndSettle();
    expect(find.text(nl.verjongingTitel), findsOneWidget);
    expect(prov.verjongingVoorRapport, isNotNull);
    expect(find.text(nl.sectVerjHoofd), findsOneWidget);

    // Uitzetten op het verjongingsscherm verbergt invoer en resultaten.
    await t.tap(find.byType(Switch).first);
    await t.pumpAndSettle();
    expect(prov.verjongingVoorRapport, isNull);
    expect(find.text(nl.sectVerjHoofd), findsNothing);
    expect(find.text(nl.verjUitgeschakeld), findsOneWidget);
  });
}
