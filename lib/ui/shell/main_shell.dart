import 'package:material_ui/material_ui.dart';

import '../../language.dart';
import '../ask/ask_page.dart';
import '../documents/documents_page.dart';
import '../guide/guide_page.dart';
import '../more/more_page.dart';
import '../motion/fade_through.dart';
import '../motion/haptics.dart';
import 'tab_app_bar.dart';

/// The main screens after "Gör appen redo": a top bar and the tab bar
/// "Flikmeny" (Guide · Fråga · Dokument · Mer). The tabs keep their
/// state when the user switches between them. A switch fades the new tab
/// and its title in, with a light haptic tick.
class MainShell extends StatefulWidget {
  const MainShell({super.key, this.initialTab = 0});

  /// 0 Guide, 1 Fråga, 2 Dokument, 3 Mer.
  final int initialTab;

  @override
  State<MainShell> createState() => _MainShellState();
}

class _Tab {
  const _Tab(
    this.svLabel,
    this.enLabel,
    this.svTitle,
    this.enTitle,
    this.icon,
    this.selectedIcon,
    this.page,
  );

  final String svLabel;
  final String enLabel;
  final String svTitle;
  final String enTitle;
  String get label => tr(svLabel, enLabel);
  String get title => tr(svTitle, enTitle);
  final IconData icon;
  final IconData selectedIcon;
  /// Null for Dokument, which reads the library and the controller from [AppScope].
  final Widget? page;
}

const _tabs = [
  _Tab('Guide', 'Guide', 'Guide', 'Guide', Icons.checklist_outlined, Icons.checklist,
      GuidePage()),
  _Tab('Fråga', 'Ask', 'Fråga källorna', 'Ask the sources', Icons.forum_outlined, Icons.forum,
      AskPage()),
  _Tab('Dokument', 'Documents', 'Dokument', 'Documents', Icons.folder_open_outlined, Icons.folder_open,
      null),
  _Tab('Mer', 'More', 'Mer', 'More', Icons.more_horiz, Icons.more_horiz, MorePage()),
];

class _MainShellState extends State<MainShell> {
  late int _index = widget.initialTab;

  void _select(int index) {
    if (index == _index) return;
    Haptics.selection();
    setState(() => _index = index);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: TabAppBar(tabIndex: _index, title: _tabs[_index].title),
      body: FadeThroughIndexedStack(
        index: _index,
        children: [
          for (final tab in _tabs)
            tab.page ?? const DocumentsPage(),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: _select,
        destinations: [
          for (final tab in _tabs)
            NavigationDestination(
              icon: Icon(tab.icon),
              selectedIcon: Icon(tab.selectedIcon),
              label: tab.label,
            ),
        ],
      ),
    );
  }
}
