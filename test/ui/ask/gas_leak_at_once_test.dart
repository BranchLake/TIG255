// The gas warning shows as soon as the question is sent: while the AI
// works, when the answer comes and when the AI fails.
import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shelter/ai/analyzer.dart';
import 'package:shelter/ai/idea_mode_settings.dart';
import 'package:shelter/ui/ask/ask_page.dart';

import '../../ai/idea_mode_settings_test.dart' show MemoryStore;
import 'ask_test_support.dart';

const _question = 'Det luktar gas i skyddsrummet, vad gör vi?';
final _warning = find.text(AnswerTexts.gasLeak);

AgentAnswer _answer({int paragraphs = 1}) => AgentAnswer(
  status: AnswerStatus.answered,
  notices: const [AnswerTexts.gasLeak],
  paragraphs: [
    for (var i = 0; i < paragraphs; i++)
      AnswerParagraph(
        'Stycke $i: Skyddsrummet ska ha grundutrustning, vattenkärl, '
        'toalettkärl och belysning som fungerar utan ström.',
        [passage()],
      ),
  ],
  libraryVersion: version,
);

void main() {
  setUp(() {
    IdeaModeSettings.instance = IdeaModeSettings(store: MemoryStore());
  });

  Future<void> send(WidgetTester tester, String question) async {
    await tester.enterText(find.byType(TextField), question);
    await tester.tap(find.byTooltip('Skicka'));
    // The dots pulse while the AI works, so the screen never settles.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
  }

  testWidgets('shown while the AI works, and stays put when the answer '
      'arrives', (tester) async {
    final answer = Completer<AgentAnswer>();
    await pumpAsk(tester, FakeAnalyzer((_) => answer.future));
    await send(tester, _question);
    expect(find.byKey(const ValueKey('ask-loading')), findsOneWidget);
    expect(_warning, findsOneWidget);
    final top = tester.getTopLeft(_warning);
    expect(
      top.dy,
      lessThan(tester.getTopLeft(find.byKey(const ValueKey('ask-loading'))).dy),
    );

    answer.complete(_answer());
    await tester.pump();
    // Mid cross-fade: still one warning, in the same place.
    await tester.pump(const Duration(milliseconds: 100));
    expect(_warning, findsOneWidget);
    expect(tester.getTopLeft(_warning), top);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('ask-answer')), findsOneWidget);
    expect(_warning, findsOneWidget);
    expect(tester.getTopLeft(_warning), top);
  });

  testWidgets('stays when the AI fails, and through a retry', (tester) async {
    var pending = Completer<AgentAnswer>();
    await pumpAsk(tester, FakeAnalyzer((_) => pending.future));
    await send(tester, _question);
    pending.completeError(const AiException(AiErrorKind.badResponse));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('ask-error')), findsOneWidget);
    expect(_warning, findsOneWidget);

    pending = Completer<AgentAnswer>();
    await tester.tap(find.text(AskPage.retry));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byKey(const ValueKey('ask-loading')), findsOneWidget);
    expect(_warning, findsOneWidget);
    pending.complete(_answer());
    await tester.pumpAndSettle();
    expect(_warning, findsOneWidget);
  });

  testWidgets('a long answer does not scroll the warning away', (tester) async {
    final answer = Completer<AgentAnswer>();
    await pumpAsk(
      tester,
      FakeAnalyzer((_) => answer.future),
      size: const Size(360 * 2.625, 640 * 2.625),
    );
    await send(tester, _question);
    // Let the scroll that follows a sent question finish.
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 500));
    expect(_warning.hitTestable(), findsOneWidget);
    answer.complete(_answer(paragraphs: 8));
    await tester.pumpAndSettle();
    expect(_warning.hitTestable(), findsOneWidget);
  });

  testWidgets('reduced motion: at once', (tester) async {
    final answer = Completer<AgentAnswer>();
    await pumpAsk(
      tester,
      FakeAnalyzer((_) => answer.future),
      reduceMotion: true,
    );
    await tester.enterText(find.byType(TextField), _question);
    await tester.tap(find.byTooltip('Skicka'));
    await tester.pump();
    expect(_warning.hitTestable(), findsOneWidget);
    answer.complete(_answer());
    await tester.pumpAndSettle();
    expect(_warning, findsOneWidget);
  });

  testWidgets('read out by a screen reader when it appears', (tester) async {
    final semantics = tester.ensureSemantics();
    final answer = Completer<AgentAnswer>();
    await pumpAsk(tester, FakeAnalyzer((_) => answer.future));
    await send(tester, _question);
    expect(
      tester.getSemantics(_warning),
      isSemantics(label: AnswerTexts.gasLeak, isLiveRegion: true),
    );
    answer.complete(_answer());
    await tester.pumpAndSettle();
    semantics.dispose();
  });

  testWidgets('an ordinary question gets no warning', (tester) async {
    final answer = Completer<AgentAnswer>();
    await pumpAsk(tester, FakeAnalyzer((_) => answer.future));
    await send(tester, 'Hur kontrollerar vi gasfiltret?');
    expect(_warning, findsNothing);
    answer.complete(answered());
    await tester.pumpAndSettle();
    expect(_warning, findsNothing);
  });
}
