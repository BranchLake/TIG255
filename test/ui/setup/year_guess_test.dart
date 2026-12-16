import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shelter/ai/analyzer.dart';
import 'package:shelter/main.dart';
import 'package:shelter/ui/more/profile_edit_page.dart';
import 'package:shelter/ui/setup/construction_year_step.dart';
import 'package:shelter/ui/setup/year_guess_page.dart';

import '../../agent/fakes.dart';
import '../fake_model_installer.dart';
import '../test_app.dart';

String _json() => jsonEncode({
  'ranges': [
    {
      'from': 1962,
      'to': 1978,
      'level': 'medel',
      'evidence': 'Dörrtyp som användes 1962–1978.',
      'citations': ['SR15:7:41#1'],
    },
    {
      'from': 1980,
      'to': 1990,
      'level': 'hog',
      'evidence': 'Ventilationsaggregat från 1980-talet.',
      'citations': ['SR15:7:41#1'],
    },
  ],
});

Analyzer _analyzer() => analyzerWith(
  ScriptedEngine(
    toolReplies: [
      searches(['dörr']),
      const ModelMessage(text: 'Klar.'),
    ],
    jsonReplies: [_json()],
  ),
);

/// Step 3 with a recorder for the chosen year.
Future<List<int>> _pumpStep(WidgetTester tester, {Analyzer? analyzer}) async {
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 2.625;
  addTearDown(tester.view.reset);
  final chosen = <int>[];
  await tester.pumpWidget(
    ShelterApp(
      database: openTestDatabase(),
      installer: FakeModelInstaller(),
      analyzer: analyzer,
      home: Scaffold(
        body: ConstructionYearStep(
          onBack: () {},
          onContinueWithoutYear: () {},
          onYearChosen: chosen.add,
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return chosen;
}

void main() {
  testWidgets('describe, see cards, pick a range saves its start year',
      (tester) async {
    final chosen = await _pumpStep(tester, analyzer: _analyzer());
    await tester.tap(find.text('Gissa byggåret'));
    await tester.pumpAndSettle();

    await tester.enterText(
        find.byKey(YearGuessPage.describeKey), 'Tjock stålgasdörr');
    await tester.tap(find.text('Föreslå byggår'));
    await tester.pumpAndSettle();

    expect(find.text('Hög'), findsOneWidget);
    expect(find.text('1980–1990'), findsOneWidget);
    expect(find.text('Regelverk: TB 78'), findsOneWidget);
    // The cards are taller in the redesign: scroll to the second one.
    await tester.scrollUntilVisible(find.text('Medel'), 200,
        scrollable: find.byType(Scrollable).first);
    expect(find.text('Medel'), findsOneWidget);
    expect(find.textContaining('Dörrtyp som användes'), findsOneWidget);
    expect(find.textContaining('Källa:'), findsWidgets);
    // Only the spanning range is flagged.
    expect(find.text('Kontrollera – skiljer sig mellan årgångar'),
        findsOneWidget);
    expect(find.textContaining('%'), findsNothing);

    await tester.ensureVisible(find.text('Välj det här (1962)'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Välj det här (1962)'));
    await tester.pumpAndSettle();
    expect(chosen, [1962]);
    expect(find.text('Gissa byggåret'), findsWidgets);
  });

  testWidgets('without an analyzer: notice, manual year, skip',
      (tester) async {
    final chosen = await _pumpStep(tester);
    await tester.tap(find.text('Gissa byggåret'));
    await tester.pumpAndSettle();

    expect(find.textContaining('inte tillgänglig'), findsOneWidget);
    expect(find.text('Föreslå byggår'), findsNothing);

    await tester.enterText(find.byKey(YearGuessPage.manualKey), '1900');
    await tester.tap(find.text('Använd byggåret'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Ange byggåret med fyra siffror'),
        findsOneWidget);
    expect(chosen, isEmpty);

    await tester.enterText(find.byKey(YearGuessPage.manualKey), '1985');
    await tester.tap(find.text('Använd byggåret'));
    await tester.pumpAndSettle();
    expect(chosen, [1985]);

    await tester.tap(find.text('Gissa byggåret'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Hoppa över'));
    await tester.pumpAndSettle();
    expect(chosen, [1985]);
    expect(find.text('Steg 3 av 3'), findsOneWidget);
  });

  testWidgets('cancel with back chooses nothing', (tester) async {
    final chosen = await _pumpStep(tester, analyzer: _analyzer());
    await tester.tap(find.text('Gissa byggåret'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Tillbaka'));
    await tester.pumpAndSettle();
    expect(chosen, isEmpty);
    expect(find.text('Steg 3 av 3'), findsOneWidget);
  });

  testWidgets('asks for input before searching', (tester) async {
    await _pumpStep(tester, analyzer: _analyzer());
    await tester.tap(find.text('Gissa byggåret'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Föreslå byggår'));
    await tester.pumpAndSettle();
    expect(find.text('Beskriv skyddsrummet eller lägg till en bild.'),
        findsOneWidget);
  });

  testWidgets('profile editor shows the rule set and fills the guessed year',
      (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ShelterApp(
        database: openTestDatabase(profile: completedProfile),
        installer: FakeModelInstaller(),
        analyzer: _analyzer(),
        home: const ProfileEditPage(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Byggt enligt Nskr (typ 2)'), findsOneWidget);
    expect(find.text('Källa: SK 16 · 1'), findsOneWidget);

    await tester.tap(find.text('Hjälp mig gissa byggåret'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(YearGuessPage.describeKey), 'Dörr');
    await tester.tap(find.text('Föreslå byggår'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Välj det här (1980)'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Välj det här (1980)'));
    await tester.pumpAndSettle();

    expect(find.text('1980'), findsOneWidget);
    expect(find.text('Byggt enligt TB 78 (typ 2)'), findsOneWidget);
  });
}
