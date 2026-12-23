import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shelter/ai/analyzer.dart';
import 'package:shelter/ai/idea_mode_settings.dart';
import 'package:shelter/main.dart';
import 'package:shelter/storage/storage.dart';
import 'package:shelter/ui/ask/chat_history.dart';
import 'package:shelter/ui/ask/chat_history_page.dart';
import 'package:shelter/ui/theme.dart';
import 'package:shelter/ui/shell/main_shell.dart';

import '../test/ai/idea_mode_settings_test.dart' show MemoryStore;
import '../test/ui/ask/ask_test_support.dart';
import '../test/ui/fake_model_installer.dart';
import '../test/ui/guide/guide_test_app.dart';
import 'screenshot_helper.dart';

/// Fråga källorna (Figma 3.1) as PNGs in build/screenshots/.
void main() {
  setUpAll(loadAppFonts);
  setUp(() => IdeaModeSettings.instance = IdeaModeSettings(store: MemoryStore()));

  Future<void> shoot(
    WidgetTester tester,
    String name,
    Analyzer analyzer, {
    String question = 'Vad ska finnas i skyddsrummet?',
    Future<void> Function()? before,
    Future<void> Function()? after,
  }) async {
    await pumpPhone(
      tester,
      ShelterApp(
        database: openGuideDatabase(),
        installer: FakeModelInstaller(),
        guide: loadRealGuide(),
        analyzer: analyzer,
        home: const MainShell(initialTab: 1),
      ),
    );
    await before?.call();
    await ask(tester, question);
    await after?.call();
    await saveScreenshot(tester, name);
  }

  Future<void> tapGrundlig(WidgetTester tester) async {
    await tester.tap(find.text('Grundlig'));
    await tester.pumpAndSettle();
  }

  testWidgets('ask: answer with citations', (tester) async {
    await shoot(tester, 'ask-answer', FakeAnalyzer((_) async => answered()));
  });

  testWidgets('ask: answer from the sources plus own thoughts',
      (tester) async {
    final a = AgentAnswer(
      status: AnswerStatus.answered,
      paragraphs: [
        AnswerParagraph(
          'Skyddsrummet ska ha en grundutrustning med bland annat '
          'toalettkärl och vattenkärl.',
          [passage()],
        ),
      ],
      ownThoughts: const [
        'Gör gärna en checklista och bocka av utrustningen när ni packar '
            'upp den, så att inget glöms bort.',
      ],
      libraryVersion: version,
    );
    await shoot(tester, 'ask-own-thoughts', FakeAnalyzer((_) async => a));
  });

  testWidgets('ask: Idéläge with ideas', (tester) async {
    IdeaModeSettings.instance = IdeaModeSettings(store: MemoryStore(true));
    final tathet = passage(
      id: 'MCF0197:iordningstallande:tathet',
      number: '',
      text: 'Det är viktigt att skyddsrummet blir tätt.',
    );
    final a = AgentAnswer(
      status: AnswerStatus.answered,
      quotes: [
        AnswerQuote('Det är viktigt att skyddsrummet blir tätt.', tathet),
      ],
      ideas: const [
        'Fukta en tygbit och tryck in den i glipan där packningen läcker, '
            'tills en ny packning finns.',
        'Kontrollera tätningen med handen mot glipan: känns det drag, '
            'tryck in mer tyg.',
      ],
      notices: const [AnswerTexts.combustionWarning],
      libraryVersion: version,
    );
    await shoot(tester, 'ask-ideas', FakeAnalyzer((_) async => a),
        question: 'Dörrpackningen läcker och vi har ingen ny. Vad gör vi?');
  });

  testWidgets('ask: Grundlig banner', (tester) async {
    await shoot(tester, 'ask-level-grundlig',
        FakeAnalyzer((_) async => answered()),
        before: () => tapGrundlig(tester));
  });

  testWidgets('ask: Snabb banner', (tester) async {
    // Snabb is already selected: tapping it again opens its explanation.
    await shoot(tester, 'ask-level-snabb',
        FakeAnalyzer((_) async => answered()), before: () async {
      await tester.tap(find.text('Snabb'));
      await tester.pumpAndSettle();
    });
  });

  testWidgets('ask: Grundlig banner with Idéläge', (tester) async {
    IdeaModeSettings.instance = IdeaModeSettings(store: MemoryStore(true));
    await shoot(tester, 'ask-level-grundlig-ideas',
        FakeAnalyzer((_) async => answered()),
        before: () => tapGrundlig(tester));
  });

  testWidgets('ask: nothing found', (tester) async {
    await shoot(tester, 'ask-nothing-found',
        FakeAnalyzer((_) async => plain(AnswerStatus.nothingFound)),
        question: 'Hur stor är min tomt?');
  });

  testWidgets('ask: gas leak notice', (tester) async {
    final a = AgentAnswer(
      status: AnswerStatus.nothingFound,
      notices: const [AnswerTexts.gasLeak],
      libraryVersion: version,
    );
    await shoot(tester, 'ask-gas-leak', FakeAnalyzer((_) async => a),
        question: 'Det luktar gas i skyddsrummet, vad gör vi?');
  });

  testWidgets('ask: refused structural', (tester) async {
    final a = AgentAnswer(
      status: AnswerStatus.refusedStructural,
      notices: const [AnswerTexts.structuralReferral],
      quotes: [AnswerQuote('Citat ur källan.', passage())],
      libraryVersion: version,
    );
    await shoot(tester, 'ask-refused', FakeAnalyzer((_) async => a),
        question: 'Kan jag ta bort en vägg?');
  });

  /// A short core answer and a conflict (guardrail 6): the summary and the
  /// source chips, with the passages behind "Visa avsnitten".
  AgentAnswer conflictAnswer() {
    final a = passage(
      text: 'Vattenkärlen ska rymma minst 10 liter per person som '
          'skyddsrummet är dimensionerat för.',
    );
    final b = passage(
      id: 'SR15:7:42',
      number: '7:42',
      text: 'Vatten bör finnas för minst två dygn. Räkna med några liter '
          'per person och dygn för dryck och enklare hygien.',
    );
    return AgentAnswer(
      status: AnswerStatus.answered,
      paragraphs: [
        AnswerParagraph(
          'Räkna med vatten för minst två dygn, i vattenkärl som skyddsrummet '
          'ska ha.',
          [a, b],
        ),
      ],
      conflict: SourceConflict(
        first: a,
        second: b,
        description: 'Avsnitt 7:41 anger 10 liter per person totalt, medan '
            '7:42 anger några liter per person och dygn.',
      ),
      notices: const [AnswerTexts.conflict],
      libraryVersion: version,
    );
  }

  Future<void> scrollToConflict(WidgetTester tester) async {
    await tester.ensureVisible(find.text('Källorna säger olika'));
    await tester.pumpAndSettle();
  }

  testWidgets('ask: conflict, summary and links', (tester) async {
    await shoot(tester, 'ask-conflict',
        FakeAnalyzer((_) async => conflictAnswer()),
        question: 'Hur mycket vatten behöver vi?',
        after: () => scrollToConflict(tester));
  });

  testWidgets('ask: conflict, passages shown', (tester) async {
    await shoot(tester, 'ask-conflict-expanded',
        FakeAnalyzer((_) async => conflictAnswer()),
        question: 'Hur mycket vatten behöver vi?', after: () async {
      await tester.ensureVisible(find.text('Visa avsnitten'));
      await tester.tap(find.text('Visa avsnitten'));
      await tester.pumpAndSettle();
      await scrollToConflict(tester);
    });
  });

  testWidgets('ask: error', (tester) async {
    await shoot(
        tester,
        'ask-error',
        FakeAnalyzer(
            (_) async => throw const AiException(AiErrorKind.noConnection)));
  });

  // ----------------------------------------------------------- Historik
  final now = DateTime(2026, 12, 16, 18, 30);

  /// A database with a few saved conversations, one pinned.
  ShelterDatabase seeded() {
    var t = now.subtract(const Duration(days: 40));
    final db = ShelterDatabase.openInMemory(clock: () => t);
    addTearDown(db.close);
    db.profile.save(const ShelterProfile(
        name: 'Brf Åkern', setupCompleted: true, editionId: 'SR15'));
    void add(String q, AgentAnswer a, Duration later, {bool pin = false}) {
      t = t.add(later);
      final c = db.chats.create(title: ChatStore.titleFrom(q));
      db.chats.addTurn(c.id,
          question: q,
          answerJson: jsonEncode(a.toJson()),
          answerPreview: ChatStore.previewFrom(a.text),
          thinkingLevel: 'snabb',
          engine: 'online');
      if (pin) db.chats.setPinned(c.id, true);
    }

    add('Vad ska finnas i skyddsrummet?', answered(), Duration.zero,
        pin: true);
    add('Hur ofta ska filtret bytas?', plain(AnswerStatus.nothingFound),
        const Duration(days: 20));
    add('Dörrpackningen läcker och vi har ingen ny. Vad gör vi?', answered(),
        const Duration(days: 19, hours: 2));
    add('Hur mycket vatten behöver vi per person och dygn?', answered(),
        const Duration(hours: 22));
    return db;
  }

  Widget historyApp(ShelterDatabase db, {bool dark = false}) {
    final page = ChatHistoryPage(
      history: ChatHistory(db.chats),
      now: () => now,
    );
    return ShelterApp(
      database: db,
      installer: FakeModelInstaller(),
      guide: loadRealGuide(),
      home: dark
          ? Theme(
              data: ThemeData(
                colorScheme: ColorScheme.fromSeed(
                  seedColor: shelterBlue,
                  brightness: Brightness.dark,
                ),
              ),
              child: page,
            )
          : page,
    );
  }

  testWidgets('ask: history list', (tester) async {
    await pumpPhone(tester, historyApp(seeded()));
    await saveScreenshot(tester, 'ask-history');
  });

  testWidgets('ask: history list, dark', (tester) async {
    await pumpPhone(tester, historyApp(seeded(), dark: true));
    await saveScreenshot(tester, 'ask-history-dark');
  });

  testWidgets('ask: history empty', (tester) async {
    await pumpPhone(tester, historyApp(openGuideDatabase()));
    await saveScreenshot(tester, 'ask-history-empty');
  });

  testWidgets('ask: restored conversation', (tester) async {
    final db = seeded();
    await pumpPhone(
      tester,
      ShelterApp(
        database: db,
        installer: FakeModelInstaller(),
        guide: loadRealGuide(),
        analyzer: FakeAnalyzer((_) async => answered()),
        home: ChatHistoryScope(
          store: db.chats,
          child: const MainShell(initialTab: 1),
        ),
      ),
    );
    await saveScreenshot(tester, 'ask-restored');
  });
}
