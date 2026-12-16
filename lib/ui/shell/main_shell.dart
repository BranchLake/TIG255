import 'package:material_ui/material_ui.dart';

import '../ask/ask_page.dart';
import '../documents/documents_page.dart';
import '../guide/guide_page.dart';
import '../guide/now_playing_bar.dart';
import '../more/more_page.dart';
import '../theme.dart';
import '../widgets/shelter_app_bar.dart';

/// The main screens after "Gör appen redo": a top bar, the tab bar
/// (Guide, Fråga, Dokument, Mer) and, above it, the "Pågående steg" bar
/// with the step to do next, like a music app's player. Fråga has its
/// own field at the bottom, so the bar steps aside there. The tabs keep
/// their state when the user switches between them.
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
  _Tab(
    'Guide',
    'Guide',
    Icons.checklist_rounded,
    Icons.checklist_rounded,
    GuidePage(),
  ),
  _Tab(
    'Fråga',
    'Fråga källorna',
    Icons.forum_outlined,
    Icons.forum_rounded,
    AskPage(),
  ),
  _Tab(
    'Dokument',
    'Dokument',
    Icons.folder_open_outlined,
    Icons.folder_open_rounded,
    null,
  ),
  _Tab(
    'Mer',
    'Mer',
    Icons.more_horiz_rounded,
    Icons.more_horiz_rounded,
    MorePage(),
  ),
];

class _MainShellState extends State<MainShell> {
  late int _index = widget.initialTab;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: ShelterAppBar(title: _tabs[_index].title),
      body: IndexedStack(
        index: _index,
        children: [for (final tab in _tabs) tab.page ?? const DocumentsPage()],
      ),
      bottomNavigationBar: _TabBar(
        top: _index == 1 ? null : const NowPlayingBar(),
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

/// The tab bar: a flat bar on the page's own colour with a hairline
/// above it, and [top] (the "Pågående steg" bar) over it.
class _TabBar extends StatelessWidget {
  const _TabBar({required this.child, this.top});

  final Widget child;
  final Widget? top;

  @override
  Widget build(BuildContext context) {
    final palette = ShelterPalette.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: palette.glass,
        border: Border(top: BorderSide(color: palette.hairline)),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ?top,
            MediaQuery.removePadding(
              context: context,
              removeBottom: true,
              child: child,
            ),
          ],
        ),
      ),
    );
  }
}
