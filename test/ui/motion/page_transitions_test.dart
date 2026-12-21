import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shelter/ui/motion/page_transitions.dart';
import 'package:shelter/ui/theme.dart';

/// A home page with a button that pushes a second page.
Widget _app({bool reduce = false}) {
  final app = MaterialApp(
    theme: buildShelterTheme(),
    home: Builder(
      builder: (context) => Scaffold(
        body: Center(
          child: TextButton(
            onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
              builder: (_) => const Scaffold(body: Text('Sida två')),
            )),
            child: const Text('Öppna'),
          ),
        ),
      ),
    ),
  );
  if (!reduce) return app;
  return MediaQuery(
    data: const MediaQueryData(disableAnimations: true),
    child: app,
  );
}

/// The opacity of the nearest fade above "Sida två", from the route's
/// transition.
double _pageOpacity(WidgetTester tester) {
  final fades = tester.widgetList<FadeTransition>(find.ancestor(
    of: find.text('Sida två'),
    matching: find.byType(FadeTransition),
  ));
  return fades.fold(1.0, (o, f) => o * f.opacity.value);
}

void main() {
  test('the theme uses the Shelter transition on Android', () {
    final builders = buildShelterTheme().pageTransitionsTheme.builders;
    expect(builders[TargetPlatform.android],
        isA<ShelterPageTransitionsBuilder>());
    // Predictive back stays: the builder is Flutter's predictive one.
    expect(builders[TargetPlatform.android],
        isA<PredictiveBackPageTransitionsBuilder>());
    expect(const ShelterPageTransitionsBuilder().transitionDuration,
        const Duration(milliseconds: 300));
  });

  testWidgets('a push fades in over about 300 ms and a pop goes back',
      (tester) async {
    await tester.pumpWidget(_app());
    await tester.tap(find.text('Öppna'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(_pageOpacity(tester), allOf(greaterThan(0), lessThan(1)));

    await tester.pump(const Duration(milliseconds: 210));
    expect(_pageOpacity(tester), 1);
    expect(tester.hasRunningAnimations, isFalse);

    // Back (the Android back button) still pops.
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Sida två'), findsNothing);
    expect(find.text('Öppna'), findsOneWidget);
  });

  testWidgets('with reduced motion on the phone, push and pop are instant',
      (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    expect(const ShelterPageTransitionsBuilder().transitionDuration,
        Duration.zero);

    await tester.pumpWidget(_app());
    await tester.tap(find.text('Öppna'));
    await tester.pump();
    await tester.pump();
    expect(_pageOpacity(tester), 1);
    expect(tester.hasRunningAnimations, isFalse);

    await tester.binding.handlePopRoute();
    await tester.pump();
    await tester.pump();
    expect(find.text('Sida två'), findsNothing);
  });

  testWidgets('with reduced motion from a MediaQuery, a push shows at once',
      (tester) async {
    await tester.pumpWidget(_app(reduce: true));
    await tester.tap(find.text('Öppna'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 16));
    expect(_pageOpacity(tester), 1);

    await tester.binding.handlePopRoute();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 16));
    // Still in the tree until the route is done, but already invisible.
    expect(_pageOpacity(tester), 0);
    await tester.pumpAndSettle();
    expect(find.text('Sida två'), findsNothing);
  });
}
