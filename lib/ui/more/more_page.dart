import 'package:material_ui/material_ui.dart';

import '../../storage/storage.dart';
import '../state/app_scope.dart';
import '../state/model_status.dart';
import '../widgets/storage_warning_banner.dart';
import 'profile_edit_page.dart';

/// The Mer tab (Figma 5.1): profile, QR handover, AI mode, thinking
/// level, model status and library version, in that order.
class MorePage extends StatelessWidget {
  const MorePage({super.key});

  static String modelStatusText(ModelPhase phase) => switch (phase) {
        ModelPhase.installed => 'Installerad',
        ModelPhase.unsupported => 'Stöds inte på den här enheten',
        ModelPhase.downloading => 'Laddas ner',
        ModelPhase.checking => 'Kontrollerar …',
        ModelPhase.notInstalled || ModelPhase.failed => 'Inte nedladdad',
      };

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    return ListenableBuilder(
      listenable: Listenable.merge([scope.profile, scope.model]),
      builder: (context, _) {
        final ShelterProfile profile = scope.profile.value;
        final name = profile.name?.trim() ?? '';
        final rows = [
          _Row(
            title: 'Skyddsrumsprofil',
            value: name.isEmpty ? 'Inte angiven' : name,
            onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
              builder: (_) => const ProfileEditPage(),
            )),
          ),
          const _Row(
            title: 'Överlämning med QR',
            subtitle: 'Kommer senare',
            value: 'Visa / skanna',
            enabled: false,
          ),
          const _Row(title: 'AI-läge', value: 'Auto'),
          const _Row(title: 'Tankenivå', value: 'Snabb'),
          _Row(
            title: 'Modellstatus',
            value: modelStatusText(scope.model.value.phase),
          ),
          _Row(
            title: 'Biblioteksversion',
            value: scope.libraryVersion ?? '–',
          ),
        ];
        return ListView(
          padding: const EdgeInsets.symmetric(vertical: 8),
          children: [
            const StorageWarningBanner(
              padding: EdgeInsets.fromLTRB(16, 8, 16, 8),
            ),
            ...ListTile.divideTiles(context: context, tiles: rows),
          ],
        );
      },
    );
  }
}

/// "Listrad" in Figma: a title with its value on the right.
class _Row extends StatelessWidget {
  const _Row({
    required this.title,
    required this.value,
    this.subtitle,
    this.onTap,
    this.enabled = true,
  });

  final String title;
  final String value;
  final String? subtitle;
  final VoidCallback? onTap;
  final bool enabled;

  /// Above this text scale the value moves under the title, where it
  /// has the full width, instead of being squeezed on the right.
  static const stackAbove = 1.3;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final valueStyle = theme.textTheme.bodyMedium?.copyWith(
      color: enabled ? theme.colorScheme.onSurfaceVariant : theme.disabledColor,
    );
    final stacked = MediaQuery.textScalerOf(context).scale(1) > stackAbove;
    if (stacked) {
      return ListTile(
        enabled: enabled,
        title: Text(title),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(value, style: valueStyle),
            if (subtitle != null) Text(subtitle!),
          ],
        ),
        onTap: onTap,
      );
    }
    return ListTile(
      enabled: enabled,
      title: Text(title),
      subtitle: subtitle == null ? null : Text(subtitle!),
      trailing: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.sizeOf(context).width * 0.45,
        ),
        child: Text(
          value,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.end,
          style: valueStyle,
        ),
      ),
      onTap: onTap,
    );
  }
}
