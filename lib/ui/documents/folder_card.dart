import 'package:material_ui/material_ui.dart';

import '../design/tile.dart';
import '../theme.dart';

/// A large folder card on the Dokument landing page, like a big listing
/// card. The library's folder is a deep blue gradient; the user's own
/// folder is a plain white tile, so the two never blur together
/// (README §7).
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
      child: Tile(
        onTap: onTap,
        radius: 28,
        gradient: library
            ? const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFF2A62BF), shelterBlue, Color(0xFF163F82)],
              )
            : null,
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
                      color: library ? Colors.white : palette.actionContainer,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: SizedBox.square(
                      dimension: 56,
                      child: Icon(
                        icon,
                        size: 30,
                        color: library
                            ? shelterBlue
                            : palette.onActionContainer,
                      ),
                    ),
                  ),
                  const Spacer(),
                  Icon(Icons.chevron_right_rounded, size: 32, color: fg),
                ],
              ),
              const SizedBox(height: 16),
              Text(
                title,
                style: theme.textTheme.headlineSmall?.copyWith(color: fg),
              ),
              const SizedBox(height: 6),
              Text(
                description,
                style: theme.textTheme.bodyLarge?.copyWith(color: fg),
              ),
              const SizedBox(height: 10),
              Text(
                count,
                style: theme.textTheme.titleMedium?.copyWith(color: fg),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
