import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shelter/ai/analyzer.dart';
import 'package:shelter/ai/online_ai.dart';
import 'package:shelter/diagnostics/diag_log.dart';

import '../ui/test_app.dart';

/// Answers with its own name, or throws [failWith].
class _Engine implements ChatEngine {
  _Engine(this.name);
  final String name;
  AiErrorKind? failWith;
  int calls = 0;

  @override
  Future<EngineAvailability> availability() async =>
      const EngineAvailability.available();

  Future<String> _answer() async {
    calls++;
    if (failWith != null) throw AiException(failWith!);
    return name;
  }

  @override
  Future<ModelMessage> toolTurn(
    EngineConversation conversation, {
    required List<ToolSpec> tools,
    required ThinkingLevel thinking,
  }) async => ModelMessage(text: await _answer());

  @override
  Future<String> jsonTurn(
    EngineConversation conversation, {
    required Map<String, Object?> schema,
    required ThinkingLevel thinking,
  }) => _answer();
}

class _MemStore implements OnlineAiStore {
  _MemStore([this.saved]);
  String? saved;
  @override
  Future<String?> read() async => saved;
  @override
  Future<void> write(String choice) async => saved = choice;
}

EngineConversation _text() =>
    EngineConversation(system: 's', messages: [const UserMessage('Fråga')]);

EngineConversation _photo() => EngineConversation(
  system: 's',
  messages: [
    UserMessage('Fråga', photos: [AskPhoto(bytes: Uint8List(3))]),
  ],
);

