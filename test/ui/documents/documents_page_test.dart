import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shelter/main.dart';
import 'package:shelter/ui/documents/documents_page.dart';
import 'package:shelter/ui/documents/pdf_reader_page.dart';
import 'package:shelter/ui/documents/web_source_page.dart';
import 'package:shelter/ui/guide/source_passage_page.dart';

import '../fake_model_installer.dart';
import '../guide/guide_test_app.dart';

void main() {
  testWidgets('Dokument lists the four PDFs and the web page', (tester) async {
    final guide = loadRealGuide();
    await pumpGuideApp(tester, database: openGuideDatabase(), guide: guide);
    await tester.tap(find.descendant(
        of: find.byType(NavigationBar), matching: find.text('Dokument')));
    await tester.pumpAndSettle();

    expect(find.text('Officiella källor'), findsOneWidget);
    expect(find.text('Mina dokument och bilder'), findsOneWidget);
    for (final id in ['SR15', 'SK16', 'MCF0197', 'OKK', 'MCFU']) {
      expect(find.byKey(ValueKey('source-$id')), findsOneWidget, reason: id);
    }
    expect(find.textContaining('Webbsida'), findsOneWidget);
    expect(find.textContaining('PDF · '), findsNWidgets(4));
    // The user's own part is still there.
    expect(find.text('Mina referensfoton'), findsOneWidget);
  });

  testWidgets('the web page lists its sections and opens one',
      (tester) async {
    final guide = loadRealGuide();
    final sections = webSourceSections(guide.library, 'MCFU');
    expect(sections.length, greaterThan(10));
    expect(sections.first.sourceId, 'MCFU');

    await pumpGuideApp(tester, database: openGuideDatabase(), guide: guide);
    await tester.tap(find.descendant(
        of: find.byType(NavigationBar), matching: find.text('Dokument')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('source-MCFU')));
    await tester.pumpAndSettle();
    expect(find.byType(WebSourcePage), findsOneWidget);
    await tester.tap(find.byKey(ValueKey('web-section-${sections.first.id}')));
    await tester.pumpAndSettle();
    expect(find.byType(SourcePassagePage), findsOneWidget);
    expect(find.text('Visa originalet'), findsNothing);
  });

  testWidgets('a PDF source passage has "Visa originalet"', (tester) async {
    final guide = loadRealGuide();
    await tester.pumpWidget(ShelterApp(
      database: openGuideDatabase(),
      installer: FakeModelInstaller(),
      guide: guide,
      libraryVersion: guide.library.libraryVersion,
      home: SourcePassagePage(library: guide.library, sectionId: 'SR15:7:41'),
    ));
    await tester.pumpAndSettle();
    expect(find.text('Visa originalet'), findsOneWidget);
  });

  test('page indicator text', () {
    expect(pageIndicatorLabel(3, 120), 'Sida 3 av 120');
    expect(pageIndicatorLabel(3, null), 'Sida 3');
  });

  test('source subtitle', () {
    final s = loadRealGuide().library.source('SR15')!;
    expect(sourceSubtitle(s), contains('2022'));
  });
}
