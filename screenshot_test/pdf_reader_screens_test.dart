import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shelter/language.dart';
import 'package:shelter/main.dart';
import 'package:shelter/ui/documents/pdf_fast_scroller.dart';
import 'package:shelter/ui/documents/pdf_reader_page.dart';

import '../test/ui/documents/fake_pdf_document.dart';
import '../test/ui/fake_model_installer.dart';
import '../test/ui/guide/guide_test_app.dart';
import 'screenshot_helper.dart';

/// The PDF reader's navigation: the page bar, the fast-scroll handle (idle
/// and dragged, with its page bubble) and "Gå till sida".
///
/// pdfx can't render pages on a test host, so this uses the paged viewer
/// (as on Windows) with a fake 180-page document whose pages never load:
/// the page area stays empty, the controls are real.
void main() {
  setUpAll(loadAppFonts);

  final handle = find.byKey(const ValueKey('fast-scroll-handle'));

  Future<void> openReader(WidgetTester tester, {int initialPage = 42}) async {
    // The paged viewer is chosen on the first build. Back to Android after
    // that and rebuild, so the theme draws with Roboto (a Windows theme asks
    // for Segoe UI, which isn't loaded).
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    await pumpPhone(
        tester,
        ShelterApp(
          database: openGuideDatabase(),
          installer: FakeModelInstaller(),
          home: PdfReaderPage(
            assetPath: 'sr15.pdf',
            title: 'SR 15',
            initialPage: initialPage,
            openDocument: (_) => Future.value(FakePdfDocument(180)),
          ),
        ));
    debugDefaultTargetPlatformOverride = null;
    rebuildAllWidgets();
    await tester.pumpAndSettle();
  }

  testWidgets('4.3 PDF-läsaren – sidfält och snabbläddring', (tester) async {
    await openReader(tester);
    expect(handle, findsOneWidget);
    await saveScreenshot(tester, '4_3_pdf_lasare_sidfalt');
  });

  testWidgets('4.3 PDF-läsaren – dra i handtaget', (tester) async {
    await openReader(tester, initialPage: 1);
    final gesture = await tester.startGesture(tester.getCenter(handle));
    await gesture.moveBy(const Offset(0, 20));
    await gesture.moveBy(const Offset(0, 260));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byKey(const ValueKey('fast-scroll-bubble')), findsOneWidget);
    await saveScreenshot(tester, '4_3_pdf_lasare_snabblaggring_dra');
    await gesture.up();
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('4.3 PDF-läsaren – Gå till sida', (tester) async {
    await openReader(tester);
    await tester.tap(find.byKey(const ValueKey('page-button')));
    await tester.pumpAndSettle();
    await saveScreenshot(tester, '4_3_pdf_lasare_ga_till_sida');
    await tester.enterText(
        find.byKey(const ValueKey('go-to-page-field')), '250');
    await tester.tap(find.text('Gå'));
    await tester.pumpAndSettle();
    await saveScreenshot(tester, '4_3_pdf_lasare_ga_till_sida_fel');
  });

  testWidgets('4.3 PDF-läsaren – 360 dp, textskala 1,5', (tester) async {
    await openReader(tester);
    tester.view.physicalSize = const Size(360 * 3, 740 * 3);
    tester.view.devicePixelRatio = 3;
    tester.platformDispatcher.textScaleFactorTestValue = 1.5;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpAndSettle();
    expect(find.byType(PdfFastScroller), findsOneWidget);
    await saveScreenshot(tester, '4_3_pdf_lasare_360_1_5');
    expect(tester.takeException(), isNull);
  });
}
