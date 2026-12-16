import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shelter/agent/agent_analyzer.dart';
import 'package:shelter/agent/tools.dart';
import 'package:shelter/ai/analyzer.dart';
import 'package:shelter/main.dart';
import 'package:shelter/storage/storage.dart';
import 'package:shelter/ui/guide/guide_widgets.dart';
import 'package:shelter/ui/state/guide_controller.dart';

import '../../agent/fakes.dart';
import '../fake_model_installer.dart';
import 'guide_test_app.dart';

const detailStepId = 'sr15.fredsinredning';
const detailPhaseId = 'sr15.fas.rensa';

/// An analyzer whose engine answers with [jsonReplies], reading the real
/// library.
AgentAnalyzer detailAnalyzer(
  GuideContent guide,
  ScriptedEngine engine,
) => AgentAnalyzer(
  engine: engine,
  retriever: FakeRetriever([]),
  sections: RepositorySectionSource(guide.library),
  libraryVersion: testVersion,
);

/// JSON for one valid and one uncited detail step of [detailStepId].
String detailJson(GuideContent guide) {
  final chunk = guide.library
      .chunksOf(guide.steps.step(detailStepId)!.sourceIds.first)
      .first
      .id;
  return stepsJsonFor([
    ('Ta fram vattenkärlen ur förrådet.', [chunk]),
    ('Ett påstående utan källa.', []),
  ]);
}

String stepsJsonFor(List<(String, List<String>)> steps) =>
    '{"steps":[${[for (final (t, c) in steps) '{"text":"$t","citations":[${[for (final x in c) '"$x"'].join(',')}]}'].join(',')}]}';

Future<void> pumpDetailApp(
  WidgetTester tester, {
  required ShelterDatabase db,
  required GuideContent guide,
  Analyzer? analyzer,
}) async {
  tester.view.physicalSize = const Size(1080, 6000);
  tester.view.devicePixelRatio = 2.625;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(ShelterApp(
    database: db,
    installer: FakeModelInstaller(),
    guide: guide,
    libraryVersion: guide.library.libraryVersion,
    analyzer: analyzer,
  ));
  await tester.pumpAndSettle();
  await openGuideTab(tester);
}

Future<void> openDetailStep(WidgetTester tester) async {
  final phase = find.byKey(const ValueKey('phase-$detailPhaseId'));
  await tester.ensureVisible(phase);
  await tester.tap(phase);
  await tester.pumpAndSettle();
  await tester.tap(find
      .descendant(
          of: find.byKey(const ValueKey('step-$detailStepId')),
          matching: find.byType(Text))
      .first);
  await tester.pumpAndSettle();
}

Future<void> tapText(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f);
  await tester.pumpAndSettle();
  await tester.tap(f);
  await tester.pumpAndSettle();
}

void main() {
  late GuideContent guide;
  setUp(() {
    DetailStepCache.clear();
    guide = loadRealGuide();
  });

  testWidgets('shows labelled steps with source chips, no checkbox, '
      'progress unchanged', (tester) async {
    final db = openGuideDatabase();
    final engine = ScriptedEngine(jsonReplies: [detailJson(guide)]);
    await pumpDetailApp(tester,
        db: db, guide: guide, analyzer: detailAnalyzer(guide, engine));
    await openDetailStep(tester);

    final checkboxes = find.byType(Checkbox).evaluate().length;
    expect(find.text('Visa detaljsteg (AI)'), findsOneWidget);
    expect(find.text('AI-genererad detalj'), findsNothing);
    await tapText(tester, find.text('Visa detaljsteg (AI)'));

    expect(find.text('AI-genererad detalj'), findsOneWidget);
    expect(find.text('Ta fram vattenkärlen ur förrådet.'), findsOneWidget);
    expect(find.text('Ett påstående utan källa.'), findsNothing);
    final card = find.byKey(const ValueKey('detail-step'));
    expect(find.descendant(of: card, matching: find.byType(Checkbox)),
        findsNothing);
    expect(find.descendant(of: card, matching: find.byType(ActionChip)),
        findsWidgets);
    expect(find.byType(Checkbox).evaluate().length, checkboxes);
    expect(db.progress.all(), isEmpty);
    expect(find.byKey(const ValueKey('mark-done')), findsOneWidget);
  });

  testWidgets('caches per step for the session', (tester) async {
    final engine = ScriptedEngine(jsonReplies: [detailJson(guide)]);
    await pumpDetailApp(tester,
        db: openGuideDatabase(),
        guide: guide,
        analyzer: detailAnalyzer(guide, engine));
    await openDetailStep(tester);
    await tapText(tester, find.text('Visa detaljsteg (AI)'));
    expect(engine.jsonTurns, hasLength(1));
    await goBack(tester);
    await tester.tap(find
        .descendant(
            of: find.byKey(const ValueKey('step-$detailStepId')),
            matching: find.byType(Text))
        .first);
    await tester.pumpAndSettle();
    expect(find.text('AI-genererad detalj'), findsOneWidget);
    expect(engine.jsonTurns, hasLength(1));
  });

  testWidgets('no analyzer: Swedish notice, the step stays usable',
      (tester) async {
    await pumpDetailApp(tester, db: openGuideDatabase(), guide: guide);
    await openDetailStep(tester);
    await tapText(tester, find.text('Visa detaljsteg (AI)'));
    expect(find.byKey(const ValueKey('detail-notice')), findsOneWidget);
    expect(find.byKey(const ValueKey('mark-done')), findsOneWidget);
  });

  testWidgets('empty result says "Inga detaljsteg i källorna"',
      (tester) async {
    final engine = ScriptedEngine(jsonReplies: ['{"steps":[]}']);
    await pumpDetailApp(tester,
        db: openGuideDatabase(),
        guide: guide,
        analyzer: detailAnalyzer(guide, engine));
    await openDetailStep(tester);
    await tapText(tester, find.text('Visa detaljsteg (AI)'));
    expect(find.text('Inga detaljsteg i källorna'), findsOneWidget);
  });

  testWidgets('error shows the Swedish message and "Försök igen" retries',
      (tester) async {
    var calls = 0;
    final engine = ScriptedEngine(onJsonTurn: (_) {
      if (calls++ == 0) throw const AiException(AiErrorKind.noConnection);
      return detailJson(guide);
    });
    await pumpDetailApp(tester,
        db: openGuideDatabase(),
        guide: guide,
        analyzer: detailAnalyzer(guide, engine));
    await openDetailStep(tester);
    await tapText(tester, find.text('Visa detaljsteg (AI)'));
    expect(find.text('Ingen internetanslutning.'), findsOneWidget);
    await tapText(tester, find.text('Försök igen'));
    expect(find.text('AI-genererad detalj'), findsOneWidget);
  });

  testWidgets('2.2b shows each source chip once, under "Källor"',
      (tester) async {
    await pumpDetailApp(tester, db: openGuideDatabase(), guide: guide);
    final phase = find.byKey(const ValueKey('phase-sr15.fas.dorrar'));
    await tester.ensureVisible(phase);
    await tester.tap(phase);
    await tester.pumpAndSettle();
    await tester.tap(find
        .descendant(
            of: find.byKey(const ValueKey('step-sr15.dorrar.losa-delar')),
            matching: find.byType(Text))
        .first);
    await tester.pumpAndSettle();
    final chips = find.byType(ActionChip);
    final labels = [
      for (final c in tester.widgetList<ActionChip>(chips))
        (c.label as Text).data,
    ];
    expect(labels.toSet().length, labels.length);
  });
}