void main() {
  late _Engine gemini;
  late _Engine groq;
  late QuotaTracker quota;

  setUp(() {
    gemini = _Engine('gemini');
    groq = _Engine('groq');
    quota = QuotaTracker();
  });

  RoutingEngine router(
    OnlineAiChoice choice, {
    bool withGemini = true,
    bool withGroq = true,
  }) {
    final settings = OnlineAiSettings(
      store: _MemStore(),
      hasGemini: withGemini,
      hasGroq: withGroq,
    )..choice.value = choice;
    return RoutingEngine(
      gemini: withGemini ? gemini : null,
      groq: withGroq ? groq : null,
      settingsOverride: settings,
      quota: quota,
    );
  }

  Future<String> ask(RoutingEngine r, EngineConversation c) async =>
      (await r.toolTurn(
        c,
        tools: const [],
        thinking: ThinkingLevel.snabb,
      )).text;

  group('Automatiskt', () {
    test('text goes to Groq, a photo goes to Gemini', () async {
      final r = router(OnlineAiChoice.auto);
      expect(await ask(r, _text()), 'groq');
      expect(await ask(r, _photo()), 'gemini');
      expect(
        await r.jsonTurn(
          _photo(),
          schema: const {},
          thinking: ThinkingLevel.snabb,
        ),
        'gemini',
        reason: 'the answer step of a photo question also goes to Gemini',
      );
    });

    for (final kind in [
      AiErrorKind.rateLimited,
      AiErrorKind.modelUnavailable,
      AiErrorKind.serviceError,
      AiErrorKind.timeout,
    ]) {
      test('Groq $kind on text: Gemini takes the step', () async {
        groq.failWith = kind;
        expect(await ask(router(OnlineAiChoice.auto), _text()), 'gemini');
        expect((groq.calls, gemini.calls), (1, 1));
      });
    }

    test('a switch to Gemini is in the diagnostic log', () async {
      final dir = Directory.systemTemp.createTempSync('online_ai_diag');
      final previous = DiagLog.instance;
      DiagLog.instance = DiagLog(directory: () async => dir, mirror: false);
      addTearDown(() {
        DiagLog.instance = previous;
        dir.deleteSync(recursive: true);
      });
      await DiagLog.instance.init();
      groq.failWith = AiErrorKind.rateLimited;
      expect(await ask(router(OnlineAiChoice.auto), _text()), 'gemini');
      expect(
        DiagLog.instance.readLines(),
        contains('W/Online-AI: _Engine gav rateLimited, provar _Engine'),
      );
    });

    test('other Groq errors are not handed to Gemini', () async {
      groq.failWith = AiErrorKind.accessDenied;
      await expectLater(
        ask(router(OnlineAiChoice.auto), _text()),
        throwsA(isA<AiException>()),
      );
      expect(gemini.calls, 0);
    });

    test('a failing Gemini photo step is not sent to Groq', () async {
      gemini.failWith = AiErrorKind.serviceError;
      await expectLater(
        ask(router(OnlineAiChoice.auto), _photo()),
        throwsA(
          isA<AiException>().having(
            (e) => e.kind,
            'kind',
            AiErrorKind.serviceError,
          ),
        ),
      );
      expect(groq.calls, 0);
    });

    test('with only one key, that service answers what it can', () async {
      expect(
        await ask(router(OnlineAiChoice.auto, withGroq: false), _text()),
        'gemini',
      );
      expect(
        await ask(router(OnlineAiChoice.auto, withGemini: false), _text()),
        'groq',
      );
    });
  });

  test('Gemini: every question goes to Gemini', () async {
    final r = router(OnlineAiChoice.gemini);
    expect(await ask(r, _text()), 'gemini');
    expect(await ask(r, _photo()), 'gemini');
    expect(groq.calls, 0);
  });

  test('Groq: text goes to Groq, with no fallback to Gemini', () async {
    final r = router(OnlineAiChoice.groq);
    expect(await ask(r, _text()), 'groq');
    groq.failWith = AiErrorKind.rateLimited;
    await expectLater(ask(r, _text()), throwsA(isA<AiException>()));
    expect(gemini.calls, 0);
  });

  test(
    'a choice without its key: not available, and nothing is sent',
    () async {
      final r = router(OnlineAiChoice.groq, withGroq: false);
      expect((await r.availability()).isAvailable, isFalse);
      await expectLater(
        ask(r, _text()),
        throwsA(
          isA<AiException>().having(
            (e) => e.kind,
            'kind',
            AiErrorKind.notConfigured,
          ),
        ),
      );
      expect(gemini.calls, 0);
    },
  );

  group('the setting', () {
    test('is saved and restored; junk means Automatiskt', () async {
      final store = _MemStore();
      await OnlineAiSettings(store: store).select(OnlineAiChoice.groq);
      expect(store.saved, 'groq');

      final restored = OnlineAiSettings(store: _MemStore('groq'));
      await restored.load();
      expect(restored.choice.value, OnlineAiChoice.groq);

      final junk = OnlineAiSettings(store: _MemStore('lila'));
      await junk.load();
      expect(junk.choice.value, OnlineAiChoice.auto);
    });

    test('staleChoice: the saved service lost its key, another has one', () {
      OnlineAiSettings keys({required bool gemini, required bool groq}) =>
          OnlineAiSettings(
            store: _MemStore(),
            hasGemini: gemini,
            hasGroq: groq,
          );

      final onlyGroq = keys(gemini: false, groq: true);
      expect(onlyGroq.staleChoice, isNull); // Automatiskt still works
      onlyGroq.choice.value = OnlineAiChoice.groq;
      expect(onlyGroq.staleChoice, isNull);
      onlyGroq.choice.value = OnlineAiChoice.gemini;
      expect(onlyGroq.staleChoice, OnlineAiChoice.gemini);

      final onlyGemini = keys(gemini: true, groq: false)
        ..choice.value = OnlineAiChoice.groq;
      expect(onlyGemini.staleChoice, OnlineAiChoice.groq);

      // No key at all is not "stale": the plain no-key text applies.
      final none = keys(gemini: false, groq: false)
        ..choice.value = OnlineAiChoice.gemini;
      expect(none.staleChoice, isNull);
    });

    test('stale-key texts name the service', () {
      expect(
        OnlineAiSettings.staleWarning(OnlineAiChoice.gemini),
        'Gemini saknar nyckel i den här versionen av appen. '
        'Välj en annan tjänst.',
      );
      expect(
        OnlineAiSettings.staleReason(OnlineAiChoice.groq),
        'Den valda online-tjänsten (Groq) saknar nyckel. '
        'Byt under Mer, Online-tjänst.',
      );
    });

    test('a service can be chosen only with its key', () {
      final onlyGroq = OnlineAiSettings(
        store: _MemStore(),
        hasGemini: false,
        hasGroq: true,
      );
      expect(onlyGroq.canChoose(OnlineAiChoice.auto), isTrue);
      expect(onlyGroq.canChoose(OnlineAiChoice.groq), isTrue);
      expect(onlyGroq.canChoose(OnlineAiChoice.gemini), isFalse);
    });
  });

  group('Mer → Online-tjänst', () {
    Future<_MemStore> openMer(
      WidgetTester tester, {
      bool hasGemini = true,
      bool hasGroq = true,
    }) async {
      final store = _MemStore();
      OnlineAiSettings.instance = OnlineAiSettings(
        store: store,
        hasGemini: hasGemini,
        hasGroq: hasGroq,
      );
      addTearDown(() => OnlineAiSettings.instance = OnlineAiSettings());
      await pumpShelterApp(
        tester,
        database: openTestDatabase(profile: completedProfile),
      );
      await tester.tap(find.text('Mer'));
      await tester.pumpAndSettle();
      return store;
    }

    testWidgets('choosing Groq is shown and saved', (tester) async {
      final store = await openMer(tester);
      expect(find.text('Automatiskt'), findsOneWidget);
      await tester.tap(find.widgetWithText(ListTile, 'Online-tjänst'));
      await tester.pumpAndSettle();
      expect(
        find.text('Groq för textfrågor, Gemini för frågor med bild'),
        findsOneWidget,
      );
      await tester.tap(find.text('Groq'));
      await tester.pumpAndSettle();
      expect(store.saved, 'groq');
      expect(OnlineAiSettings.instance.choice.value, OnlineAiChoice.groq);
      expect(find.text('Groq'), findsOneWidget);
    });

    testWidgets('a service without a key is greyed out', (tester) async {
      await openMer(tester, hasGemini: false);
      await tester.tap(find.widgetWithText(ListTile, 'Online-tjänst'));
      await tester.pumpAndSettle();
      expect(find.text(OnlineAiSettings.noKeyReason), findsOneWidget);
    });

    testWidgets('no key at all: the row says Saknas', (tester) async {
      await openMer(tester, hasGemini: false, hasGroq: false);
      expect(find.text('Saknas'), findsOneWidget);
      expect(
        find.text('Saknar nyckel i den här versionen av appen.'),
        findsOneWidget,
      );
      expect(find.textContaining('Välj en annan tjänst'), findsNothing);
    });

    testWidgets('saved Gemini, only a Groq key: the row warns until '
        'another service is chosen', (tester) async {
      const warning =
          'Gemini saknar nyckel i den här versionen av appen. '
          'Välj en annan tjänst.';
      final store = _MemStore('gemini');
      OnlineAiSettings.instance = OnlineAiSettings(
        store: store,
        hasGemini: false,
        hasGroq: true,
      );
      addTearDown(() => OnlineAiSettings.instance = OnlineAiSettings());
      await OnlineAiSettings.instance.load();
      await pumpShelterApp(
        tester,
        database: openTestDatabase(profile: completedProfile),
      );
      await tester.tap(find.text('Mer'));
      await tester.pumpAndSettle();

      final row = find.widgetWithText(ListTile, 'Online-tjänst');
      expect(
        find.descendant(of: row, matching: find.text('Gemini')),
        findsOneWidget,
        reason: 'the saved choice is shown, not silently changed',
      );
      final text = tester.widget<Text>(
        find.descendant(of: row, matching: find.text(warning)),
      );
      final context = tester.element(row);
      expect(text.style?.color, Theme.of(context).colorScheme.error);
      expect(store.saved, 'gemini');

      // In the dialog Gemini is greyed out with the no-key text.
      await tester.tap(row);
      await tester.pumpAndSettle();
      final gemini = tester.widget<RadioListTile<OnlineAiChoice>>(
        find.widgetWithText(RadioListTile<OnlineAiChoice>, 'Gemini'),
      );
      expect(gemini.enabled, isFalse);
      expect(find.text(OnlineAiSettings.noKeyReason), findsOneWidget);

      await tester.tap(find.text('Groq'));
      await tester.pumpAndSettle();
      expect(store.saved, 'groq');
      expect(find.text(warning), findsNothing);
    });
  });
}
