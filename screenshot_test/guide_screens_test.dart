import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shelter/language.dart';
import 'package:shelter/main.dart';
import 'package:shelter/storage/storage.dart';
import 'package:shelter/ui/state/guide_controller.dart';

import '../test/ui/fake_model_installer.dart';
import '../test/ui/guide/guide_test_app.dart';
import 'screenshot_helper.dart';

class _NoLanguageStore implements LanguageStore {
  @override
  Future<String?> read() async => null;

  @override
  Future<void> write(String language) async {}
}

/// Guide screens (Figma 2.1, 2.2, 2.2b, the source passage and the
/// library error) as PNGs in build/screenshots/.
void main() {
  setUpAll(loadAppFonts);

  Widget app(ShelterDatabase db, GuideContent? guide) => ShelterApp(
        database: db,
        installer: FakeModelInstaller(),
        guide: guide,
        libraryVersion: guide?.library.libraryVersion,
      );

  ShelterDatabase withProgress() {
    final db = openGuideDatabase();
    for (final id in [
      'sr15.tomning',
      'sr15.fredsinredning',
      'sr15.in-och-utrymningsvagar',
      'sr15.luftsluss',
    ]) {
      db.progress.markDone(id);
    }
    return db;
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  Future<void> openPhase(WidgetTester tester, String id) =>
      tap(tester, find.byKey(ValueKey('phase-$id')));

  Future<void> openStep(WidgetTester tester, String id) => tap(
      tester,
      find
          .descendant(
              of: find.byKey(ValueKey('step-$id')),
              matching: find.byType(Text))
          .first);

  /// Decodes the asset images on screen so they show in the PNG.
  Future<void> loadImages(WidgetTester tester) async {
    await tester.runAsync(() async {
      for (final e in find.byType(Image).evaluate()) {
        await precacheImage((e.widget as Image).image, e);
      }
    });
    await tester.pumpAndSettle();
  }

  testWidgets('2.1 Guide – Faser', (tester) async {
    await pumpPhone(tester, app(withProgress(), loadRealGuide()));
    await saveScreenshot(tester, '2_1_guide_faser');
  });

  // The phases and steps in English (Mer → Språk → English). Not in Figma.
  void useEnglish() {
    LanguageSettings.instance = LanguageSettings(store: _NoLanguageStore())
      ..language.value = AppLanguage.en;
    addTearDown(() => LanguageSettings.instance = LanguageSettings());
  }

  testWidgets('2.1 Guide – Faser, på engelska', (tester) async {
    useEnglish();
    await pumpPhone(tester, app(withProgress(), loadRealGuide()));
    await saveScreenshot(tester, '2_1_guide_faser_english');
  });

  testWidgets('2.2 Guide – Steg, på engelska', (tester) async {
    useEnglish();
    await pumpPhone(tester, app(withProgress(), loadRealGuide()));
    await openPhase(tester, 'sr15.fas.dorrar');
    await saveScreenshot(tester, '2_2_guide_steg_english');
  });

  testWidgets('2.2 Guide – Steg', (tester) async {
    await pumpPhone(tester, app(withProgress(), loadRealGuide()));
    await openPhase(tester, 'sr15.fas.dorrar');
    await saveScreenshot(tester, '2_2_guide_steg');
  });

  // Motion: a step just ticked (check, strikethrough, bar and count have
  // settled).
  testWidgets('2.2 Guide – Steg, ett steg bockat', (tester) async {
    await pumpPhone(tester, app(withProgress(), loadRealGuide()));
    await openPhase(tester, 'sr15.fas.dorrar');
    await tap(tester, find.byKey(const ValueKey('check-sr15.dorrar.ta-fram')));
    await saveScreenshot(tester, '2_2_guide_steg_bockat');
  });

  // Motion: the last step of a phase ticked: the check badge, the full bar
  // and the "Fasen är klar" SnackBar.
  testWidgets('2.2 Guide – Fasen är klar', (tester) async {
    final db = openGuideDatabase();
    db.progress.markDone('sr15.tomning');
    db.progress.markDone('sr15.fredsinredning');
    await pumpPhone(tester, app(db, loadRealGuide()));
    await openPhase(tester, 'sr15.fas.rensa');
    await tap(tester,
        find.byKey(const ValueKey('check-sr15.in-och-utrymningsvagar')));
    await saveScreenshot(tester, '2_2_guide_fasen_klar');
  });

  testWidgets('2.2b Stegdetalj', (tester) async {
    await pumpPhone(tester, app(withProgress(), loadRealGuide()));
    await openPhase(tester, 'sr15.fas.dorrar');
    await openStep(tester, 'sr15.dorrar.losa-delar');
    await loadImages(tester);
    await saveScreenshot(tester, '2_2b_stegdetalj');
  });

  testWidgets('Källtext', (tester) async {
    await pumpPhone(tester, app(withProgress(), loadRealGuide()));
    await openPhase(tester, 'sr15.fas.rensa');
    await openStep(tester, 'sr15.fredsinredning');
    await tap(tester, find.text('Källa: SR 15 · 7:41'));
    await saveScreenshot(tester, '2_2c_kalltext');
  });

  testWidgets('2.1 Guide – biblioteket kunde inte öppnas', (tester) async {
    await pumpPhone(tester, app(openGuideDatabase(), null));
    await saveScreenshot(tester, '2_1_guide_biblioteksfel');
  });
}
