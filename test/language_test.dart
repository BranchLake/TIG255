import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shelter/equipment/equipment_controller.dart';
import 'package:shelter/guide/step_list.dart';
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

  group('guide texts', () {
    StepList bundled() => StepList.fromJsonString(
      File(StepList.sr15AssetPath).readAsStringSync(),
    );

    test('every phase, step, condition and note has an English text', () {
      final list = bundled();
      for (final p in list.phases) {
        expect(p.titleEn, isNotNull, reason: p.id);
      }
      for (final s in list.steps) {
        expect(s.titleEn, isNotNull, reason: s.id);
        if (s.appliesTo != null) {
          expect(s.appliesTo!.textEn, isNotNull, reason: s.id);
        }
      }
      for (final n in list.notes) {
        expect(n.titleEn, isNotNull, reason: n.id);
      }
    });

    test('the shown text follows the language; the AI keeps Swedish', () async {
      _useMemStore();
      final list = bundled();
      final step = list.step('sr15.vattenkarl')!;
      final phase = list.phases.firstWhere((p) => p.id == 'sr15.fas.vatten');
      final luftsluss = list.step('sr15.luftsluss')!.appliesTo!;
      final note = list.notes.firstWhere((n) => n.id == 'sr15.not.avbrott');
      final option = StepOption(step.id, step.title, enTitle: step.titleEn);

      expect(step.displayTitle, 'Fyll vattenkärlen');
      expect(phase.displayTitle, 'Vatten och toalett');
      expect(luftsluss.displayText, 'Gäller när luftslussen är monterbar.');
      expect(note.displayTitle, 'Var beredd på avbrott i vatten, el och värme.');
      expect(option.title, 'Fyll vattenkärlen');

      await LanguageSettings.instance.select(AppLanguage.en);
      expect(step.displayTitle, 'Fill the water containers');
      expect(phase.displayTitle, 'Water and toilets');
      expect(luftsluss.displayText, 'Applies when the airlock is removable.');
      expect(
        note.displayTitle,
        'Be prepared for interruptions in water, electricity and heating.',
      );
      expect(option.title, 'Fill the water containers');
      // What goes to the AI stays Swedish.
      expect(step.title, 'Fyll vattenkärlen');
      expect(luftsluss.text, 'Gäller när luftslussen är monterbar.');
    });

    test('a missing English text falls back to Swedish', () async {
      _useMemStore();
      await LanguageSettings.instance.select(AppLanguage.en);
      final phase = GuidePhase(id: 'p', order: 1, title: 'Bara svenska');
      expect(phase.displayTitle, 'Bara svenska');
    });

    test('titleEn must be text when present', () {
      expect(
        () => StepList.fromJson({
          'edition': 'SR15',
          'version': 1,
          'libraryVersion': '2026.12.0',
          'phases': [
            {'id': 'p1', 'order': 1, 'title': 'Första', 'titleEn': 3},
          ],
          'steps': [
            {
              'id': 's1',
              'phaseId': 'p1',
              'order': 1,
              'title': 'Ett',
              'sourceIds': ['A:1'],
            },
          ],
          'notes': [],
        }),
        throwsFormatException,
      );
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
