import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shelter/ui/guide/step_detail_page.dart';

import 'guide_test_app.dart';

void main() {
  testWidgets('"Pågående steg" opens the first unticked step', (tester) async {
    final handle = tester.ensureSemantics();
    final guide = loadRealGuide();
    final db = openGuideDatabase();
    db.progress.markDone('sr15.tomning');
    await pumpGuideApp(tester, database: db, guide: guide);

    final next = guide.steps.steps.firstWhere((s) => s.id != 'sr15.tomning');
    final bar = find.byKey(const ValueKey('now-playing'));
    expect(bar, findsOneWidget);
    expect(
      find.bySemanticsLabel(
        RegExp('^Pågående steg: ${RegExp.escape(next.title)}'),
      ),
      findsOneWidget,
    );

    await tester.tap(bar);
    await tester.pumpAndSettle();
    expect(find.byType(StepDetailPage), findsOneWidget);
    expect(find.text(next.title), findsOneWidget);
    handle.dispose();
  });

  testWidgets('the bar is gone once every step is ticked', (tester) async {
    final guide = loadRealGuide();
    final db = openGuideDatabase();
    for (final s in guide.steps.steps) {
      db.progress.markDone(s.id);
    }
    await pumpGuideApp(tester, database: db, guide: guide);
    expect(find.byKey(const ValueKey('now-playing')), findsNothing);
  });
}
