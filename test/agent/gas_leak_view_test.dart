// The gas-leak notice is on screen whatever the answer is, in the app's
// language.
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shelter/ai/analyzer.dart';
import 'package:shelter/language.dart';
import 'package:shelter/ui/ask/answer_view.dart';

import 'fakes.dart';

class _Store implements LanguageStore {
  @override
  Future<String?> read() async => null;
  @override
  Future<void> write(String language) async {}
}

void main() {
  Future<void> show(WidgetTester tester, AnswerStatus status) =>
      tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: AnswerView(
                answer: AgentAnswer(
                  status: status,
                  notices: const [AnswerTexts.gasLeak, AnswerTexts.noVerdict],
                  ownThoughts: status == AnswerStatus.answered
                      ? const ['Vädra.']
                      : const [],
                  libraryVersion: testVersion,
                ),
                onOpen: (_) {},
              ),
            ),
          ),
        ),
      );

  test('both cases: a leak in the building, and gas from outside', () {
    expect(
      AnswerTexts.gasLeak,
      'Läcker en gasledning, gasflaska eller gasspis? Då är det en '
      'nödsituation. Undvik eld och gnistor, gå ut och ring 112. Kommer '
      'gasen utifrån, till exempel vid ett larm, ska du inte gå ut: följ '
      'myndigheternas anvisningar.',
    );
  });

  for (final status in AnswerStatus.values) {
    testWidgets('${status.name}: Swedish and English', (tester) async {
      await show(tester, status);
      final notice = find.text(AnswerTexts.gasLeak);
      expect(notice, findsOneWidget);
      // Above everything else in the card, and looks like a warning.
      final top = tester.getTopLeft(notice).dy;
      for (final e in find.byType(Text).evaluate()) {
        if ((e.widget as Text).data == AnswerTexts.gasLeak) continue;
        expect(tester.getTopLeft(find.byWidget(e.widget)).dy, greaterThan(top));
      }
      expect(find.byIcon(Icons.warning_amber_rounded), findsOneWidget);

      LanguageSettings.instance = LanguageSettings(store: _Store());
      addTearDown(() => LanguageSettings.instance = LanguageSettings());
      await LanguageSettings.instance.select(AppLanguage.en);
      await tester.pumpWidget(const SizedBox());
      await show(tester, status);
      expect(find.text(AnswerTexts.gasLeak), findsNothing);
      expect(
        find.text(
          'Is a gas pipe, gas bottle or gas cooker leaking? Then it is an '
          'emergency. Avoid flames and sparks, get out and call 112. If the '
          'gas comes from outside, for example during an alarm, do not go '
          "out: follow the authorities' instructions.",
        ),
        findsOneWidget,
      );
    });
  }
}
