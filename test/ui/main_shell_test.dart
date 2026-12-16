import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shelter/diagnostics/diag_log.dart';
import 'package:shelter/storage/storage.dart';
import 'package:shelter/ui/setup/profile_form.dart';

import 'fake_model_installer.dart';
import 'test_app.dart';

Future<void> _openTab(WidgetTester tester, String label) async {
  await tester.tap(find.descendant(
    of: find.byType(NavigationBar),
    matching: find.text(label),
  ));
  await tester.pumpAndSettle();
}

String _appBarTitle(WidgetTester tester) {
  final appBar = tester.widget<AppBar>(find.byType(AppBar));
  final title = tester.widget<Text>(find.descendant(
    of: find.byWidget(appBar.title!),
    matching: find.byType(Text),
  ));
  return title.data!;
}

void main() {
  testWidgets('four tabs with their titles', (tester) async {
    await pumpShelterApp(tester,
        database: openTestDatabase(profile: completedProfile));

    expect(_appBarTitle(tester), 'Guide');
    for (final (label, title) in [
      ('Fråga', 'Fråga källorna'),
      ('Dokument', 'Dokument'),
      ('Mer', 'Mer'),
      ('Guide', 'Guide'),
    ]) {
      await _openTab(tester, label);
      expect(_appBarTitle(tester), title);
    }
  });

  testWidgets('tabs keep their state when switching', (tester) async {
    await pumpShelterApp(tester,
        database: openTestDatabase(profile: completedProfile));

    // Scroll the Mer list a little, switch away and back.
    await _openTab(tester, 'Mer');
    final moreList = find.byType(Scrollable).last;
    final stateBefore = tester.state(moreList);
    await _openTab(tester, 'Guide');
    await _openTab(tester, 'Mer');
    expect(tester.state(find.byType(Scrollable).last), same(stateBefore));
  });

  testWidgets('Guide shows the profile line', (tester) async {
    await pumpShelterApp(tester,
        database: openTestDatabase(
            profile: const ShelterProfile(setupCompleted: true)));
    expect(find.text('Byggår okänt'), findsOneWidget);
    // No library in this test app: the Guide shows its error state.
    expect(find.text('Biblioteket kunde inte öppnas.'), findsOneWidget);
  });

  testWidgets('Fråga without AI shows that it is unavailable and the input is '
      'disabled', (tester) async {
    await pumpShelterApp(tester,
        database: openTestDatabase(profile: completedProfile));
    await _openTab(tester, 'Fråga');
    expect(find.textContaining('Online-AI är inte tillgänglig'),
        findsWidgets);
    final field = tester.widget<TextField>(find.byType(TextField));
    expect(field.enabled, isFalse);
  });

  testWidgets('Dokument: headings, empty states and banner',
      (tester) async {
    await pumpShelterApp(tester,
        database: openTestDatabase(profile: completedProfile));
    await _openTab(tester, 'Dokument');
    expect(find.text('Officiella källor'), findsOneWidget);
    await tester.tap(find.text('Mina dokument och bilder'));
    await tester.pumpAndSettle();
    for (final text in [
      'Mina referensfoton',
      'Inga referensfoton än',
      'Egna dokument',
      'Inga egna dokument än',
      'Dina foton och dokument används som data, aldrig som granskade '
          'källor.',
    ]) {
      await tester.scrollUntilVisible(find.text(text), 200,
          scrollable: find.byType(Scrollable).last);
      expect(find.text(text), findsOneWidget, reason: text);
    }
  });

  group('Mer', () {
    testWidgets('rows in the Figma order with their values', (tester) async {
      await pumpShelterApp(tester,
          database: openTestDatabase(profile: completedProfile),
          installer: FakeModelInstaller(installed: true));
      await _openTab(tester, 'Mer');

      final titles = tester
          .widgetList<ListTile>(find.byType(ListTile))
          .map((t) => (t.title! as Text).data)
          .toList();
      expect(titles, [
        'Skyddsrumsprofil',
        'Överlämning med QR',
        'Språk',
        'AI-läge',
        'Online-tjänst',
        'AI-minne (offline)',
        'Tankenivå',
        'Modellstatus',
        'Biblioteksversion',
        'Felsökningslogg',
      ]);
      expect(find.text('Källaren, Storgatan 4'), findsOneWidget);
      expect(find.text('Visa / skanna'), findsOneWidget);
      expect(find.text('Kommer senare'), findsOneWidget);
      expect(
          tester
              .widget<ListTile>(
                  find.widgetWithText(ListTile, 'Överlämning med QR'))
              .enabled,
          isFalse);
      expect(find.text('Auto'), findsOneWidget);
      expect(find.text('Snabb'), findsOneWidget);
      expect(find.text('Installerad'), findsOneWidget);
      expect(find.text('–'), findsOneWidget);
      expect(find.text('AI på telefonen'), findsOneWidget);
    });

    testWidgets('the shared log names the saved AI mode and online service',
        (tester) async {
      await pumpShelterApp(tester,
          database: openTestDatabase(profile: completedProfile),
          installer: FakeModelInstaller(installed: true));
      final summary = await tester.runAsync(DiagLog.instance.summary);
      expect(summary, contains('AI-läge: val auto (sparat)'));
      expect(summary, contains('Online-tjänst: auto (Automatiskt)'));
      expect(summary, contains('Groq'));
    });

    testWidgets('model status and library version values', (tester) async {
      await pumpShelterApp(tester,
          database: openTestDatabase(
              profile: const ShelterProfile(setupCompleted: true)),
          installer: FakeModelInstaller(isSupportedHere: false),
          libraryVersion: 'v1.0');
      await _openTab(tester, 'Mer');

      expect(find.text('Inte angiven'), findsOneWidget);
      expect(find.text('Stöds inte på den här enheten'), findsOneWidget);
      expect(find.text('v1.0'), findsOneWidget);
      expect(find.text('Ingen AI'), findsOneWidget);
    });

    testWidgets('not downloaded model', (tester) async {
      await pumpShelterApp(tester,
          database: openTestDatabase(profile: completedProfile));
      await _openTab(tester, 'Mer');
      expect(find.text('Inte nedladdad'), findsOneWidget);
    });

    testWidgets('edit the profile and go back', (tester) async {
      final db = openTestDatabase(profile: completedProfile);
      await pumpShelterApp(tester, database: db);
      await _openTab(tester, 'Mer');

      await tester.tap(find.text('Skyddsrumsprofil'));
      await tester.pumpAndSettle();

      expect(_appBarTitle(tester), 'Skyddsrumsprofil');
      expect(find.text('Steg 2 av 3'), findsNothing);
      expect(find.text('Vet inte byggåret'), findsNothing);
      expect(find.text('Källaren, Storgatan 4'), findsOneWidget);
      expect(find.text('60'), findsOneWidget);
      expect(find.text('1972'), findsOneWidget);

      await tester.enterText(
          find.byKey(ProfileForm.nameFieldKey), 'Skyddsrummet, Ågatan 2');
      await tester.enterText(find.byKey(ProfileForm.yearFieldKey), '');
      await tester.tap(find.text('Spara'));
      await tester.pumpAndSettle();

      expect(_appBarTitle(tester), 'Mer');
      expect(find.text('Skyddsrummet, Ågatan 2'), findsOneWidget);
      final saved = db.profile.read();
      expect(saved.name, 'Skyddsrummet, Ågatan 2');
      expect(saved.places, 60);
      expect(saved.constructionYear, isNull);
      expect(saved.setupCompleted, isTrue);

      await _openTab(tester, 'Guide');
      expect(find.text('Skyddsrummet, Ågatan 2 · Byggår okänt'),
          findsOneWidget);
    });
  });
}
