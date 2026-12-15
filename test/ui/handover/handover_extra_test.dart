import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shelter/handover/handover.dart';
import 'package:shelter/storage/storage.dart';
import '../../handover/handover_fixtures.dart';
import 'package:shelter/ui/handover/scan_qr_page.dart';
import 'package:shelter/ui/handover/show_qr_page.dart';

import 'handover_test_support.dart';

void main() {
  testWidgets('shown QR content decodes to exactly the ticked steps', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);
    final db = phoneA(n: 4);
    await tester.pumpWidget(MaterialApp(
        home: ShowQrPage(service: serviceFor(db), clock: () => fixedNow)));
    final qr = find
        .byWidgetPredicate((w) => w.runtimeType.toString() == 'PrettyQrDataView')
        .evaluate()
        .single
        .widget as dynamic;
    final payload = HandoverCodec.decode(qr.data as String, now: fixedNow);
    expect(payload.steps.map((e) => e.stepId).toList(),
        [for (var i = 0; i < 4; i++) steps.steps[i].id]);
    expect(payload.constructionYear, 1995);
    expect(payload.libraryVersion, bundledLibraryVersion());
  });

  testWidgets('a code for another edition shows a Swedish warning', (
    tester,
  ) async {
    final b = memoryDb();
    final a = memoryDb();
    a.progress.markDone(steps.steps[0].id, at: t0);
    final other = HandoverCodec.encode(
      HandoverPayload(
        libraryVersion: bundledLibraryVersion(),
        editionId: 'SR99',
        constructionYear: 1980,
        steps: [ProgressEntry(stepId: steps.steps[0].id, doneAt: t0)],
      ),
      now: fixedNow,
    );
    final scanner = FakeScanner();
    await tester.pumpWidget(MaterialApp(
      home: ScanQrPage(
          service: serviceFor(b), scannerBuilder: scanner.build, onApplied: (_) {}),
    ));
    scanner.scan(other);
    await tester.pump();
    expect(find.textContaining('Koden gäller utgåvan SR99'), findsOneWidget);
  });
}
