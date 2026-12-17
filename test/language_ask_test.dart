// The language switch (lib/language.dart) on the screens from the
// fix-safety-guardrails branch: Fråga with own thoughts and Idéläge, the
// chat history, the diagnostic log and AI error codes. In English the
// app's own texts are English; the answer itself stays Swedish.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shelter/ai/analyzer.dart';
import 'package:shelter/ai/idea_mode_settings.dart';
import 'package:shelter/diagnostics/diag_log.dart';
import 'package:shelter/language.dart';
import 'package:shelter/main.dart';
import 'package:shelter/storage/storage.dart';
import 'package:shelter/ui/ask/answer_view.dart';
import 'package:shelter/ui/ask/ask_page.dart';
import 'package:shelter/ui/ask/chat_history.dart';
import 'package:shelter/ui/ask/chat_history_page.dart';
import 'package:shelter/ui/more/diag_log_page.dart';

import 'ai/idea_mode_settings_test.dart' show MemoryStore;
import 'ui/ask/ask_test_support.dart';
import 'ui/fake_model_installer.dart';
import 'ui/guide/guide_test_app.dart';

class _MemLanguageStore implements LanguageStore {
  String? saved;

  @override
  Future<String?> read() async => saved;

  @override
  Future<void> write(String language) async => saved = language;
}

/// Uses [language] for one test, and Swedish again after.
Future<void> _use(AppLanguage language) async {
  LanguageSettings.instance = LanguageSettings(store: _MemLanguageStore());
  addTearDown(() => LanguageSettings.instance = LanguageSettings());
  await LanguageSettings.instance.select(language);
}

/// The answer's own content: stays Swedish in both languages.
const _content = [
  'Grundutrustningen ska finnas på plats.',
  'Ni behöver grundutrustning.',
  'Gör en checklista.',
  'Fukta en tygbit.',
  'Vad ska finnas?',
  'Skyddsrum SR 15',
  'Grundutrustning',
  AnswerTexts.plainLanguageLabel,
];

/// Every text and tooltip on screen.
List<String> _shown(WidgetTester tester) => [
  for (final w in tester.widgetList<Text>(find.byType(Text)))
    w.data ?? w.textSpan?.toPlainText() ?? '',
  for (final w in tester.widgetList<Tooltip>(find.byType(Tooltip)))
    w.message ?? '',
];

final _swedishLetters = RegExp('[åäöÅÄÖ]');

/// Fails on a Swedish text that is not the answer's content.
void _expectNoSwedishChrome(WidgetTester tester) {
  final chrome = [
    for (final t in _shown(tester))
      if (_swedishLetters.hasMatch(t) && !_content.any(t.contains)) t,
  ];
  expect(chrome, isEmpty);
}

AgentAnswer _withOwnThoughtsAndIdeas() => AgentAnswer(
  status: AnswerStatus.answered,
  quotes: [AnswerQuote('Grundutrustningen ska finnas på plats.', passage())],
  explanationLabel: AnswerTexts.plainLanguageLabel,
  paragraphs: [
    AnswerParagraph('Ni behöver grundutrustning.', [passage()]),
  ],
  ownThoughts: const ['Gör en checklista.'],
  ideas: const ['Fukta en tygbit.'],
  libraryVersion: version,
);

