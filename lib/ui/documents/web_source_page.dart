import 'package:material_ui/material_ui.dart';

import '../../language.dart';
import '../../library/library.dart';
import '../guide/source_passage_page.dart';
import '../widgets/shelter_app_bar.dart';

/// The sections of a web source in document order. Never throws.
List<LibrarySection> webSourceSections(LibraryRepository library, String id) {
  try {
    return library.sectionsOfSource(id);
  } catch (e) {
    debugPrint('Could not list the sections of $id: $e');
    return const [];
  }
}

/// A saved web page: its sections as a list. A tap opens the section as
/// readable text with its images.
class WebSourcePage extends StatelessWidget {
  const WebSourcePage({super.key, required this.library, required this.source});

  final LibraryRepository library;
  final LibrarySource source;

  @override
  Widget build(BuildContext context) {
    final sections = webSourceSections(library, source.id);
    final byId = {for (final s in sections) s.id: s};
    int depth(LibrarySection s) {
      var d = 0;
      var p = s.parentId;
      while (p != null && byId.containsKey(p)) {
        d++;
        p = byId[p]!.parentId;
      }
      return d;
    }

    return Scaffold(
      appBar: ShelterAppBar(title: source.title, showSymbol: false),
      body: sections.isEmpty
          ? Padding(
              padding: EdgeInsets.all(16),
              child: Text(tr('Webbsidan har inga avsnitt i biblioteket.',
                  'The web page has no sections in the library.')),
            )
          : ListView(
              children: [
                for (final s in sections)
                  ListTile(
                    key: ValueKey('web-section-${s.id}'),
                    contentPadding:
                        EdgeInsets.only(left: 16.0 + 20 * depth(s), right: 16),
                    title: Text(s.title),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => SourcePassagePage(
                            library: library, sectionId: s.id),
                      ),
                    ),
                  ),
              ],
            ),
    );
  }
}
