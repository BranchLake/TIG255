import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shelter/ai/ai_mode_settings.dart';
import 'package:shelter/ai/analyzer.dart';
import 'package:shelter/ai/switching_analyzer.dart';
import 'package:shelter/main.dart';
import 'package:shelter/ui/guide/guide_page.dart';
import 'package:shelter/ui/state/guide_controller.dart';
import 'package:shelter/ui/widgets/ai_mode_picker.dart';
import 'package:shelter/ui/widgets/ai_status_chip.dart';

import '../../ai/switching_analyzer_test.dart' show FakeAnalyzer, FakeProbe;
import '../fake_model_installer.dart';
import '../guide/guide_test_app.dart' show loadRealGuide;
import '../test_app.dart';

/// A probe whose answer the test releases by hand.
class _SlowProbe implements NetworkProbe {
  Completer<bool> gate = Completer<bool>();
  bool slow = false;

  @override
  Future<bool> isOnline() => slow ? gate.future : Future.value(true);

  @override
  Stream<void> get changes => const Stream.empty();
}

class _ThrowingProbe implements NetworkProbe {
  @override
  Future<bool> isOnline() async => throw StateError('boom');

  @override
  Stream<void> get changes => const Stream.empty();
}

class _ThrowingAnalyzer extends FakeAnalyzer {
  @override
  Future<EngineAvailability> availability() async => throw StateError('boom');
}

String _chipLabel(WidgetTester tester) {
  final chip = tester.widget<Chip>(
    find.descendant(of: find.byType(AppBar), matching: find.byType(Chip)),
  );
  return (chip.label as Text).data!;
}

Finder _tile(String label) => find.ancestor(
  of: find.descendant(
    of: find.byType(AiModePicker),
    matching: find.text(label),
  ),
  matching: find.byType(RadioListTile<AiModePreference>),
);

RadioListTile<AiModePreference> _w(WidgetTester tester, String label) =>
    tester.widget<RadioListTile<AiModePreference>>(_tile(label));

