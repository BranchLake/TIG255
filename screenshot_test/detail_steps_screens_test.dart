import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shelter/main.dart';
import 'package:shelter/ui/guide/guide_widgets.dart';

import '../test/agent/fakes.dart';
import '../test/ui/guide/detail_steps_test.dart'
    show detailAnalyzer, detailJson, detailPhaseId, detailStepId;
import '../test/ui/fake_model_installer.dart';
import '../test/ui/guide/guide_test_app.dart';
import 'screenshot_helper.dart';

/// 2.2b with AI-generated detail steps (Issue #8).
void main() {
  setUpAll(loadAppFonts);
  setUp(DetailStepCache.clear);

  testWidgets('2.2b Stegdetalj med AI-detaljsteg', (tester) async {
    final guide = loadRealGuide();
    final engine = ScriptedEngine(jsonReplies: [detailJson(guide)]);
    await pumpPhone(
      tester,
      ShelterApp(
        database: openGuideDatabase(),
        installer: FakeModelInstaller(),
        guide: guide,
        libraryVersion: guide.library.libraryVersion,
        analyzer: detailAnalyzer(guide, engine),
      ),
    );
    await openGuideTab(tester);
    Future<void> tap(Finder f) async {
      await tester.ensureVisible(f);
      await tester.pumpAndSettle();
      await tester.tap(f);
      await tester.pumpAndSettle();
    }

    // Round 3: the phase tiles sit below the summary, so scroll to them.
    await tester.scrollUntilVisible(
        find.byKey(const ValueKey('phase-$detailPhaseId')), 200,
        scrollable: find.byType(Scrollable).first);
    await tap(find.byKey(const ValueKey('phase-$detailPhaseId')));
    await tap(find
        .descendant(
            of: find.byKey(const ValueKey('step-$detailStepId')),
            matching: find.byType(Text))
        .first);
    await tap(find.text('Visa detaljsteg (AI)'));
    await saveScreenshot(tester, '2_2b_stegdetalj_ai_detaljer');
  });
}
