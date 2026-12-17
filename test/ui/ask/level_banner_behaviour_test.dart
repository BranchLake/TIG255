// Tester's checks for the Snabb / Grundlig banner on the Fråga tab: the
// level that reaches the analyzer, semantics, the Idéläge banner after the
// refactor, and that the banner state is not kept.
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shelter/ai/analyzer.dart';
import 'package:shelter/ai/idea_mode_settings.dart';
import 'package:shelter/ui/ask/ask_page.dart';

import '../../ai/idea_mode_settings_test.dart' show MemoryStore;
import 'ask_test_support.dart';

void main() {
  setUp(() {
    IdeaModeSettings.instance = IdeaModeSettings(store: MemoryStore());
  });

  final banner = find.byKey(const ValueKey('level-banner'));
  final close = find.byKey(const ValueKey('level-banner-close'));
  final idea = find.byKey(const ValueKey('idea-mode-on'));

  Set<ThinkingLevel> selected(WidgetTester tester) => tester
      .widget<SegmentedButton<ThinkingLevel>>(
          find.byType(SegmentedButton<ThinkingLevel>))
      .selected;

  testWidgets('the chosen level reaches the analyzer, also after a reselect '
      'and after closing the banner', (tester) async {
    final fake = FakeAnalyzer((_) async => answered());
    await pumpAsk(tester, fake);

    // Default: Snabb, no banner.
    await ask(tester, 'Fråga ett?');
    expect(fake.requests.last.thinkingLevel, ThinkingLevel.snabb);
    expect(banner, findsNothing);

    await tester.tap(find.text('Grundlig'));
    await tester.pumpAndSettle();
    await ask(tester, 'Fråga två?');
    expect(fake.requests.last.thinkingLevel, ThinkingLevel.grundlig);

    // Reselect Grundlig after closing: level stays, banner comes back.
    await tester.tap(close);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Grundlig'));
    await tester.pumpAndSettle();
    expect(banner, findsOneWidget);
    expect(selected(tester), {ThinkingLevel.grundlig});
    await tester.tap(close);
    await tester.pumpAndSettle();
    await ask(tester, 'Fråga tre?');
    expect(fake.requests.last.thinkingLevel, ThinkingLevel.grundlig);

    await tester.tap(find.text('Snabb'));
    await tester.pumpAndSettle();
    await ask(tester, 'Fråga fyra?');
    expect(fake.requests.last.thinkingLevel, ThinkingLevel.snabb);
    expect(fake.requests.map((r) => r.ideaMode), everyElement(isFalse));
  });

  testWidgets('a tap on the selected segment never leaves an empty '
      'selection, not even for one frame', (tester) async {
    await pumpAsk(tester, FakeAnalyzer((_) async => answered()));
    for (var i = 0; i < 3; i++) {
      await tester.tap(find.text('Snabb'));
      await tester.pump(); // one frame only
      expect(selected(tester), {ThinkingLevel.snabb});
      await tester.pumpAndSettle();
      expect(selected(tester), {ThinkingLevel.snabb});
    }
    // Semantics: the Snabb segment is still reported as selected.
    final handle = tester.ensureSemantics();
    expect(
      tester.getSemantics(find.text('Snabb')),
      isSemantics(isSelected: true),
    );
    expect(
      tester.getSemantics(find.text('Grundlig')),
      isSemantics(isSelected: false),
    );
    handle.dispose();
  });

  testWidgets('accessibility: close button says "Stäng" and the banner text '
      'is in the semantics tree', (tester) async {
    final handle = tester.ensureSemantics();
    await pumpAsk(tester, FakeAnalyzer((_) async => answered()));
    await tester.tap(find.text('Grundlig'));
    await tester.pumpAndSettle();

    expect(
      tester.getSemantics(close),
      isSemantics(tooltip: 'Stäng', isButton: true, hasTapAction: true),
    );
    expect(find.bySemanticsLabel(AskPage.levelGrundligInfo), findsOneWidget);
    // androidTapTargetGuideline is not checked page-wide: the
    // SegmentedButton segments (40 dp high) predate this change.
    final r = tester.getSemantics(close).rect;
    expect(r.width >= 48 && r.height >= 48, isTrue, reason: '$r');
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    handle.dispose();
  });

  testWidgets('Idéläge banner after the refactor: same colours, no close '
      'button, 16/8 padding, and unaffected by the level banner',
      (tester) async {
    await pumpAsk(tester, FakeAnalyzer((_) async => answered()));
    await tester.tap(find.byKey(const ValueKey('idea-mode')));
    await tester.pumpAndSettle();

    final scheme = Theme.of(tester.element(idea)).colorScheme;
    final material = tester.widget<Material>(find.descendant(of: idea, matching: find.byType(Material)).first);
    expect(material.color, scheme.tertiaryContainer);
    expect(find.descendant(of: idea, matching: find.byType(IconButton)),
        findsNothing);
    expect(find.descendant(of: idea, matching: find.byIcon(Icons.lightbulb)),
        findsOneWidget);
    expect(find.descendant(of: idea, matching: find.text(AskPage.ideaModeOn)),
        findsOneWidget);
    final pad = tester.widget<Padding>(find
        .descendant(of: idea, matching: find.byType(Padding))
        .first);
    expect(pad.padding,
        const EdgeInsets.symmetric(horizontal: 16, vertical: 8));
    final ideaHeight = tester.getSize(idea).height;

    // Level banner opens and closes; Idéläge banner stays as it was.
    await tester.tap(find.text('Grundlig'));
    await tester.pumpAndSettle();
    expect(idea, findsOneWidget);
    expect(tester.getSize(idea).height, ideaHeight);
    final levelMaterial = tester.widget<Material>(find.descendant(of: banner, matching: find.byType(Material)).first);
    expect(levelMaterial.color, scheme.secondaryContainer);
    await tester.tap(close);
    await tester.pumpAndSettle();
    expect(idea, findsOneWidget);
    expect(IdeaModeSettings.instance.enabled.value, isTrue);

    // Turning Idéläge off hides only that banner.
    await tester.tap(find.text('Snabb'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('idea-mode')));
    await tester.pumpAndSettle();
    expect(idea, findsNothing);
    expect(banner, findsOneWidget);
  });

  testWidgets('the banner is not kept: a new page starts without it, on the '
      'default level', (tester) async {
    await pumpAsk(tester, FakeAnalyzer((_) async => answered()));
    await tester.tap(find.text('Grundlig'));
    await tester.pumpAndSettle();
    expect(banner, findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await pumpAsk(tester, FakeAnalyzer((_) async => answered()));
    expect(banner, findsNothing);
    expect(selected(tester), {ThinkingLevel.snabb});
  });

  testWidgets('both banners, long Grundlig text, 320 dp and text scale 1,3: '
      'no overflow', (tester) async {
    await pumpAsk(tester, FakeAnalyzer((_) async => answered()),
        textScale: 1.3, size: const Size(840, 1800));
    await tester.tap(find.byKey(const ValueKey('idea-mode')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Grundlig'));
    await tester.pumpAndSettle();
    expect(banner, findsOneWidget);
    expect(idea, findsOneWidget);
    expect(tester.takeException(), isNull);
    // With an answer on screen too.
    await ask(tester);
    expect(tester.takeException(), isNull);
  });

  test('texts are Swedish and honest against the search caps', () {
    expect(AskPage.levelSnabbInfo, startsWith('Snabb:'));
    expect(AskPage.levelGrundligInfo, contains('upp till 10'));
    expect(AskPage.levelGrundligInfo, contains('batteri'));
    expect(AskPage.closeBanner, 'Stäng');
  });
}
