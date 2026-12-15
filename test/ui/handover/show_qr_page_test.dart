import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shelter/ui/handover/show_qr_page.dart';

import 'handover_test_support.dart';

void main() {
  testWidgets('shows the QR code, version, date and what is included', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);
    final service = serviceFor(phoneA());
    await tester.pumpWidget(
      MaterialApp(
        home: ShowQrPage(service: service, clock: () => fixedNow),
      ),
    );
    final code = service.buildCode();
    expect(
      find.byWidgetPredicate((w) =>
            w.runtimeType.toString() == 'PrettyQrDataView' &&
            (w as dynamic).data == code),
      findsOneWidget,
    );
    expect(find.text('Visa QR-kod'), findsOneWidget);
    expect(find.textContaining('Biblioteksversion: '), findsOneWidget);
    expect(find.textContaining('Skapad: '), findsOneWidget);
    expect(find.text('Klara steg: 3'), findsOneWidget);
    expect(find.textContaining('Bara de steg du har bockat av'), findsOneWidget);
  });
}
