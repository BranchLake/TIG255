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
  MenuItem(title: 'Home', icon: Icons.home_outlined, page: HomePage()),
  MenuItem(
    title: 'AI Chat',
    icon: Icons.chat_bubble_outline,
    page: ChatPage(),
  ),
  MenuItem(
    title: 'Camera',
    icon: Icons.camera_alt_outlined,
    page: CameraPage(),
  ),
  MenuItem(
    title: 'Section 1',
    icon: Icons.folder_outlined,
    page: PlaceholderPage(title: 'Section 1'),
  ),
  MenuItem(
    title: 'Section 2',
    icon: Icons.folder_outlined,
    page: PlaceholderPage(title: 'Section 2'),
  ),
  MenuItem(
    title: 'Settings',
    icon: Icons.settings_outlined,
    page: PlaceholderPage(title: 'Settings'),
  ),
];
