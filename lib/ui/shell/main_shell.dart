import 'package:material_ui/material_ui.dart';

import '../ask/ask_page.dart';
import '../documents/documents_page.dart';
import '../guide/guide_page.dart';
import '../more/more_page.dart';
import '../theme.dart';
import '../widgets/shelter_app_bar.dart';

/// The main screens after "Gör appen redo": a top bar and the tab bar
/// (Guide, Fråga, Dokument, Mer) as a white tray with a soft top edge,
/// where the open tab sits in an orange-rimmed tile. The tabs keep their
/// state when the user switches between them.
class MainShell extends StatefulWidget {
  const MainShell({super.key, this.initialTab = 0});

  /// 0 Guide, 1 Fråga, 2 Dokument, 3 Mer.
  final int initialTab;

  @override
  State<MainShell> createState() => _MainShellState();
}

class _Tab {
  const _Tab(this.label, this.title, this.icon, this.selectedIcon, this.page);

  final String label;
  final String title;
  final IconData icon;
  final IconData selectedIcon;
  /// Null for Dokument, which reads the library and the controller from [AppScope].
  final Widget? page;
}

const _tabs = [
  _Tab('Guide', 'Guide', Icons.route_outlined, Icons.route, GuidePage()),
  _Tab('Fråga', 'Fråga källorna', Icons.forum_outlined, Icons.forum_rounded,
      AskPage()),
  _Tab('Dokument', 'Dokument', Icons.folder_open_outlined,
      Icons.folder_open_rounded, null),
  _Tab('Mer', 'Mer', Icons.more_horiz_rounded, Icons.more_horiz_rounded,
      MorePage()),
];

class _MainShellState extends State<MainShell> {
  late int _index = widget.initialTab;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: ShelterAppBar(title: _tabs[_index].title),
      body: IndexedStack(
        index: _index,
        children: [
          for (final tab in _tabs)
            tab.page ?? const DocumentsPage(),
        ],
      ),
      bottomNavigationBar: DecoratedBox(
        decoration: BoxDecoration(
          border: Border(
            top: BorderSide(
                color: ShelterPalette.of(context).cardEdge, width: 2),
          ),
        ),
        child: NavigationBar(
          selectedIndex: _index,
          onDestinationSelected: (i) => setState(() => _index = i),
          destinations: [
            for (final tab in _tabs)
              NavigationDestination(
                icon: Icon(tab.icon),
                selectedIcon: Icon(tab.selectedIcon),
                label: tab.label,
              ),
          ],
        ),
      ),
    );
  }
}
