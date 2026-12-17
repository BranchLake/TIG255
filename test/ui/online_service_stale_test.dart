// Tester checks for the "Online-tjänst" rename, the one missing-key text and
// the stale-key warning (the saved service lost its key in this build).
// Uses the real RoutingEngine with real Gemini/Groq engines given test keys.

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shelter/agent/agent_analyzer.dart';
import 'package:shelter/ai/ai_mode_settings.dart';
import 'package:shelter/ai/gemini/gemini_engine.dart';
import 'package:shelter/ai/groq/groq_engine.dart';
import 'package:shelter/ai/online_ai.dart';
import 'package:shelter/ai/switching_analyzer.dart';
import 'package:shelter/main.dart';
import 'package:shelter/ui/widgets/ai_status_chip.dart';

import '../agent/fakes.dart';
import '../ai/switching_analyzer_test.dart' show FakeAnalyzer, FakeProbe;
import 'fake_model_installer.dart';
import 'test_app.dart';

class _MemStore implements OnlineAiStore {
  _MemStore([this.saved]);
  String? saved;
  int writes = 0;
  @override
  Future<String?> read() async => saved;
  @override
  Future<void> write(String choice) async {
    writes++;
    saved = choice;
  }
}

/// staleChoice throws: the picker must fall back to the plain text.
class _ThrowingSettings extends OnlineAiSettings {
  _ThrowingSettings()
      : super(store: _MemStore(), hasGemini: false, hasGroq: true);
  @override
  OnlineAiChoice? get staleChoice => throw StateError('boom');
}

SwitchingAnalyzer _realSwitching(OnlineAiSettings keys, {bool online = true}) =>
    SwitchingAnalyzer(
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
      onDevice: FakeAnalyzer(available: false),
      probe: FakeProbe(online),
      settings: AiModeSettings(store: MemoryAiModeStore()),
      onlineSettingsOverride: keys,
    );

const _oldText = 'Finns inte i den här versionen av appen';

