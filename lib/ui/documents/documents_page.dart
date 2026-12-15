import 'package:material_ui/material_ui.dart';

import '../../library/library.dart';
import '../equipment/equipment_page.dart';
import '../state/app_scope.dart';
import 'pdf_reader_page.dart';
import 'web_source_page.dart';

/// The Dokument tab: the official sources in their original form, then the
/// user's own photos and documents (the equipment page).
class DocumentsPage extends StatelessWidget {
  const DocumentsPage({super.key});

  static const officialHeading = 'Officiella källor';
  static const ownHeading = 'Mina dokument och bilder';
  static const webLabel = 'Webbsida';
  static const noLibrary = 'Biblioteket kunde inte öppnas.';

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    final library = scope.guide.content?.library;
    final heading = Theme.of(context)
        .textTheme
        .titleLarge
        ?.copyWith(fontWeight: FontWeight.bold);
    return EquipmentPage(
      controller: scope.equipment,
      header: [
        Text(officialHeading, style: heading),
        const SizedBox(height: 8),
        if (library == null)
          const Text(noLibrary)
        else
          for (final s in library.manifest.sources)
            _SourceCard(library: library, source: s),
        const SizedBox(height: 24),
        Text(ownHeading, style: heading),
        const SizedBox(height: 8),
      ],
    );
  }
}

/// `Boverket · SR 15 · Revidering 2022-02-04 · 2022`, built from what the
/// library knows.
String sourceSubtitle(LibrarySource s) => [
      s.publisher,
      if (s.issue != null && s.issue!.isNotEmpty) s.issue!,
      '${s.year}',
    ].join(' · ');

class _SourceCard extends StatelessWidget {
  const _SourceCard({required this.library, required this.source});

  final LibraryRepository library;
  final LibrarySource source;

  @override
  Widget build(BuildContext context) {
    final asset = source.assetPath;
    final isPdf = !source.isWeb && asset != null;
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        key: ValueKey('source-${source.id}'),
        leading: Icon(isPdf
            ? Icons.picture_as_pdf_outlined
            : Icons.language_outlined),
        title: Text(source.title),
        subtitle: Text(
          '${sourceSubtitle(source)}\n'
          '${isPdf ? 'PDF · ${source.pageCount} sidor' : DocumentsPage.webLabel}',
        ),
        isThreeLine: true,
        trailing: const Icon(Icons.chevron_right),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => isPdf
                ? PdfReaderPage(assetPath: asset, title: source.title)
                : WebSourcePage(library: library, source: source),
          ),
        ),
      ),
    );
  }
}
