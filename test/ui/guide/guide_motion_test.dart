import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shelter/ui/guide/guide_widgets.dart';
import 'package:shelter/ui/guide/phase_page.dart';
import 'package:shelter/ui/motion/haptics.dart';
import 'package:shelter/ui/motion/motion.dart';
import 'package:shelter/ui/state/app_scope.dart';
import 'package:shelter/ui/state/guide_controller.dart';

import 'guide_screens_test.dart' show checkbox, openPhase, tapVisible;
import 'guide_test_app.dart';

const _rensa = 'sr15.fas.rensa';
const _tomning = 'sr15.tomning';
const _fredsinredning = 'sr15.fredsinredning';
const _vagar = 'sr15.in-och-utrymningsvagar';
const _tomningTitle = 'Töm skyddsrummet på det som hör till fredsanvändningen';

/// The style the title of [stepId] is painted with.
TextStyle _titleStyle(WidgetTester tester, String stepId) => tester
    .widget<RichText>(find.descendant(
        of: find.byKey(ValueKey('title-$stepId')),
        matching: find.byType(RichText)))
    .text
    .style!;

double _badgeScale(WidgetTester tester) => tester
    .widget<AnimatedScale>(find.descendant(
        of: find.byKey(const ValueKey('phase-complete-badge')),
        matching: find.byType(AnimatedScale)))
    .scale;

double? _phaseBar(WidgetTester tester) => tester
    .widget<LinearProgressIndicator>(find.descendant(
        of: find.byType(PhasePage),
        matching: find.byType(LinearProgressIndicator)))
    .value;

Finder get _snack => find.text(phaseCompleteMessage);

