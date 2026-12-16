import 'package:material_ui/material_ui.dart';

import '../../library/library.dart';
import '../documents/pdf_reader_page.dart';
import '../widgets/shelter_app_bar.dart';
import 'library_lookup.dart';
import 'source_format.dart';
import '../theme.dart';

/// Opens the passage behind a source chip as a tall sheet over the
/// current screen, like a map app's place card: the screen behind stays
/// in view at the top, and pulling the handle down closes it.
Future<void> showSourcePassage(
  BuildContext context,
  LibraryRepository library,
  String sectionId,
) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  showDragHandle: true,
  builder: (_) => FractionallySizedBox(
    heightFactor: 0.94,
    child: SourcePassagePage(
      library: library,
      sectionId: sectionId,
      inSheet: true,
    ),
  ),
);

/// The quoted passage behind a source chip: source, section, pages,
/// library version, the verbatim section text and its figures.
///
/// Long sections are shown chunk by chunk, so the list stays lazy. The
/// text is selectable. "Visa originalet" opens the PDF at the passage.
class SourcePassagePage extends StatelessWidget {
  const SourcePassagePage({
    super.key,
    required this.library,
    required this.sectionId,
    this.inSheet = false,
  });

  final LibraryRepository library;
  final String sectionId;

  /// True inside [showSourcePassage]'s sheet: a compact header with a
  /// button that lowers the sheet, instead of the full top bar.
  final bool inSheet;

  PreferredSizeWidget _bar(BuildContext context) {
    if (!inSheet) return const ShelterAppBar(title: title, showSymbol: false);
    return AppBar(
      automaticallyImplyLeading: false,
      toolbarHeight: 48,
      titleSpacing: 20,
      backgroundColor: Colors.transparent,
      title: Text(title, style: Theme.of(context).textTheme.titleLarge),
      actions: [
        IconButton(
          tooltip: MaterialLocalizations.of(context).backButtonTooltip,
          icon: const Icon(Icons.keyboard_arrow_down_rounded, size: 30),
          onPressed: () => Navigator.of(context).maybePop(),
        ),
        const SizedBox(width: 8),
      ],
    );
  }

  static const title = 'Källa';
  static const quoteLabel = 'Citat ur källan, ordagrant';
  static const showOriginalLabel = 'Visa originalet';
  static const noTextLabel =
      'Avsnittet har ingen egen text. Se underavsnitten i källan.';

  @override
  Widget build(BuildContext context) {
    final text = library.sectionTextOrNull(sectionId);
    if (text == null) {
      return Scaffold(
        appBar: _bar(context),
        body: const Padding(
          padding: EdgeInsets.all(16),
          child: Text('Avsnittet finns inte i biblioteket.'),
        ),
      );
    }
    final section = text.section;
    final figures = library.figuresOrEmpty(sectionId);
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodyMedium?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final parts = text.parts;

    final header = <Widget>[
      Text(section.sourceTitle, style: theme.textTheme.titleSmall),
      const SizedBox(height: 4),
      Text(sectionHeading(section), style: theme.textTheme.headlineSmall),
      const SizedBox(height: 4),
      Text(pageRangeLabel(section), style: muted),
      Text(libraryVersionLabel(section.libraryVersion), style: muted),
      const SizedBox(height: 16),
      Row(
        children: [
          Icon(Icons.format_quote,
              size: 18, color: theme.colorScheme.secondary),
          const SizedBox(width: 6),
          Expanded(
            child: Text(quoteLabel, style: theme.textTheme.labelLarge),
          ),
        ],
      ),
      const SizedBox(height: 8),
    ];

    final figureWidgets = <Widget>[
      if (figures.isNotEmpty) ...[
        const SizedBox(height: 16),
        Text('Bilder och tabeller', style: theme.textTheme.titleMedium),
        const SizedBox(height: 8),
      ],
      for (final f in figures) _PassageFigure(figure: f),
    ];

    final asset = section.sourceAssetPath;
    final items = <Widget>[
      if (asset != null && hasPage(section.pageStart))
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Align(
            alignment: Alignment.centerLeft,
            child: OutlinedButton.icon(
              key: const ValueKey('show-original'),
              icon: const Icon(Icons.picture_as_pdf_outlined),
              label: const Text(showOriginalLabel),
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => PdfReaderPage(
                    assetPath: asset,
                    title: section.sourceTitle,
                    initialPage: section.pageStart,
                  ),
                ),
              ),
            ),
          ),
        ),
      ...header,
      if (parts.isEmpty)
        _QuoteBlock(child: Text(section.text.isEmpty ? noTextLabel : section.text))
      else
        for (final part in parts) _QuoteBlock(child: Text(part.text)),
      ...figureWidgets,
    ];

    return Scaffold(
      appBar: _bar(context),
      body: SelectionArea(
        child: ListView.builder(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
          itemCount: items.length,
          itemBuilder: (_, i) => items[i],
        ),
      ),
    );
  }
}

/// A quoted part of the section, with a bar on the left.
class _QuoteBlock extends StatelessWidget {
  const _QuoteBlock({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    // The library's own words: on the library's blue.
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: ShelterPalette.of(context).citation,
        borderRadius: BorderRadius.circular(18),
        border: Border(
            left: BorderSide(
                color: ShelterPalette.of(context).citationEdge, width: 4)),
      ),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      child: DefaultTextStyle.merge(
        style: Theme.of(context)
            .textTheme
            .bodyLarge
            ?.copyWith(color: ShelterPalette.of(context).onCitation),
        child: child,
      ),
    );
  }
}

class _PassageFigure extends StatelessWidget {
  const _PassageFigure({required this.figure});

  final LibraryFigure figure;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final asset = figure.assetPath;
    final caption = figure.caption?.trim() ?? '';
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (asset != null)
            Image.asset(
              asset,
              fit: BoxFit.contain,
              semanticLabel: figure.label,
              errorBuilder: (_, _, _) => const SizedBox(
                height: 60,
                child: Center(child: Icon(Icons.broken_image_outlined)),
              ),
            ),
          const SizedBox(height: 4),
          Text(
            hasPage(figure.page)
                ? '${figure.label} · s. ${figure.printedPageNumber}'
                : figure.label,
            style: theme.textTheme.labelMedium,
          ),
          if (caption.isNotEmpty) Text(caption, style: theme.textTheme.bodySmall),
        ],
      ),
    );
  }
}
