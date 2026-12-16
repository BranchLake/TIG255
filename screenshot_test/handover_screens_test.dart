import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shelter/ui/theme.dart';
import 'package:shelter/ui/handover/qr_scanner.dart';
import 'package:shelter/ui/handover/scan_qr_page.dart';
import 'package:shelter/ui/handover/show_qr_page.dart';

import '../test/ui/handover/handover_test_support.dart';
import 'screenshot_helper.dart';

void main() {
  setUpAll(loadAppFonts);

  testWidgets('handover: Visa QR-kod', (tester) async {
    final service = serviceFor(phoneA(n: 18));
    await pumpPhone(
      tester,
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: buildShelterTheme(),
        darkTheme: buildShelterDarkTheme(),
        home: ShowQrPage(service: service, clock: () => fixedNow),
      ),
    );
    await saveScreenshot(tester, 'handover_show');
  });

  Future<FakeScanner> scanPage(WidgetTester tester, {String? library}) async {
    final scanner = FakeScanner();
    await pumpPhone(
      tester,
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: buildShelterTheme(),
        darkTheme: buildShelterDarkTheme(),
        home: ScanQrPage(
          service: serviceFor(phoneA(n: 1)),
          scannerBuilder: scanner.build,
        ),
      ),
    );
    return scanner;
  }

  testWidgets('handover: preview with version warning', (tester) async {
    final scanner = await scanPage(tester);
    scanner.scan(serviceFor(phoneA(n: 5), library: '2020.01.0').buildCode());
    await tester.pumpAndSettle();
    await saveScreenshot(tester, 'handover_preview_warning');
  });

  testWidgets('handover: error', (tester) async {
    final scanner = await scanPage(tester);
    scanner.scan('https://example.com');
    await tester.pumpAndSettle();
    await saveScreenshot(tester, 'handover_error');
  });

  testWidgets('handover: camera denied', (tester) async {
    final scanner = await scanPage(tester);
    scanner.fail(QrScanProblem.permissionDenied);
    await tester.pumpAndSettle();
    await saveScreenshot(tester, 'handover_camera_denied');
  });
}
