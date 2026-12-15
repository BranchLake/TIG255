import 'package:material_ui/material_ui.dart';

import '../ask/ask_page.dart';
import '../equipment/equipment_page.dart';
import '../guide/guide_page.dart';
import '../more/more_page.dart';
import '../state/app_scope.dart';
import '../widgets/shelter_app_bar.dart';

/// The main screens after "Gör appen redo": a top bar and the tab bar
/// "Flikmeny" (Guide · Fråga · Utrustning · Mer). The tabs keep their
/// state when the user switches between them.
class MainShell extends StatefulWidget {
  const MainShell({super.key, this.initialTab = 0});

  /// 0 Guide, 1 Fråga, 2 Utrustning, 3 Mer.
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
  /// Null for Utrustning, which is built with the controller from [AppScope].
  final Widget? page;
}

const _tabs = [
  _Tab('Guide', 'Guide', Icons.checklist_outlined, Icons.checklist,
      GuidePage()),
  _Tab('Fråga', 'Fråga källorna', Icons.forum_outlined, Icons.forum,
      AskPage()),
  _Tab('Utrustning', 'Utrustning', Icons.inventory_2_outlined,
      Icons.inventory_2, null),
  _Tab('Mer', 'Mer', Icons.more_horiz, Icons.more_horiz, MorePage()),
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
            tab.page ??
                EquipmentPage(controller: AppScope.of(context).equipment),
        ],
      ),
      bottomNavigationBar: NavigationBar(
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
    );
  }
}
