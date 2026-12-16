import 'package:material_ui/material_ui.dart';
import 'package:pdfx/pdfx.dart';

import '../../language.dart';
import '../widgets/shelter_app_bar.dart';

/// `Sida 3 av 120`.
String pageIndicatorLabel(int page, int? total) =>
    total == null
        ? tr('Sida $page', 'Page $page')
        : tr('Sida $page av $total', 'Page $page of $total');

/// Reads one of the bundled official PDFs in its original form, offline:
/// scroll through the pages, pinch to zoom. [initialPage] is 1-based.
class PdfReaderPage extends StatefulWidget {
  const PdfReaderPage({
    super.key,
    required this.assetPath,
    required this.title,
    this.initialPage = 1,
  });

  final String assetPath;
  final String title;
  final int initialPage;

  static String get errorText =>
      tr('Dokumentet kunde inte öppnas.', 'The document could not be opened.');

  @override
  State<PdfReaderPage> createState() => _PdfReaderPageState();
}

class _PdfReaderPageState extends State<PdfReaderPage> {
  late final PdfControllerPinch _controller = PdfControllerPinch(
    document: PdfDocument.openAsset(widget.assetPath),
    initialPage: widget.initialPage < 1 ? 1 : widget.initialPage,
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: ShelterAppBar(title: widget.title, showSymbol: false),
      body: Column(
        children: [
          Expanded(
            child: PdfViewPinch(
              controller: _controller,
              builders: PdfViewPinchBuilders<DefaultBuilderOptions>(
                options: const DefaultBuilderOptions(),
                errorBuilder: (_, _) => Center(
                  child: Padding(
                    padding: EdgeInsets.all(24),
                    child: Text(PdfReaderPage.errorText),
                  ),
                ),
              ),
            ),
          ),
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
