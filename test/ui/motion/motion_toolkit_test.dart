import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shelter/ui/motion/animated_progress.dart';
import 'package:shelter/ui/motion/haptics.dart';
import 'package:shelter/ui/motion/motion.dart';
import 'package:shelter/ui/motion/pop.dart';

/// [child] in a minimal app, optionally with reduced motion.
Widget _host(Widget child, {bool reduce = false}) => MaterialApp(
      home: Builder(
        builder: (context) => MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: reduce),
          child: Scaffold(body: Center(child: child)),
        ),
      ),
    );

double? _barValue(WidgetTester tester) => tester
    .widget<LinearProgressIndicator>(find.byType(LinearProgressIndicator))
    .value;

void main() {
  group('AnimatedProgressBar', () {
    testWidgets('starts at its first value without animating',
        (tester) async {
      await tester.pumpWidget(_host(const AnimatedProgressBar(value: 0.4)));
      expect(_barValue(tester), 0.4);
    });

    testWidgets('glides from the old value to the new one', (tester) async {
      await tester.pumpWidget(_host(const AnimatedProgressBar(value: 0.2)));
      await tester.pumpWidget(_host(const AnimatedProgressBar(value: 0.8)));

      await tester.pump(Motion.progress ~/ 3);
      final mid = _barValue(tester)!;
      expect(mid, greaterThan(0.2));
      expect(mid, lessThan(0.8));

      await tester.pump(Motion.progress);
      expect(_barValue(tester), closeTo(0.8, 1e-9));
      expect(tester.hasRunningAnimations, isFalse);
    });

    testWidgets('also glides down', (tester) async {
      await tester.pumpWidget(_host(const AnimatedProgressBar(value: 1)));
      await tester.pumpWidget(_host(const AnimatedProgressBar(value: 0.5)));
      await tester.pump(Motion.progress ~/ 3);
      expect(_barValue(tester), allOf(greaterThan(0.5), lessThan(1)));
      await tester.pumpAndSettle();
      expect(_barValue(tester), closeTo(0.5, 1e-9));
    });

    testWidgets('is instant with reduced motion', (tester) async {
      await tester.pumpWidget(
          _host(const AnimatedProgressBar(value: 0.2), reduce: true));
      await tester.pumpWidget(
          _host(const AnimatedProgressBar(value: 0.8), reduce: true));
      expect(_barValue(tester), closeTo(0.8, 1e-9));
      expect(tester.hasRunningAnimations, isFalse);
    });

    testWidgets('clamps values outside 0–1', (tester) async {
      await tester.pumpWidget(_host(const AnimatedProgressBar(value: 1.7)));
      expect(_barValue(tester), 1);
    });

    testWidgets('null shows the normal indeterminate bar', (tester) async {
      await tester.pumpWidget(_host(const AnimatedProgressBar(value: null)));
      expect(_barValue(tester), isNull);
      // Indeterminate bars keep moving.
      await tester.pump(const Duration(milliseconds: 100));
      expect(tester.hasRunningAnimations, isTrue);
    });

    testWidgets('passes the theme colours through unless given',
        (tester) async {
      await tester.pumpWidget(_host(const AnimatedProgressBar(value: 0.5)));
      expect(
          tester
              .widget<LinearProgressIndicator>(
                  find.byType(LinearProgressIndicator))
              .color,
          isNull);
    });
  });

  group('AnimatedCountText', () {
    testWidgets('cross-fades to the new text and settles on one',
        (tester) async {
      await tester.pumpWidget(_host(const AnimatedCountText('1 av 3')));
      await tester.pumpWidget(_host(const AnimatedCountText('2 av 3')));
      await tester.pump(Motion.count ~/ 2);
      // Both while it changes.
      expect(find.text('1 av 3'), findsOneWidget);
      expect(find.text('2 av 3'), findsOneWidget);
      await tester.pumpAndSettle();
      expect(find.text('1 av 3'), findsNothing);
      expect(find.text('2 av 3'), findsOneWidget);
    });

    testWidgets('is instant with reduced motion', (tester) async {
      await tester
          .pumpWidget(_host(const AnimatedCountText('1 av 3'), reduce: true));
      await tester
          .pumpWidget(_host(const AnimatedCountText('2 av 3'), reduce: true));
      expect(find.text('1 av 3'), findsNothing);
      expect(find.text('2 av 3'), findsOneWidget);
    });
  });

  group('PopOnActivate', () {
    double scale(WidgetTester tester) => tester
        .widget<ScaleTransition>(find.descendant(
            of: find.byType(PopOnActivate),
            matching: find.byType(ScaleTransition)))
        .scale
        .value;

    Widget pop(bool active, {bool reduce = false}) => _host(
        PopOnActivate(active: active, child: const Icon(Icons.check)),
        reduce: reduce);

    testWidgets('pops when it turns on, and settles at 1', (tester) async {
      await tester.pumpWidget(pop(false));
      await tester.pumpWidget(pop(true));
      await tester.pump(Motion.tick * 0.4);
      expect(scale(tester), greaterThan(1.1));
      await tester.pumpAndSettle();
      expect(scale(tester), 1);
    });

    testWidgets('no pop on the first build or when turning off',
        (tester) async {
      await tester.pumpWidget(pop(true));
      expect(tester.hasRunningAnimations, isFalse);
      await tester.pumpWidget(pop(false));
      expect(tester.hasRunningAnimations, isFalse);
      expect(scale(tester), 1);
    });

    testWidgets('no pop with reduced motion', (tester) async {
      await tester.pumpWidget(pop(false, reduce: true));
      await tester.pumpWidget(pop(true, reduce: true));
      expect(tester.hasRunningAnimations, isFalse);
      expect(scale(tester), 1);
    });
  });

  group('Haptics', () {
    tearDown(() {
      Haptics.enabled = true;
      Haptics.debugOnHaptic = null;
    });

    test('passes each kind to the hook', () {
      final got = <HapticKind>[];
      Haptics.debugOnHaptic = got.add;
      Haptics.selection();
      Haptics.light();
      Haptics.medium();
      expect(got, [HapticKind.selection, HapticKind.light, HapticKind.medium]);
    });

    test('enabled = false turns them all off', () {
      final got = <HapticKind>[];
      Haptics.debugOnHaptic = got.add;
      Haptics.enabled = false;
      Haptics.selection();
      Haptics.medium();
      expect(got, isEmpty);
    });

    testWidgets('without a hook they reach the platform', (tester) async {
      final calls = <Object?>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform, (call) async {
        if (call.method == 'HapticFeedback.vibrate') calls.add(call.arguments);
        return null;
      });
      addTearDown(() => tester.binding.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, null));
      Haptics.selection();
      Haptics.medium();
      expect(calls, [
        'HapticFeedbackType.selectionClick',
        'HapticFeedbackType.mediumImpact',
      ]);
    });
  });
}
