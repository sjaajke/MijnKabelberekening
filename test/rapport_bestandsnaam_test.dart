import 'package:flutter_test/flutter_test.dart';
import 'package:mijnkabelberekening/berekening/rapport.dart';

void main() {
  final moment = DateTime(2026, 3, 5, 9, 7);

  test('naam, datum en tijd in de bestandsnaam', () {
    expect(rapportBestandsnaam('Voeding keuken', 'pdf', moment: moment),
        'Kabelberekening_Voeding keuken_05-03-2026_09-07.pdf');
  });

  test('ongeldige tekens worden vervangen', () {
    expect(rapportBestandsnaam(r'HV1/K2: a\b', 'pdf', moment: moment),
        'Kabelberekening_HV1-K2- a-b_05-03-2026_09-07.pdf');
  });

  test('zonder naam vervalt het naamdeel', () {
    expect(rapportBestandsnaam('  ', 'pdf', moment: moment),
        'Kabelberekening_05-03-2026_09-07.pdf');
  });

  test('Excel krijgt dezelfde opbouw', () {
    expect(rapportBestandsnaam('Voeding keuken', 'xlsx', moment: moment),
        'Kabelberekening_Voeding keuken_05-03-2026_09-07.xlsx');
  });
}
