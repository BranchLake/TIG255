import 'package:flutter_test/flutter_test.dart';
import 'package:shelter/main.dart';

import 'screenshot_helper.dart';

/// One PNG per screen in build/screenshots/. Look at them, and compare them
/// with the Figma wireframes. Add a block here for every new screen.
void main() {
  setUpAll(loadAppFonts);

  testWidgets('Hem', (tester) async {
    await pumpPhone(tester, const ShelterApp());
    await saveScreenshot(tester, '01_hem');
  });

  testWidgets('Meny öppen', (tester) async {
    await pumpPhone(tester, const ShelterApp());
    await tester.tap(find.byTooltip('Öppna navigeringsmenyn'));
    await tester.pumpAndSettle();
    await saveScreenshot(tester, '02_meny');
  });

  testWidgets('Kamera', (tester) async {
    await pumpPhone(tester, const ShelterApp());
    await tester.tap(find.byTooltip('Öppna navigeringsmenyn'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Kamera'));
    await tester.pumpAndSettle();
    await saveScreenshot(tester, '03_kamera');
  });

  testWidgets('Inställningar', (tester) async {
    await pumpPhone(tester, const ShelterApp());
    await tester.tap(find.byTooltip('Öppna navigeringsmenyn'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Inställningar'));
    await tester.pumpAndSettle();
    await saveScreenshot(tester, '04_installningar');
  });
}
