import 'package:material_ui/material_ui.dart';
import 'package:pdfx/pdfx.dart';

/// What the reader's navigation controls (the page button, the go-to-page
/// dialog and the fast-scroll handle) need from a pdfx viewer.
///
/// One interface for both viewers: the continuous [PdfViewPinch] (Android)
/// and the paged [PdfView] (Windows). Read the getters when building, after
/// [changes] has notified; they are only meaningful once [pageCount] is set.
abstract class PdfPager {
  /// Notifies when [page], [pageCount] or [progress] may have changed.
  Listenable get changes;

  /// The page in view, 1-based.
  int get page;

  /// The number of pages, or null while the document is loading.
  int? get pageCount;

  /// Where the view is in the document: 0 at the start, 1 at the end.
  double get progress;

  /// Shows [page] (1-based) at once, without animation. Pages out of range
  /// and calls before the document has loaded are ignored.
  void jumpToPage(int page);
}

/// `page` as a fraction of the document: 0 on the first page, 1 on the
/// last.
double pageProgress(int page, int pageCount) =>
    pageCount <= 1 ? 0 : ((page - 1) / (pageCount - 1)).clamp(0.0, 1.0);

/// The page at [fraction] (0–1) of a [pageCount]-page document.
int pageAtFraction(double fraction, int pageCount) =>
    pageCount <= 1 ? 1 : 1 + (fraction.clamp(0.0, 1.0) * (pageCount - 1)).round();

/// [PdfViewPinch]: one continuous, zoomable column of pages.
class PinchPdfPager implements PdfPager {
  PinchPdfPager(this.controller)
      : changes = Listenable.merge(
            [controller, controller.pageListenable, controller.loadingState]);

  final PdfControllerPinch controller;

  @override
  final Listenable changes;

  @override
  int? get pageCount => controller.pagesCount;

  /// pdfx updates `pageListenable` from a listener that runs before it
  /// works out which pages are visible, so it lags one scroll event behind.
  /// Read the page from the visible pages instead, once they exist.
  @override
  int get page {
    if (pageCount == null) return controller.pageListenable.value;
    final visible = controller.visiblePages;
    return visible.isEmpty ? controller.pageListenable.value : controller.page;
  }

  @override
  double get progress => controller.documentProgress;

  @override
  void jumpToPage(int page) {
    final count = pageCount;
    if (count == null || page < 1 || page > count) return;
    // Not pdfx's `jumpToPage`, which goes to the page after [page].
    controller.animateToPage(pageNumber: page, duration: Duration.zero);
  }
}

/// [PdfView]: one page at a time (Windows).
class PagedPdfPager implements PdfPager {
  PagedPdfPager(this.controller)
      : changes = Listenable.merge(
            [controller.pageListenable, controller.loadingState]);

  final PdfController controller;

  @override
  final Listenable changes;

  @override
  int? get pageCount => controller.pagesCount;

  @override
  int get page => controller.pageListenable.value;

  @override
  double get progress {
    final count = pageCount;
    return count == null ? 0 : pageProgress(page, count);
  }

  @override
  void jumpToPage(int page) {
    final count = pageCount;
    if (count == null || page < 1 || page > count) return;
    controller.jumpToPage(page);
  }
}

/// A pager for tests and screenshots, with no pdfx viewer behind it.
@visibleForTesting
class FakePdfPager extends ChangeNotifier implements PdfPager {
  FakePdfPager({this.page = 1, this.pageCount});

  @override
  int page;

  @override
  int? pageCount;

  /// Every page [jumpToPage] was asked for.
  final jumps = <int>[];

  @override
  Listenable get changes => this;

  @override
  double get progress => pageCount == null ? 0 : pageProgress(page, pageCount!);

  @override
  void jumpToPage(int page) {
    jumps.add(page);
    this.page = page;
    notifyListeners();
  }
}
