import 'package:material_ui/material_ui.dart';

import '../../library/library.dart';
import '../theme/shelter_theme.dart';
import '../widgets/ruled_panel.dart';
import '../widgets/shelter_app_bar.dart';
import 'library_lookup.dart';
import 'source_format.dart';

/// The quoted passage behind a source chip: source, section, pages,
/// library version, the verbatim section text and its figures.
///
/// Long sections are shown chunk by chunk, so the list stays lazy. The
/// text is selectable. Opening the PDF itself comes later.
class SourcePassagePage extends StatelessWidget {
  const SourcePassagePage({
    super.key,
    required this.library,
    required this.sectionId,
  });

  final LibraryRepository library;
  final String sectionId;

  static const title = 'Källa';
  static const quoteLabel = 'Citat ur källan, ordagrant';
  static const noTextLabel =
      'Avsnittet har ingen egen text. Se underavsnitten i källan.';

  @override
  Widget build(BuildContext context) {
    final text = library.sectionTextOrNull(sectionId);
    if (text == null) {
      return Scaffold(
        appBar: const ShelterAppBar(title: title, showSymbol: false),
        body: const Padding(
          padding: Space.page,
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
      Text(section.sourceTitle,
          style: theme.textTheme.titleSmall
              ?.copyWith(color: theme.colorScheme.primary)),
      const SizedBox(height: Space.xs),
      Text(sectionHeading(section), style: theme.textTheme.headlineSmall),
      const SizedBox(height: Space.s),
      Text(pageRangeLabel(section), style: muted),
      Text(libraryVersionLabel(section.libraryVersion), style: muted),
      const SizedBox(height: Space.xl),
      Row(
        children: [
          Icon(Icons.format_quote, size: 20, color: theme.colorScheme.primary),
          const SizedBox(width: Space.s - 2),
          Expanded(
            child: Text(quoteLabel, style: theme.textTheme.titleSmall),
          ),
        ],
      ),
      const SizedBox(height: Space.s),
    ];

    final figureWidgets = <Widget>[
      if (figures.isNotEmpty) ...[
        const SizedBox(height: Space.xl),
        Text('Bilder och tabeller', style: theme.textTheme.titleMedium),
        const SizedBox(height: Space.s),
      ],
      for (final f in figures) _PassageFigure(figure: f),
    ];

    final items = <Widget>[
      ...header,
      if (parts.isEmpty)
        _QuoteBlock(child: Text(section.text.isEmpty ? noTextLabel : section.text))
      else
        for (final part in parts) _QuoteBlock(child: Text(part.text)),
      ...figureWidgets,
    ];

    return Scaffold(
      appBar: const ShelterAppBar(title: title, showSymbol: false),
      body: SelectionArea(
        child: ListView.builder(
          padding: const EdgeInsets.fromLTRB(
              Space.l, Space.l, Space.l, Space.xxl),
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
    // The library's own words: the blue library rule, as in answers.
    return RuledPanel(
      voice: PanelVoice.library,
      filled: false,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: DefaultTextStyle.merge(
          style: Theme.of(context)
              .textTheme
              .bodyMedium
              ?.copyWith(height: 1.55),
          child: child,
        ),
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
      padding: const EdgeInsets.only(bottom: Space.l),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (asset != null)
            // Figures are black on white: a white frame in both themes.
            DecoratedBox(
              decoration: BoxDecoration(
                color: ShelterPalette.paper,
                borderRadius: BorderRadius.circular(Radii.chip),
                border: Border.all(color: theme.colorScheme.outlineVariant),
              ),
              child: Padding(
                padding: const EdgeInsets.all(Space.s),
                child: Image.asset(
                  asset,
                  fit: BoxFit.contain,
                  semanticLabel: figure.label,
                  errorBuilder: (_, _, _) => const SizedBox(
                    height: 60,
                    child: Center(
                        child: Icon(Icons.broken_image_outlined,
                            color: ShelterPalette.inkMuted)),
                  ),
                ),
              ),
            ),
          const SizedBox(height: Space.s - 2),
          Text(
            hasPage(figure.page)
                ? '${figure.label} · s. ${figure.printedPageNumber}'
                : figure.label,
            style: theme.textTheme.labelMedium,
          ),
          if (caption.isNotEmpty)
            Text(caption,
                style: theme.textTheme.bodySmall
                    ?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
        ],
      ),
    );
  }
}
