import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pdfx/pdfx.dart';
import 'package:shelter/ui/documents/pdf_fast_scroller.dart';
import 'package:shelter/ui/documents/pdf_page_navigator.dart';
import 'package:shelter/ui/documents/pdf_reader_page.dart';

import '../test_app.dart';
import 'fake_pdf_document.dart';

/// The page bar and the fast-scroll handle inside the real reader. The
/// paged viewer (Windows) loads a fake document, so the whole path from the
/// controls to pdfx's page controller runs. The pinch viewer (Android)
/// needs pdfx's native side to lay out pages, so here it only gets as far
/// as loading.
void main() {
  void pretend(TargetPlatform platform) {
    debugDefaultTargetPlatformOverride = platform;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
  }

  String indicator(WidgetTester tester) =>
      tester.widget<Text>(find.byKey(const ValueKey('page-indicator'))).data!;

  final handle = find.byKey(const ValueKey('fast-scroll-handle'));

  Future<void> pumpReader(WidgetTester tester, Future<PdfDocument> document,
      {int initialPage = 1}) async {
    await pumpShelterApp(
      tester,
      database: openTestDatabase(),
      home: PdfReaderPage(
        assetPath: 'doc.pdf',
        title: 'SR 15',
        initialPage: initialPage,
        openDocument: (_) => document,
      ),
    );
  }

  group('Windows, paged viewer', () {
    testWidgets('the page bar counts the pages', (tester) async {
      pretend(TargetPlatform.windows);
      await pumpReader(tester, Future.value(FakePdfDocument(40)));
      expect(find.byType(PdfView), findsOneWidget);
      expect(indicator(tester), 'Sida 1 av 40');
      expect(handle, findsOneWidget);
    });

    testWidgets('opens at the page asked for', (tester) async {
      pretend(TargetPlatform.windows);
      await pumpReader(tester, Future.value(FakePdfDocument(40)),
          initialPage: 10);
      expect(indicator(tester), 'Sida 10 av 40');
    });

    testWidgets('go to a page, then the last and the first', (tester) async {
      pretend(TargetPlatform.windows);
      await pumpReader(tester, Future.value(FakePdfDocument(40)));

      await tester.tap(find.byKey(const ValueKey('page-button')));
      await tester.pumpAndSettle();
      await tester.enterText(
          find.byKey(const ValueKey('go-to-page-field')), '25');
      await tester.tap(find.text('Gå'));
      await tester.pumpAndSettle();
      expect(find.byType(GoToPageDialog), findsNothing);
      expect(indicator(tester), 'Sida 25 av 40');

      await tester.tap(find.byTooltip('Sista sidan'));
      await tester.pumpAndSettle();
      expect(indicator(tester), 'Sida 40 av 40');

      await tester.tap(find.byTooltip('Första sidan'));
      await tester.pumpAndSettle();
      expect(indicator(tester), 'Sida 1 av 40');
    });

    testWidgets('dragging the handle to the bottom shows the last page',
        (tester) async {
      pretend(TargetPlatform.windows);
      await pumpReader(tester, Future.value(FakePdfDocument(40)));
      final area = tester.getRect(find.byType(PdfFastScroller));
      final gesture = await tester.startGesture(tester.getCenter(handle));
      await gesture.moveBy(const Offset(0, 20));
      await gesture.moveTo(Offset(area.right - 10, area.bottom - 1));
      await tester.pump();
      expect(
          find.descendant(
              of: find.byKey(const ValueKey('fast-scroll-bubble')),
              matching: find.text('Sida 40 av 40')),
          findsOneWidget);
      await gesture.up();
      await tester.pumpAndSettle();
      expect(indicator(tester), 'Sida 40 av 40');
    });

    testWidgets('a short document has no handle', (tester) async {
      pretend(TargetPlatform.windows);
      await pumpReader(tester, Future.value(FakePdfDocument(2)));
      expect(indicator(tester), 'Sida 1 av 2');
      expect(handle, findsNothing);
    });
  });

  testWidgets('Android, while loading: the opening page, no handle, no dialog',
      (tester) async {
    pretend(TargetPlatform.android);
    await pumpReader(tester, Completer<PdfDocument>().future, initialPage: 7);
    expect(find.byType(PdfViewPinch), findsOneWidget);
    expect(indicator(tester), 'Sida 7');
    expect(handle, findsNothing);
    await tester.tap(find.byKey(const ValueKey('page-button')));
    await tester.pumpAndSettle();
    expect(find.byType(GoToPageDialog), findsNothing);
  });
}
