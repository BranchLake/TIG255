import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shelter/handover/handover.dart';
import 'package:shelter/storage/storage.dart';
import 'package:shelter/ui/handover/qr_scanner.dart';
import 'package:shelter/ui/handover/scan_qr_page.dart';

import 'handover_test_support.dart';

void main() {
  late FakeScanner scanner;
  late ShelterDatabase b;
  ShelterProfile? applied;

  Future<void> pump(WidgetTester tester, {String? library}) async {
    scanner = FakeScanner();
    applied = null;
    await tester.pumpWidget(
      MaterialApp(
        home: ScanQrPage(
          service: serviceFor(b, library: library),
          scannerBuilder: scanner.build,
          onApplied: (p) => applied = p,
        ),
      ),
    );
  }

  setUp(() {
    b = memoryDb();
    b.progress.markDone(steps.steps[10].id, at: t0);
  });

  String codeFromA({int n = 3, String? library}) {
    final a = phoneA(n: n);
    return serviceFor(a, library: library).buildCode();
  }

  testWidgets('preview, then confirm replaces the status', (tester) async {
    await pump(tester);
    scanner.scan(codeFromA());
    await tester.pump();
    expect(find.text('Koden innehåller'), findsOneWidget);
    expect(find.text('3'), findsOneWidget);
    expect(find.textContaining('Din nuvarande status ersätts'), findsOneWidget);
    expect(find.textContaining('biblioteksversion'), findsNothing);
    // Nothing written yet.
    expect(b.progress.asMap().length, 1);

    await tester.tap(find.text('Ersätt min status'));
    await tester.pump();
    expect(find.text('Status ersatt'), findsOneWidget);
    expect(b.progress.asMap().length, 3);
    expect(applied?.constructionYear, 1995);
  });

  testWidgets('a different library version shows a warning', (tester) async {
    await pump(tester);
    scanner.scan(codeFromA(library: '2020.01.0'));
    await tester.pump();
    expect(find.textContaining('biblioteksversion 2020.01.0'), findsOneWidget);
  });

  testWidgets('cancel leaves the status alone', (tester) async {
    await pump(tester);
    scanner.scan(codeFromA());
    await tester.pump();
    await tester.tap(find.text('Avbryt'));
    await tester.pumpAndSettle();
    expect(b.progress.asMap().length, 1);
    expect(applied, isNull);
  });

  testWidgets('an unrelated code gives the Swedish error, and retry works', (
    tester,
  ) async {
    await pump(tester);
    scanner.scan('https://example.com');
    await tester.pump();
    expect(find.text('Koden kommer inte från Skyddsrum 48h.'), findsOneWidget);
    expect(find.text('Ersätt min status'), findsNothing);
    await tester.tap(find.text('Skanna igen'));
    await tester.pump();
    expect(find.textContaining('Rikta kameran'), findsOneWidget);
  });

  testWidgets('a damaged code gives the service error', (tester) async {
    await pump(tester);
    scanner.scan('SR48H1:abc');
    await tester.pump();
    expect(
      find.text(HandoverException.messageFor(HandoverErrorKind.corrupt)),
      findsOneWidget,
    );
  });

  testWidgets('camera permission denied is explained in Swedish', (
    tester,
  ) async {
    await pump(tester);
    scanner.fail(QrScanProblem.permissionDenied);
    await tester.pump();
    expect(find.text('Kameran är avstängd'), findsOneWidget);
    expect(find.textContaining('telefonens inställningar'), findsOneWidget);
  });
}
