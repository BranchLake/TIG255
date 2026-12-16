import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shelter/ui/guide/guide_page.dart';
import 'package:shelter/ui/guide/guide_search_page.dart';
import 'package:shelter/ui/guide/source_passage_page.dart';
import 'package:shelter/ui/guide/step_detail_page.dart';

import 'guide_test_app.dart';

void main() {
  testWidgets('the search finds steps by title and opens one', (tester) async {
    final guide = loadRealGuide();
    await pumpGuideApp(tester, database: openGuideDatabase(), guide: guide);
    expect(find.text(GuidePage.searchLabel), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('guide-search')));
    await tester.pumpAndSettle();
    expect(find.text(GuideSearchPage.startNote), findsOneWidget);

    await tester.enterText(
      find.byKey(const ValueKey('guide-search-field')),
      'luftsluss',
    );
    await tester.pumpAndSettle();
    expect(
      find.textContaining(GuideSearchPage.stepsHeading, findRichText: true),
      findsWidgets,
    );
    expect(find.text('Montera luftslussen'), findsOneWidget);

    await tester.tap(find.text('Montera luftslussen'));
    await tester.pumpAndSettle();
    expect(find.byType(StepDetailPage), findsOneWidget);
  });

  testWidgets('the search finds library passages and opens the source', (
    tester,
  ) async {
    final guide = loadRealGuide();
    final sections = GuideSearchPage.matchSections(
      guide.library,
      'grundutrustning',
    );
    expect(sections, isNotEmpty);

    await pumpGuideApp(tester, database: openGuideDatabase(), guide: guide);
    await tester.tap(find.byKey(const ValueKey('guide-search')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('guide-search-field')),
      'grundutrustning',
    );
    await tester.pumpAndSettle();
    final hit = find.textContaining('Källa:').first;
    await tester.ensureVisible(hit);
    await tester.tap(hit);
    await tester.pumpAndSettle();
    expect(find.byType(SourcePassagePage), findsOneWidget);
  });

  testWidgets('no hits says so in Swedish', (tester) async {
    await pumpGuideApp(
      tester,
      database: openGuideDatabase(),
      guide: loadRealGuide(),
    );
    await tester.tap(find.byKey(const ValueKey('guide-search')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('guide-search-field')),
      'qzxw',
    );
    await tester.pumpAndSettle();
    expect(find.text(GuideSearchPage.noHits('qzxw')), findsOneWidget);
  });
}
