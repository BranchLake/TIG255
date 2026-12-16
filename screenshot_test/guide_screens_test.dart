import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shelter/main.dart';
import 'package:shelter/storage/storage.dart';
import 'package:shelter/ui/state/guide_controller.dart';

import '../test/ui/fake_model_installer.dart';
import '../test/ui/guide/guide_test_app.dart';
import 'screenshot_helper.dart';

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
          matching: find.byType(Text),
        )
        .first,
  );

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

  testWidgets('2.1 Guide – stigen genom faserna', (tester) async {
    await pumpPhone(tester, app(withProgress(), loadRealGuide()));
    await tester.ensureVisible(
      find.byKey(const ValueKey('phase-sr15.fas.vatten')),
    );
    await tester.pumpAndSettle();
    await saveScreenshot(tester, '2_1_guide_stigen');
  });

  testWidgets('2.1 Guide – alla steg bockade', (tester) async {
    final db = openGuideDatabase();
    final guide = loadRealGuide();
    for (final s in guide.steps.steps) {
      db.progress.markDone(s.id);
    }
    await pumpPhone(tester, app(db, guide));
    await saveScreenshot(tester, '2_1_guide_alla_klara');
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -3000));
    await tester.pumpAndSettle();
    await saveScreenshot(tester, '2_1_guide_alla_klara_mal');
  });

  testWidgets('2.2 Guide – Steg', (tester) async {
    await pumpPhone(tester, app(withProgress(), loadRealGuide()));
    await openPhase(tester, 'sr15.fas.dorrar');
    await saveScreenshot(tester, '2_2_guide_steg');
  });

  testWidgets('2.2b Stegdetalj', (tester) async {
    await pumpPhone(tester, app(withProgress(), loadRealGuide()));
    await openPhase(tester, 'sr15.fas.dorrar');
    await openStep(tester, 'sr15.dorrar.losa-delar');
    await loadImages(tester);
    await saveScreenshot(tester, '2_2b_stegdetalj');
  });

  testWidgets('2.2b Stegdetalj – bockad', (tester) async {
    await pumpPhone(tester, app(withProgress(), loadRealGuide()));
    await openPhase(tester, 'sr15.fas.rensa');
    await openStep(tester, 'sr15.fredsinredning');
    await saveScreenshot(tester, '2_2b_stegdetalj_klar');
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
