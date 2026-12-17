import 'package:material_ui/material_ui.dart';

import '../../language.dart';
import '../../library/library.dart';
import '../documents/pdf_reader_page.dart';
import '../widgets/shelter_app_bar.dart';
import 'library_lookup.dart';
import 'source_format.dart';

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
  });

  final LibraryRepository library;
  final String sectionId;

  static String get title => tr('Källa', 'Source');
  static String get quoteLabel =>
      tr('Citat ur källan, ordagrant', 'Quote from the source, word for word');
  static String get showOriginalLabel =>
      tr('Visa originalet', 'Show the original');
  static String get noTextLabel => tr(
      'Avsnittet har ingen egen text. Se underavsnitten i källan.',
      'The section has no text of its own. See the subsections in the '
          'source.');

  @override
  Widget build(BuildContext context) {
    final text = library.sectionTextOrNull(sectionId);
    if (text == null) {
      return Scaffold(
        appBar: ShelterAppBar(title: title, showSymbol: false),
        body: Padding(
          padding: EdgeInsets.all(16),
          child: Text(tr('Avsnittet finns inte i biblioteket.',
              'The section is not in the library.')),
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
      Text(sectionHeading(section), style: theme.textTheme.titleLarge),
      const SizedBox(height: 4),
      Text(pageRangeLabel(section), style: muted),
      Text(libraryVersionLabel(section.libraryVersion), style: muted),
      const SizedBox(height: 16),
      Row(
        children: [
          Icon(Icons.format_quote, size: 18, color: theme.colorScheme.primary),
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
        Text(tr('Bilder och tabeller', 'Pictures and tables'), style: theme.textTheme.titleSmall),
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
              label: Text(showOriginalLabel),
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
      appBar: ShelterAppBar(title: title, showSymbol: false),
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
    final scheme = Theme.of(context).colorScheme;
    return Container(
      decoration: BoxDecoration(
        border: Border(left: BorderSide(color: scheme.primary, width: 3)),
      ),
      padding: const EdgeInsets.fromLTRB(12, 2, 0, 2),
      child: DefaultTextStyle.merge(
        style: Theme.of(context).textTheme.bodyMedium?.copyWith(height: 1.4),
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
                ? '${figure.label} · ${tr('s.', 'p.')} ${figure.printedPageNumber}'
                : figure.label,
            style: theme.textTheme.labelMedium,
          ),
          if (caption.isNotEmpty) Text(caption, style: theme.textTheme.bodySmall),
        ],
      ),
    );
  }
}
