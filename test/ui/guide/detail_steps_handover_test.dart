import 'package:flutter_test/flutter_test.dart';
import 'package:shelter/handover/handover.dart';

import '../../agent/fakes.dart';
import '../handover/handover_test_support.dart' as ho;
import '../../ui/guide/guide_test_app.dart';
import 'detail_steps_test.dart' show detailAnalyzer, detailJson, pumpDetailApp, openDetailStep, tapText;
import 'package:shelter/ui/guide/guide_widgets.dart';

void main() {
  testWidgets('showing AI details changes neither progress nor the QR code', (
    tester,
  ) async {
    DetailStepCache.clear();
    final guide = loadRealGuide();
    final db = openGuideDatabase();
    final service = HandoverService(
      database: db,
      stepList: guide.steps,
      libraryVersion: guide.library.libraryVersion,
      clock: () => ho.fixedNow,
    );
    final before = service.buildCode();
    final progress = db.progress.all();
    final engine = ScriptedEngine(jsonReplies: [detailJson(guide)]);
    await pumpDetailApp(tester,
        db: db, guide: guide, analyzer: detailAnalyzer(guide, engine));
    await openDetailStep(tester);
    await tapText(tester, find.text('Visa detaljsteg (AI)'));
    expect(find.text('AI-genererad detalj'), findsOneWidget);
    expect(db.progress.all(), progress);
    expect(service.buildCode(), before);
    expect(service.currentPayload().steps, isEmpty);
  });
}
