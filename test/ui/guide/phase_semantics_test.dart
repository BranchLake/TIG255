import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'guide_test_app.dart';

void main() {
  testWidgets('phase tiles read "Fas N, namn, X av Y klara"', (tester) async {
    final handle = tester.ensureSemantics();
    final guide = loadRealGuide();
    final db = openGuideDatabase();
    db.progress.markDone('sr15.tomning');
    await pumpGuideApp(tester, database: db, guide: guide);
    await tester.scrollUntilVisible(
        find.byKey(const ValueKey('phase-sr15.fas.rensa')), 150,
        scrollable: find.byType(Scrollable).first);
    expect(find.bySemanticsLabel('Fas 1, Rensa och tillträde, 1 av 3 klara'),
        findsWidgets);
    handle.dispose();
  });
}
