// The banner that explains Snabb or Grundlig on the Fråga tab.
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shelter/ai/analyzer.dart';
import 'package:shelter/ai/idea_mode_settings.dart';
import 'package:shelter/language.dart';
import 'package:shelter/ui/ask/ask_page.dart';

import '../../ai/idea_mode_settings_test.dart' show MemoryStore;
import 'ask_test_support.dart';

class _MemLanguageStore implements LanguageStore {
  String? saved;

  @override
  Future<String?> read() async => saved;

  @override
  Future<void> write(String language) async => saved = language;
}

void main() {
  setUp(() {
    IdeaModeSettings.instance = IdeaModeSettings(store: MemoryStore());
  });

  final banner = find.byKey(const ValueKey('level-banner'));
  final close = find.byKey(const ValueKey('level-banner-close'));

  ThinkingLevel selected(WidgetTester tester) => tester
      .widget<SegmentedButton<ThinkingLevel>>(
          find.byType(SegmentedButton<ThinkingLevel>))
      .selected
      .single;

  testWidgets('hidden at start; a tap on a level shows it, ✕ closes it and '
      'a tap on the selected level opens it again', (tester) async {
    final fake = FakeAnalyzer((_) async => answered());
    await pumpAsk(tester, fake);
    expect(banner, findsNothing);
    expect(selected(tester), ThinkingLevel.snabb);

    await tester.tap(find.text('Grundlig'));
    await tester.pumpAndSettle();
    expect(banner, findsOneWidget);
    expect(find.text(AskPage.levelGrundligInfo), findsOneWidget);
    expect(find.byIcon(Icons.manage_search), findsOneWidget);
    expect(selected(tester), ThinkingLevel.grundlig);

    await tester.tap(find.text('Snabb'));
    await tester.pumpAndSettle();
    expect(find.text(AskPage.levelSnabbInfo), findsOneWidget);
    expect(find.text(AskPage.levelGrundligInfo), findsNothing);
    expect(find.byIcon(Icons.bolt), findsOneWidget);
    expect(selected(tester), ThinkingLevel.snabb);

    expect(find.byTooltip('Stäng'), findsOneWidget);
    final size = tester.getSize(close);
    expect(size.width, greaterThanOrEqualTo(48));
    expect(size.height, greaterThanOrEqualTo(48));
    await tester.tap(close);
    await tester.pumpAndSettle();
    expect(banner, findsNothing);
    expect(selected(tester), ThinkingLevel.snabb);

    // The selected segment again: the level stays, the banner comes back.
    await tester.tap(find.text('Snabb'));
    await tester.pumpAndSettle();
    expect(banner, findsOneWidget);
    expect(find.text(AskPage.levelSnabbInfo), findsOneWidget);
    expect(selected(tester), ThinkingLevel.snabb);

    // The banner changes nothing that is sent.
    await ask(tester);
    expect(fake.requests.single.ideaMode, isFalse);
  });

  testWidgets('above the Idéläge banner, under the bar; both fit at '
      '360 dp ×1,3', (tester) async {
    await pumpAsk(tester, FakeAnalyzer((_) async => answered()),
        textScale: 1.3, size: const Size(945, 2100));
    expect(tester.view.physicalSize.width / tester.view.devicePixelRatio,
        closeTo(360, 0.5));
    await tester.tap(find.byKey(const ValueKey('idea-mode')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Grundlig'));
    await tester.pumpAndSettle();

    final idea = find.byKey(const ValueKey('idea-mode-on'));
    expect(banner, findsOneWidget);
    expect(idea, findsOneWidget);
    expect(tester.takeException(), isNull);
    final bar = find.byKey(const ValueKey('ask-conversation-bar'));
    expect(tester.getTopLeft(banner).dy, tester.getBottomLeft(bar).dy);
    expect(tester.getTopLeft(idea).dy, tester.getBottomLeft(banner).dy);
  });

  testWidgets('English mode shows the English text', (tester) async {
    LanguageSettings.instance = LanguageSettings(store: _MemLanguageStore());
    addTearDown(() => LanguageSettings.instance = LanguageSettings());
    await LanguageSettings.instance.select(AppLanguage.en);

    await pumpAsk(tester, FakeAnalyzer((_) async => answered()));
    await tester.tap(find.text('Thorough'));
    await tester.pumpAndSettle();
    expect(
        find.text('Thorough: the AI searches the sources up to 10 times and '
            'thinks longer. It can take several minutes and uses more '
            'battery on the phone.'),
        findsOneWidget);
    expect(find.byTooltip('Close'), findsOneWidget);
    await tester.tap(find.text('Fast'));
    await tester.pumpAndSettle();
    expect(
        find.text('Fast: the AI makes a few searches in the sources and '
            'answers quickly. Suits most questions.'),
        findsOneWidget);
  });
}
