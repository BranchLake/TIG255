import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shelter/agent/agent_analyzer.dart';
import 'package:shelter/ai/ai_mode_settings.dart';
import 'package:shelter/ai/gemini/gemini_engine.dart';
import 'package:shelter/ai/groq/groq_engine.dart';
import 'package:shelter/ai/online_ai.dart';
import 'package:shelter/ai/switching_analyzer.dart';
import 'package:shelter/main.dart';
import 'package:shelter/ui/widgets/ai_mode_picker.dart';
import 'package:shelter/ui/widgets/ai_status_chip.dart';

import '../../agent/fakes.dart';
import '../../ai/switching_analyzer_test.dart' show FakeAnalyzer, FakeProbe;
import '../fake_model_installer.dart';
import '../test_app.dart';

class _NoStore implements OnlineAiStore {
  @override
  Future<String?> read() async => null;
  @override
  Future<void> write(String choice) async {}
}

/// The picker's "Online-AI" with the real online wiring (RoutingEngine over
/// Gemini and Groq, as `OnlineAi.engine()` builds it), for each set of keys.
void main() {
  late FakeProbe probe;
  late SwitchingAnalyzer switching;

  setUp(() {
    probe = FakeProbe(true);
    AiModeSettings.instance = AiModeSettings(store: MemoryAiModeStore());
  });

  Future<void> pump(
    WidgetTester tester, {
    required bool gemini,
    required bool groq,
    OnlineAiChoice choice = OnlineAiChoice.auto,
  }) async {
    final keys = OnlineAiSettings(
      store: _NoStore(),
      hasGemini: gemini,
      hasGroq: groq,
    )..choice.value = choice;
    // Same shape as OnlineAi.engine(): only services with a key take part.
    final engine = RoutingEngine(
      gemini: gemini ? GeminiEngine(apiKey: 'test') : null,
      groq: groq ? GroqEngine(apiKey: 'test') : null,
      settingsOverride: keys,
    );
    switching = SwitchingAnalyzer(
      online: AgentAnalyzer(
        engine: engine,
        retriever: FakeRetriever(const []),
        sections: FakeSections({}),
        libraryVersion: 'test',
      ),
      onDevice: FakeAnalyzer(),
      probe: probe,
      settings: AiModeSettings(store: MemoryAiModeStore()),
    );
    addTearDown(switching.dispose);
    await switching.start();
    await tester.pumpWidget(ShelterApp(
      database: openTestDatabase(profile: completedProfile),
      installer: FakeModelInstaller(installed: true),
      analyzer: switching,
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(AiStatusChip));
    await tester.pumpAndSettle();
    expect(find.byType(AiModePicker), findsOneWidget);
  }

  RadioListTile<AiModePreference> onlineTile(WidgetTester tester) =>
      tester.widget<RadioListTile<AiModePreference>>(
        find.ancestor(
          of: find.descendant(
            of: find.byType(AiModePicker),
            matching: find.text('Online-AI'),
          ),
          matching: find.byType(RadioListTile<AiModePreference>),
        ),
      );

  testWidgets('only Groq configured: Online-AI can be chosen', (tester) async {
    await pump(tester, gemini: false, groq: true);
    expect(onlineTile(tester).enabled, isNot(false));
    expect(find.text(SwitchingAnalyzer.noKeyReason), findsNothing);
    expect(switching.mode.value, AiMode.online);
  });

  testWidgets('only Gemini configured: Online-AI can be chosen', (
    tester,
  ) async {
    await pump(tester, gemini: true, groq: false);
    expect(onlineTile(tester).enabled, isNot(false));
    expect(find.text(SwitchingAnalyzer.noKeyReason), findsNothing);
    expect(switching.mode.value, AiMode.online);
  });

  testWidgets('no online key: Online-AI is disabled with the no-key reason', (
    tester,
  ) async {
    await pump(tester, gemini: false, groq: false);
    expect(onlineTile(tester).enabled, isFalse);
    expect(find.text(SwitchingAnalyzer.noKeyReason), findsOneWidget);
    expect(switching.mode.value, AiMode.onDevice);
  });

  testWidgets('only Groq, offline: the reason is the missing internet', (
    tester,
  ) async {
    probe.online = false;
    await pump(tester, gemini: false, groq: true);
    expect(onlineTile(tester).enabled, isFalse);
    expect(find.text(SwitchingAnalyzer.noInternetReason), findsOneWidget);
    expect(find.text(SwitchingAnalyzer.noKeyReason), findsNothing);
  });
}
