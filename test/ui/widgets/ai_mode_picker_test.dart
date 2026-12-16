import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shelter/ai/ai_mode_settings.dart';
import 'package:shelter/ai/switching_analyzer.dart';
import 'package:shelter/main.dart';
import 'package:shelter/ui/widgets/ai_mode_picker.dart';
import 'package:shelter/ui/widgets/ai_status_chip.dart';

import '../../ai/switching_analyzer_test.dart' show FakeAnalyzer, FakeProbe;
import '../fake_model_installer.dart';
import '../test_app.dart';

String _chipLabel(WidgetTester tester) {
  final chip = tester.widget<Chip>(
    find.descendant(of: find.byType(AppBar), matching: find.byType(Chip)),
  );
  return (chip.label as Text).data!;
}

void main() {
  late FakeAnalyzer gemini, gemma;
  late FakeProbe probe;
  late MemoryAiModeStore store;
  late SwitchingAnalyzer switching;

  setUp(() {
    gemini = FakeAnalyzer();
    gemma = FakeAnalyzer();
    probe = FakeProbe(true);
    store = MemoryAiModeStore();
    AiModeSettings.instance = AiModeSettings(store: MemoryAiModeStore());
  });

  Future<void> pump(WidgetTester tester, {bool installed = true}) async {
    final settings = AiModeSettings(store: store);
    await settings.load();
    switching = SwitchingAnalyzer(
      online: gemini,
      onDevice: gemma,
      probe: probe,
      settings: settings,
    );
    addTearDown(switching.dispose);
    await switching.start();
    await tester.pumpWidget(ShelterApp(
      database: openTestDatabase(profile: completedProfile),
      installer: FakeModelInstaller(installed: installed),
      analyzer: switching,
    ));
    await tester.pumpAndSettle();
  }

  Future<void> openFromChip(WidgetTester tester) async {
    await tester.tap(find.byType(AiStatusChip));
    await tester.pumpAndSettle();
    expect(find.byType(AiModePicker), findsOneWidget);
  }

  Finder tile(String label) => find.ancestor(
    of: find.descendant(
      of: find.byType(AiModePicker),
      matching: find.text(label),
    ),
    matching: find.byType(RadioListTile<AiModePreference>),
  );

  testWidgets('chip opens the picker; choosing applies, saves and closes', (
    tester,
  ) async {
    await pump(tester);
    expect(_chipLabel(tester), 'Online-AI');
    await openFromChip(tester);

    // Four choices, in order, the current one marked.
    final labels = [
      for (final t in tester.widgetList<RadioListTile<AiModePreference>>(
        find.byType(RadioListTile<AiModePreference>),
      ))
        (t.title! as Text).data,
    ];
    expect(labels, ['Automatiskt', 'Online-AI', 'AI på telefonen', 'Ingen AI']);
    expect(
      tester.widget<RadioGroup<AiModePreference>>(
        find.byType(RadioGroup<AiModePreference>),
      ).groupValue,
      AiModePreference.auto,
    );

    await tester.tap(tile('Ingen AI'));
    await tester.pumpAndSettle();
    expect(find.byType(AiModePicker), findsNothing);
    expect(_chipLabel(tester), 'Ingen AI');
    expect(store.saved, 'none');
    expect(gemini.requests, isEmpty);
    expect(gemma.requests, isEmpty);

    // The Ask page shows its no-AI state.
    await tester.tap(find.text('Fråga'));
    await tester.pumpAndSettle();
    expect(find.text(SwitchingAnalyzer.aiOffText), findsOneWidget);

    // Back to a forced engine.
    await openFromChip(tester);
    await tester.tap(tile('AI på telefonen'));
    await tester.pumpAndSettle();
    expect(_chipLabel(tester), 'AI på telefonen');
    expect(store.saved, 'onDeviceOnly');
    expect(find.text(SwitchingAnalyzer.aiOffText), findsNothing);
  });

  testWidgets('unavailable choices are disabled with a Swedish reason', (
    tester,
  ) async {
    probe.online = false;
    gemma.available = false;
    await pump(tester, installed: false);
    await openFromChip(tester);

    expect(find.text(SwitchingAnalyzer.noInternetReason), findsOneWidget);
    expect(find.text(AiModePicker.notDownloadedReason), findsOneWidget);
    RadioListTile<AiModePreference> w(String l) =>
        tester.widget<RadioListTile<AiModePreference>>(tile(l));
    expect(w('Online-AI').enabled, isFalse);
    expect(w('AI på telefonen').enabled, isFalse);
    expect(w('Automatiskt').enabled, isNot(false));
    expect(w('Ingen AI').enabled, isNot(false));

    // A disabled choice can't be picked.
    await tester.tap(tile('Online-AI'));
    await tester.pumpAndSettle();
    expect(find.byType(AiModePicker), findsOneWidget);
    expect(switching.preference.value, AiModePreference.auto);
    expect(store.saved, isNull);
  });

  testWidgets('no Gemini key: Online-AI says so', (tester) async {
    gemini.available = false;
    await pump(tester);
    await openFromChip(tester);
    expect(find.text(SwitchingAnalyzer.noKeyReason), findsOneWidget);
  });

  testWidgets('Mer opens the same picker and shares the state', (
    tester,
  ) async {
    await pump(tester);
    await tester.tap(find.text('Mer'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('AI-läge'));
    await tester.pumpAndSettle();
    expect(find.byType(AiModePicker), findsOneWidget);
    await tester.tap(tile('Online-AI'));
    await tester.pumpAndSettle();
    expect(switching.preference.value, AiModePreference.onlineOnly);
    expect(store.saved, 'onlineOnly');
    // The row shows the choice; the chip picker marks it.
    expect(find.text('Online-AI'), findsWidgets);
    await openFromChip(tester);
    expect(
      tester.widget<RadioGroup<AiModePreference>>(
        find.byType(RadioGroup<AiModePreference>),
      ).groupValue,
      AiModePreference.onlineOnly,
    );
  });

  testWidgets('compact chip opens the picker too, and is a button', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 640) * 3;
    tester.view.devicePixelRatio = 3;
    tester.platformDispatcher.textScaleFactorTestValue = 2.0;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await pump(tester);
    expect(
      find.descendant(of: find.byType(AppBar), matching: find.byType(Chip)),
      findsNothing,
      reason: 'compact chip expected at x2.0 on 360 dp',
    );
    expect(tester.getSize(find.byType(AiStatusChip)), const Size(48, 48));
    final handle = tester.ensureSemantics();
    expect(
      tester.getSemantics(find.bySemanticsLabel('AI-läge: Online-AI')),
      matchesSemantics(
        label: 'AI-läge: Online-AI',
        isButton: true,
        hasTapAction: true,
        onTapHint: AiStatusChip.tapHint,
      ),
    );
    await openFromChip(tester);
    await tester.ensureVisible(tile('Ingen AI'));
    await tester.tap(tile('Ingen AI'));
    await tester.pumpAndSettle();
    expect(switching.preference.value, AiModePreference.none);
    expect(find.bySemanticsLabel('AI-läge: Ingen AI'), findsOneWidget);
    handle.dispose();
  });

  testWidgets('full chip has a 48 dp high tap target', (tester) async {
    await pump(tester);
    expect(
      tester.getSize(find.byType(AiStatusChip)).height,
      greaterThanOrEqualTo(48),
    );
  });

  testWidgets('without a switching analyzer the picker still works', (
    tester,
  ) async {
    await pumpShelterApp(
      tester,
      database: openTestDatabase(profile: completedProfile),
      installer: FakeModelInstaller(installed: true),
    );
    expect(_chipLabel(tester), 'AI på telefonen');
    await openFromChip(tester);
    await tester.tap(tile('Ingen AI'));
    await tester.pumpAndSettle();
    expect(_chipLabel(tester), 'Ingen AI');
    expect(AiModeSettings.instance.preference.value, AiModePreference.none);
  });

  testWidgets('Automatiskt offline with a key, no model: chip agrees with '
      'the picker', (tester) async {
    probe.online = false;
    gemma.available = false;
    await pump(tester, installed: false);
    expect(_chipLabel(tester), 'Ingen AI');
    await openFromChip(tester);
    expect(find.text(SwitchingAnalyzer.noInternetReason), findsOneWidget);
  });

  testWidgets('Ingen AI banner is neutral; failures keep the error style', (
    tester,
  ) async {
    await pump(tester);
    await openFromChip(tester);
    await tester.tap(tile('Ingen AI'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Fråga'));
    await tester.pumpAndSettle();
    final scheme = Theme.of(tester.element(find.byType(Scaffold).first))
        .colorScheme;
    BoxDecoration deco() => tester
        .widget<Container>(find.byKey(const ValueKey('ask-unavailable')))
        .decoration! as BoxDecoration;
    expect(deco().color, scheme.surfaceContainerHigh);
    expect(find.byIcon(Icons.info_outline), findsOneWidget);

    // Online-AI forced offline is a failure: error style.
    await openFromChip(tester);
    await tester.tap(tile('Automatiskt'));
    await tester.pumpAndSettle();
    probe.online = false;
    gemma.available = false;
    await switching.select(AiModePreference.onlineOnly);
    await tester.pumpAndSettle();
    expect(find.text(SwitchingAnalyzer.onlineOfflineText), findsOneWidget);
    expect(deco().color, scheme.errorContainer);
  });
}
