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

  /// The app on the Guide tab; it opens on Hem.
  Future<void> pumpGuide(WidgetTester tester, Widget app) async {
    await pumpPhone(tester, app);
    await openGuideTab(tester);
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  // Round 3: the phase tiles sit below the summary, so scroll to them.
  Future<void> openPhase(WidgetTester tester, String id) async {
    await tester.scrollUntilVisible(
      find.byKey(ValueKey('phase-$id')),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tap(tester, find.byKey(ValueKey('phase-$id')));
  }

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
    await pumpGuide(tester, app(withProgress(), loadRealGuide()));
    await saveScreenshot(tester, '2_1_guide_faser');
  });

  testWidgets('2.1 Guide – stigen genom faserna', (tester) async {
    await pumpGuide(tester, app(withProgress(), loadRealGuide()));
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('phase-sr15.fas.vatten')),
      200,
      scrollable: find.byType(Scrollable).first,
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
    await pumpGuide(tester, app(db, guide));
    await saveScreenshot(tester, '2_1_guide_alla_klara');
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -3000));
    await tester.pumpAndSettle();
    await saveScreenshot(tester, '2_1_guide_alla_klara_mal');
  });

  testWidgets('2.1 Guide – sök i guiden och källorna', (tester) async {
    await pumpGuide(tester, app(withProgress(), loadRealGuide()));
    await tap(tester, find.byKey(const ValueKey('guide-search')));
    await tester.enterText(
      find.byKey(const ValueKey('guide-search-field')),
      'dörr',
    );
    await tester.pumpAndSettle();
    await saveScreenshot(tester, '2_1b_guide_sok');
  });

  testWidgets('2.2 Guide – Steg', (tester) async {
    await pumpGuide(tester, app(withProgress(), loadRealGuide()));
    await openPhase(tester, 'sr15.fas.dorrar');
    await saveScreenshot(tester, '2_2_guide_steg');
  });

  testWidgets('2.2b Stegdetalj', (tester) async {
    await pumpGuide(tester, app(withProgress(), loadRealGuide()));
    await openPhase(tester, 'sr15.fas.dorrar');
    await openStep(tester, 'sr15.dorrar.losa-delar');
    await loadImages(tester);
    await saveScreenshot(tester, '2_2b_stegdetalj');
  });

  testWidgets('2.2b Stegdetalj – bockad', (tester) async {
    await pumpGuide(tester, app(withProgress(), loadRealGuide()));
    await openPhase(tester, 'sr15.fas.rensa');
    await openStep(tester, 'sr15.fredsinredning');
    await saveScreenshot(tester, '2_2b_stegdetalj_klar');
  });

  testWidgets('Källtext', (tester) async {
    await pumpGuide(tester, app(withProgress(), loadRealGuide()));
    await openPhase(tester, 'sr15.fas.rensa');
    await openStep(tester, 'sr15.fredsinredning');
    await tap(tester, find.text('Källa: SR 15 · 7:41'));
    await saveScreenshot(tester, '2_2c_kalltext');
  });

  // Round 3: the summary, a phase and a step on a small phone with large
  // text: nothing may overflow.
  testWidgets('2.1–2.2b Guide – 360 dp, textskala 1,5', (tester) async {
    tester.view.physicalSize = const Size(360 * 3, 740 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    tester.platformDispatcher.textScaleFactorTestValue = 1.5;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await pumpGuide(tester, app(withProgress(), loadRealGuide()));
    tester.view.physicalSize = const Size(360 * 3, 740 * 3);
    tester.view.devicePixelRatio = 3;
    await tester.pumpAndSettle();
    await saveScreenshot(tester, '2_1_guide_360_1_5');
    await openPhase(tester, 'sr15.fas.dorrar');
    await saveScreenshot(tester, '2_2_guide_steg_360_1_5');
    await openStep(tester, 'sr15.dorrar.losa-delar');
    await saveScreenshot(tester, '2_2b_stegdetalj_360_1_5');
    expect(tester.takeException(), isNull);
  });

  testWidgets('2.1 Guide – biblioteket kunde inte öppnas', (tester) async {
    await pumpGuide(tester, app(openGuideDatabase(), null));
    await saveScreenshot(tester, '2_1_guide_biblioteksfel');
  });
}
