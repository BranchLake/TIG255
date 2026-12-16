import 'package:material_ui/material_ui.dart';

/// A large folder card on the Dokument landing page.
class FolderCard extends StatelessWidget {
  const FolderCard({
    super.key,
    required this.icon,
    required this.title,
    required this.description,
    required this.count,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String description;
  final String count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 200),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 32),
            child: Row(children: [
              Icon(icon, size: 44, color: theme.colorScheme.primary),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(title,
                        style: theme.textTheme.headlineMedium?.copyWith(
                            fontSize: 30, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 8),
                    Text(description,
                        style: theme.textTheme.titleLarge?.copyWith(
                            fontSize: 22, fontWeight: FontWeight.w400)),
                    const SizedBox(height: 8),
                    Text(count,
                        style: theme.textTheme.titleLarge?.copyWith(
                            fontSize: 22,
                            fontWeight: FontWeight.w700,
                            color: theme.colorScheme.primary)),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right),
            ]),
          ),
        ),
      ),
    );
  }
}
