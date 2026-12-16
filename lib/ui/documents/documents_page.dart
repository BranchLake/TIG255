import 'package:material_ui/material_ui.dart';

import '../../library/library.dart';
import '../equipment/equipment_page.dart';
import '../state/app_scope.dart';
import '../theme.dart';
import '../widgets/shelter_app_bar.dart';
import 'folder_card.dart';
import 'pdf_reader_page.dart';
import 'web_source_page.dart';

/// The Dokument tab: two folders to choose from, "Officiella källor" and
/// "Mina dokument och bilder". Each opens its own page, like Guide → phase.
class DocumentsPage extends StatelessWidget {
  const DocumentsPage({super.key});

  static const officialHeading = 'Officiella källor';
  static const ownHeading = 'Mina dokument och bilder';
  static const webLabel = 'Webbsida';
  static const noLibrary = 'Biblioteket kunde inte öppnas.';

  /// "1 källa" / "5 källor".
  static String sourcesCount(int n) => n == 1 ? '1 källa' : '$n källor';

  /// "3 bilder · 2 dokument", with the singular for one.
  static String ownCount(int photos, int docs) =>
      '${photos == 1 ? '1 bild' : '$photos bilder'} · '
      '${docs == 1 ? '1 dokument' : '$docs dokument'}';

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    final library = scope.guide.content?.library;
    final c = scope.equipment;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        FolderCard(
          key: const ValueKey('folder-official'),
          library: true,
          icon: Icons.account_balance_outlined,
          title: officialHeading,
          description: 'SR 15, SK 16 och MCF:s skrifter i originalform.',
          count: library == null
              ? noLibrary
              : sourcesCount(library.manifest.sources.length),
          onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
            builder: (_) => const OfficialSourcesPage(),
          )),
        ),
        if (c == null)
          FolderCard(
            key: const ValueKey('folder-own'),
            icon: Icons.photo_library_outlined,
            title: ownHeading,
            description: 'Dina referensfoton och egna dokument.',
            count: ownCount(0, 0),
            onTap: () => _openOwn(context),
          )
        else
          ListenableBuilder(
            listenable: c,
            builder: (_, _) => FolderCard(
              key: const ValueKey('folder-own'),
              icon: Icons.photo_library_outlined,
              title: ownHeading,
              description: 'Dina referensfoton och egna dokument.',
              count: ownCount(c.photos.length, c.documents.length),
              onTap: () => _openOwn(context),
            ),
          ),
      ],
    );
  }

  void _openOwn(BuildContext context) =>
      Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => const OwnDocumentsPage(),
      ));
}

/// The official sources in their original form.
class OfficialSourcesPage extends StatelessWidget {
  const OfficialSourcesPage({super.key});

  @override
  Widget build(BuildContext context) {
    final library = AppScope.of(context).guide.content?.library;
    return Scaffold(
      appBar: const ShelterAppBar(
          title: DocumentsPage.officialHeading, showSymbol: false),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (library == null)
            const Text(DocumentsPage.noLibrary)
          else
            for (final s in library.manifest.sources)
              _SourceCard(library: library, source: s),
        ],
      ),
    );
  }
}

/// The user's own photos and documents.
class OwnDocumentsPage extends StatelessWidget {
  const OwnDocumentsPage({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
        // Shorter than the list entry, so the AI chip keeps its label.
        appBar: const ShelterAppBar(title: 'Mina dokument', showSymbol: false),
        body: EquipmentPage(controller: AppScope.of(context).equipment),
      );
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
      margin: const EdgeInsets.only(bottom: 12),
      shape: keycapCard(context, radius: 18, lip: 4),
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        contentPadding: const EdgeInsets.fromLTRB(16, 4, 12, 8),
        key: ValueKey('source-${source.id}'),
        // The library's blue: these are the official sources.
        leading: Icon(
            isPdf ? Icons.picture_as_pdf_outlined : Icons.language_outlined,
            size: 28,
            color: Theme.of(context).colorScheme.secondary),
        title: Text(source.title),
        subtitle: Text(
          '${sourceSubtitle(source)}\n'
          '${isPdf ? 'PDF · ${source.pageCount} sidor' : DocumentsPage.webLabel}',
        ),
        isThreeLine: true,
        trailing: const Icon(Icons.chevron_right, size: 28),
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
