import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shelter/ai/analyzer.dart';
import 'package:shelter/ai/idea_mode_settings.dart';
import 'package:shelter/main.dart';
import 'package:shelter/storage/storage.dart';
import 'package:shelter/ui/ask/ask_page.dart';
import 'package:shelter/ui/ask/chat_history.dart';
import 'package:shelter/ui/ask/chat_history_page.dart';

import '../../ai/idea_mode_settings_test.dart' show MemoryStore;
import '../fake_model_installer.dart';
import '../guide/guide_test_app.dart';
import 'ask_test_support.dart';

/// An answer with every part filled in.
AgentAnswer fullAnswer() => AgentAnswer(
  status: AnswerStatus.answered,
  quotes: [AnswerQuote('Grundutrustningen ska finnas på plats.', passage())],
  explanationLabel: AnswerTexts.plainLanguageLabel,
  paragraphs: [
    AnswerParagraph('Ni behöver grundutrustning.', [
      passage(),
      passage(id: 'SR15:7:42', number: '7:42', text: 'Vattenkärl.'),
    ]),
  ],
  conflict: SourceConflict(
    first: passage(text: 'Text ett.'),
    second: Passage(
      chunkId: 'MCF:web#1',
      sectionId: 'MCF:web',
      sectionTitle: 'Webbsida',
      sourceId: 'MCF',
      sourceTitle: 'MCF',
      page: '0',
      pageIndex: 0,
      text: 'Text två.',
      libraryVersion: version,
    ),
    description: 'Källorna säger olika.',
  ),
  notices: const [AnswerTexts.conflict],
  ownThoughts: const ['Gör en checklista.'],
  ideas: const ['Fukta en tygbit.'],
  libraryVersion: version,
  searchesUsed: 3,
  searchCap: 10,
  droppedClaims: 1,
);

