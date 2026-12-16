import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shelter/language.dart';
import 'package:shelter/ui/format.dart';

import 'ui/fake_model_installer.dart';
import 'ui/test_app.dart';

class _MemStore implements LanguageStore {
  _MemStore([this.saved]);

  String? saved;

  @override
  Future<String?> read() async => saved;

  @override
  Future<void> write(String language) async => saved = language;
}

/// Uses a fresh in-memory setting for one test, and Swedish again after.
_MemStore _useMemStore([String? saved]) {
  final store = _MemStore(saved);
  LanguageSettings.instance = LanguageSettings(store: store);
  addTearDown(() => LanguageSettings.instance = LanguageSettings());
  return store;
}

void main() {
  group('LanguageSettings', () {
    test('Swedish by default and for an unknown value', () async {
      _useMemStore();
      await LanguageSettings.instance.load();
      expect(currentLanguage, AppLanguage.sv);

      final junk = LanguageSettings(store: _MemStore('lila'));
      await junk.load();
      expect(junk.language.value, AppLanguage.sv);
    });

    test('the choice is saved and read back', () async {
      final store = _useMemStore();
      await LanguageSettings.instance.select(AppLanguage.en);
      expect(store.saved, 'en');

      final restored = LanguageSettings(store: _MemStore('en'));
      await restored.load();
      expect(restored.language.value, AppLanguage.en);
    });

    test('one locale per language, Swedish first', () {
      expect(AppLanguage.values.map((l) => l.locale.languageCode), [
        'sv',
        'en',
      ]);
    });
  });

  group('tr and number formats', () {
    test('Swedish', () {
      _useMemStore();
      expect(tr('Spara', 'Save'), 'Spara');
      expect(formatGb(2.58), '2,6 GB');
      expect(formatPercent(45), '45 %');
    });

    test('English', () async {
      _useMemStore();
      await LanguageSettings.instance.select(AppLanguage.en);
      expect(tr('Spara', 'Save'), 'Save');
      expect(formatGb(2.58), '2.6 GB');
      expect(formatPercent(45), '45%');
    });
  });

  group('Mer → Språk', () {
    Future<_MemStore> openMer(WidgetTester tester) async {
      final store = _useMemStore();
      tester.view.physicalSize = const Size(1080, 3400);
      addTearDown(tester.view.resetPhysicalSize);
      await pumpShelterApp(
        tester,
        database: openTestDatabase(profile: completedProfile),
        installer: FakeModelInstaller(installed: true),
      );
      await tester.tap(find.text('Mer'));
      await tester.pumpAndSettle();
      return store;
    }

    String backTooltip(WidgetTester tester) =>
        MaterialLocalizations.of(
          tester.element(find.byType(NavigationBar)),
        ).backButtonTooltip;

    testWidgets('switching to English and back, on the same screen', (
      tester,
    ) async {
      final store = await openMer(tester);
      expect(find.widgetWithText(ListTile, 'Språk'), findsOneWidget);
      expect(find.text('Svenska'), findsOneWidget);
      expect(backTooltip(tester), 'Tillbaka');

      await tester.tap(find.text('Språk'));
      await tester.pumpAndSettle();
      // Each language is named in itself.
      expect(find.widgetWithText(RadioListTile<AppLanguage>, 'English'),
          findsOneWidget);
      await tester.tap(find.text('English'));
      await tester.pumpAndSettle();

      expect(store.saved, 'en');
      // Still on the More tab, now in English: the app's own texts and
      // Flutter's.
      expect(find.widgetWithText(ListTile, 'Language'), findsOneWidget);
      expect(find.text('English'), findsOneWidget);
      expect(find.text('Shelter profile'), findsOneWidget);
      expect(find.text('Library version'), findsOneWidget);
      expect(find.text('More'), findsWidgets);
      expect(find.text('Ask'), findsOneWidget);
      expect(find.text('Documents'), findsOneWidget);
      expect(find.text('Mer'), findsNothing);
      expect(find.text('Skyddsrumsprofil'), findsNothing);
      expect(backTooltip(tester), 'Back');

      await tester.tap(find.text('Language'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Svenska'));
      await tester.pumpAndSettle();

      expect(store.saved, 'sv');
      expect(find.text('Skyddsrumsprofil'), findsOneWidget);
      expect(find.text('Mer'), findsWidgets);
      expect(backTooltip(tester), 'Tillbaka');
    });
  });
}
