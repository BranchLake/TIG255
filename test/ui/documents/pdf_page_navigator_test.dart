import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shelter/language.dart';
import 'package:shelter/ui/documents/pdf_fast_scroller.dart';
import 'package:shelter/ui/documents/pdf_page_navigator.dart';
import 'package:shelter/ui/documents/pdf_pager.dart';

class _MemStore implements LanguageStore {
  String? saved;

  @override
  Future<String?> read() async => saved;

  @override
  Future<void> write(String language) async => saved = language;
}

/// The reader's navigation (page bar, go-to-page dialog, fast-scroll
/// handle) against a fake pager, since pdfx can't load a document here.
void main() {
  /// A 600 dp tall viewer area with the handle, and the page bar below.
  Future<void> pumpNavigator(WidgetTester tester, FakePdfPager pager) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Column(
          children: [
            Expanded(
              child: Stack(
                children: [
                  const Positioned.fill(child: ColoredBox(color: Colors.white)),
                  Positioned.fill(child: PdfFastScroller(pager: pager)),
                ],
              ),
            ),
            PdfPageBar(pager: pager),
          ],
        ),
      ),
    ));
    await tester.pumpAndSettle();
  }

  String indicator(WidgetTester tester) =>
      tester.widget<Text>(find.byKey(const ValueKey('page-indicator'))).data!;

  group('pageInputError', () {
    test('a page in range is fine', () {
      expect(pageInputError('1', 180), isNull);
      expect(pageInputError('180', 180), isNull);
      expect(pageInputError(' 42 ', 180), isNull);
    });

    test('empty', () {
      expect(pageInputError('', 180), 'Skriv ett sidnummer.');
      expect(pageInputError('  ', 180), 'Skriv ett sidnummer.');
    });

    test('not a number', () {
      expect(pageInputError('abc', 180), 'Skriv sidnumret med siffror.');
      expect(pageInputError('4,5', 180), 'Skriv sidnumret med siffror.');
    });

    test('out of range: 0, negative, too high', () {
      const error = 'Välj en sida mellan 1 och 180.';
      expect(pageInputError('0', 180), error);
      expect(pageInputError('-3', 180), error);
      expect(pageInputError('181', 180), error);
    });
  });

  group('page fractions', () {
    test('pageProgress: first page 0, last page 1', () {
      expect(pageProgress(1, 180), 0);
      expect(pageProgress(180, 180), 1);
      expect(pageProgress(1, 1), 0);
      expect(pageProgress(51, 101), 0.5);
    });

    test('pageAtFraction: the ends and the middle', () {
      expect(pageAtFraction(0, 180), 1);
      expect(pageAtFraction(1, 180), 180);
      expect(pageAtFraction(0.5, 101), 51);
      expect(pageAtFraction(-1, 180), 1);
      expect(pageAtFraction(2, 180), 180);
    });
  });

  group('page bar', () {
    testWidgets('shows the page and follows the pager', (tester) async {
      final pager = FakePdfPager(page: 12, pageCount: 180);
      await pumpNavigator(tester, pager);
      expect(indicator(tester), 'Sida 12 av 180');

      pager
        ..page = 13
        ..notifyListeners();
      await tester.pump();
      expect(indicator(tester), 'Sida 13 av 180');
    });

    testWidgets('while loading: no count, nothing to tap', (tester) async {
      final pager = FakePdfPager();
      await pumpNavigator(tester, pager);
      expect(indicator(tester), 'Sida 1');
      await tester.tap(find.byKey(const ValueKey('page-button')));
      await tester.pumpAndSettle();
      expect(find.byType(GoToPageDialog), findsNothing);
      expect(find.byKey(const ValueKey('fast-scroll-handle')), findsNothing);
    });

    testWidgets('first and last page', (tester) async {
      final pager = FakePdfPager(page: 12, pageCount: 180);
      await pumpNavigator(tester, pager);
      await tester.tap(find.byTooltip('Sista sidan'));
      await tester.pump();
      expect(pager.jumps, [180]);
      expect(indicator(tester), 'Sida 180 av 180');
      // Already on the last page: the button is off.
      await tester.tap(find.byTooltip('Sista sidan'));
      await tester.tap(find.byTooltip('Första sidan'));
      await tester.pump();
      expect(pager.jumps, [180, 1]);
    });

    testWidgets('the page button has a semantics label', (tester) async {
      final handle = tester.ensureSemantics();
      await pumpNavigator(tester, FakePdfPager(page: 12, pageCount: 180));
      expect(find.bySemanticsLabel('Sida 12 av 180. Gå till sida'),
          findsOneWidget);
      handle.dispose();
    });
  });

  group('go-to-page dialog', () {
    Future<FakePdfPager> openDialog(WidgetTester tester) async {
      final pager = FakePdfPager(page: 12, pageCount: 180);
      await pumpNavigator(tester, pager);
      await tester.tap(find.byKey(const ValueKey('page-button')));
      await tester.pumpAndSettle();
      expect(find.text('Gå till sida'), findsOneWidget);
      expect(find.text('Sida 1–180'), findsOneWidget);
      return pager;
    }

    Future<void> enter(WidgetTester tester, String text) async {
      await tester.enterText(
          find.byKey(const ValueKey('go-to-page-field')), text);
      await tester.tap(find.text('Gå'));
      await tester.pumpAndSettle();
    }

    testWidgets('a number keyboard', (tester) async {
      await openDialog(tester);
      final field = tester.widget<TextField>(
          find.byKey(const ValueKey('go-to-page-field')));
      expect(field.keyboardType, TextInputType.number);
    });

    testWidgets('rejects 0, too high, empty and letters', (tester) async {
      final pager = await openDialog(tester);
      await enter(tester, '0');
      expect(find.text('Välj en sida mellan 1 och 180.'), findsOneWidget);
      await enter(tester, '181');
      expect(find.text('Välj en sida mellan 1 och 180.'), findsOneWidget);
      await enter(tester, '');
      expect(find.text('Skriv ett sidnummer.'), findsOneWidget);
      await enter(tester, 'tolv');
      expect(find.text('Skriv sidnumret med siffror.'), findsOneWidget);
      expect(find.byType(GoToPageDialog), findsOneWidget);
      expect(pager.jumps, isEmpty);
    });

    testWidgets('a valid page jumps there and closes', (tester) async {
      final pager = await openDialog(tester);
      await enter(tester, '42');
      expect(find.byType(GoToPageDialog), findsNothing);
      expect(pager.jumps, [42]);
      expect(indicator(tester), 'Sida 42 av 180');
    });

    testWidgets('the keyboard action also jumps', (tester) async {
      final pager = await openDialog(tester);
      await tester.enterText(
          find.byKey(const ValueKey('go-to-page-field')), '7');
      await tester.testTextInput.receiveAction(TextInputAction.go);
      await tester.pumpAndSettle();
      expect(pager.jumps, [7]);
    });

    testWidgets('Avbryt leaves the page alone', (tester) async {
      final pager = await openDialog(tester);
      await tester.enterText(
          find.byKey(const ValueKey('go-to-page-field')), '42');
      await tester.tap(find.text('Avbryt'));
      await tester.pumpAndSettle();
      expect(find.byType(GoToPageDialog), findsNothing);
      expect(pager.jumps, isEmpty);
    });
  });

  group('fast-scroll handle', () {
    final handle = find.byKey(const ValueKey('fast-scroll-handle'));
    final bubble = find.byKey(const ValueKey('fast-scroll-bubble'));

    testWidgets('not shown for a short document', (tester) async {
      await pumpNavigator(tester, FakePdfPager(pageCount: 3));
      expect(handle, findsNothing);
    });

    testWidgets('easy to grab, and at the top on page 1', (tester) async {
      await pumpNavigator(tester, FakePdfPager(pageCount: 180));
      final rect = tester.getRect(handle);
      expect(rect.height, greaterThanOrEqualTo(48));
      expect(rect.width, greaterThanOrEqualTo(48));
      expect(rect.right, 400);
      expect(rect.top, PdfFastScroller.trackMargin);
    });

    testWidgets('sits further down on a later page', (tester) async {
      await pumpNavigator(tester, FakePdfPager(page: 180, pageCount: 180));
      final area = tester.getRect(find.byType(PdfFastScroller));
      expect(tester.getRect(handle).bottom,
          area.bottom - PdfFastScroller.trackMargin);
    });

    testWidgets('dragging maps to pages and shows the bubble',
        (tester) async {
      final pager = FakePdfPager(pageCount: 101);
      await pumpNavigator(tester, pager);
      final area = tester.getRect(find.byType(PdfFastScroller));
      final travel = area.height -
          PdfFastScroller.hitHeight -
          2 * PdfFastScroller.trackMargin;

      final gesture = await tester.startGesture(tester.getCenter(handle));
      // Past the drag slop first, then to half the track.
      await gesture.moveBy(const Offset(0, 20));
      await gesture.moveBy(Offset(0, travel / 2 - 20));
      await tester.pump();
      expect(pager.page, 51);
      expect(bubble, findsOneWidget);
      expect(find.descendant(of: bubble, matching: find.text('Sida 51 av 101')),
          findsOneWidget);
      // The tab grows while held.
      final tab = find.descendant(
          of: handle, matching: find.byType(AnimatedContainer));
      await tester.pump(const Duration(milliseconds: 200));
      expect(tester.getSize(tab), const Size(36, 60));

      // Past the end of the track: the last page.
      await gesture.moveBy(Offset(0, travel / 2 + 40));
      await tester.pump();
      expect(pager.page, 101);
      expect(find.descendant(of: bubble, matching: find.text('Sida 101 av 101')),
          findsOneWidget);

      await gesture.up();
      await tester.pumpAndSettle();
      expect(bubble, findsNothing);
      expect(tester.getSize(tab), const Size(28, 52));
      // Each page jumped to once, in order.
      expect(pager.jumps.first, greaterThan(1));
      expect(pager.jumps.last, 101);
      expect(pager.jumps.toSet().length, pager.jumps.length);
    });

    testWidgets('dragging back up to the top reaches page 1', (tester) async {
      final pager = FakePdfPager(page: 90, pageCount: 180);
      await pumpNavigator(tester, pager);
      await tester.drag(handle, const Offset(0, -2000));
      await tester.pumpAndSettle();
      expect(pager.page, 1);
    });

    testWidgets('semantics: a slider with the page as its value',
        (tester) async {
      final semantics = tester.ensureSemantics();
      final pager = FakePdfPager(page: 12, pageCount: 180);
      await pumpNavigator(tester, pager);
      expect(
        tester.getSemantics(handle),
        matchesSemantics(
          label: 'Snabbläddring',
          value: 'Sida 12 av 180',
          increasedValue: 'Sida 13 av 180',
          decreasedValue: 'Sida 11 av 180',
          hint: 'Dra uppåt eller nedåt för att bläddra snabbt',
          isSlider: true,
          hasIncreaseAction: true,
          hasDecreaseAction: true,
        ),
      );
      tester.semantics.increase(find.semantics.byLabel('Snabbläddring'));
      await tester.pump();
      expect(pager.jumps, [13]);
      semantics.dispose();
    });
  });

  group('English', () {
    setUp(() async {
      LanguageSettings.instance = LanguageSettings(store: _MemStore());
      await LanguageSettings.instance.select(AppLanguage.en);
    });
    tearDown(() => LanguageSettings.instance = LanguageSettings());

    testWidgets('bar, dialog, errors and bubble', (tester) async {
      final pager = FakePdfPager(page: 12, pageCount: 180);
      await pumpNavigator(tester, pager);
      expect(indicator(tester), 'Page 12 of 180');
      expect(find.byTooltip('First page'), findsOneWidget);
      expect(find.byTooltip('Last page'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('page-button')));
      await tester.pumpAndSettle();
      expect(find.text('Go to page'), findsWidgets);
      expect(find.text('Page 1–180'), findsOneWidget);
      expect(find.text('Cancel'), findsOneWidget);
      await tester.enterText(
          find.byKey(const ValueKey('go-to-page-field')), '999');
      await tester.tap(find.text('Go'));
      await tester.pumpAndSettle();
      expect(find.text('Choose a page between 1 and 180.'), findsOneWidget);
      await tester.enterText(
          find.byKey(const ValueKey('go-to-page-field')), '');
      await tester.tap(find.text('Go'));
      await tester.pumpAndSettle();
      expect(find.text('Enter a page number.'), findsOneWidget);
      await tester.enterText(
          find.byKey(const ValueKey('go-to-page-field')), 'x');
      await tester.tap(find.text('Go'));
      await tester.pumpAndSettle();
      expect(find.text('Write the page number in digits.'), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();

      final gesture = await tester.startGesture(tester.getCenter(
          find.byKey(const ValueKey('fast-scroll-handle'))));
      await gesture.moveBy(const Offset(0, 30));
      await tester.pump();
      expect(
          find.descendant(
              of: find.byKey(const ValueKey('fast-scroll-bubble')),
              matching: find.textContaining('Page ')),
          findsOneWidget);
      await gesture.up();
      await tester.pumpAndSettle();
    });
  });
}