void main() {
  late GuideContent guide;
  late List<HapticKind> haptics;

  setUp(() {
    guide = loadRealGuide();
    haptics = [];
    Haptics.debugOnHaptic = haptics.add;
  });
  tearDown(() => Haptics.debugOnHaptic = null);

  /// Taps the checkbox and pumps one frame, without settling.
  Future<void> tick(WidgetTester tester, String stepId) async {
    await tester.ensureVisible(checkbox(stepId));
    await tester.pumpAndSettle();
    await tester.tap(checkbox(stepId));
    await tester.pump();
  }

  testWidgets('a tick gives a selection haptic and animates into the ticked '
      'state', (tester) async {
    await pumpGuideApp(tester, database: openGuideDatabase(), guide: guide);
    await openPhase(tester, _rensa);
    final before = _titleStyle(tester, _tomning);
    expect(before.decoration, TextDecoration.none);
    expect(_phaseBar(tester), 0);

    await tick(tester, _tomning);
    // The haptic comes at once, with the tap.
    expect(haptics, [HapticKind.selection]);

    // Halfway: the check pops, the title colour and the bar are moving.
    await tester.pump(Motion.tick * 0.4);
    final pop = tester
        .widget<ScaleTransition>(find
            .ancestor(
                of: checkbox(_tomning), matching: find.byType(ScaleTransition))
            .first)
        .scale
        .value;
    expect(pop, greaterThan(1));
    final midColor = _titleStyle(tester, _tomning).color;
    expect(midColor, isNot(before.color));
    expect(_phaseBar(tester), allOf(greaterThan(0), lessThan(1 / 3)));

    await tester.pumpAndSettle();
    final theme = Theme.of(tester.element(find.byType(PhasePage)));
    final after = _titleStyle(tester, _tomning);
    expect(after.decoration, TextDecoration.lineThrough);
    expect(after.color, theme.colorScheme.onSurfaceVariant);
    expect(_phaseBar(tester), closeTo(1 / 3, 1e-9));
    expect(find.text(PhasePage.doneLabel(1, 3)), findsOneWidget);
    expect(tester.widget<Checkbox>(checkbox(_tomning)).value, isTrue);
    // Not the last step: no phase-complete moment.
    expect(_snack, findsNothing);
    expect(_badgeScale(tester), 0);
  });

  testWidgets('unticking is quiet: no haptic, and the title animates back',
      (tester) async {
    final db = openGuideDatabase();
    db.progress.markDone(_tomning);
    await pumpGuideApp(tester, database: db, guide: guide);
    await openPhase(tester, _rensa);

    await tick(tester, _tomning);
    expect(haptics, isEmpty);
    await tester.pumpAndSettle();
    expect(_titleStyle(tester, _tomning).decoration, TextDecoration.none);
    expect(db.progress.isDone(_tomning), isFalse);
  });

  testWidgets('the last step of a phase: medium haptic, badge and SnackBar, '
      'exactly once; unticking reverts it quietly', (tester) async {
    final db = openGuideDatabase();
    db.progress.markDone(_tomning);
    db.progress.markDone(_fredsinredning);
    await pumpGuideApp(tester, database: db, guide: guide);
    await openPhase(tester, _rensa);
    // The page opens on 2 of 3: no badge, no moment.
    expect(_badgeScale(tester), 0);
    expect(_snack, findsNothing);
    expect(haptics, isEmpty);

    await tick(tester, _vagar);
    expect(haptics, [HapticKind.medium]);
    await tester.pumpAndSettle();
    expect(_snack, findsOneWidget);
    expect(_badgeScale(tester), 1);
    expect(_phaseBar(tester), closeTo(1, 1e-9));
    expect(find.text(PhasePage.doneLabel(3, 3)), findsOneWidget);

    // Rebuilds don't fire it again: reload() notifies every listener.
    AppScope.of(tester.element(find.byType(Navigator).first)).guide.reload();
    await tester.pumpAndSettle();
    expect(haptics, [HapticKind.medium]);

    // Unticking: no haptic, no message, the badge and bar go back.
    await tick(tester, _vagar);
    await tester.pumpAndSettle();
    expect(haptics, [HapticKind.medium]);
    expect(_badgeScale(tester), 0);
    expect(_phaseBar(tester), closeTo(2 / 3, 1e-9));
    expect(find.text(PhasePage.doneLabel(2, 3)), findsOneWidget);

    // Wait for the SnackBar to go.
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();
    expect(_snack, findsNothing);

    // Ticking it again is a new transition to complete: it fires again.
    await tick(tester, _vagar);
    await tester.pumpAndSettle();
    expect(haptics, [HapticKind.medium, HapticKind.medium]);
    expect(_snack, findsOneWidget);
  });

  testWidgets('reopening a complete phase shows the badge without a moment',
      (tester) async {
    final db = openGuideDatabase();
    for (final id in [_tomning, _fredsinredning, _vagar]) {
      db.progress.markDone(id);
    }
    await pumpGuideApp(tester, database: db, guide: guide);
    // 2.1 shows the check next to "3 av 3".
    expect(
        find.descendant(
            of: find.byKey(const ValueKey('phase-$_rensa')),
            matching: find.byType(PhaseCompleteBadge)),
        findsOneWidget);
    expect(
        find.descendant(
            of: find.byKey(const ValueKey('phase-sr15.fas.dorrar')),
            matching: find.byType(PhaseCompleteBadge)),
        findsNothing);

    await openPhase(tester, _rensa);
    expect(_badgeScale(tester), 1);
    expect(_snack, findsNothing);
    expect(haptics, isEmpty);
  });

  testWidgets('ticking the last step from 2.2b is also the moment',
      (tester) async {
    final db = openGuideDatabase();
    db.progress.markDone(_fredsinredning);
    db.progress.markDone(_vagar);
    await pumpGuideApp(tester, database: db, guide: guide);
    await openPhase(tester, _rensa);
    await tapVisible(tester, find.text(_tomningTitle));
    await tapVisible(tester, find.byKey(const ValueKey('mark-done')));
    expect(haptics, [HapticKind.medium]);
    expect(_snack, findsOneWidget);
  });

  testWidgets('with reduced motion the change is instant, haptics still fire',
      (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    final db = openGuideDatabase();
    db.progress.markDone(_tomning);
    db.progress.markDone(_fredsinredning);
    await pumpGuideApp(tester, database: db, guide: guide);
    await openPhase(tester, _rensa);

    await tick(tester, _vagar);
    expect(haptics, [HapticKind.medium]);
    // One frame later everything is in its final state.
    await tester.pump();
    expect(_titleStyle(tester, _vagar).decoration, TextDecoration.lineThrough);
    expect(_badgeScale(tester), 1);
    expect(_phaseBar(tester), closeTo(1, 1e-9));
    expect(find.text(PhasePage.doneLabel(2, 3)), findsNothing);
    expect(find.text(PhasePage.doneLabel(3, 3)), findsOneWidget);
    // The checkbox does not pop.
    final pop = tester
        .widget<ScaleTransition>(find
            .ancestor(of: checkbox(_vagar), matching: find.byType(ScaleTransition))
            .first)
        .scale
        .value;
    expect(pop, 1);
  });
}
