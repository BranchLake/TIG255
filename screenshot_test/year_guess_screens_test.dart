import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shelter/ai/analyzer.dart';
import 'package:shelter/main.dart';
import 'package:shelter/ui/more/profile_edit_page.dart';
import 'package:shelter/ui/setup/year_guess_page.dart';

import '../test/agent/fakes.dart';
import '../test/ui/fake_model_installer.dart';
import '../test/ui/guide/guide_test_app.dart';
import 'screenshot_helper.dart';

/// Construction-year guess flow (Issue #10) as PNGs in build/screenshots/.
void main() {
  setUpAll(loadAppFonts);

  final json = jsonEncode({
    'ranges': [
      {
        'from': 1980,
        'to': 1990,
        'level': 'hog',
        'evidence': 'Ventilationsaggregat från 1980-talet.',
        'citations': ['SR15:7:41#1'],
      },
      {
        'from': 1962,
        'to': 1978,
        'level': 'medel',
        'evidence': 'Dörrtyp som användes 1962–1978.',
        'citations': ['SR15:7:41#1'],
      },
    ],
  });

  Widget app({bool ai = true, Widget? home}) => ShelterApp(
    database: openGuideDatabase(),
    installer: FakeModelInstaller(),
    guide: loadRealGuide(),
    analyzer: ai
        ? analyzerWith(
            ScriptedEngine(
              toolReplies: [
                searches(['dörr']),
                const ModelMessage(text: 'Klar.'),
              ],
              jsonReplies: [json],
            ),
          )
        : null,
    home: home ?? const YearGuessPage(),
  );

  testWidgets('year guess: input', (tester) async {
    await pumpPhone(tester, app());
    await tester.enterText(
        find.byKey(YearGuessPage.describeKey), 'Tjock stålgasdörr med handtag');
    await tester.pumpAndSettle();
    await saveScreenshot(tester, 'year-guess-input');
  });

  testWidgets('year guess: cards', (tester) async {
    await pumpPhone(tester, app());
    await tester.enterText(
        find.byKey(YearGuessPage.describeKey), 'Tjock stålgasdörr med handtag');
    await tester.tap(find.text('Föreslå byggår'));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -300));
    await tester.pumpAndSettle();
    await saveScreenshot(tester, 'year-guess-cards');
  });

  testWidgets('year guess: no AI', (tester) async {
    await pumpPhone(tester, app(ai: false));
    await saveScreenshot(tester, 'year-guess-no-ai');
  });

  testWidgets('profile editor with rule set', (tester) async {
    await pumpPhone(tester, app(home: const ProfileEditPage()));
    await saveScreenshot(tester, 'profile-edit-rule-set');
  });
}