void main() {
  setUp(() {
    AiModeSettings.instance = AiModeSettings(store: MemoryAiModeStore());
  });
  tearDown(() => OnlineAiSettings.instance = OnlineAiSettings());

  group('blockers with the real RoutingEngine', () {
    test('saved Groq, only a Gemini key: the reason names Groq', () async {
      final keys = OnlineAiSettings(
        store: _MemStore('groq'),
        hasGemini: true,
        hasGroq: false,
      );
      await keys.load();
      final s = _realSwitching(keys);
      addTearDown(s.dispose);
      expect(
        (await s.blockers()).online,
        'Den valda online-tjänsten (Groq) saknar nyckel. '
        'Byt under Mer, Online-tjänst.',
      );
      expect(keys.choice.value, OnlineAiChoice.groq);
    });

    test('saved Gemini, only a Groq key: the reason names Gemini', () async {
      final store = _MemStore('gemini');
      final keys =
          OnlineAiSettings(store: store, hasGemini: false, hasGroq: true);
      await keys.load();
      final s = _realSwitching(keys);
      addTearDown(s.dispose);
      expect(
        (await s.blockers()).online,
        'Den valda online-tjänsten (Gemini) saknar nyckel. '
        'Byt under Mer, Online-tjänst.',
      );
      expect(store.writes, 0, reason: 'never changed silently');
    });

    test('Automatiskt is never stale: online usable with one key', () async {
      for (final (gemini, groq) in [(true, false), (false, true)]) {
        final keys = OnlineAiSettings(
          store: _MemStore('auto'),
          hasGemini: gemini,
          hasGroq: groq,
        );
        await keys.load();
        expect(keys.staleChoice, isNull);
        final s = _realSwitching(keys);
        addTearDown(s.dispose);
        expect((await s.blockers()).online, isNull);
      }
    });

    test('no key at all: the plain text, even with a saved service',
        () async {
      final keys = OnlineAiSettings(
        store: _MemStore('gemini'),
        hasGemini: false,
        hasGroq: false,
      );
      await keys.load();
      final s = _realSwitching(keys);
      addTearDown(s.dispose);
      expect(
        (await s.blockers()).online,
        'Saknar nyckel i den här versionen av appen.',
      );
    });

    test('stale and offline: the key reason wins over no internet', () async {
      final keys = OnlineAiSettings(
        store: _MemStore('gemini'),
        hasGemini: false,
        hasGroq: true,
      );
      await keys.load();
      final s = _realSwitching(keys, online: false);
      addTearDown(s.dispose);
      expect(
        (await s.blockers()).online,
        OnlineAiSettings.staleReason(OnlineAiChoice.gemini),
      );
    });

    test('a throwing lookup gives the plain text, no crash', () async {
      final keys = _ThrowingSettings()..choice.value = OnlineAiChoice.gemini;
      final s = SwitchingAnalyzer(
        online: FakeAnalyzer(available: false),
        onDevice: FakeAnalyzer(available: false),
        probe: FakeProbe(true),
        settings: AiModeSettings(store: MemoryAiModeStore()),
        onlineSettingsOverride: keys,
      );
      addTearDown(s.dispose);
      expect((await s.blockers()).online, SwitchingAnalyzer.noKeyReason);
    });
  });

  group('picker and Mer, real engines', () {
    Future<_MemStore> pumpApp(
      WidgetTester tester, {
      required String saved,
      required bool gemini,
      required bool groq,
      double textScale = 1.0,
    }) async {
      final store = _MemStore(saved);
      final keys =
          OnlineAiSettings(store: store, hasGemini: gemini, hasGroq: groq);
      await keys.load();
      OnlineAiSettings.instance = keys;
      final s = _realSwitching(keys);
      addTearDown(s.dispose);
      await s.start();
      tester.platformDispatcher.textScaleFactorTestValue = textScale;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await tester.pumpWidget(ShelterApp(
        database: openTestDatabase(profile: completedProfile),
        installer: FakeModelInstaller(installed: true),
        analyzer: s,
      ));
      await tester.pumpAndSettle();
      return store;
    }

    testWidgets('chip picker: saved Groq without key names Groq',
        (tester) async {
      await pumpApp(tester, saved: 'groq', gemini: true, groq: false);
      await tester.tap(find.byType(AiStatusChip));
      await tester.pumpAndSettle();
      expect(
        find.text('Den valda online-tjänsten (Groq) saknar nyckel. '
            'Byt under Mer, Online-tjänst.'),
        findsOneWidget,
      );
      expect(find.text('Online-AI'), findsWidgets,
          reason: 'the picker choice still says Online-AI');
      expect(find.textContaining(_oldText), findsNothing);
      expect(find.textContaining('Saknar nyckel i den här'), findsNothing);
    });

    testWidgets('Mer: saved Groq without key warns in red; picking '
        'Automatiskt saves it and clears the picker reason too',
        (tester) async {
      const warning = 'Groq saknar nyckel i den här versionen av appen. '
          'Välj en annan tjänst.';
      final store =
          await pumpApp(tester, saved: 'groq', gemini: true, groq: false);
      await tester.tap(find.text('Mer'));
      await tester.pumpAndSettle();
      final row = find.widgetWithText(ListTile, 'Online-tjänst');
      expect(find.descendant(of: row, matching: find.text('Groq')),
          findsOneWidget);
      final t = tester.widget<Text>(
          find.descendant(of: row, matching: find.text(warning)));
      expect(t.style?.color,
          Theme.of(tester.element(row)).colorScheme.error);

      // Dismissing the dialog changes nothing.
      await tester.tap(row);
      await tester.pumpAndSettle();
      expect(find.text('Online-tjänst'), findsNWidgets(2)); // row + title
      final groqTile = tester.widget<RadioListTile<OnlineAiChoice>>(
          find.widgetWithText(RadioListTile<OnlineAiChoice>, 'Groq'));
      expect(groqTile.enabled, isFalse);
      expect(find.text('Saknar nyckel i den här versionen av appen.'),
          findsOneWidget);
      await tester.tapAt(const Offset(5, 5));
      await tester.pumpAndSettle();
      expect(store.saved, 'groq');
      expect(store.writes, 0);
      expect(find.text(warning), findsOneWidget);

      await tester.tap(row);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Automatiskt').last);
      await tester.pumpAndSettle();
      expect(store.saved, 'auto');
      expect(find.text(warning), findsNothing);

      // The picker no longer blocks Online-AI.
      await tester.tap(find.byType(AiStatusChip));
      await tester.pumpAndSettle();
      expect(find.textContaining('Den valda online-tjänsten'), findsNothing);
      expect(find.text(SwitchingAnalyzer.noKeyReason), findsNothing);
    });

    testWidgets('Mer at large text: the warning is shown in red, stacked, '
        'without overflow', (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.625;
      addTearDown(tester.view.reset);
      await pumpApp(tester,
          saved: 'gemini', gemini: false, groq: true, textScale: 2.0);
      await tester.tap(find.text('Mer'));
      await tester.pumpAndSettle();
      const warning = 'Gemini saknar nyckel i den här versionen av appen. '
          'Välj en annan tjänst.';
      await tester.scrollUntilVisible(find.text(warning), 100,
          scrollable: find.byType(Scrollable).first);
      final row = find.widgetWithText(ListTile, 'Online-tjänst');
      final t = tester.widget<Text>(
          find.descendant(of: row, matching: find.text(warning)));
      expect(t.style?.color,
          Theme.of(tester.element(row)).colorScheme.error);
      // Value sits under the title (stacked layout): Gemini above warning.
      final value = find.descendant(of: row, matching: find.text('Gemini'));
      expect(tester.getTopLeft(value).dy,
          lessThan(tester.getTopLeft(find.text(warning)).dy));
      expect(tester.takeException(), isNull);
    });

    testWidgets('Mer, no key at all with saved Gemini: plain text only',
        (tester) async {
      await pumpApp(tester, saved: 'gemini', gemini: false, groq: false);
      await tester.tap(find.text('Mer'));
      await tester.pumpAndSettle();
      final row = find.widgetWithText(ListTile, 'Online-tjänst');
      expect(find.descendant(of: row, matching: find.text('Saknas')),
          findsOneWidget);
      expect(
          find.descendant(
              of: row,
              matching:
                  find.text('Saknar nyckel i den här versionen av appen.')),
          findsOneWidget);
      expect(find.textContaining('Välj en annan tjänst'), findsNothing);
      expect(find.textContaining(_oldText), findsNothing);

      await tester.tap(find.byType(AiStatusChip));
      await tester.pumpAndSettle();
      expect(find.text('Saknar nyckel i den här versionen av appen.'),
          findsWidgets);
      expect(find.textContaining('Den valda online-tjänsten'), findsNothing);
    });
  });
}
