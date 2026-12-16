import 'package:material_ui/material_ui.dart';

import '../design/slab.dart';
import '../theme.dart';

/// A large folder key on the Dokument landing page. The library's folder
/// is the library's blue; the user's own folder is plain white, so the
/// two never blur together (README §7).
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
    final fg = library ? Colors.white : theme.colorScheme.onSurface;
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Slab(
        onTap: onTap,
        radius: 28,
        lip: 6,
        color: library ? shelterBlue : null,
        lipColor: library ? const Color(0xFF0F2D63) : null,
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
                          ? Colors.white
                          : palette.actionContainer,
                      shape: BoxShape.circle,
                    ),
                    child: SizedBox.square(
                      dimension: 56,
                      child: Icon(icon,
                          size: 30,
                          color: library
                              ? shelterBlue
                              : palette.onActionContainer),
                    ),
                  ),
                  const Spacer(),
                  Icon(Icons.arrow_forward_rounded, size: 30, color: fg),
                ],
              ),
              const SizedBox(height: 16),
              Text(title,
                  style: theme.textTheme.headlineSmall?.copyWith(color: fg)),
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