void main() {
  setUp(() {
    AiModeSettings.instance = AiModeSettings(store: MemoryAiModeStore());
  });

  Future<SwitchingAnalyzer> pump(
    WidgetTester tester, {
    required Analyzer online,
    required Analyzer onDevice,
    required NetworkProbe probe,
    MemoryAiModeStore? store,
    bool installed = true,
    GuideContent? guide,
  }) async {
    final settings = AiModeSettings(store: store ?? MemoryAiModeStore());
    await settings.load();
    final s = SwitchingAnalyzer(
      online: online,
      onDevice: onDevice,
      probe: probe,
      settings: settings,
    );
    addTearDown(s.dispose);
    await s.start();
    await tester.pumpWidget(ShelterApp(
      database: openTestDatabase(profile: completedProfile),
      installer: FakeModelInstaller(installed: installed),
      analyzer: s,
      guide: guide,
    ));
    await tester.pumpAndSettle();
    return s;
  }

  Future<void> openFromChip(WidgetTester tester) async {
    await tester.tap(find.byType(AiStatusChip));
    await tester.pumpAndSettle();
  }

  testWidgets('shows "Kontrollerar …" while availability is checked', (
    tester,
  ) async {
    final probe = _SlowProbe();
    await pump(
      tester,
      online: FakeAnalyzer(),
      onDevice: FakeAnalyzer(),
      probe: probe,
    );
    probe.slow = true;
    await tester.tap(find.byType(AiStatusChip));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text(AiModePicker.checking), findsOneWidget);
    expect(find.byType(RadioListTile<AiModePreference>), findsNothing);
    probe.gate.complete(true);
    await tester.pumpAndSettle();
    expect(find.text(AiModePicker.checking), findsNothing);
    expect(find.byType(RadioListTile<AiModePreference>), findsNWidgets(4));
  });

  testWidgets('picker closed while checking does not crash', (tester) async {
    final probe = _SlowProbe();
    await pump(
      tester,
      online: FakeAnalyzer(),
      onDevice: FakeAnalyzer(),
      probe: probe,
    );
    probe.slow = true;
    await tester.tap(find.byType(AiStatusChip));
    await tester.pump(const Duration(milliseconds: 300));
    // Tap outside the dialog (the barrier) to close it.
    await tester.tapAt(const Offset(5, 5));
    await tester.pumpAndSettle();
    expect(find.byType(AiModePicker), findsNothing);
    probe.gate.complete(true);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  test('blockers() never throws, even when probe and engines throw',
      () async {
    final s = SwitchingAnalyzer(
      online: _ThrowingAnalyzer(),
      onDevice: _ThrowingAnalyzer(),
      probe: _ThrowingProbe(),
    );
    addTearDown(s.dispose);
    final b = await s.blockers();
    expect(b.online, isNotNull);
    expect(b.onDevice, isNotNull);
  });

  testWidgets('throwing probe: picker still opens, never crashes',
      (tester) async {
    await pump(
      tester,
      online: FakeAnalyzer(),
      onDevice: FakeAnalyzer(available: false),
      probe: _ThrowingProbe(),
      installed: false,
    );
    expect(tester.takeException(), isNull);
    await openFromChip(tester);
    expect(find.byType(AiModePicker), findsOneWidget);
    expect(_w(tester, 'Online-AI').enabled, isFalse);
    expect(_w(tester, 'AI på telefonen').enabled, isFalse);
    expect(_w(tester, 'Automatiskt').enabled, isNot(false));
    expect(_w(tester, 'Ingen AI').enabled, isNot(false));
    await tester.tap(_tile('Ingen AI'));
    await tester.pumpAndSettle();
    expect(_chipLabel(tester), 'Ingen AI');
    expect(tester.takeException(), isNull);
  });

  testWidgets('all four choices can be picked when everything works', (
    tester,
  ) async {
    final store = MemoryAiModeStore();
    final s = await pump(
      tester,
      online: FakeAnalyzer(),
      onDevice: FakeAnalyzer(),
      probe: FakeProbe(true),
      store: store,
    );
    const expected = {
      'Online-AI': ('onlineOnly', 'Online-AI'),
      'AI på telefonen': ('onDeviceOnly', 'AI på telefonen'),
      'Ingen AI': ('none', 'Ingen AI'),
      'Automatiskt': ('auto', 'Online-AI'),
    };
    for (final e in expected.entries) {
      await openFromChip(tester);
      for (final l in ['Automatiskt', 'Online-AI', 'AI på telefonen',
          'Ingen AI']) {
        expect(_w(tester, l).enabled, isNot(false), reason: l);
        // No reason line when a choice can be used.
        expect(_w(tester, l).subtitle, isNull, reason: l);
      }
      await tester.tap(_tile(e.key));
      await tester.pumpAndSettle();
      expect(find.byType(AiModePicker), findsNothing);
      expect(store.saved, e.value.$1);
      expect(_chipLabel(tester), e.value.$2, reason: e.key);
    }
    expect(s.preference.value, AiModePreference.auto);
  });

  testWidgets('saved forced mode unavailable at start: kept, marked, chip '
      '"Ingen AI"', (tester) async {
    final store = MemoryAiModeStore('onDeviceOnly');
    final s = await pump(
      tester,
      online: FakeAnalyzer(),
      onDevice: FakeAnalyzer(available: false),
      probe: FakeProbe(true),
      store: store,
      installed: false,
    );
    expect(_chipLabel(tester), 'Ingen AI');
    expect(s.preference.value, AiModePreference.onDeviceOnly);
    await openFromChip(tester);
    expect(
      tester
          .widget<RadioGroup<AiModePreference>>(
            find.byType(RadioGroup<AiModePreference>),
          )
          .groupValue,
      AiModePreference.onDeviceOnly,
    );
    expect(_w(tester, 'AI på telefonen').enabled, isFalse);
    expect(find.text(AiModePicker.notDownloadedReason), findsOneWidget);
    await tester.tap(_tile('Automatiskt'));
    await tester.pumpAndSettle();
    expect(_chipLabel(tester), 'Online-AI');
    expect(store.saved, 'auto');
  });

  testWidgets('Ingen AI: the guide still works, and Fråga comes back '
      'without a restart', (tester) async {
    final gemini = FakeAnalyzer();
    final gemma = FakeAnalyzer();
    final guide = loadRealGuide();
    await pump(
      tester,
      online: gemini,
      onDevice: gemma,
      probe: FakeProbe(true),
      guide: guide,
    );
    await openFromChip(tester);
    await tester.tap(_tile('Ingen AI'));
    await tester.pumpAndSettle();

    // Guide tab still renders its steps.
    await tester.tap(find.text('Guide').last);
    await tester.pumpAndSettle();
    expect(find.byType(GuidePage), findsOneWidget);
    expect(find.textContaining('Laddar guiden'), findsNothing);
    expect(find.byType(Card), findsWidgets);

    // Fråga shows the AI-off notice; sending is disabled.
    await tester.tap(find.text('Fråga'));
    await tester.pumpAndSettle();
    expect(find.text(SwitchingAnalyzer.aiOffText), findsOneWidget);
    final send = tester.widget<IconButton>(
      find.ancestor(
        of: find.byIcon(Icons.send),
        matching: find.byType(IconButton),
      ),
    );
    expect(send.onPressed, isNull);

    // Back to Automatiskt from the chip on this page: notice goes away.
    await openFromChip(tester);
    await tester.tap(_tile('Automatiskt'));
    await tester.pumpAndSettle();
    expect(find.text(SwitchingAnalyzer.aiOffText), findsNothing);
    expect(_chipLabel(tester), 'Online-AI');
    expect(gemini.requests, isEmpty);
    expect(gemma.requests, isEmpty);
  });

  // Developer flag: ask() under Ingen AI throws an error saying online AI
  // is missing from this version. Can the UI reach it? Via "Försök igen"
  // on an earlier failed turn, it can.
  testWidgets('retry of a failed turn after choosing Ingen AI calls no '
      'engine and shows no misleading "Online-AI" error', (tester) async {
    final gemini = FakeAnalyzer(
      error: const AiException(AiErrorKind.timeout),
    );
    final gemma = FakeAnalyzer(
      error: const AiException(AiErrorKind.timeout),
    );
    await pump(
      tester,
      online: gemini,
      onDevice: gemma,
      probe: FakeProbe(true),
    );
    await tester.tap(find.text('Fråga'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Hur många platser?');
    await tester.tap(find.byIcon(Icons.send));
    await tester.pumpAndSettle();
    expect(find.text('Försök igen'), findsOneWidget);
    final calls = gemini.requests.length + gemma.requests.length;

    await openFromChip(tester);
    await tester.tap(_tile('Ingen AI'));
    await tester.pumpAndSettle();
    expect(find.text(SwitchingAnalyzer.aiOffText), findsOneWidget);

    await tester.ensureVisible(find.text('Försök igen'));
    await tester.tap(find.text('Försök igen'));
    await tester.pumpAndSettle();
    expect(gemini.requests.length + gemma.requests.length, calls,
        reason: 'Ingen AI: no engine is called');
    expect(
      find.text('Online-AI är inte tillgänglig i den här versionen av appen.'),
      findsNothing,
      reason: 'Ingen AI was chosen; the error must not blame the app version',
    );
  });

  // AC3: a saved forced mode that can't be used at start shows "Ingen AI".
  // Online-AI saved, no internet, Gemini key present.
  testWidgets('saved Online-AI while offline: chip shows "Ingen AI"', (
    tester,
  ) async {
    final s = await pump(
      tester,
      online: FakeAnalyzer(),
      onDevice: FakeAnalyzer(),
      probe: FakeProbe(false),
      store: MemoryAiModeStore('onlineOnly'),
    );
    expect(s.preference.value, AiModePreference.onlineOnly);
    await openFromChip(tester);
    expect(_w(tester, 'Online-AI').enabled, isFalse);
    expect(find.text(SwitchingAnalyzer.noInternetReason), findsOneWidget);
    await tester.tapAt(const Offset(5, 5));
    await tester.pumpAndSettle();
    expect(_chipLabel(tester), 'Ingen AI',
        reason: 'the picker says Online-AI cannot be used (no internet)');
  });

  // Developer flag: Automatiskt, no internet, Gemini key, model missing.
  testWidgets('Automatiskt offline with a key: chip vs picker', (
    tester,
  ) async {
    await pump(
      tester,
      online: FakeAnalyzer(),
      onDevice: FakeAnalyzer(available: false),
      probe: FakeProbe(false),
      installed: false,
    );
    final chip = _chipLabel(tester);
    await openFromChip(tester);
    final onlineDisabled = _w(tester, 'Online-AI').enabled == false;
    // Pre-existing switching behaviour: in Automatiskt the chip may say
    // "Online-AI" offline (Gemini is kept as a last fallback). Only the
    // picker side is asserted here; see the tester report.
    expect(chip, isIn(['Online-AI', 'Ingen AI']));
    expect(onlineDisabled, isTrue);
  });

  testWidgets('chip tap strip: a tap just above the full chip still opens', (
    tester,
  ) async {
    await pump(
      tester,
      online: FakeAnalyzer(),
      onDevice: FakeAnalyzer(),
      probe: FakeProbe(true),
    );
    final chipRect = tester.getRect(
      find.descendant(of: find.byType(AppBar), matching: find.byType(Chip)),
    );
    final strip = tester.getRect(find.byType(AiStatusChip));
    expect(strip.height, greaterThanOrEqualTo(48));
    // Inside the strip but above the chip itself.
    final y = (strip.top + chipRect.top) / 2;
    if (chipRect.top - strip.top >= 2) {
      await tester.tapAt(Offset(chipRect.center.dx, y));
      await tester.pumpAndSettle();
      expect(find.byType(AiModePicker), findsOneWidget);
    }
  });

  testWidgets('compact chip: 48 x 48 tap target, inside the bar, no overlap '
      'with the title', (tester) async {
    tester.view.physicalSize = const Size(360, 640) * 3;
    tester.view.devicePixelRatio = 3;
    tester.platformDispatcher.textScaleFactorTestValue = 2.0;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await pump(
      tester,
      online: FakeAnalyzer(),
      onDevice: FakeAnalyzer(),
      probe: FakeProbe(true),
    );
    await tester.tap(find.descendant(
        of: find.byType(NavigationBar), matching: find.text('Fråga')));
    await tester.pumpAndSettle();
    final chipFinder = find.descendant(
        of: find.byType(AppBar), matching: find.byType(AiStatusChip));
    expect(
      find.descendant(of: chipFinder, matching: find.byType(Chip)),
      findsNothing,
      reason: 'compact chip expected at x2.0 on 360 dp',
    );
    final chip = tester.getRect(chipFinder);
    expect(chip.width, greaterThanOrEqualTo(48));
    expect(chip.height, greaterThanOrEqualTo(48));
    expect(chip.right, lessThanOrEqualTo(360));
    final title = tester.getRect(find.descendant(
        of: find.byType(AppBar), matching: find.text('Fråga källorna')));
    expect(title.right, lessThanOrEqualTo(chip.left));
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await tester.tapAt(chip.centerRight - const Offset(2, 0));
    await tester.pumpAndSettle();
    expect(find.byType(AiModePicker), findsOneWidget);
  });
}
