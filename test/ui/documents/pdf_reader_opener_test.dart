import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pdfx/pdfx.dart';
import 'package:shelter/ui/documents/pdf_reader_page.dart';

import '../test_app.dart';

/// The injectable opener on PdfReaderPage: production uses pdfx's own
/// asset opener, and the viewer choice still follows the target platform.
/// Uses a never-completing fake, so no test here reaches pdfx's host check
/// (which throws on Linux CI).
void main() {
  void pretend(TargetPlatform platform) {
    debugDefaultTargetPlatformOverride = platform;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
  }

  Future<List<String>> pumpReader(WidgetTester tester) async {
    final opened = <String>[];
    await pumpShelterApp(
      tester,
      database: openTestDatabase(),
      home: PdfReaderPage(
        assetPath: 'doc.pdf',
        title: 'SR 15',
        openDocument: (path) {
          opened.add(path);
          return Completer<PdfDocument>().future;
        },
      ),
    );
    return opened;
  }

  test('the default opener is pdfx PdfDocument.openAsset', () {
    const page = PdfReaderPage(assetPath: 'a.pdf', title: 'A');
    expect(page.openDocument, equals(PdfDocument.openAsset));
  });

  testWidgets('Android: the pinch viewer, the asset opened once',
      (tester) async {
    pretend(TargetPlatform.android);
    final opened = await pumpReader(tester);
    expect(opened, ['doc.pdf']);
    expect(find.byType(PdfViewPinch), findsOneWidget);
    expect(find.byType(PdfView), findsNothing);
  });

  testWidgets('Windows: the paged viewer, the asset opened once',
      (tester) async {
    pretend(TargetPlatform.windows);
    final opened = await pumpReader(tester);
    expect(opened, ['doc.pdf']);
    expect(find.byType(PdfView), findsOneWidget);
    expect(find.byType(PdfViewPinch), findsNothing);
  });
}
