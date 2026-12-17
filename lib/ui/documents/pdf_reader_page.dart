import 'package:material_ui/material_ui.dart';
import 'package:pdfx/pdfx.dart';

import '../../language.dart';
import '../../platform_features.dart';
import '../widgets/shelter_app_bar.dart';

/// `Sida 3 av 120`.
String pageIndicatorLabel(int page, int? total) =>
    total == null
        ? tr('Sida $page', 'Page $page')
        : tr('Sida $page av $total', 'Page $page of $total');

/// Reads one of the bundled official PDFs in its original form, offline:
/// scroll through the pages, pinch to zoom. [initialPage] is 1-based.
///
/// On Windows, where pdfx has no pinch viewer, it shows one page at a
/// time: scroll or swipe to the next, and zoom in on the page.
class PdfReaderPage extends StatefulWidget {
  const PdfReaderPage({
    super.key,
    required this.assetPath,
    required this.title,
    this.initialPage = 1,
    this.openDocument = PdfDocument.openAsset,
  });

  final String assetPath;
  final String title;
  final int initialPage;

  /// Opens [assetPath]. The default is pdfx's own asset opener; tests pass
  /// a fake, because pdfx throws an uncaught error on hosts it doesn't
  /// support (Linux, where CI runs).
  final Future<PdfDocument> Function(String assetPath) openDocument;

  static String get errorText =>
      tr('Dokumentet kunde inte öppnas.', 'The document could not be opened.');

  @override
  State<PdfReaderPage> createState() => _PdfReaderPageState();
}

class _PdfReaderPageState extends State<PdfReaderPage> {
  int get _firstPage => widget.initialPage < 1 ? 1 : widget.initialPage;

  late final PdfControllerPinch? _pinch = PlatformFeatures.pinchPdfViewer
      ? PdfControllerPinch(
          document: widget.openDocument(widget.assetPath),
          initialPage: _firstPage,
        )
      : null;

  late final PdfController? _paged = _pinch == null
      ? PdfController(
          document: widget.openDocument(widget.assetPath),
          initialPage: _firstPage,
        )
      : null;

  BasePdfController get _controller => (_pinch ?? _paged)!;

  @override
  void dispose() {
    _pinch?.dispose();
    _paged?.dispose();
    super.dispose();
  }

  static Widget _error(BuildContext context, Exception error) => Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(PdfReaderPage.errorText),
        ),
      );

  Widget _viewer() {
    final pinch = _pinch;
    if (pinch != null) {
      return PdfViewPinch(
        controller: pinch,
        builders: PdfViewPinchBuilders<DefaultBuilderOptions>(
          options: const DefaultBuilderOptions(),
          errorBuilder: _error,
        ),
      );
    }
    return PdfView(
      controller: _paged!,
      scrollDirection: Axis.vertical,
      builders: PdfViewBuilders<DefaultBuilderOptions>(
        options: const DefaultBuilderOptions(),
        errorBuilder: _error,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: ShelterAppBar(title: widget.title, showSymbol: false),
      body: Column(
        children: [
          Expanded(child: _viewer()),
          Material(
            color: theme.colorScheme.surfaceContainer,
            child: SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: ListenableBuilder(
                  listenable:
                      Listenable.merge([_controller.pageListenable, _controller.loadingState]),
                  builder: (_, _) => Text(
                    key: const ValueKey('page-indicator'),
                    pageIndicatorLabel(
                        _controller.pageListenable.value, _controller.pagesCount),
                    style: theme.textTheme.labelLarge,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
