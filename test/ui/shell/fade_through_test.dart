import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shelter/ui/motion/fade_through.dart';

/// Two tabs: A with a text field and a long list, B with a spinner.
Widget _host(int index, {bool reduce = false}) => MaterialApp(
      home: Builder(
        builder: (context) => MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: reduce),
          child: Scaffold(
            body: FadeThroughIndexedStack(
              index: index,
              children: [
                Column(
                  children: [
                    const TextField(key: Key('field')),
                    Expanded(
                      child: ListView.builder(
                        key: const Key('list'),
                        itemCount: 100,
                        itemBuilder: (_, i) => ListTile(title: Text('Rad $i')),
                      ),
                    ),
                  ],
                ),
                const Center(child: CircularProgressIndicator()),
              ],
            ),
          ),
        ),
      ),
    );

double _opacity(WidgetTester tester) => tester
    .widget<FadeTransition>(find.descendant(
      of: find.byType(FadeThroughIndexedStack),
      matching: find.byType(FadeTransition),
    ).first)
    .opacity
    .value;

void main() {
  testWidgets('the first tab shows at once, without a fade', (tester) async {
    await tester.pumpWidget(_host(0));
    expect(_opacity(tester), 1);
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('typed text and the scroll offset survive a switch',
      (tester) async {
    await tester.pumpWidget(_host(0));
    await tester.enterText(find.byKey(const Key('field')), 'Hej skyddsrum');
    await tester.drag(find.byKey(const Key('list')), const Offset(0, -500));
    await tester.pumpAndSettle();
    final offset = tester
        .state<ScrollableState>(find.descendant(
          of: find.byKey(const Key('list')),
          matching: find.byType(Scrollable),
        ))
        .position
        .pixels;
    expect(offset, greaterThan(0));

    await tester.pumpWidget(_host(1));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpWidget(_host(0));
    await tester.pumpAndSettle();

    expect(find.text('Hej skyddsrum'), findsOneWidget);
    expect(
      tester
          .state<ScrollableState>(find.descendant(
            of: find.byKey(const Key('list')),
            matching: find.byType(Scrollable),
          ))
          .position
          .pixels,
      offset,
    );
  });

  testWidgets('the new tab fades in and settles', (tester) async {
    await tester.pumpWidget(_host(0));
    await tester.pumpWidget(_host(1));
    expect(_opacity(tester), 0);

    await tester.pump(FadeThroughIndexedStack.defaultDuration ~/ 2);
    expect(_opacity(tester), allOf(greaterThan(0), lessThan(1)));
    final scale = tester
        .widget<ScaleTransition>(find.descendant(
          of: find.byType(FadeThroughIndexedStack),
          matching: find.byType(ScaleTransition),
        ))
        .scale
        .value;
    expect(scale, allOf(greaterThan(FadeThroughIndexedStack.startScale),
        lessThan(1)));

    await tester.pump(FadeThroughIndexedStack.defaultDuration);
    expect(_opacity(tester), 1);
    // B's spinner keeps the app animating; the switch itself is done.
  });

  testWidgets('hidden tabs are paused and take no taps', (tester) async {
    await tester.pumpWidget(_host(1));
    await tester.pump(const Duration(milliseconds: 500));

    // A is hidden: its ticker scope is off and its field can't be hit.
    final fieldContext = tester.element(
        find.byKey(const Key('field'), skipOffstage: false));
    expect(TickerMode.valuesOf(fieldContext).enabled, isFalse);
    expect(find.byKey(const Key('field')).hitTestable(), findsNothing);

    // B is shown and animating.
    final spinnerContext = tester.element(find.byType(CircularProgressIndicator));
    expect(TickerMode.valuesOf(spinnerContext).enabled, isTrue);
  });

  testWidgets('reduced motion switches at once', (tester) async {
    await tester.pumpWidget(_host(0, reduce: true));
    await tester.pumpWidget(_host(1, reduce: true));
    expect(_opacity(tester), 1);
    await tester.pumpWidget(_host(0, reduce: true));
    expect(_opacity(tester), 1);
    expect(tester.hasRunningAnimations, isFalse);
  });
}
