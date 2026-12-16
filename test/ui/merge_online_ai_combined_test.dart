// Tester checks for the change-ai-status x main (Groq) merge: the shared
// AI-läge picker and main's Online-AI provider choice working together.
// ignore_for_file: invalid_use_of_protected_member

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

import '../agent/fakes.dart';
import '../ai/switching_analyzer_test.dart' show FakeAnalyzer, FakeProbe;
import 'fake_model_installer.dart';
import 'test_app.dart';

class _MemStore implements OnlineAiStore {
  String? saved;
  @override
  Future<String?> read() async => saved;
  @override
  Future<void> write(String choice) async => saved = choice;
}

SwitchingAnalyzer _switching({
  required OnlineAiSettings keys,
  required FakeProbe probe,
  AiModeSettings? settings,
  bool device = true,
}) => SwitchingAnalyzer(
  online: AgentAnalyzer(
    engine: RoutingEngine(
      gemini: keys.hasGemini ? GeminiEngine(apiKey: 'test') : null,
      groq: keys.hasGroq ? GroqEngine(apiKey: 'test') : null,
      settingsOverride: keys,
    ),
    retriever: FakeRetriever(const []),
    sections: FakeSections({}),
    libraryVersion: 'test',
  ),
  onDevice: FakeAnalyzer(available: device),
  probe: probe,
  settings: settings ?? AiModeSettings(store: MemoryAiModeStore()),
  onlineSettingsOverride: keys,
);

void main() {
  setUp(() {
    AiModeSettings.instance = AiModeSettings(store: MemoryAiModeStore());
  });
  tearDown(() => OnlineAiSettings.instance = OnlineAiSettings());

  group('Online-AI provider choice x AI-läge', () {
    test('Online-AI forced: switching provider to one without a key '
        'turns the mode to none after refresh, and back again', () async {
      final keys = OnlineAiSettings(
        store: _MemStore(),
        hasGemini: false,
        hasGroq: true,
      );
      final s = _switching(keys: keys, probe: FakeProbe(true));
      addTearDown(s.dispose);
      await s.select(AiModePreference.onlineOnly);
      await s.start();
      expect(s.mode.value, AiMode.online);

      keys.choice.value = OnlineAiChoice.gemini; // stale: no Gemini key
      await s.refresh();
      expect(s.mode.value, AiMode.none);
      final b = await s.blockers();
      expect(
        b.online,
        'Den valda online-tjänsten (Gemini) saknar nyckel. '
        'Byt under Mer, Online-tjänst.',
      );

      keys.choice.value = OnlineAiChoice.groq;
      await s.refresh();
      expect(s.mode.value, AiMode.online);
    });

    test('Automatiskt with Gemini only: online, picker has no reason',
        () async {
      final keys = OnlineAiSettings(
        store: _MemStore(),
        hasGemini: true,
        hasGroq: false,
      );
      final s = _switching(keys: keys, probe: FakeProbe(true));
      addTearDown(s.dispose);
      await s.start();
      expect(s.mode.value, AiMode.online);
      expect((await s.blockers()).online, isNull);
    });

    test('Automatiskt offline with keys: only the phone is used', () async {
      final keys = OnlineAiSettings(
        store: _MemStore(),
        hasGemini: true,
        hasGroq: true,
      );
      final s = _switching(keys: keys, probe: FakeProbe(false));
      addTearDown(s.dispose);
      await s.start();
      expect(s.mode.value, AiMode.onDevice);
      expect(
        (await s.blockers()).online,
        SwitchingAnalyzer.noInternetReason,
      );
    });
  });

  group('ShelterApp default analyzer wiring', () {
    testWidgets('the Online-AI choice listener is added with the analyzer '
        'and removed when the app is disposed', (tester) async {
      final store = _MemStore();
      OnlineAiSettings.instance = OnlineAiSettings(
        store: store,
        hasGemini: true,
        hasGroq: true,
      );
      final choice = OnlineAiSettings.instance.choice;
      expect(choice.hasListeners, isFalse);
      await pumpShelterApp(
        tester,
        database: openTestDatabase(profile: completedProfile),
      );
      // On the Guide tab only the app's own listener is attached.
      expect(choice.hasListeners, isTrue);

      // Rebuilds must not stack listeners: changing the choice twice and
      // pumping must leave the app working and still one listener set.
      await tester.tap(find.text('Mer'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ListTile, 'Online-tjänst'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Gemini'));
      await tester.pumpAndSettle();
      expect(store.saved, 'gemini');
      expect(find.text('Gemini'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
      expect(choice.hasListeners, isFalse,
          reason: '_onlineChoice listener leaked after dispose');
    });

    testWidgets('Mer: AI-läge, Online-tjänst, AI-minne in that order and both '
        'dialogs open with Swedish texts', (tester) async {
      OnlineAiSettings.instance = OnlineAiSettings(
        store: _MemStore(),
        hasGemini: true,
        hasGroq: false,
      );
      await pumpShelterApp(
        tester,
        database: openTestDatabase(profile: completedProfile),
      );
      await tester.tap(find.text('Mer'));
      await tester.pumpAndSettle();
      final y1 = tester.getTopLeft(find.text('AI-läge')).dy;
      final y2 = tester.getTopLeft(find.text('Online-tjänst')).dy;
      final y3 = tester.getTopLeft(find.text('AI-minne (offline)')).dy;
      expect(y1 < y2 && y2 < y3, isTrue);

      // AI-läge opens the shared picker with the four choices.
      await tester.tap(find.text('AI-läge'));
      await tester.pumpAndSettle();
      expect(find.byType(AiModePicker), findsOneWidget);
      for (final p in AiModePreference.values) {
        expect(
          find.descendant(
            of: find.byType(AiModePicker),
            matching: find.text(p.label),
          ),
          findsOneWidget,
        );
      }
      await tester.tapAt(const Offset(5, 5));
      await tester.pumpAndSettle();

      // Online-tjänst opens main's provider dialog; Groq has no key.
      await tester.tap(find.widgetWithText(ListTile, 'Online-tjänst'));
      await tester.pumpAndSettle();
      expect(find.text('Gemini för alla frågor'), findsOneWidget);
      expect(find.text(OnlineAiSettings.noKeyReason), findsOneWidget);
    });

    testWidgets('chip picker with injected analyzer: Groq only, forced '
        'Online-AI, then provider changed in Mer to Gemini: the picker '
        'names the service that lost its key', (tester) async {
      final keys = OnlineAiSettings(
        store: _MemStore(),
        hasGemini: false,
        hasGroq: true,
      );
      OnlineAiSettings.instance = keys;
      final s = _switching(keys: keys, probe: FakeProbe(true));
      addTearDown(s.dispose);
      await s.start();
      await tester.pumpWidget(ShelterApp(
        database: openTestDatabase(profile: completedProfile),
        installer: FakeModelInstaller(installed: true),
        analyzer: s,
      ));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(AiStatusChip));
      await tester.pumpAndSettle();
      expect(find.text(SwitchingAnalyzer.noKeyReason), findsNothing);
      await tester.tapAt(const Offset(5, 5));
      await tester.pumpAndSettle();

      keys.choice.value = OnlineAiChoice.gemini;
      await tester.tap(find.byType(AiStatusChip));
      await tester.pumpAndSettle();
      expect(find.text(SwitchingAnalyzer.noKeyReason), findsNothing);
      expect(
        find.text(OnlineAiSettings.staleReason(OnlineAiChoice.gemini)),
        findsOneWidget,
      );
    });
  });
}
