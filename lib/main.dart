import 'package:material_ui/material_ui.dart';

import 'menu_items.dart';

void main() {
  runApp(const ShelterApp());
}

class ShelterApp extends StatelessWidget {
  const ShelterApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Shelter',
      debugShowCheckedModeBanner: false,
      // The app is Swedish only: this also makes Flutter's own texts
      // (tooltips, dialogs, date pickers) Swedish.
      locale: const Locale('sv', 'SE'),
      supportedLocales: const [Locale('sv', 'SE')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.indigo),
      ),
      home: const MainShell(),
    );
  }
}

/// The app's main frame: a top bar, a collapsible menu on the left
/// (opened with the ☰ button or by swiping from the left edge),
/// and the currently selected page.
class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _selectedIndex = 0;

  /// Pages the user has opened. They stay alive when switching sections,
  /// so e.g. the chat keeps its history; unopened pages aren't built yet.
  final Set<int> _visited = {0};

  void _selectItem(int index) {
    setState(() {
      _selectedIndex = index;
      _visited.add(index);
    });
    Navigator.of(context).pop(); // close the menu
  }

  @override
  Widget build(BuildContext context) {
    final item = menuItems[_selectedIndex];

    return Scaffold(
      appBar: AppBar(title: Text(item.title)),
      drawer: NavigationDrawer(
        selectedIndex: _selectedIndex,
        onDestinationSelected: _selectItem,
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(28, 24, 16, 16),
            child: Text(
              'Meny',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
            ),
          ),
          for (final menuItem in menuItems)
            NavigationDrawerDestination(
              icon: Icon(menuItem.icon),
              label: Text(menuItem.title),
            ),
        ],
      ),
      body: IndexedStack(
        index: _selectedIndex,
        children: [
          for (var i = 0; i < menuItems.length; i++)
            _visited.contains(i) ? menuItems[i].page : const SizedBox.shrink(),
        ],
      ),
    );
  }
}
