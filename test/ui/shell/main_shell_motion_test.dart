import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shelter/ui/motion/fade_through.dart';
import 'package:shelter/ui/motion/haptics.dart';
import 'package:shelter/ui/widgets/shelter_app_bar.dart';

import '../test_app.dart';

Finder _tab(String label) => find.descendant(
      of: find.byType(NavigationBar),
      matching: find.text(label),
    );

/// The titles of the app bars on screen, the settled one first.
List<String> _titles(WidgetTester tester) => tester
    .widgetList<ShelterAppBar>(find.byType(ShelterAppBar))
    .map((bar) => bar.title)
    .toList();

double _bodyOpacity(WidgetTester tester) => tester
    .widget<FadeTransition>(find.descendant(
      of: find.byType(FadeThroughIndexedStack),
      matching: find.byType(FadeTransition),
    ).first)
    .opacity
    .value;

void main() {
  late List<HapticKind> haptics;

  setUp(() {
    haptics = [];
    Haptics.debugOnHaptic = haptics.add;
  });
  tearDown(() => Haptics.debugOnHaptic = null);

  testWidgets('a tab switch fades the body and the title, then settles',
      (tester) async {
    await pumpShelterApp(tester,
        database: openTestDatabase(profile: completedProfile));
    expect(_titles(tester), ['Guide']);

    await tester.tap(_tab('Mer'));
    await tester.pump();
    await tester.pump(FadeThroughIndexedStack.defaultDuration ~/ 2);

    // Mid-fade: the new title is in place, the old one fades out on top.
    expect(_titles(tester), ['Mer', 'Guide']);
    expect(_bodyOpacity(tester), allOf(greaterThan(0), lessThan(1)));
    // Only the new bar is visible to screen readers and takes taps.
    expect(find.byType(ShelterAppBar).hitTestable(), findsOneWidget);

    await tester.pumpAndSettle();
    expect(_titles(tester), ['Mer']);
    expect(_bodyOpacity(tester), 1);
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('a tab switch gives one selection haptic; the same tab none',
      (tester) async {
    await pumpShelterApp(tester,
        database: openTestDatabase(profile: completedProfile));

    await tester.tap(_tab('Dokument'));
    await tester.pumpAndSettle();
    expect(haptics, [HapticKind.selection]);

    await tester.tap(_tab('Dokument'));
    await tester.pumpAndSettle();
    expect(haptics, [HapticKind.selection]);
  });

  testWidgets('the scroll offset and the chat field survive tab switches',
      (tester) async {
    await pumpShelterApp(tester,
        database: openTestDatabase(profile: completedProfile));

    await tester.tap(_tab('Fråga'));
    await tester.pumpAndSettle();
    final field = tester.state(find.byType(EditableText));

    await tester.tap(_tab('Mer'));
    await tester.pumpAndSettle();
    final moreList = find.byType(Scrollable).last;
    await tester.drag(moreList, const Offset(0, -200));
    await tester.pumpAndSettle();
    final offset = tester.state<ScrollableState>(moreList).position.pixels;
    expect(offset, greaterThan(0));

    await tester.tap(_tab('Fråga'));
    await tester.pumpAndSettle();
    expect(tester.state(find.byType(EditableText)), same(field));

    await tester.tap(_tab('Mer'));
    await tester.pumpAndSettle();
    expect(
      tester.state<ScrollableState>(find.byType(Scrollable).last)
          .position
          .pixels,
      offset,
    );
  });

  testWidgets('with reduced motion the tab and title switch at once',
      (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await pumpShelterApp(tester,
        database: openTestDatabase(profile: completedProfile));

    await tester.tap(_tab('Mer'));
    await tester.pump();
    expect(_titles(tester), ['Mer']);
    expect(_bodyOpacity(tester), 1);
    // The haptic still fires.
    expect(haptics, [HapticKind.selection]);
  });
}
