// Layout of the "AI-läge" picker: the title, the "Kontrollerar …" row and
// the radio column share one left edge, at text scale 1.0 and 2.0.
import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shelter/ai/ai_mode_settings.dart';
import 'package:shelter/ai/analyzer.dart';
import 'package:shelter/ai/switching_analyzer.dart';
import 'package:shelter/main.dart';
import 'package:shelter/ui/widgets/ai_mode_picker.dart';
import 'package:shelter/ui/widgets/ai_status_chip.dart';

import '../../ai/switching_analyzer_test.dart' show FakeAnalyzer, FakeProbe;
import '../fake_model_installer.dart';
import '../test_app.dart';

/// Answers availability at once until [hold] is set; then waits for [gate].
class _Slow extends FakeAnalyzer {
  bool hold = false;
  final gate = Completer<void>();

  @override
  Future<EngineAvailability> availability() async {
    if (hold) await gate.future;
    return super.availability();
  }
}

void main() {
  late _Slow gemma;
  late SwitchingAnalyzer switching;

  setUp(() {
    AiModeSettings.instance = AiModeSettings(store: MemoryAiModeStore());
  });

  Future<void> pumpApp(WidgetTester tester, {
    required double scale,
    required Size size,
  }) async {
    tester.view.physicalSize = size * 3;
    tester.view.devicePixelRatio = 3;
    tester.platformDispatcher.textScaleFactorTestValue = scale;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    gemma = _Slow();
    final settings = AiModeSettings(store: MemoryAiModeStore());
    await settings.load();
    switching = SwitchingAnalyzer(
      online: FakeAnalyzer(),
      onDevice: gemma,
      probe: FakeProbe(true),
      settings: settings,
    );
    addTearDown(switching.dispose);
    await switching.start();
    await tester.pumpWidget(ShelterApp(
      database: openTestDatabase(profile: completedProfile),
      installer: FakeModelInstaller(installed: true),
      analyzer: switching,
    ));
    await tester.pumpAndSettle();
  }

  Finder inPicker(Finder f) =>
      find.descendant(of: find.byType(AiModePicker), matching: f);

  double titleLeft(WidgetTester tester) =>
      tester.getTopLeft(inPicker(find.text(AiModePicker.title))).dx;

  /// Left edge of the drawn radio circle (20 dp, centred in its box).
  double radioCircleLeft(WidgetTester tester, Finder radio) =>
      tester.getCenter(radio).dx - 10;

  for (final (scale, size) in [
    (1.0, const Size(411, 914)),
    (2.0, const Size(411, 914)),
    (2.0, const Size(360, 640)),
  ]) {
    final name = 'x$scale on ${size.width.toInt()} dp';

    testWidgets('$name: title lines up with every radio, nothing clipped', (
      tester,
    ) async {
      await pumpApp(tester, scale: scale, size: size);
      await tester.tap(find.byType(AiStatusChip));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      final left = titleLeft(tester);
      final dialogLeft =
          tester.getTopLeft(inPicker(find.byType(Material)).first).dx;
      // The title sits 24 dp in from the dialog edge at every scale.
      expect(left - dialogLeft, closeTo(24, 0.5));

      final radios = inPicker(find.byType(Radio<AiModePreference>));
      expect(radios, findsNWidgets(4));
      for (var i = 0; i < 4; i++) {
        final r = radios.at(i);
        await tester.ensureVisible(r);
        await tester.pumpAndSettle();
        expect(
          (radioCircleLeft(tester, r) - titleLeft(tester)).abs(),
          lessThanOrEqualTo(3),
          reason: 'radio $i drifts from the title at $name',
        );
      }

      // Every option label is fully on screen inside the dialog.
      final dialogRect = tester.getRect(inPicker(find.byType(Material)).first);
      for (final p in AiModePreference.values) {
        final label = inPicker(find.text(p.label));
        await tester.ensureVisible(label);
        await tester.pumpAndSettle();
        final r = tester.getRect(label);
        expect(r.left, greaterThanOrEqualTo(dialogRect.left));
        expect(r.right, lessThanOrEqualTo(dialogRect.right + 0.5));
      }
      expect(tester.takeException(), isNull);
    });

    testWidgets('$name: "Kontrollerar …" row lines up with the title', (
      tester,
    ) async {
      await pumpApp(tester, scale: scale, size: size);
      gemma.hold = true;
      await tester.tap(find.byType(AiStatusChip));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(inPicker(find.text(AiModePicker.checking)), findsOneWidget);
      final spinner = inPicker(find.byType(CircularProgressIndicator));
      expect(
        tester.getTopLeft(spinner).dx,
        closeTo(titleLeft(tester), 0.5),
      );
      expect(tester.takeException(), isNull);
      gemma.gate.complete();
      await tester.pumpAndSettle();
      expect(inPicker(find.byType(Radio<AiModePreference>)), findsNWidgets(4));
    });
  }
}
