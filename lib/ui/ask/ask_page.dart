import 'package:material_ui/material_ui.dart';

import '../widgets/empty_state.dart';

/// The "Fråga källorna" tab (Figma 3.1). The chat is Issue #6; until then
/// it shows an empty state and no input that pretends to work.
class AskPage extends StatelessWidget {
  const AskPage({super.key});

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: const [
        SizedBox(height: 24),
        EmptyState(
          icon: Icons.forum_outlined,
          title: 'Frågor till källorna finns inte i appen än',
          message: 'Här kommer du att kunna ställa frågor om ert skyddsrum '
              'och få svar med hänvisningar till källorna.',
        ),
      ],
    );
  }
}
