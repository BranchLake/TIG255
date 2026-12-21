import 'dart:async';

import 'package:pdfx/pdfx.dart';

/// A loaded document of [pagesCount] pages whose pages never finish
/// loading, so a viewer gets a page count without touching pdfx's native
/// side (which throws on test hosts). Enough for the paged `PdfView`; the
/// pinch viewer waits for page 1 and stays loading.
class FakePdfDocument extends PdfDocument {
  FakePdfDocument(int pagesCount)
      : super(sourceName: 'fake', id: 'fake-$pagesCount', pagesCount: pagesCount);

  @override
  Future<PdfPage> getPage(int pageNumber, {bool autoCloseAndroid = false}) =>
      Completer<PdfPage>().future;

  @override
  Future<void> close() async => isClosed = true;

  @override
  bool operator ==(Object other) => identical(this, other);

  @override
  int get hashCode => id.hashCode;
}
