import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shelter/main.dart';
import 'package:shelter/ui/guide/guide_page.dart';
import 'package:shelter/ui/guide/phase_page.dart';
import 'package:shelter/ui/guide/source_passage_page.dart';
import 'package:shelter/ui/guide/step_detail_page.dart';
import 'package:shelter/ui/state/guide_controller.dart';

import '../fake_model_installer.dart';
import 'guide_test_app.dart';

Future<void> tapVisible(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Finder phaseCard(String id) => find.byKey(ValueKey('phase-$id'));
Finder checkbox(String stepId) => find.byKey(ValueKey('check-$stepId'));

Future<String> countIn(WidgetTester tester, String phaseId) async {
  await tester.scrollUntilVisible(phaseCard(phaseId), 150,
      scrollable: find.byType(Scrollable).first);
  final texts = tester
      .widgetList<Text>(
          find.descendant(of: phaseCard(phaseId), matching: find.byType(Text)))
      .map((t) => t.data!)
      .toList();
  return texts.last;
}

Future<void> openPhase(WidgetTester tester, String phaseId) async {
  await tester.scrollUntilVisible(phaseCard(phaseId), 150,
      scrollable: find.byType(Scrollable).first);
  await tapVisible(tester, phaseCard(phaseId));
}

/// Opens 2.2b by tapping the step's title on its card.
Future<void> openStep(WidgetTester tester, String stepId) => tapVisible(
    tester,
    find.descendant(
        of: find.byKey(ValueKey('step-$stepId')),
        matching: find.byType(Text)).first);

void main() {
  late GuideContent guide;
  setUp(() => guide = loadRealGuide());

  testWidgets('2.1 shows the profile line, global notes and every phase '
      'with "X av Y"', (tester) async {
    final db = openGuideDatabase();
    db.progress.markDone('sr15.tomning');
    db.progress.markDone('sr15.fredsinredning');
    db.progress.markDone('sr15.luftsluss');
    // Not a step in the list: must not count.
    db.progress.markDone('okänt.steg');
    await pumpGuideApp(tester, database: db, guide: guide);

    expect(find.text('Källaren, Storgatan 4 · Byggår 1972'), findsOneWidget);
    expect(
        find.text('Följ skyddsrummets iordningställanderitning om den finns.'),
        findsOneWidget);
    expect(find.text('Rensa och tillträde'), findsOneWidget);
    expect(await countIn(tester, 'sr15.fas.rensa'), '2 av 3');
    expect(await countIn(tester, 'sr15.fas.dorrar'), '1 av 5');
    expect(await countIn(tester, 'sr15.fas.ventilation'), '0 av 4');
    expect(await countIn(tester, 'sr15.fas.ovrigt'), '0 av 3');
    expect(await countIn(tester, 'sr15.fas.vatten'), '0 av 3');
    // Notes never have a checkbox.
    expect(find.byType(Checkbox), findsNothing);
  });

  testWidgets('2.2 lists the steps in order; phase notes have no checkbox',
      (tester) async {
    await pumpGuideApp(tester, database: openGuideDatabase(), guide: guide);
    await openPhase(tester, 'sr15.fas.ventilation');

    expect(find.text('Ventilation och filter'), findsOneWidget);
    expect(find.text('0 av 4 klara'), findsOneWidget);
    expect(find.text('Skyddsrummet behöver bli tätt för att övertryck ska '
        'uppnås.'), findsOneWidget);
    // One checkbox per step, none for the note.
    expect(find.byType(Checkbox), findsNWidgets(4));
    final titles = guide.steps.stepsIn('sr15.fas.ventilation');
    final y = [
      for (final s in titles) tester.getTopLeft(find.text(s.title)).dy,
    ];
    expect(y, [...y]..sort());
  });

  testWidgets('ticking in 2.2 updates 2.1 and 2.2b and survives a rebuild',
      (tester) async {
    final db = openGuideDatabase();
    await pumpGuideApp(tester, database: db, guide: guide);
    await openPhase(tester, 'sr15.fas.rensa');
    await tapVisible(tester, checkbox('sr15.tomning'));

    expect(db.progress.isDone('sr15.tomning'), isTrue);
    expect(find.text('1 av 3 klara'), findsOneWidget);
    final title = tester.widget<Text>(find.text(
        'Töm skyddsrummet på det som hör till fredsanvändningen'));
    expect(title.style?.decoration, TextDecoration.lineThrough);

    // 2.2b shows it ticked.
    await openStep(tester, 'sr15.tomning');
    expect(find.byType(StepDetailPage), findsOneWidget);
    expect(
        tester
            .widget<CheckboxListTile>(find.byKey(const ValueKey('mark-done')))
            .value,
        isTrue);
    await goBack(tester);
    await goBack(tester);
    expect(await countIn(tester, 'sr15.fas.rensa'), '1 av 3');

    // A new app on the same database (a restart).
    await tester.pumpWidget(const SizedBox());
    await pumpGuideApp(tester, database: db, guide: guide);
    expect(await countIn(tester, 'sr15.fas.rensa'), '1 av 3');
  });

  testWidgets('unticking in 2.2b updates 2.2 and the database',
      (tester) async {
    final db = openGuideDatabase();
    db.progress.markDone('sr15.vattenkarl');
    await pumpGuideApp(tester, database: db, guide: guide);
    await openPhase(tester, 'sr15.fas.vatten');
    expect(find.text('1 av 3 klara'), findsOneWidget);

    await openStep(tester, 'sr15.vattenkarl');
    await tapVisible(tester, find.text(StepDetailPage.markDoneLabel));
    expect(db.progress.isDone('sr15.vattenkarl'), isFalse);
    await goBack(tester);
    expect(find.text('0 av 3 klara'), findsOneWidget);
    expect(tester.widget<Checkbox>(checkbox('sr15.vattenkarl')).value, isFalse);
  });

  testWidgets('2.2 rows show only number and title; details are in 2.2b',
      (tester) async {
    await pumpGuideApp(tester, database: openGuideDatabase(), guide: guide);
    await openPhase(tester, 'sr15.fas.dorrar');

    expect(find.text(PhasePage.stepsHint), findsOneWidget);
    for (final (i, s) in guide.steps.stepsIn('sr15.fas.dorrar').indexed) {
      final texts = tester
          .widgetList<Text>(find.descendant(
              of: find.byKey(ValueKey('step-${s.id}')),
              matching: find.byType(Text)))
          .map((t) => t.data)
          .toList();
      expect(texts, ['${i + 1}.', s.title]);
    }

    await openStep(tester, 'sr15.luftsluss');
    expect(find.text('Gör först: Ta fram inbyggda skyddsrumsdörrar'),
        findsOneWidget);
    expect(find.text('Gäller när luftslussen är monterbar.'), findsOneWidget);
    expect(find.textContaining('Källa: '), findsNWidgets(3));
  });

  testWidgets('"Gör först" never locks, and goes away when done',
      (tester) async {
    final db = openGuideDatabase();
    await pumpGuideApp(tester, database: db, guide: guide);
    await openPhase(tester, 'sr15.fas.dorrar');

    const hint = 'Gör först: Ta fram inbyggda skyddsrumsdörrar';
    // The dependent step can be ticked before its dependency.
    final dependent = checkbox('sr15.luftsluss');
    expect(tester.widget<Checkbox>(dependent).onChanged, isNotNull);
    await tapVisible(tester, dependent);
    expect(db.progress.isDone('sr15.luftsluss'), isTrue);
    await openStep(tester, 'sr15.luftsluss');
    expect(find.text(hint), findsOneWidget);
    await goBack(tester);

    await tapVisible(tester, checkbox('sr15.dorrar.ta-fram'));
    await openStep(tester, 'sr15.luftsluss');
    expect(find.text(hint), findsNothing);
  });

  testWidgets('the source chip opens the verbatim passage', (tester) async {
    await pumpGuideApp(tester, database: openGuideDatabase(), guide: guide);
    await openPhase(tester, 'sr15.fas.rensa');
    await openStep(tester, 'sr15.fredsinredning');
    // 2.2b lists every source.
    expect(find.text('Källa: MCF0197 · s. 14'), findsOneWidget);
    expect(find.text('Källa: SR 15 · 7:31'), findsOneWidget);
    await tapVisible(tester, find.text('Källa: SR 15 · 7:41'));

    expect(find.byType(SourcePassagePage), findsOneWidget);
    expect(find.text('Skyddsrum SR 15 – Handbok'), findsOneWidget);
    expect(find.text('7:41 Grundutrustning'), findsOneWidget);
    expect(find.text('s. 105–107'), findsOneWidget);
    expect(find.text('Biblioteksversion 2026.12.1'), findsOneWidget);
    expect(find.text(SourcePassagePage.quoteLabel), findsOneWidget);
    final first = guide.library.chunksOf('SR15:7:41').first.text;
    expect(find.text(first), findsOneWidget);
    expect(find.byType(SelectionArea), findsOneWidget);
  });

  testWidgets('a note chip on 2.1 opens its passage', (tester) async {
    await pumpGuideApp(tester, database: openGuideDatabase(), guide: guide);
    await tapVisible(tester, find.text('Källa: MCF0197 · s. 15').first);
    final section = guide.library.section('MCF0197:iordningstallande:ritning')!;
    expect(find.text(section.text), findsOneWidget);
    expect(find.text('s. 15'), findsOneWidget);
  });

  testWidgets('2.2b shows the first library figure', (tester) async {
    await pumpGuideApp(tester, database: openGuideDatabase(), guide: guide);
    await openPhase(tester, 'sr15.fas.dorrar');
    await openStep(tester, 'sr15.dorrar.ta-fram');
    expect(find.text('Ta fram inbyggda skyddsrumsdörrar'), findsOneWidget);
    expect(find.text('Biblioteksbild SK 16 fig. 03.1a'), findsOneWidget);
    expect(find.byType(Image), findsOneWidget);
  });

  testWidgets('the whole edition can be ticked', (tester) async {
    final db = openGuideDatabase();
    await pumpGuideApp(tester, database: db, guide: guide);
    for (final phase in guide.steps.phases) {
      await openPhase(tester, phase.id);
      for (final step in guide.steps.stepsIn(phase.id)) {
        await tapVisible(tester, checkbox(step.id));
      }
      await goBack(tester);
    }
    for (final phase in guide.steps.phases) {
      final n = guide.steps.stepsIn(phase.id).length;
      expect(await countIn(tester, phase.id), '$n av $n');
    }
    expect(db.progress.asMap().keys.toSet(),
        {for (final s in guide.steps.steps) s.id});
    expect(guide.steps.steps, hasLength(18));
  });

  group('"Ingen AI" banner', () {
    testWidgets('shown when the chip says Ingen AI', (tester) async {
      await pumpGuideApp(tester, database: openGuideDatabase(), guide: guide);
      await openPhase(tester, 'sr15.fas.rensa');
      expect(find.text(PhasePage.noAiBanner), findsOneWidget);
    });

    testWidgets('hidden when the model is on the phone', (tester) async {
      await pumpGuideApp(tester,
          database: openGuideDatabase(),
          guide: guide,
          installer: FakeModelInstaller(installed: true));
      await openPhase(tester, 'sr15.fas.rensa');
      expect(find.bySemanticsLabel('AI-läge: AI på telefonen'),
          findsOneWidget);
      expect(find.text(PhasePage.noAiBanner), findsNothing);
      // The guide is the same without AI: steps and checkboxes.
      expect(find.byType(Checkbox), findsNWidgets(3));
    });
  });

  group('library failure', () {
    testWidgets('Guide shows a Swedish error and Mer shows "–"',
        (tester) async {
      await pumpGuideApp(tester, database: openGuideDatabase());
      expect(find.text(GuidePage.libraryErrorTitle), findsOneWidget);
      expect(find.text('Källaren, Storgatan 4 · Byggår 1972'), findsOneWidget);
      await tester.tap(find.descendant(
          of: find.byType(NavigationBar), matching: find.text('Mer')));
      await tester.pumpAndSettle();
      expect(find.text('–'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    Future<void> openMer(WidgetTester tester) async {
      await tester.tap(find.descendant(
          of: find.byType(NavigationBar), matching: find.text('Mer')));
      await tester.pumpAndSettle();
    }

    testWidgets('createApp still starts when the library fails',
        (tester) async {
      final app = await createApp(
        openDefault: () async => openGuideDatabase(),
        installer: FakeModelInstaller(),
        openLibrary: () async => throw Exception('corrupt'),
      );
      await tester.pumpWidget(app);
      await tester.pumpAndSettle();
      expect(find.text(GuidePage.libraryErrorTitle), findsOneWidget);
      expect(find.textContaining('Exception'), findsNothing);
      await openMer(tester);
      expect(find.text('–'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('createApp loads the guide and passes the library version',
        (tester) async {
      final app = await createApp(
        openDefault: () async => openGuideDatabase(),
        installer: FakeModelInstaller(),
        openLibrary: () async => guide.library,
        loadSteps: () async => guide.steps,
      );
      await tester.pumpWidget(app);
      await tester.pumpAndSettle();
      // The guide opens with a tall hero; scroll to the first phase.
      await tester.scrollUntilVisible(find.text('Rensa och tillträde'), 200,
          scrollable: find.byType(Scrollable).first);
      expect(find.text('Rensa och tillträde'), findsOneWidget);
      await openMer(tester);
      expect(find.text('2026.12.1'), findsOneWidget);
    });

    testWidgets('while loading, the guide says so and nothing crashes',
        (tester) async {
      final pending = Completer<GuideContent?>();
      await tester.pumpWidget(ShelterApp(
        database: openGuideDatabase(),
        installer: FakeModelInstaller(),
        loadingGuide: pending.future,
      ));
      await tester.pumpAndSettle();
      expect(find.text(GuidePage.loadingTitle), findsOneWidget);
      pending.complete(guide);
      await tester.pumpAndSettle();
      expect(find.text(GuidePage.loadingTitle), findsNothing);
      await tester.scrollUntilVisible(find.text('Rensa och tillträde'), 200,
          scrollable: find.byType(Scrollable).first);
      expect(find.text('Rensa och tillträde'), findsOneWidget);
    });
  });
}