void main() {
  setUp(
    () => IdeaModeSettings.instance = IdeaModeSettings(store: MemoryStore()),
  );

  group('AgentAnswer JSON', () {
    test('round-trips every part, citations included', () {
      final a = fullAnswer();
      final json = jsonDecode(jsonEncode(a.toJson())) as Map<String, Object?>;
      final b = AgentAnswer.fromJson(json);
      expect(jsonEncode(b.toJson()), jsonEncode(a.toJson()));
      expect(b.text, a.text);
      expect(b.status, AnswerStatus.answered);
      expect(b.ownThoughts, ['Gör en checklista.']);
      expect(b.ideas, ['Fukta en tygbit.']);
      expect(b.explanationLabel, AnswerTexts.plainLanguageLabel);
      expect([for (final p in b.sources) p.chunkId],
          [for (final p in a.sources) p.chunkId]);
      expect(b.paragraphs.single.citations.last.sectionNumber, '7:42');
      expect(b.conflict!.second.sectionNumber, isNull);
      expect(b.conflict!.second.hasPage, isFalse);
      expect(b.conflict!.description, 'Källorna säger olika.');
      expect(b.searchesUsed, 3);
      expect(b.searchCap, 10);
      expect(b.droppedClaims, 1);
      expect(b.libraryVersion, version);
    });

    test('every status round-trips', () {
      for (final s in AnswerStatus.values) {
        final a = AgentAnswer(status: s, libraryVersion: version);
        expect(AgentAnswer.fromJson(a.toJson()).text, a.text);
      }
    });

    test('a broken record is a FormatException', () {
      expect(() => AgentAnswer.fromJson({'status': 'nej'}),
          throwsFormatException);
      expect(() => AgentAnswer.fromJson({}), throwsFormatException);
    });
  });

  group('ChatHistory', () {
    late Directory dir;
    late ShelterDatabase db;
    late ChatHistory history;

    setUp(() {
      dir = Directory.systemTemp.createTempSync('shelter_chat_photos');
      db = ShelterDatabase.openInMemory();
      history = ChatHistory(db.chats, photoDirectory: () async => dir);
    });

    tearDown(() {
      db.close();
      if (dir.existsSync()) dir.deleteSync(recursive: true);
    });

    test('saves turns with photo copies and deletes them again', () async {
      final id = await history.saveTurn(
        conversationId: null,
        question: '  Vad ska finnas i skyddsrummet?  ',
        answer: fullAnswer(),
        ideaMode: true,
        thinkingLevel: 'grundlig',
        engine: 'online',
        photos: [Uint8List.fromList([1, 2, 3])],
      );
      final again = await history.saveTurn(
        conversationId: id,
        question: 'Och vatten?',
        answer: plain(AnswerStatus.nothingFound),
        ideaMode: false,
        thinkingLevel: 'snabb',
      );
      expect(again, id);
      final c = history.get(id)!;
      expect(c.title, 'Vad ska finnas i skyddsrummet?');
      expect(c.turnCount, 2);
      expect(c.preview, AnswerTexts.nothingFound);

      final turns = history.turns(id);
      expect(turns.first.ideaMode, isTrue);
      expect(turns.first.thinkingLevel, 'grundlig');
      expect(turns.first.engine, 'online');
      expect(turns.first.answer.text, fullAnswer().text);
      final photo = File(turns.first.photoPaths.single);
      expect(photo.readAsBytesSync(), [1, 2, 3]);
      expect(photo.path, startsWith(dir.path));

      history.delete(id);
      expect(history.list(), isEmpty);
      expect(photo.existsSync(), isFalse);
    });

    test('delete all removes every photo copy', () async {
      for (var i = 0; i < 2; i++) {
        await history.saveTurn(
          conversationId: null,
          question: 'Fråga $i',
          answer: answered(),
          ideaMode: false,
          thinkingLevel: 'snabb',
          photos: [Uint8List.fromList([i])],
        );
      }
      expect(dir.listSync(), hasLength(2));
      history.deleteAll();
      expect(history.list(), isEmpty);
      expect(dir.listSync(), isEmpty);
    });

    test('dates are Swedish', () {
      final now = DateTime(2026, 12, 16, 18);
      expect(formatChatDate(DateTime(2026, 12, 16, 9, 5), now: now),
          'I dag 09:05');
      expect(formatChatDate(DateTime(2026, 12, 15, 23, 59), now: now),
          'I går 23:59');
      expect(formatChatDate(DateTime(2026, 3, 3, 14, 5), now: now),
          '3 mars 14:05');
      expect(formatChatDate(DateTime(2025, 12, 3, 14, 5), now: now),
          '3 dec. 2025');
    });
  });

  group('Fråga with history', () {
    late String path;

    setUp(() {
      final dir = Directory.systemTemp.createTempSync('shelter_chat_ui');
      addTearDown(() => dir.deleteSync(recursive: true));
      path = '${dir.path}/${ShelterDatabase.fileName}';
    });

    /// One app start: a new database instance on the same file.
    Future<ShelterDatabase> start(
      WidgetTester tester,
      Analyzer analyzer,
    ) async {
      final db = ShelterDatabase.openFile(path);
      addTearDown(db.close);
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.625;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        ShelterApp(
          database: db,
          installer: FakeModelInstaller(),
          guide: loadRealGuide(),
          analyzer: analyzer,
          home: ChatHistoryScope(
            store: db.chats,
            child: const Scaffold(body: AskPage()),
          ),
        ),
      );
      await tester.pumpAndSettle();
      return db;
    }

    Future<void> stop(WidgetTester tester) async {
      await tester.pumpWidget(const SizedBox());
    }

    Future<void> openHistory(WidgetTester tester) async {
      await tester.tap(find.byTooltip(AskPage.historyTooltip));
      await tester.pumpAndSettle();
    }

    Future<void> menu(WidgetTester tester, String title, String action) async {
      await tester.tap(find.descendant(
        of: find.widgetWithText(ListTile, title),
        matching: find.byTooltip(ChatHistoryPage.menuTooltip),
      ));
      await tester.pumpAndSettle();
      await tester.tap(find.text(action).last);
      await tester.pumpAndSettle();
    }

    List<String> titles(ShelterDatabase db) =>
        [for (final c in db.chats.list()) c.title];

    testWidgets('restores the latest conversation after a fresh start',
        (tester) async {
      final fake = FakeAnalyzer((_) async => answered());
      var db = await start(tester, fake);
      await ask(tester, 'Vad ska finnas i skyddsrummet?');
      expect(db.chats.list().single.turnCount, 1);
      await stop(tester);
      db.close();

      db = await start(tester, fake);
      expect(find.text('Vad ska finnas i skyddsrummet?'), findsWidgets);
      expect(find.text('Ni behöver grundutrustning.'), findsOneWidget);
      expect(find.text('Källor: SR 15'), findsOneWidget);

      // Citations still open the verbatim passage.
      await tester.tap(find.text('Källor: SR 15').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Källa: SR 15 · 7:41').first);
      await tester.pumpAndSettle();
      expect(find.text('Citat ur källan, ordagrant'), findsOneWidget);
      await goBack(tester);

      // Continuing adds to the same conversation, with its history.
      await ask(tester, 'Och vatten?');
      expect(db.chats.list().single.turnCount, 2);
      expect(fake.requests.last.history, hasLength(2));
    });

    testWidgets('Ny konversation, then open the old one from Historik',
        (tester) async {
      final fake = FakeAnalyzer((_) async => answered());
      final db = await start(tester, fake);
      await ask(tester, 'Första frågan');
      await tester.tap(find.byTooltip(AskPage.newConversation));
      await tester.pumpAndSettle();
      expect(find.text('Första frågan'), findsNothing);
      expect(find.text(AskPage.newConversation), findsOneWidget);
      await ask(tester, 'Andra frågan');
      expect(titles(db), ['Andra frågan', 'Första frågan']);
      expect(fake.requests.last.history, isEmpty);

      await openHistory(tester);
      expect(find.text(ChatHistoryPage.title), findsOneWidget);
      await tester.tap(find.text('Första frågan'));
      await tester.pumpAndSettle();
      expect(find.text('Andra frågan'), findsNothing);
      expect(find.text('Första frågan'), findsWidgets);
      expect(find.text('Ni behöver grundutrustning.'), findsOneWidget);
    });

    testWidgets('pin, rename, delete and delete all', (tester) async {
      final db = await start(tester, FakeAnalyzer((_) async => answered()));
      for (final q in ['A-fråga', 'B-fråga', 'C-fråga']) {
        await ask(tester, q);
        await tester.tap(find.byTooltip(AskPage.newConversation));
        await tester.pumpAndSettle();
      }
      await openHistory(tester);
      expect(find.text(ChatHistoryPage.pinnedHeading), findsNothing);

      await menu(tester, 'A-fråga', ChatHistoryPage.pin);
      expect(db.chats.list().first.title, 'A-fråga');
      expect(db.chats.list().first.pinned, isTrue);
      expect(find.text(ChatHistoryPage.pinnedHeading), findsOneWidget);
      expect(find.text(ChatHistoryPage.otherHeading), findsOneWidget);
      expect(
        tester.getTopLeft(find.text('A-fråga')).dy,
        lessThan(tester.getTopLeft(find.text('C-fråga')).dy),
      );

      await menu(tester, 'B-fråga', ChatHistoryPage.rename);
      await tester.enterText(
          find.byKey(const ValueKey('chat-rename-field')), 'Dörren');
      await tester.tap(find.text(ChatHistoryPage.save));
      await tester.pumpAndSettle();
      expect(find.text('Dörren'), findsOneWidget);
      expect(titles(db), ['A-fråga', 'C-fråga', 'Dörren']);

      await menu(tester, 'C-fråga', ChatHistoryPage.delete);
      expect(find.text(ChatHistoryPage.deleteTitle), findsOneWidget);
      await tester.tap(find.text(ChatHistoryPage.cancel));
      await tester.pumpAndSettle();
      expect(titles(db), hasLength(3));
      await menu(tester, 'C-fråga', ChatHistoryPage.delete);
      await tester.tap(find.widgetWithText(FilledButton, ChatHistoryPage.delete));
      await tester.pumpAndSettle();
      expect(titles(db), ['A-fråga', 'Dörren']);
      expect(find.text(ChatHistoryPage.deleted), findsOneWidget);

      await menu(tester, 'A-fråga', ChatHistoryPage.unpin);
      expect(db.chats.list().every((c) => !c.pinned), isTrue);

      await tester.ensureVisible(
          find.byKey(const ValueKey('chat-history-delete-all')));
      await tester.tap(find.byKey(const ValueKey('chat-history-delete-all')));
      await tester.pumpAndSettle();
      expect(find.text(ChatHistoryPage.deleteAllTitle), findsOneWidget);
      await tester.tap(find.widgetWithText(FilledButton, ChatHistoryPage.delete));
      await tester.pumpAndSettle();
      expect(db.chats.list(), isEmpty);
      expect(find.text(ChatHistoryPage.emptyTitle), findsOneWidget);
    });

    testWidgets('long-press opens the same actions', (tester) async {
      final db = await start(tester, FakeAnalyzer((_) async => answered()));
      await ask(tester, 'A-fråga');
      await openHistory(tester);
      await tester.longPress(find.text('A-fråga'));
      await tester.pumpAndSettle();
      await tester.tap(find.text(ChatHistoryPage.pin));
      await tester.pumpAndSettle();
      expect(db.chats.list().single.pinned, isTrue);
    });

    testWidgets('deleting the open conversation clears Fråga',
        (tester) async {
      await start(tester, FakeAnalyzer((_) async => answered()));
      await ask(tester, 'A-fråga');
      await openHistory(tester);
      await menu(tester, 'A-fråga', ChatHistoryPage.delete);
      await tester.tap(find.widgetWithText(FilledButton, ChatHistoryPage.delete));
      await tester.pumpAndSettle();
      await goBack(tester);
      expect(find.text('A-fråga'), findsNothing);
      expect(find.text(AskPage.newConversation), findsOneWidget);
    });

    testWidgets('errors are not saved', (tester) async {
      final db = await start(
        tester,
        FakeAnalyzer(
            (_) async => throw const AiException(AiErrorKind.noConnection)),
      );
      await ask(tester);
      expect(db.chats.list(), isEmpty);
    });

    testWidgets('a gone photo and an older library version are shown',
        (tester) async {
      final seed = ShelterDatabase.openFile(path);
      final c = seed.chats.create(title: 'Med foto');
      seed.chats.addTurn(
        c.id,
        question: 'Med foto',
        answerJson: jsonEncode(AgentAnswer(
          status: AnswerStatus.answered,
          paragraphs: [
            AnswerParagraph('Ni behöver grundutrustning.', [passage()]),
          ],
          libraryVersion: '2020.1',
        ).toJson()),
        thinkingLevel: 'snabb',
        photoPaths: const ['/finns/inte.png'],
      );
      seed.close();

      await start(tester, FakeAnalyzer((_) async => answered()));
      expect(find.byTooltip(AskPage.photoGone), findsOneWidget);
      expect(find.byKey(const ValueKey('ask-older-version')), findsOneWidget);
      expect(find.text('Ni behöver grundutrustning.'), findsOneWidget);
    });
  });

  testWidgets('real app shell: saves turns and restores them after a restart',
      (tester) async {
    final dir = Directory.systemTemp.createTempSync('shelter_chat_app');
    addTearDown(() => dir.deleteSync(recursive: true));
    final path = '${dir.path}/${ShelterDatabase.fileName}';
    final fake = FakeAnalyzer((_) async => answered());
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);

    // No `home`: main.dart picks MainShell and wraps it in ChatHistoryScope.
    Future<ShelterDatabase> launch() async {
      final db = ShelterDatabase.openFile(path);
      addTearDown(db.close);
      db.profile.save(guideProfile);
      await tester.pumpWidget(ShelterApp(
        database: db,
        installer: FakeModelInstaller(),
        guide: loadRealGuide(),
        analyzer: fake,
      ));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Fråga'));
      await tester.pumpAndSettle();
      return db;
    }

    var db = await launch();
    await ask(tester, 'Vad ska finnas i skyddsrummet?');
    expect(db.chats.list().single.turnCount, 1);
    await tester.pumpWidget(const SizedBox());
    db.close();

    db = await launch();
    final turns = find.byKey(const ValueKey('ask-turns'));
    expect(
      find.descendant(
          of: turns, matching: find.text('Vad ska finnas i skyddsrummet?')),
      findsOneWidget,
    );
    expect(find.text('Ni behöver grundutrustning.'), findsOneWidget);
    expect(
      tester
          .widget<Text>(find.byKey(const ValueKey('ask-conversation-title')))
          .data,
      'Vad ska finnas i skyddsrummet?',
    );
  });
}
