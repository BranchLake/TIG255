import 'package:material_ui/material_ui.dart';

import '../../guide/step_list.dart';
import '../../library/library.dart';
import '../../retrieval/fts_query.dart';
import '../state/guide_controller.dart';
import '../theme.dart';
import 'guide_widgets.dart';
import 'library_lookup.dart';
import 'source_format.dart';
import 'step_detail_page.dart';

/// "Sök i guiden och källorna": one field that finds steps by their
/// title and passages in the bundled library with its own full-text
/// search. Works offline and without AI; it only finds, it never answers.
class GuideSearchPage extends StatefulWidget {
  const GuideSearchPage({super.key, required this.content});

  final GuideContent content;

  static const hint = 'Sök i guiden och källorna';
  static const startNote =
      'Skriv ett ord, till exempel dörr, filter eller vatten.';
  static const stepsHeading = 'Steg';
  static const sourcesHeading = 'I källorna';
  static String noHits(String query) => 'Inga träffar för ”$query”.';

  /// The steps whose title holds every word of [query], in guide order.
  static List<GuideStep> matchSteps(StepList steps, String query) {
    final words = query
        .toLowerCase()
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty)
        .toList();
    if (words.isEmpty) return const [];
    return [
      for (final s in steps.steps)
        if (words.every(s.title.toLowerCase().contains)) s,
    ];
  }

  /// Library sections that match [query], best first, one per section.
  static List<String> matchSections(LibraryRepository library, String query) {
    final expression = FtsQuery.parse(query).stemmedAllTermsExpression;
    if (expression == null) return const [];
    try {
      final seen = <String>{};
      return [
        for (final m in library.matchChunks(expression, limit: 24))
          if (seen.add(m.chunk.sectionId)) m.chunk.sectionId,
      ].take(8).toList();
    } catch (e) {
      debugPrint('Search failed: $e');
      return const [];
    }
  }

  @override
  State<GuideSearchPage> createState() => _GuideSearchPageState();
}

class _GuideSearchPageState extends State<GuideSearchPage> {
  final _controller = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final content = widget.content;
    final query = _query.trim();
    final steps = GuideSearchPage.matchSteps(content.steps, query);
    final sections = GuideSearchPage.matchSections(content.library, query);
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: Padding(
          padding: const EdgeInsets.only(right: 16),
          child: TextField(
            key: const ValueKey('guide-search-field'),
            controller: _controller,
            autofocus: true,
            textInputAction: TextInputAction.search,
            style: theme.textTheme.bodyLarge,
            onChanged: (v) => setState(() => _query = v),
            decoration: InputDecoration(
              hintText: GuideSearchPage.hint,
              prefixIcon: const Icon(Icons.search_rounded),
              suffixIcon: _query.isEmpty
                  ? null
                  : IconButton(
                      tooltip: 'Rensa',
                      icon: const Icon(Icons.close_rounded),
                      onPressed: () {
                        _controller.clear();
                        setState(() => _query = '');
                      },
                    ),
              contentPadding: const EdgeInsets.symmetric(vertical: 12),
            ),
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          if (query.isEmpty)
            _Note(GuideSearchPage.startNote)
          else if (steps.isEmpty && sections.isEmpty)
            _Note(GuideSearchPage.noHits(query))
          else ...[
            if (steps.isNotEmpty) ...[
              _Heading(GuideSearchPage.stepsHeading, steps.length),
              _Group(
                children: [
                  for (final s in steps)
                    _StepHit(step: s, steps: content.steps),
                ],
              ),
            ],
            if (sections.isNotEmpty) ...[
              _Heading(GuideSearchPage.sourcesHeading, sections.length),
              _Group(
                children: [
                  for (final id in sections)
                    _SourceHit(library: content.library, sectionId: id),
                ],
              ),
            ],
          ],
        ],
      ),
    );
  }
}

class _Note extends StatelessWidget {
  const _Note(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 16, 4, 0),
      child: Text(
        text,
        style: theme.textTheme.bodyLarge?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
        ),
      ),
    );
  }
}

/// "Steg 3": a section heading with its number of hits.
class _Heading extends StatelessWidget {
  const _Heading(this.title, this.count);

  final String title;
  final int count;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 20, 4, 8),
      child: Semantics(
        header: true,
        child: Text.rich(
          TextSpan(
            text: title,
            children: [
              TextSpan(
                text: '  $count',
                style: TextStyle(
                  color: theme.colorScheme.onSurfaceVariant,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
          style: theme.textTheme.titleMedium,
        ),
      ),
    );
  }
}

/// Hits as one crisp list: rows split by hairlines.
class _Group extends StatelessWidget {
  const _Group({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final palette = ShelterPalette.of(context);
    return Material(
      color: palette.card,
      shape: tileShape(context),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0) const Divider(height: 1, indent: 60),
            children[i],
          ],
        ],
      ),
    );
  }
}

/// A step hit: the phase number in its colour, the title and the phase.
class _StepHit extends StatelessWidget {
  const _StepHit({required this.step, required this.steps});

  final GuideStep step;
  final StepList steps;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final phase = steps.phases.where((p) => p.id == step.phaseId).firstOrNull;
    final tone = PhaseTone.forOrder(phase?.order ?? 1);
    return InkWell(
      onTap: () => Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(
          builder: (_) => StepDetailPage(stepId: step.id),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
        child: Row(
          children: [
            ExcludeSemantics(
              child: SizedBox(
                width: 32,
                child: Text(
                  '${phase?.order ?? ''}',
                  style: numeralStyle(
                    context,
                    size: 26,
                    color: tone.on(context),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(step.title, style: theme.textTheme.titleMedium),
                  if (phase != null)
                    Text(
                      'Fas ${phase.order}: ${phase.title}',
                      style: theme.textTheme.bodySmall,
                    ),
                ],
              ),
            ),
            Icon(
              Icons.chevron_right_rounded,
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ],
        ),
      ),
    );
  }
}

/// A library hit: the section's title and its source, in library blue.
class _SourceHit extends StatelessWidget {
  const _SourceHit({required this.library, required this.sectionId});

  final LibraryRepository library;
  final String sectionId;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = ShelterPalette.of(context);
    final section = library.sectionOrNull(sectionId);
    return InkWell(
      onTap: () => openSourcePassage(context, library, sectionId),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
        child: Row(
          children: [
            ExcludeSemantics(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: palette.citation,
                  borderRadius: BorderRadius.circular(Radii.tag),
                ),
                child: SizedBox.square(
                  dimension: 32,
                  child: Icon(
                    Icons.menu_book_rounded,
                    size: 18,
                    color: palette.onCitation,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    section?.title ?? sectionId,
                    style: theme.textTheme.titleMedium,
                  ),
                  Text(
                    sourceChipLabel(sectionId, section),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.secondary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
            Icon(
              Icons.chevron_right_rounded,
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ],
        ),
      ),
    );
  }
}