void main() {
  setUp(
    () => IdeaModeSettings.instance = IdeaModeSettings(store: MemoryStore()),
  );

  group('Fråga', () {
    Future<void> pumpWithHistory(WidgetTester tester, Analyzer analyzer) async {
      final dir = Directory.systemTemp.createTempSync('shelter_lang_ask');
      addTearDown(() => dir.deleteSync(recursive: true));
      final db = ShelterDatabase.openFile(
        '${dir.path}/${ShelterDatabase.fileName}',
      );
      addTearDown(db.close);
      tester.view.physicalSize = const Size(1080, 4000);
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
    }

    Future<void> askIt(WidgetTester tester, String send) async {
      await tester.enterText(find.byType(TextField), 'Vad ska finnas?');
      await tester.tap(find.byTooltip(send));
      await tester.pumpAndSettle();
    }

    testWidgets('English: Idéläge, own thoughts, ideas and the stamp', (
      tester,
    ) async {
      await _use(AppLanguage.en);
      await IdeaModeSettings.instance.set(true);
      await pumpWithHistory(
        tester,
        FakeAnalyzer((_) async => _withOwnThoughtsAndIdeas()),
      );
      expect(find.text('Idea mode – stopgaps and ideas'), findsOneWidget);
      expect(find.text(AskPage.ideaModeOn), findsOneWidget);
      expect(AskPage.ideaModeOn, startsWith('Idea mode is on'));
      expect(find.byTooltip('History'), findsOneWidget);
      expect(find.byTooltip('New conversation'), findsOneWidget);
      _expectNoSwedishChrome(tester);

      await askIt(tester, 'Send');
      expect(find.text("The AI's own thoughts"), findsOneWidget);
      expect(find.text('Ideas from the AI'), findsOneWidget);
      expect(find.text('Library version $version'), findsOneWidget);
      // The answer itself stays Swedish.
      expect(find.text('Gör en checklista.'), findsOneWidget);
      expect(find.text(AnswerTexts.ownThoughtsHeading), findsNothing);
      _expectNoSwedishChrome(tester);
    });

    testWidgets('Swedish: no English chrome', (tester) async {
      await _use(AppLanguage.sv);
      await IdeaModeSettings.instance.set(true);
      await pumpWithHistory(
        tester,
        FakeAnalyzer((_) async => _withOwnThoughtsAndIdeas()),
      );
      await askIt(tester, 'Skicka');
      expect(find.text('Idéläge – nödlösningar och idéer'), findsOneWidget);
      expect(find.text(AnswerTexts.ownThoughtsHeading), findsOneWidget);
      expect(find.text(AnswerTexts.ideasHeading), findsOneWidget);
      expect(find.text('Biblioteksversion $version'), findsOneWidget);
      expect(find.byTooltip('Historik'), findsOneWidget);
      for (final en in [
        'Idea mode – stopgaps and ideas',
        "The AI's own thoughts",
        'Ideas from the AI',
        'Library version $version',
      ]) {
        expect(find.text(en), findsNothing, reason: en);
      }
    });

    testWidgets('English: an error with its code', (tester) async {
      await _use(AppLanguage.en);
      await pumpWithHistory(
        tester,
        FakeAnalyzer(
          (_) async => throw const AiException(
            AiErrorKind.replyTooLong,
            code: 'GEMMA-LÄNGD',
          ),
        ),
      );
      await askIt(tester, 'Send');
      expect(
        find.textContaining('got too long and was cut off. Try again'),
        findsOneWidget,
      );
      expect(find.textContaining('(code GEMMA-LÄNGD)'), findsOneWidget);
    });
  });

  group('fixed safety notices', () {
    const safety = [
      AnswerTexts.combustionWarning,
      AnswerTexts.hazardRemoved,
      AnswerTexts.doorSealStopgap,
      AnswerTexts.noVerdict,
    ];

    AgentAnswer withSafety() => AgentAnswer(
      status: AnswerStatus.answered,
      paragraphs: [
        AnswerParagraph('Ni behöver grundutrustning.', [passage()]),
      ],
      ideas: const ['Fukta en tygbit.'],
      notices: const [...safety, 'Okänd text från AI:n.'],
      libraryVersion: version,
    );

    testWidgets('English: shown in English, stored and sent in Swedish', (
      tester,
    ) async {
      await _use(AppLanguage.en);
      final answer = withSafety();
      await pumpAsk(tester, FakeAnalyzer((_) async => answer));
      await tester.enterText(find.byType(TextField), 'Vad ska finnas?');
      await tester.tap(find.byTooltip('Send'));
      await tester.pumpAndSettle();

      expect(find.textContaining('Never use a barbecue'), findsOneWidget);
      expect(find.textContaining('carbon monoxide'), findsOneWidget);
      expect(
        find.textContaining('The app suggests no chemical mixtures'),
        findsOneWidget,
      );
      expect(
        find.textContaining('A temporary seal, for example with a damp'),
        findsOneWidget,
      );
      expect(
        find.textContaining('cannot judge whether a shelter is approved'),
        findsOneWidget,
      );
      for (final sv in safety) {
        expect(find.text(sv), findsNothing, reason: sv);
      }
      // Unknown text is shown as it is.
      expect(find.text('Okänd text från AI:n.'), findsOneWidget);

      // What is stored and what goes to the AI stays Swedish.
      final json = jsonEncode(answer.toJson());
      for (final sv in safety) {
        expect(json, contains(jsonEncode(sv).replaceAll('"', '')));
      }
      expect(answer.notices, containsAll(safety));
      expect(answer.text, isNot(contains('Never use')));
    });

    testWidgets('Swedish: unchanged', (tester) async {
      await _use(AppLanguage.sv);
      await pumpAsk(tester, FakeAnalyzer((_) async => withSafety()));
      await tester.enterText(find.byType(TextField), 'Vad ska finnas?');
      await tester.tap(find.byTooltip('Skicka'));
      await tester.pumpAndSettle();
      for (final sv in safety) {
        expect(find.text(sv), findsOneWidget, reason: sv);
      }
      expect(find.textContaining('Never use'), findsNothing);
    });

    test('nothing found and off topic follow the language', () async {
      await _use(AppLanguage.sv);
      expect(AskTexts.fixed(AnswerTexts.nothingFound), 'Hittade inget i källorna');
      await LanguageSettings.instance.select(AppLanguage.en);
      expect(AskTexts.fixed(AnswerTexts.nothingFound),
          'Found nothing in the sources');
      expect(AskTexts.fixed(AnswerTexts.offTopic), 'I cannot answer that here');
      expect(AskTexts.fixed('Något annat'), 'Något annat');
    });
  });

  group('Historik', () {
    final now = DateTime(2026, 12, 16, 15);

    Future<ShelterDatabase> pumpHistory(WidgetTester tester) async {
      final db = ShelterDatabase.openInMemory();
      addTearDown(db.close);
      final c = db.chats.create(title: 'Fråga om vatten');
      db.chats.addTurn(
        c.id,
        question: 'Fråga om vatten',
        answerJson: '{}',
        thinkingLevel: 'snabb',
      );
      db.chats.setPinned(c.id, true);
      db.chats.create(title: 'Om dörren');
      await tester.pumpWidget(
        ShelterApp(
          database: db,
          installer: FakeModelInstaller(),
          guide: loadRealGuide(),
          home: ChatHistoryPage(
            history: ChatHistory(db.chats),
            now: () => now,
          ),
        ),
      );
      await tester.pumpAndSettle();
      return db;
    }

    testWidgets('English: headings, actions and dialogs', (tester) async {
      await _use(AppLanguage.en);
      await pumpHistory(tester);
      expect(find.text('History'), findsOneWidget);
      expect(find.text('Pinned'), findsOneWidget);
      expect(find.text('Earlier'), findsOneWidget);
      expect(find.text('Delete all history'), findsOneWidget);
      // Titles are the user's own words: allowed.
      final chrome = [
        for (final t in _shown(tester))
          if (_swedishLetters.hasMatch(t) &&
              !t.contains('Fråga om vatten') &&
              !t.contains('Om dörren'))
            t,
      ];
      expect(chrome, isEmpty);

      await tester.tap(
        find.descendant(
          of: find.widgetWithText(ListTile, 'Om dörren'),
          matching: find.byTooltip('More options'),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Pin'), findsOneWidget);
      expect(find.text('Rename'), findsOneWidget);
      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();
      expect(find.text('Delete the conversation?'), findsOneWidget);
      expect(find.text('Cancel'), findsOneWidget);
    });

    testWidgets('Swedish: no English chrome', (tester) async {
      await _use(AppLanguage.sv);
      await pumpHistory(tester);
      expect(find.text('Historik'), findsOneWidget);
      expect(find.text('Fästa'), findsOneWidget);
      for (final en in ['History', 'Pinned', 'Earlier', 'Delete all history']) {
        expect(find.text(en), findsNothing, reason: en);
      }
    });

    test('dates follow the language', () async {
      await _use(AppLanguage.sv);
      final now = DateTime(2026, 12, 16, 15);
      expect(formatChatDate(DateTime(2026, 12, 16, 14, 5), now: now),
          'I dag 14:05');
      expect(formatChatDate(DateTime(2026, 12, 15, 9, 30), now: now),
          'I går 09:30');
      expect(formatChatDate(DateTime(2026, 3, 3, 8), now: now), '3 mars 08:00');
      expect(formatChatDate(DateTime(2025, 12, 3), now: now), '3 dec. 2025');

      await LanguageSettings.instance.select(AppLanguage.en);
      expect(formatChatDate(DateTime(2026, 12, 16, 14, 5), now: now),
          'Today 14:05');
      expect(formatChatDate(DateTime(2026, 12, 15, 9, 30), now: now),
          'Yesterday 09:30');
      expect(formatChatDate(DateTime(2026, 3, 3, 8), now: now), '3 Mar 08:00');
      expect(formatChatDate(DateTime(2025, 12, 3), now: now), '3 Dec 2025');
    });
  });

  group('Felsökningslogg', () {
    Future<void> pumpLog(WidgetTester tester) async {
      final log = DiagLog(mirror: false)..info('ai', 'en rad');
      await tester.pumpWidget(MaterialApp(home: DiagLogPage(log: log)));
      await tester.pumpAndSettle();
    }

    testWidgets('English: title, intro and buttons', (tester) async {
      await _use(AppLanguage.en);
      await pumpLog(tester);
      expect(find.text('Troubleshooting log'), findsOneWidget);
      expect(find.text('Share log'), findsOneWidget);
      expect(find.text('Copy log'), findsOneWidget);
      expect(find.text('Clear log'), findsOneWidget);
      expect(DiagLogPage.intro, startsWith('The log shows'));
      // The log lines themselves are not translated.
      final chrome = [
        for (final t in _shown(tester))
          // The log's own lines (its header and entries) are not
          // translated.
          if (_swedishLetters.hasMatch(t) &&
              !t.contains('en rad') &&
              !t.startsWith('Shelter – felsökningslogg'))
            t,
      ];
      expect(chrome, isEmpty);

      await tester.tap(find.text('Clear log'));
      await tester.pumpAndSettle();
      expect(find.text('Clear the log?'), findsOneWidget);
      expect(find.text('Cancel'), findsOneWidget);
    });

    testWidgets('Swedish: no English chrome', (tester) async {
      await _use(AppLanguage.sv);
      await pumpLog(tester);
      expect(find.text('Felsökningslogg'), findsOneWidget);
      expect(find.text('Dela logg'), findsOneWidget);
      for (final en in ['Troubleshooting log', 'Share log', 'Copy log']) {
        expect(find.text(en), findsNothing, reason: en);
      }
    });
  });

  test('AI error codes follow the language', () async {
    await _use(AppLanguage.sv);
    const e = AiException(AiErrorKind.contextFull, code: 'GEMMA-KONTEXT');
    expect(e.message, endsWith('(kod GEMMA-KONTEXT)'));
    await LanguageSettings.instance.select(AppLanguage.en);
    expect(e.message, endsWith('(code GEMMA-KONTEXT)'));
    expect(e.baseMessage, startsWith('The question and the sources'));
    expect(
      const AiException(AiErrorKind.quotaExhausted).message,
      startsWith("Today's free quota"),
    );
  });
}
