import 'package:material_ui/material_ui.dart';

import 'pages/camera_page.dart';
import 'pages/chat_page.dart';
import 'pages/home_page.dart';
import 'pages/placeholder_page.dart';

/// One entry in the side menu.
class MenuItem {
  const MenuItem({required this.title, required this.icon, required this.page});

  final String title;
  final IconData icon;
  final Widget page;
}

/// The contents of the side menu, top to bottom.
/// To add a section: create a page in lib/pages/ and add an entry here.
const List<MenuItem> menuItems = [
  MenuItem(title: 'Hem', icon: Icons.home_outlined, page: HomePage()),
  MenuItem(
    title: 'AI-chatt',
    icon: Icons.chat_bubble_outline,
    page: ChatPage(),
  ),
  MenuItem(
    title: 'Kamera',
    icon: Icons.camera_alt_outlined,
    page: CameraPage(),
  ),
  MenuItem(
    title: 'Avsnitt 1',
    icon: Icons.folder_outlined,
    page: PlaceholderPage(title: 'Avsnitt 1'),
  ),
  MenuItem(
    title: 'Avsnitt 2',
    icon: Icons.folder_outlined,
    page: PlaceholderPage(title: 'Avsnitt 2'),
  ),
  MenuItem(
    title: 'Inställningar',
    icon: Icons.settings_outlined,
    page: PlaceholderPage(title: 'Inställningar'),
  ),
];
