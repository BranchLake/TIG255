import 'package:material_ui/material_ui.dart';

import '../../language.dart';
import '../../library/library.dart';
import '../equipment/equipment_page.dart';
import '../state/app_scope.dart';
import '../widgets/shelter_app_bar.dart';
import 'folder_card.dart';
import 'pdf_reader_page.dart';
import 'web_source_page.dart';

/// The Dokument tab: two folders to choose from, "Officiella källor" and
/// "Mina dokument och bilder". Each opens its own page, like Guide → phase.
class DocumentsPage extends StatelessWidget {
  const DocumentsPage({super.key});

  static String get officialHeading =>
      tr('Officiella källor', 'Official sources');
  static String get ownHeading =>
      tr('Mina dokument och bilder', 'My documents and pictures');
  static String get webLabel => tr('Webbsida', 'Web page');
  static String get noLibrary =>
      tr('Biblioteket kunde inte öppnas.', 'The library could not be opened.');

  /// "1 källa" / "5 källor".
  static String sourcesCount(int n) => n == 1
      ? tr('1 källa', '1 source')
      : tr('$n källor', '$n sources');

  /// "3 bilder · 2 dokument", with the singular for one.
  static String ownCount(int photos, int docs) =>
      '${photos == 1 ? tr('1 bild', '1 picture') : tr('$photos bilder', '$photos pictures')} · '
      '${docs == 1 ? tr('1 dokument', '1 document') : tr('$docs dokument', '$docs documents')}';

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
          icon: Icons.account_balance_outlined,
          title: officialHeading,
          description: tr('SR 15, SK 16 och MCF:s skrifter i originalform.',
              'SR 15, SK 16 and the MCF publications in their original form.'),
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
            description: tr('Dina referensfoton och egna dokument.',
                'Your reference photos and own documents.'),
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
              description: tr('Dina referensfoton och egna dokument.',
                'Your reference photos and own documents.'),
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
      appBar: ShelterAppBar(
          title: DocumentsPage.officialHeading, showSymbol: false),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (library == null)
            Text(DocumentsPage.noLibrary)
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
        appBar: ShelterAppBar(
            title: tr('Mina dokument', 'My documents'), showSymbol: false),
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
          '${isPdf ? 'PDF · ${source.pageCount} ${tr('sidor', 'pages')}' : DocumentsPage.webLabel}',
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
