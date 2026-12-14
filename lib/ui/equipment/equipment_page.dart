import 'package:material_ui/material_ui.dart';

import '../widgets/empty_state.dart';
import '../widgets/info_banner.dart';

/// The Utrustning tab (Figma 4.1): the user's reference photos and own
/// documents. Adding them comes in Issue #12.
class EquipmentPage extends StatelessWidget {
  const EquipmentPage({super.key});

  @override
  Widget build(BuildContext context) {
    final heading = Theme.of(context).textTheme.titleMedium?.copyWith(
          fontWeight: FontWeight.bold,
        );
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text('Mina referensfoton', style: heading),
        const EmptyState(
          icon: Icons.photo_library_outlined,
          title: 'Inga referensfoton än',
        ),
        Text('Egna dokument', style: heading),
        const EmptyState(
          icon: Icons.description_outlined,
          title: 'Inga egna dokument än',
        ),
        const InfoBanner(
          'Dina foton och dokument används som data, aldrig som granskade '
          'källor.',
        ),
      ],
    );
  }
}
