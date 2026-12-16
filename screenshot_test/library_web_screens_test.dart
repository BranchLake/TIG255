import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shelter/main.dart';
import 'package:shelter/ui/documents/web_source_page.dart';
import 'package:shelter/ui/guide/source_passage_page.dart';

import '../test/ui/fake_model_installer.dart';
import '../test/ui/guide/guide_test_app.dart';
import 'screenshot_helper.dart';

void main() {
  setUpAll(loadAppFonts);

  testWidgets('6.1 Dokument med 5 källor', (tester) async {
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
    await tester.tap(find.byKey(const ValueKey('folder-official')));
    await tester.pumpAndSettle();
    await saveScreenshot(tester, '6_1_dokument_fem_kallor');
  });

  testWidgets('6.2/6.3 MCF-sektioner och ett avsnitt med bilder', (tester) async {
    final lib = loadRealGuide().library;
    final web = lib.manifest.sources.where((s) => s.isWeb).toList();
    expect(web, isNotEmpty);
    final src = web.firstWhere((s) => s.title.contains('Utrustning'),
        orElse: () => web.first);
    await pumpPhone(
        tester,
        ShelterApp(
            database: openGuideDatabase(),
            installer: FakeModelInstaller(),
            home: WebSourcePage(library: lib, source: src)));
    await saveScreenshot(tester, '6_2_mcf_sektioner');
    final withFig = lib
        .sectionsOfSource(src.id)
        .firstWhere((s) => lib.figuresOf(s.id).isNotEmpty);
    await pumpPhone(
        tester,
        ShelterApp(
            database: openGuideDatabase(),
            installer: FakeModelInstaller(),
            home: SourcePassagePage(library: lib, sectionId: withFig.id)));
    await saveScreenshot(tester, '6_3_mcf_avsnitt_med_bilder');
  });

  testWidgets('6.4 Mer visar biblioteksversion', (tester) async {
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
        of: find.byType(NavigationBar), matching: find.text('Mer')));
    await tester.pumpAndSettle();
    expect(find.text('2026.12.1'), findsOneWidget);
    await saveScreenshot(tester, '6_4_mer_biblioteksversion');
  });
}
