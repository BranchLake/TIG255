import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shelter/ui/motion/typing_dots.dart';

Widget _host(Widget child, {bool reduce = false}) => MaterialApp(
  home: Builder(
    builder: (context) => MediaQuery(
      data: MediaQuery.of(context).copyWith(disableAnimations: reduce),
      child: Scaffold(body: Center(child: child)),
    ),
  ),
);

/// The opacities of the three dots, in order.
List<double> _opacities(WidgetTester tester) => [
  for (final o in tester.widgetList<Opacity>(
    find.descendant(
      of: find.byType(TypingDots),
      matching: find.byType(Opacity),
    ),
  ))
    o.opacity,
];

void main() {
  testWidgets('three dots pulse in turn', (tester) async {
    await tester.pumpWidget(_host(const TypingDots()));
    expect(_opacities(tester), hasLength(3));
    expect(tester.hasRunningAnimations, isTrue);

    // A tenth into the round the first dot is brightest; a third later,
    // the second.
    await tester.pump(TypingDots.period * 0.2);
    final early = _opacities(tester);
    expect(early[0], greaterThan(early[1]));
    expect(early[0], greaterThan(early[2]));
    await tester.pump(TypingDots.period * 0.2);
    final later = _opacities(tester);
    expect(later[1], greaterThan(later[0]));
    expect(later[1], greaterThan(later[2]));
  });

  testWidgets('the ticker stops when the dots are removed', (tester) async {
    await tester.pumpWidget(_host(const TypingDots()));
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.hasRunningAnimations, isTrue);
    await tester.pumpWidget(_host(const SizedBox()));
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('a hidden tab (TickerMode off) mutes the ticker', (tester) async {
    await tester.pumpWidget(
      _host(const TickerMode(enabled: false, child: TypingDots())),
    );
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.hasRunningAnimations, isFalse);

    await tester.pumpWidget(
      _host(const TickerMode(enabled: true, child: TypingDots())),
    );
    await tester.pump(const Duration(milliseconds: 16));
    expect(tester.hasRunningAnimations, isTrue);
  });

  testWidgets('reduced motion: three still dots', (tester) async {
    await tester.pumpWidget(_host(const TypingDots(), reduce: true));
    expect(_opacities(tester), hasLength(3));
    expect(tester.hasRunningAnimations, isFalse);
    final before = _opacities(tester);
    await tester.pump(const Duration(milliseconds: 500));
    expect(_opacities(tester), before);
    expect(before.toSet(), hasLength(1));
  });

  testWidgets('switching reduced motion on and off stops and restarts them', (
    tester,
  ) async {
    await tester.pumpWidget(_host(const TypingDots()));
    expect(tester.hasRunningAnimations, isTrue);
    await tester.pumpWidget(_host(const TypingDots(), reduce: true));
    expect(tester.hasRunningAnimations, isFalse);
    await tester.pumpWidget(_host(const TypingDots()));
    expect(tester.hasRunningAnimations, isTrue);
  });

  testWidgets('decorative: nothing in the semantics tree', (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(_host(const TypingDots()));
    final node = tester.getSemantics(find.byType(TypingDots));
    expect(node.label, isEmpty);
    handle.dispose();
  });
}
