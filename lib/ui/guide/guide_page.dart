import 'package:material_ui/material_ui.dart';

import '../../storage/storage.dart';
import '../state/app_scope.dart';
import '../widgets/empty_state.dart';

/// The Guide tab (Figma 2.1). Phases and steps come in Issues #3 and #4;
/// until then it shows the profile line and an empty state.
class GuidePage extends StatelessWidget {
  const GuidePage({super.key});

  /// "Källaren, Storgatan 4 · Byggår 1972", or "Byggår okänt". The name
  /// is left out when empty.
  static String profileLine(ShelterProfile profile) {
    final name = profile.name?.trim() ?? '';
    final year = profile.constructionYear;
    return [
      if (name.isNotEmpty) name,
      year == null ? 'Byggår okänt' : 'Byggår $year',
    ].join(' · ');
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ValueListenableBuilder<ShelterProfile>(
      valueListenable: AppScope.of(context).profile,
      builder: (context, profile, _) => ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            profileLine(profile),
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 24),
          const EmptyState(
            icon: Icons.checklist,
            title: 'Guidens steg finns inte i appen än',
            message: 'Här kommer faserna och stegen från källorna att '
                'visas, med bockar och källhänvisningar.',
          ),
        ],
      ),
    );
  }
}
