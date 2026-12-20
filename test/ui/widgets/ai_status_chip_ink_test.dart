import 'package:flutter/gestures.dart' show kPressTimeout;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shelter/ai/ai_mode_settings.dart';
import 'package:shelter/ai/switching_analyzer.dart';
import 'package:shelter/main.dart';
import 'package:shelter/ui/motion/haptics.dart';
import 'package:shelter/ui/widgets/ai_mode_picker.dart';
import 'package:shelter/ui/widgets/ai_status_chip.dart';

import '../../ai/switching_analyzer_test.dart' show FakeAnalyzer, FakeProbe;
import '../fake_model_installer.dart';
import '../test_app.dart';

/// The InkWell that takes the chip's taps (a private subclass) in the top
/// bar. The [Chip] has an InkWell of its own too, without a tap handler.
final _inkWell = find.descendant(
  of: find.descendant(
    of: find.byType(AppBar),
    matching: find.byType(AiStatusChip),
  ),
  matching: find.byWidgetPredicate((w) => w is InkWell && w.onTap != null),
);

/// The ink layer the chip's ripple paints on.
RenderObject _inkLayer(WidgetTester tester) =>
    Material.of(tester.element(_inkWell.first)) as RenderObject;

List<InkFeature> _inkFeatures(WidgetTester tester) =>
    ((_inkLayer(tester) as dynamic).debugInkFeatures as List<InkFeature>?) ??
    const [];

void main() {
  final haptics = <HapticKind>[];

  setUp(() {
    AiModeSettings.instance = AiModeSettings(store: MemoryAiModeStore());
    haptics.clear();
    Haptics.debugOnHaptic = haptics.add;
  });
  tearDown(() => Haptics.debugOnHaptic = null);

  Future<void> pump(WidgetTester tester, {bool compactText = false}) async {
    if (compactText) {
      tester.view.physicalSize = const Size(360, 640) * 3;
      tester.view.devicePixelRatio = 3;
      tester.platformDispatcher.textScaleFactorTestValue = 2.0;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    }
    final settings = AiModeSettings(store: MemoryAiModeStore());
    await settings.load();
    final s = SwitchingAnalyzer(
      online: FakeAnalyzer(),
      onDevice: FakeAnalyzer(),
      probe: FakeProbe(true),
      settings: settings,
    );
    addTearDown(s.dispose);
    await s.start();
    await tester.pumpWidget(ShelterApp(
      database: openTestDatabase(profile: completedProfile),
      installer: FakeModelInstaller(),
      analyzer: s,
    ));
    await tester.pumpAndSettle();
  }

  Rect chipRect(WidgetTester tester) => tester.getRect(
        find.descendant(of: find.byType(AppBar), matching: find.byType(Chip)),
      );

  testWidgets('one InkWell fills the 48 dp strip; no second tap recognizer',
      (tester) async {
    await pump(tester);
    expect(_inkWell, findsOneWidget);
    final strip = tester.getRect(find.byType(AiStatusChip).first);
    final ink = tester.getRect(_inkWell);
    expect(ink.height, greaterThanOrEqualTo(AiStatusChip.tapTarget));
    expect(ink.height, strip.height);
    expect(
      find.descendant(
        of: find.byType(AiStatusChip).first,
        matching: find.byWidgetPredicate(
          (w) => w is GestureDetector && w.onTap != null,
        ),
      ),
      findsOneWidget,
      reason: "only the InkWell's own detector; no outer GestureDetector",
    );
  });

  testWidgets('a tap on the strip outside the chip: ripple clipped to the '
      'chip, haptic, picker opens once', (tester) async {
    await pump(tester);
    final chip = chipRect(tester);
    final strip = tester.getRect(_inkWell);
    expect(chip.top - strip.top, greaterThanOrEqualTo(2),
        reason: 'the chip must be shorter than its 48 dp strip');
    final above = Offset(chip.center.dx, (strip.top + chip.top) / 2);

    final gesture = await tester.startGesture(above);
    await tester.pump(const Duration(milliseconds: 50));
    expect(_inkFeatures(tester), isNotEmpty, reason: 'a ripple starts');
    // The ripple is clipped to the chip's stadium, in the strip's
    // coordinates: the chip's middle is inside, the tap point is not.
    final local = chip.shift(-strip.topLeft);
    expect(
      _inkLayer(tester),
      paints
        ..clipPath(
          pathMatcher: isPathThat(
            includes: [local.center],
            excludes: [above - strip.topLeft],
          ),
        ),
    );
    await gesture.up();
    await tester.pumpAndSettle();

    expect(find.byType(AiModePicker), findsOneWidget);
    expect(haptics, [HapticKind.selection]);
  });

  testWidgets('a tap on the chip opens the picker exactly once', (
    tester,
  ) async {
    await pump(tester);
    await tester.tapAt(chipRect(tester).center);
    await tester.pump(const Duration(milliseconds: 50));
    expect(_inkFeatures(tester), isNotEmpty);
    await tester.pumpAndSettle();
    expect(find.byType(AiModePicker), findsOneWidget);
    expect(haptics, [HapticKind.selection]);
  });

  testWidgets('compact chip: a corner tap ripples inside the circle, opens '
      'once, with a haptic', (tester) async {
    await pump(tester, compactText: true);
    await tester.tap(find.descendant(
        of: find.byType(NavigationBar), matching: find.text('Fråga')));
    await tester.pumpAndSettle();
    haptics.clear();
    final compact = find.descendant(
      of: find.byType(AppBar),
      matching: find.byType(AiStatusChip),
    ).hitTestable();
    expect(
      find.descendant(of: compact, matching: find.byType(Chip)),
      findsNothing,
    );
    final ink = find.descendant(
      of: compact,
      matching: find.byWidgetPredicate((w) => w is InkWell && w.onTap != null),
    );
    expect(ink, findsOneWidget);
    final square = tester.getRect(ink);
    expect(square.width, greaterThanOrEqualTo(AiStatusChip.tapTarget));

    final corner = square.topLeft + const Offset(3, 3);
    final gesture = await tester.startGesture(corner);
    // The Tooltip's long press competes, so the tap-down (and the ripple)
    // comes after the press timeout.
    await tester.pump(kPressTimeout + const Duration(milliseconds: 50));
    final layer = Material.of(tester.element(ink)) as RenderObject;
    final center = square.size.center(Offset.zero);
    expect(
      layer,
      paints
        ..clipPath(
          pathMatcher: isPathThat(
            includes: [center],
            excludes: [
              const Offset(3, 3),
              center.translate(AiStatusChip.compactWidth / 2 + 2, 0),
            ],
          ),
        ),
    );
    await gesture.up();
    await tester.pumpAndSettle();
    expect(find.byType(AiModePicker), findsOneWidget);
    expect(haptics, [HapticKind.selection]);
  });
}
