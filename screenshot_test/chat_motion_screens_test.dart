import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shelter/ai/analyzer.dart';
import 'package:shelter/ai/idea_mode_settings.dart';
import 'package:shelter/main.dart';
import 'package:shelter/ui/shell/main_shell.dart';

import '../test/ai/idea_mode_settings_test.dart' show MemoryStore;
import '../test/ui/ask/ask_test_support.dart';
import '../test/ui/fake_model_installer.dart';
import '../test/ui/guide/guide_test_app.dart';
import 'screenshot_helper.dart';

/// Chat motion in Fråga: the typing dots while the AI thinks (frozen
/// mid-pulse) and the answer once it has swapped in.
void main() {
  setUpAll(loadAppFonts);
  setUp(
    () => IdeaModeSettings.instance = IdeaModeSettings(store: MemoryStore()),
  );

  testWidgets('chat: thinking, then the answer', (tester) async {
    final answer = Completer<AgentAnswer>();
    await pumpPhone(
      tester,
      ShelterApp(
        database: openGuideDatabase(),
        installer: FakeModelInstaller(),
        guide: loadRealGuide(),
        analyzer: FakeAnalyzer((_) => answer.future),
        home: const MainShell(initialTab: 1),
      ),
    );
    await tester.enterText(
      find.byType(TextField),
      'Vad ska finnas i skyddsrummet?',
    );
    await tester.tap(find.byTooltip('Skicka'));
    // The dots keep pulsing, so the screen never settles: pump past the
    // turn's entrance and freeze the dots mid-round.
    await tester.pump();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 450));
    await saveScreenshot(tester, 'chat-thinking');

    answer.complete(answered());
    await tester.pumpAndSettle();
    await saveScreenshot(tester, 'chat-answer');
  });

  testWidgets('chat: gas warning while thinking', (tester) async {
    final answer = Completer<AgentAnswer>();
    await pumpPhone(
      tester,
      ShelterApp(
        database: openGuideDatabase(),
        installer: FakeModelInstaller(),
        guide: loadRealGuide(),
        analyzer: FakeAnalyzer((_) => answer.future),
        home: const MainShell(initialTab: 1),
      ),
    );
    await tester.enterText(
      find.byType(TextField),
      'Det luktar gas i skyddsrummet, vad gör vi?',
    );
    await tester.tap(find.byTooltip('Skicka'));
    await tester.pump();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 450));
    await saveScreenshot(tester, 'ask-gas-leak-waiting');
    answer.complete(plain(AnswerStatus.nothingFound));
    await tester.pumpAndSettle();
  });
}
