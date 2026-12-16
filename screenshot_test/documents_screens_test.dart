import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shelter/main.dart';
import 'package:shelter/ui/documents/pdf_reader_page.dart';

import '../test/ui/fake_model_installer.dart';
import '../test/ui/guide/guide_test_app.dart';
import 'screenshot_helper.dart';

void main() {
  setUpAll(loadAppFonts);

  Future<void> openDokument(WidgetTester tester) async {
    final guide = loadRealGuide();
    await pumpPhone(
        tester,
        ShelterApp(
          database: openGuideDatabase(),
          installer: FakeModelInstaller(),
          guide: guide,
          libraryVersion: guide.library.libraryVersion,
        ));
    await tester.tap(find.descendant(
        of: find.byType(NavigationBar), matching: find.text('Dokument')));
    await tester.pumpAndSettle();
  }

  testWidgets('4.1 Dokument – två mappar', (tester) async {
    await openDokument(tester);
    await saveScreenshot(tester, '4_1_dokument_mappar');
    await tester.tap(find.byKey(const ValueKey('folder-official')));
    await tester.pumpAndSettle();
    await saveScreenshot(tester, '4_1_dokument_officiella_kallor');
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('folder-own')));
    await tester.pumpAndSettle();
    await saveScreenshot(tester, '4_1_dokument_mina');
  });

  testWidgets('4.1 Dokument – 360 dp, textskala 1,5', (tester) async {
    await openDokument(tester);
    tester.view.physicalSize = const Size(360 * 3, 740 * 3);
    tester.view.devicePixelRatio = 3;
    tester.platformDispatcher.textScaleFactorTestValue = 1.5;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpAndSettle();
    await saveScreenshot(tester, '4_1_dokument_mappar_360_1_5');
    await tester.tap(find.byKey(const ValueKey('folder-official')));
    await tester.pumpAndSettle();
    await saveScreenshot(tester, '4_1_dokument_officiella_360_1_5');
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('folder-own')));
    await tester.pumpAndSettle();
    await saveScreenshot(tester, '4_1_dokument_mina_360_1_5');
    expect(tester.takeException(), isNull);
  });

  testWidgets('4.2 PDF-läsaren (renderas tom i test)', (tester) async {
    await pumpPhone(
        tester,
        ShelterApp(
          database: openGuideDatabase(),
          installer: FakeModelInstaller(),
          home: const PdfReaderPage(
              assetPath: 'officielladokument/mcf0197-till-dig-som-ager-och-ska-underhalla-ett-skyddsrum.pdf',
              title: 'MCF0197'),
        ));
    await saveScreenshot(tester, '4_2_pdf_lasare');
  });
}
