import 'package:material_ui/material_ui.dart';

import '../design/slab.dart';
import '../theme.dart';

/// A large folder key on the Dokument landing page. The library's folder
/// is signal yellow, like everything from the library; the user's own
/// folder is plain, so the two never blur together (README §7).
class FolderCard extends StatelessWidget {
  const FolderCard({
    super.key,
    required this.icon,
    required this.title,
    required this.description,
    required this.count,
    required this.onTap,
    this.library = false,
  });

  final IconData icon;
  final String title;
  final String description;
  final String count;
  final VoidCallback onTap;

  /// True for the bundled official sources.
  final bool library;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = ShelterPalette.of(context);
    final fg = library ? palette.onSignal : theme.colorScheme.onSurface;
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Slab(
        onTap: onTap,
        radius: 24,
        color: library ? palette.signal : null,
        padding: const EdgeInsets.fromLTRB(20, 20, 16, 20),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 168),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  DecoratedBox(
                    decoration: BoxDecoration(
                      color: library
                          ? ink
                          : theme.colorScheme.surfaceContainerHigh,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: SizedBox.square(
                      dimension: 56,
                      child: Icon(icon,
                          size: 30, color: library ? signalYellow : fg),
                    ),
                  ),
                  const Spacer(),
                  Icon(Icons.arrow_forward, size: 30, color: fg),
                ],
              ),
              const SizedBox(height: 16),
              Text(title,
                  style: theme.textTheme.headlineMedium?.copyWith(color: fg)),
              const SizedBox(height: 6),
              Text(description,
                  style: theme.textTheme.bodyLarge?.copyWith(color: fg)),
              const SizedBox(height: 10),
              Text(count,
                  style: theme.textTheme.titleMedium?.copyWith(color: fg)),
            ],
          ),
        ),
      ),
    );
  }
}
