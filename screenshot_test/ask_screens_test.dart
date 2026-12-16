import 'package:flutter_test/flutter_test.dart';
import 'package:shelter/ai/analyzer.dart';
import 'package:shelter/ai/idea_mode_settings.dart';
import 'package:shelter/main.dart';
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
    await ask(tester, question);
    await saveScreenshot(tester, name);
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

  testWidgets('ask: nothing found', (tester) async {
    await shoot(tester, 'ask-nothing-found',
        FakeAnalyzer((_) async => plain(AnswerStatus.nothingFound)),
        question: 'Hur stor är min tomt?');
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

  testWidgets('ask: error', (tester) async {
    await shoot(
        tester,
        'ask-error',
        FakeAnalyzer(
            (_) async => throw const AiException(AiErrorKind.noConnection)));
  });
}
