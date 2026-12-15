import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shelter/main.dart';
import 'package:shelter/ui/documents/pdf_reader_page.dart';

import '../test/ui/fake_model_installer.dart';
import '../test/ui/guide/guide_test_app.dart';
import 'screenshot_helper.dart';

void main() {
  setUpAll(loadAppFonts);

  testWidgets('4.1 Dokument – officiella källor och egna', (tester) async {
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
    await saveScreenshot(tester, '4_1_dokument_med_kallor');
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
