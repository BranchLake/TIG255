import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shelter/ai/analyzer.dart';
import 'package:shelter/ui/ask/answer_view.dart';
import 'package:shelter/ui/ask/ask_page.dart';

import 'ask_test_support.dart';

void main() {
  testWidgets('answered: quotes, paragraphs, chips, label and stamp',
      (tester) async {
    final fake = FakeAnalyzer((_) async => answered());
    await pumpAsk(tester, fake);
    await ask(tester);
    expect(find.text('Vad ska finnas?'), findsOneWidget);
    expect(find.text('”Grundutrustningen ska finnas på plats.”'), findsOneWidget);
    expect(find.text(AnswerTexts.plainLanguageLabel), findsOneWidget);
    expect(find.text('Ni behöver grundutrustning.'), findsOneWidget);
    expect(find.text('Källa: SR 15 · 7:41'), findsWidgets);
    expect(find.text('Biblioteksversion $version'), findsOneWidget);
    expect(find.text('AI-genererat svar'), findsOneWidget);
    expect(fake.requests.single.thinkingLevel, ThinkingLevel.snabb);
  });

  testWidgets('tapping a citation opens the verbatim passage', (tester) async {
    await pumpAsk(tester, FakeAnalyzer((_) async => answered()));
    await ask(tester);
    await tester.tap(find.text('Källa: SR 15 · 7:41').first);
    await tester.pumpAndSettle();
    expect(find.text('Citat ur källan, ordagrant'), findsOneWidget);
  });

  testWidgets('conflict shows both passages', (tester) async {
    final conflict = SourceConflict(
      first: passage(text: 'Text ett.'),
      second: passage(id: 'SR15:7:42', number: '7:42', text: 'Text två.'),
    );
    await pumpAsk(
        tester, FakeAnalyzer((_) async => answered(conflict: conflict)));
    await ask(tester);
    expect(find.text('Källorna säger olika'), findsOneWidget);
    expect(find.text('”Text ett.”'), findsOneWidget);
    expect(find.text('”Text två.”'), findsOneWidget);
  });

  testWidgets('nothing found does not guess', (tester) async {
    await pumpAsk(tester,
        FakeAnalyzer((_) async => plain(AnswerStatus.nothingFound)));
    await ask(tester);
    expect(find.text('Hittade inget i källorna'), findsOneWidget);
    expect(find.text(AskTexts.nothingFoundHint), findsOneWidget);
    expect(find.text('Biblioteksversion $version'), findsOneWidget);
  });

  testWidgets('off topic', (tester) async {
    await pumpAsk(
        tester, FakeAnalyzer((_) async => plain(AnswerStatus.offTopic)));
    await ask(tester);
    expect(find.text('Det kan jag inte svara på här'), findsOneWidget);
    expect(find.text(AskTexts.offTopicHint), findsOneWidget);
  });

  testWidgets('refused structural points to the sources', (tester) async {
    final a = AgentAnswer(
      status: AnswerStatus.refusedStructural,
      notices: const [AnswerTexts.structuralReferral],
      quotes: [AnswerQuote('Citat.', passage())],
      libraryVersion: version,
    );
    await pumpAsk(tester, FakeAnalyzer((_) async => a));
    await ask(tester, 'Kan jag ta bort väggen?');
    expect(find.text(AnswerTexts.structuralReferral), findsOneWidget);
    expect(find.text(AskTexts.refusedSources), findsOneWidget);
    expect(find.text('Källa: SR 15 · 7:41'), findsOneWidget);
  });

  testWidgets('shows loading, and Grundlig is passed on', (tester) async {
    final c = Completer<AgentAnswer>();
    final fake = FakeAnalyzer((_) => c.future);
    await pumpAsk(tester, fake);
    await tester.tap(find.text('Grundlig'));
    await tester.pump();
    await tester.enterText(find.byType(TextField), 'Fråga');
    await tester.tap(find.byTooltip('Skicka'));
    await tester.pump();
    expect(find.text(AskPage.loadingGrundlig), findsOneWidget);
    expect(fake.requests.single.thinkingLevel, ThinkingLevel.grundlig);
    c.complete(answered());
    await tester.pumpAndSettle();
    expect(find.text(AskPage.loadingGrundlig), findsNothing);
  });

  testWidgets('error shows the Swedish message and retries', (tester) async {
    var fail = true;
    final fake = FakeAnalyzer((_) async {
      if (fail) throw const AiException(AiErrorKind.noConnection);
      return answered();
    });
    await pumpAsk(tester, fake);
    await ask(tester);
    expect(find.text('Ingen internetanslutning.'), findsOneWidget);
    fail = false;
    await tester.tap(find.text('Försök igen'));
    await tester.pumpAndSettle();
    expect(find.text('Ingen internetanslutning.'), findsNothing);
    expect(find.text('Ni behöver grundutrustning.'), findsOneWidget);
    expect(fake.requests, hasLength(2));
  });

  testWidgets('second question carries the history', (tester) async {
    final fake = FakeAnalyzer((_) async => answered());
    await pumpAsk(tester, fake);
    await ask(tester, 'Första');
    await ask(tester, 'Andra');
    expect(fake.requests.last.history.map((t) => t.role),
        [ChatRole.user, ChatRole.assistant]);
    expect(fake.requests.last.history.first.text, 'Första');
  });

  testWidgets('no analyzer: notice, input disabled, nothing sent',
      (tester) async {
    await pumpAsk(tester, null);
    expect(find.text(AskPage.unavailableNotice), findsOneWidget);
    final send = tester.widget<IconButton>(find.byType(IconButton).last);
    expect(send.onPressed, isNull);
  });

  testWidgets('unavailable analyzer shows its reason', (tester) async {
    await pumpAsk(
      tester,
      FakeAnalyzer((_) async => answered(),
          available: const EngineAvailability.unavailable('Ingen nyckel.')),
    );
    expect(find.text('Ingen nyckel.'), findsOneWidget);
  });

  for (final scale in [1.0, 1.3]) {
    testWidgets('fits 360 dp at text scale $scale', (tester) async {
      final conflict = SourceConflict(
        first: passage(text: 'Text ett som är ganska lång och bryts.'),
        second: passage(id: 'SR15:7:42', number: '7:42', text: 'Text två.'),
      );
      await pumpAsk(
        tester,
        FakeAnalyzer((_) async => answered(conflict: conflict)),
        textScale: scale,
        size: const Size(360 * 2.625, 800 * 2.625),
      );
      await ask(tester);
      expect(tester.takeException(), isNull);
    });
  }
}
