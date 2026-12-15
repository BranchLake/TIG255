import 'package:material_ui/material_ui.dart';

import '../state/app_scope.dart';
import 'info_banner.dart';

/// Warns that nothing is saved when the database file couldn't be opened.
/// Shows nothing when storage works.
class StorageWarningBanner extends StatelessWidget {
  const StorageWarningBanner({super.key, this.padding = EdgeInsets.zero});

  final EdgeInsetsGeometry padding;

  static const text = 'Appen kan inte spara på telefonen just nu. Det du '
      'anger sparas inte när appen stängs.';

  @override
  Widget build(BuildContext context) {
    if (AppScope.of(context).storageAvailable) return const SizedBox.shrink();
    return Padding(
      padding: padding,
      child: const InfoBanner(text, icon: Icons.warning_amber, warning: true),
    );
  }
}
