import 'package:material_ui/material_ui.dart';

import '../../language.dart';
import '../state/app_scope.dart';
import 'info_banner.dart';

/// Warns that nothing is saved when the database file couldn't be opened.
/// Shows nothing when storage works.
class StorageWarningBanner extends StatelessWidget {
  const StorageWarningBanner({super.key, this.padding = EdgeInsets.zero});

  final EdgeInsetsGeometry padding;

  static String get text => tr(
      'Appen kan inte spara på telefonen just nu. Det du '
          'anger sparas inte när appen stängs.',
      'The app cannot save on the phone right now. What you enter is not '
          'saved when the app closes.');

  @override
  Widget build(BuildContext context) {
    if (AppScope.of(context).storageAvailable) return const SizedBox.shrink();
    return Padding(
      padding: padding,
      child: InfoBanner(text, icon: Icons.warning_amber),
    );
  }
}
