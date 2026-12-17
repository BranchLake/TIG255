import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:material_ui/material_ui.dart';
import 'package:shelter/ai/analyzer.dart';
import 'package:shelter/ai/idea_mode_settings.dart';
import 'package:shelter/ui/ask/answer_view.dart';
import 'package:shelter/ui/ask/ask_page.dart';
import 'package:shelter/equipment/equipment_pickers.dart';

import '../../ai/idea_mode_settings_test.dart' show MemoryStore;
import 'ask_test_support.dart';

class _PhotoPickers extends Fake implements EquipmentPickers {
  _PhotoPickers(this.bytes);
  final Uint8List bytes;

  @override
  Future<Uint8List?> pickPhoto(PhotoSource source) async => bytes;
}

void main() {
  late MemoryStore ideaStore;
  setUp(() {
    ideaStore = MemoryStore();
    IdeaModeSettings.instance = IdeaModeSettings(store: ideaStore);
  });

  testWidgets('Idéläge: off by default; on shows the banner, is sent and '
      'saved', (tester) async {
    final fake = FakeAnalyzer((_) async => plain(AnswerStatus.nothingFound));
    await pumpAsk(tester, fake);
    expect(find.text(AskPage.ideaModeLabel), findsOneWidget);
    expect(find.byKey(const ValueKey('idea-mode-on')), findsNothing);
    await ask(tester);
    expect(fake.requests.last.ideaMode, isFalse);

    await tester.tap(find.byKey(const ValueKey('idea-mode')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('idea-mode-on')), findsOneWidget);
    expect(find.text(AskPage.ideaModeOn), findsOneWidget);
    expect(ideaStore.value, isTrue);
    await ask(tester, 'Packningen läcker, vad gör vi?');
    expect(fake.requests.last.ideaMode, isTrue);
  });

  testWidgets('Idéläge: a saved choice is on when the page opens',
      (tester) async {
    ideaStore.value = true;
    await pumpAsk(tester, FakeAnalyzer((_) async => answered()));
    expect(find.byKey(const ValueKey('idea-mode-on')), findsOneWidget);
  });

  testWidgets('ideas are a separate, labelled section after the sources',
      (tester) async {
    final a = AgentAnswer(
      status: AnswerStatus.answered,
      paragraphs: [
        AnswerParagraph('Ni behöver grundutrustning.', [passage()]),
      ],
      ideas: const ['Fukta en tygbit och tryck in den i glipan.'],
      libraryVersion: version,
    );
    await pumpAsk(tester, FakeAnalyzer((_) async => a));
    await ask(tester);
    final box = find.byKey(const ValueKey('ai-ideas'));
    expect(box, findsOneWidget);
    for (final t in [
      AnswerTexts.ideasHeading,
      AnswerTexts.ideasCaveat,
      '• Fukta en tygbit och tryck in den i glipan.',
    ]) {
      expect(find.descendant(of: box, matching: find.text(t)), findsOneWidget);
    }
    expect(find.byKey(const ValueKey('own-thoughts')), findsNothing);
    expect(
      tester.getTopLeft(find.text('Ni behöver grundutrustning.')).dy,
      lessThan(tester.getTopLeft(box).dy),
    );
  });

  Future<void> openSources(WidgetTester tester) async {
    await tester.tap(find.text('Källor: SR 15'));
    await tester.pumpAndSettle();
  }

  testWidgets('answered: the reply first; quotes and chips under Källor',
      (tester) async {
    final fake = FakeAnalyzer((_) async => answered());
    await pumpAsk(tester, fake);
    await ask(tester);
    final turns = find.byKey(const ValueKey('ask-turns'));
    expect(
      find.descendant(of: turns, matching: find.text('Vad ska finnas?')),
      findsOneWidget,
    );
    // The bar above the chat names the conversation after the question.
    expect(
      tester
          .widget<Text>(find.byKey(const ValueKey('ask-conversation-title')))
          .data,
      'Vad ska finnas?',
    );
    expect(find.text('Ni behöver grundutrustning.'), findsOneWidget);
    expect(find.text('”Grundutrustningen ska finnas på plats.”'), findsNothing);
    expect(find.textContaining('Källa: '), findsNothing);
    await openSources(tester);
    expect(find.text('”Grundutrustningen ska finnas på plats.”'), findsOneWidget);
    expect(find.text('Källa: SR 15 · 7:41'), findsWidgets);
    expect(find.text('Biblioteksversion $version'), findsOneWidget);
    expect(find.text('AI-genererat svar'), findsOneWidget);
    expect(fake.requests.single.thinkingLevel, ThinkingLevel.snabb);
  });

  testWidgets('tapping a citation opens the verbatim passage', (tester) async {
    await pumpAsk(tester, FakeAnalyzer((_) async => answered()));
    await ask(tester);
    await openSources(tester);
    await tester.tap(find.text('Källa: SR 15 · 7:41').first);
    await tester.pumpAndSettle();
    expect(find.text('Citat ur källan, ordagrant'), findsOneWidget);
  });

  testWidgets('conflict shows both passages', (tester) async {
    final conflict = SourceConflict(
      first: passage(text: 'Text ett.'),
      second: passage(
        id: 'SR15:7:42',
        number: '7:42',
        text: 'Text två. ${'Lång källtext. ' * 60}',
      ),
      description: 'De anger olika ordning.',
    );
    await pumpAsk(
        tester, FakeAnalyzer((_) async => answered(conflict: conflict)));
    await ask(tester);
    expect(find.text('Källorna säger olika'), findsOneWidget);
    expect(find.textContaining('De anger olika ordning.'), findsOneWidget);
    expect(find.textContaining('Text två.'), findsNothing);
    await openSources(tester);
    expect(find.text('”Text ett.”'), findsOneWidget);
    // Shortened: the whole section is one tap away.
    final second = tester.widget<Text>(find.textContaining('Text två.'));
    expect(second.data!.length, lessThan(310));
  });

  testWidgets('steps are numbered, in order', (tester) async {
    final a = AgentAnswer(
      status: AnswerStatus.answered,
      paragraphs: [AnswerParagraph('Fyll kärlen med dricksvatten.', [passage()])],
      steps: [
        AnswerParagraph('Skölj kärlen.', [passage()]),
        AnswerParagraph('Fyll dem.', [passage()]),
      ],
      libraryVersion: version,
    );
    await pumpAsk(tester, FakeAnalyzer((_) async => a));
    await ask(tester);
    expect(find.text(AskTexts.stepsHeading), findsOneWidget);
    expect(find.text('1'), findsOneWidget);
    expect(find.text('2'), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('Skölj kärlen.')).dy,
      lessThan(tester.getTopLeft(find.text('Fyll dem.')).dy),
    );
  });

  testWidgets('a question back: photo button, a photo alone can be sent, and '
      'the AI gets the question as history', (tester) async {
    final photo = img.encodePng(img.Image(width: 4, height: 4));
    final fake = FakeAnalyzer(
      (r) async => r.history.isEmpty
          ? const AgentAnswer(
              status: AnswerStatus.needsInfo,
              followUp: AnswerTexts.askForModel,
              libraryVersion: version,
            )
          : answered(),
    );
    await pumpAsk(tester, fake, pickers: _PhotoPickers(photo));
    await ask(tester, 'Hur byter jag filtret?');
    expect(find.text(AnswerTexts.askForModel), findsOneWidget);
    expect(find.byKey(const ValueKey('answer-sources')), findsNothing);

    await tester.tap(find.byKey(const ValueKey('follow-up-photo')));
    await tester.pumpAndSettle();
    await tester.runAsync(() async {
      await tester.tap(find.text('Välj från galleriet'));
      await tester.pump(const Duration(seconds: 1));
      await Future<void>.delayed(const Duration(seconds: 1));
    });
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Skicka'));
    await tester.pumpAndSettle();
    final r = fake.requests.last;
    expect(r.question, AskPage.photoOnly);
    expect(r.photos, hasLength(1));
    expect(r.history.last.text, AnswerTexts.askForModel);
    // Only the latest turn offers the button.
    expect(find.byKey(const ValueKey('follow-up-photo')), findsNothing);
  });

  testWidgets('nothing found does not guess', (tester) async {
    await pumpAsk(tester,
        FakeAnalyzer((_) async => plain(AnswerStatus.nothingFound)));
    await ask(tester);
    expect(find.text('Hittade inget i källorna'), findsOneWidget);
    expect(find.text(AskTexts.nothingFoundHint), findsOneWidget);
    expect(find.text('Biblioteksversion $version'), findsOneWidget);
  });

  testWidgets('own thoughts are a separate, labelled section after the '
      'sourced answer', (tester) async {
    final a = AgentAnswer(
      status: AnswerStatus.answered,
      paragraphs: [
        AnswerParagraph('Ni behöver grundutrustning.', [passage()]),
      ],
      ownThoughts: const ['Gör en checklista för familjen.'],
      libraryVersion: version,
    );
    await pumpAsk(tester, FakeAnalyzer((_) async => a));
    await ask(tester);
    final box = find.byKey(const ValueKey('own-thoughts'));
    expect(box, findsOneWidget);
    for (final t in [
      AnswerTexts.ownThoughtsHeading,
      AnswerTexts.ownThoughtsCaveat,
      'Gör en checklista för familjen.',
    ]) {
      expect(
        find.descendant(of: box, matching: find.text(t)),
        findsOneWidget,
      );
    }
    // The sourced paragraph is not inside the own-thoughts box, and comes
    // before it.
    expect(
      find.descendant(
        of: box,
        matching: find.text('Ni behöver grundutrustning.'),
      ),
      findsNothing,
    );
    expect(
      tester.getTopLeft(find.text('Ni behöver grundutrustning.')).dy,
      lessThan(tester.getTopLeft(box).dy),
    );
  });

  testWidgets('nothing found, then own thoughts', (tester) async {
    final a = AgentAnswer(
      status: AnswerStatus.nothingFound,
      ownThoughts: const ['Fråga gärna fastighetsägaren.'],
      libraryVersion: version,
    );
    await pumpAsk(tester, FakeAnalyzer((_) async => a));
    await ask(tester);
    expect(find.text('Hittade inget i källorna'), findsOneWidget);
    expect(find.text(AskTexts.nothingFoundHint), findsNothing);
    expect(find.text(AskTexts.nothingFoundOwnHint), findsOneWidget);
    final box = find.byKey(const ValueKey('own-thoughts'));
    expect(
      tester.getTopLeft(find.text('Hittade inget i källorna')).dy,
      lessThan(tester.getTopLeft(box).dy),
    );
    expect(find.text('Fråga gärna fastighetsägaren.'), findsOneWidget);
  });

  testWidgets('no own thoughts: no own-thoughts section', (tester) async {
    await pumpAsk(tester, FakeAnalyzer((_) async => answered()));
    await ask(tester);
    expect(find.byKey(const ValueKey('own-thoughts')), findsNothing);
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
