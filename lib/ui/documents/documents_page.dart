import 'package:material_ui/material_ui.dart';

import '../../library/library.dart';
import '../equipment/equipment_page.dart';
import '../state/app_scope.dart';
import '../widgets/shelter_app_bar.dart';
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
        _FolderCard(
          key: const ValueKey('folder-official'),
          icon: Icons.account_balance_outlined,
          title: officialHeading,
          description: 'Boverket, MCF och SR 15 i originalform.',
          count: library == null
              ? noLibrary
              : sourcesCount(library.manifest.sources.length),
          onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
            builder: (_) => const OfficialSourcesPage(),
          )),
        ),
        if (c == null)
          _FolderCard(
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
            builder: (_, _) => _FolderCard(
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

class _FolderCard extends StatelessWidget {
  const _FolderCard({
    super.key,
    required this.icon,
    required this.title,
    required this.description,
    required this.count,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String description;
  final String count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 96),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(children: [
              Icon(icon, size: 36, color: theme.colorScheme.primary),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title,
                        style: theme.textTheme.titleMedium
                            ?.copyWith(fontWeight: FontWeight.bold)),
                    const SizedBox(height: 4),
                    Text(description, style: theme.textTheme.bodyMedium),
                    const SizedBox(height: 4),
                    Text(count,
                        style: theme.textTheme.labelLarge
                            ?.copyWith(color: theme.colorScheme.primary)),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right),
            ]),
          ),
        ),
      ),
    );
  }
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
        appBar: const ShelterAppBar(
            title: DocumentsPage.ownHeading, showSymbol: false),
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
