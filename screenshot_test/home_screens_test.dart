import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shelter/guide/step_list.dart';
import 'package:shelter/main.dart';
import 'package:shelter/ui/state/guide_controller.dart';

import '../test/ui/fake_model_installer.dart';
import '../test/ui/guide/guide_test_app.dart';
import 'screenshot_helper.dart';

/// Hem (Figma 2.0) as PNGs in build/screenshots/.
void main() {
  setUpAll(loadAppFonts);

  /// Hem with the first [done] steps ticked and the AI on the phone.
  Widget app(GuideContent? guide, int done) {
    final db = openGuideDatabase();
    for (final s in guide?.steps.steps.take(done) ?? const <GuideStep>[]) {
      db.progress.markDone(s.id);
    }
    return ShelterApp(
      database: db,
      installer: FakeModelInstaller(installed: true),
      guide: guide,
      libraryVersion: guide?.library.libraryVersion,
    );
  }

  testWidgets('2.0 Hem', (tester) async {
    await pumpPhone(tester, app(loadRealGuide(), 5));
    await saveScreenshot(tester, '2_0_hem');
    await tester.tap(find.byKey(const ValueKey('home-handover')));
    await tester.pumpAndSettle();
    await saveScreenshot(tester, '2_0_hem_overlamning');
  });

  testWidgets('2.0 Hem – inget bockat', (tester) async {
    await pumpPhone(tester, app(loadRealGuide(), 0));
    await saveScreenshot(tester, '2_0_hem_start');
  });

  testWidgets('2.0 Hem – alla steg bockade', (tester) async {
    await pumpPhone(tester, app(loadRealGuide(), 18));
    await saveScreenshot(tester, '2_0_hem_alla_klara');
  });

  testWidgets('2.0 Hem – biblioteket kunde inte öppnas', (tester) async {
    await pumpPhone(tester, app(null, 0));
    await saveScreenshot(tester, '2_0_hem_biblioteksfel');
  });

  for (final scale in [1.0, 2.0]) {
    final s = scale.toString().replaceAll('.', '_');
    testWidgets('2.0 Hem – 360 dp, textskala $scale', (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await pumpPhone(tester, app(loadRealGuide(), 5));
      tester.view.physicalSize = const Size(360, 740) * phonePixelRatio;
      await tester.pumpAndSettle();
      await saveScreenshot(tester, '2_0_hem_360_$s');
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -3000));
      await tester.pumpAndSettle();
      await saveScreenshot(tester, '2_0_hem_360_${s}_slut');
      expect(tester.takeException(), isNull);
    });
  }
}
