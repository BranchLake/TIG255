import 'package:material_ui/material_ui.dart';

import '../../ai/gemma_settings.dart';
import '../../ai/switching_analyzer.dart';
import '../../storage/storage.dart';
import '../handover/handover_scope.dart';
import '../handover/scan_qr_page.dart';
import '../handover/show_qr_page.dart';
import '../state/app_scope.dart';
import '../format.dart';
import '../state/model_status.dart';
import '../state/theme_settings.dart';
import '../theme/shelter_theme.dart';
import '../widgets/storage_warning_banner.dart';
import 'profile_edit_page.dart';

/// The Mer tab (Figma 5.1): profile, QR handover, AI mode, thinking
/// level, model status and library version, in that order. "Utseende"
/// (light/dark) is not in Figma; it sits just above the library version.
class MorePage extends StatelessWidget {
  const MorePage({super.key});

  static String modelStatusText(ModelPhase phase) => switch (phase) {
    ModelPhase.installed => 'Installerad',
    ModelPhase.unsupported => 'Stöds inte på den här enheten',
    ModelPhase.downloading => 'Laddas ner',
    ModelPhase.checking => 'Kontrollerar …',
    ModelPhase.notInstalled || ModelPhase.failed => 'Inte nedladdad',
  };

  static String preferenceText(AiModePreference p) => switch (p) {
    AiModePreference.auto => 'Automatiskt',
    AiModePreference.onlineOnly => 'Endast online',
    AiModePreference.onDeviceOnly => 'Endast på telefonen',
  };

  /// The row's value: "Auto" as in Figma; the dialog spells it out.
  static String valueText(AiModePreference p) =>
      p == AiModePreference.auto ? 'Auto' : preferenceText(p);

  Widget _aiModeRow(BuildContext context, SwitchingAnalyzer? switching) {
    if (switching == null) {
      return const _Row(title: 'AI-läge', value: 'Auto');
    }
    return _Row(
      title: 'AI-läge',
      value: valueText(switching.preference.value),
      onTap: () async {
        final chosen = await showDialog<AiModePreference>(
          context: context,
          builder: (context) => SimpleDialog(
            title: const Text('AI-läge'),
            children: [
              RadioGroup<AiModePreference>(
                groupValue: switching.preference.value,
                onChanged: (v) => Navigator.of(context).pop(v),
                child: Column(
                  children: [
                    for (final p in AiModePreference.values)
                      RadioListTile<AiModePreference>(
                        value: p,
                        title: Text(preferenceText(p)),
                      ),
                  ],
                ),
              ),
            ],
          ),
        );
        if (chosen != null) switching.preference.value = chosen;
      },
    );
  }

  Widget _memoryRow(BuildContext context) {
    final settings = GemmaSettings.instance;
    return _Row(
      title: 'AI-minne (offline)',
      value: GemmaSettings.label(settings.memory.value),
      onTap: () async {
        final largeAllowed = await settings.largeAllowed();
        if (!context.mounted) return;
        final chosen = await showDialog<GemmaMemory>(
          context: context,
          builder: (context) => SimpleDialog(
            title: const Text('AI-minne (offline)'),
            children: [
              RadioGroup<GemmaMemory>(
                groupValue: settings.memory.value,
                onChanged: (v) => Navigator.of(context).pop(v),
                child: Column(
                  children: [
                    for (final m in GemmaMemory.values)
                      RadioListTile<GemmaMemory>(
                        value: m,
                        enabled: m != GemmaMemory.large || largeAllowed,
                        title: Text(GemmaSettings.label(m)),
                        subtitle: m == GemmaMemory.large && !largeAllowed
                            ? const Text(GemmaSettings.largeDisabledReason)
                            : null,
                      ),
                  ],
                ),
              ),
            ],
          ),
        );
        if (chosen != null) await settings.select(chosen);
      },
    );
  }

  Widget _themeRow(BuildContext context) {
    final settings = ThemeSettings.instance;
    return _Row(
      title: 'Utseende',
      value: ThemeSettings.label(settings.mode.value),
      onTap: () async {
        final chosen = await showDialog<ThemeMode>(
          context: context,
          builder: (context) => SimpleDialog(
            title: const Text('Utseende'),
            children: [
              RadioGroup<ThemeMode>(
                groupValue: settings.mode.value,
                onChanged: (v) => Navigator.of(context).pop(v),
                child: Column(
                  children: [
                    for (final m in ThemeMode.values)
                      RadioListTile<ThemeMode>(
                        value: m,
                        title: Text(ThemeSettings.label(m)),
                      ),
                  ],
                ),
              ),
            ],
          ),
        );
        if (chosen != null) await settings.select(chosen);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    final handover = HandoverScope.maybeOf(context);
    return ListenableBuilder(
      listenable: Listenable.merge([
        scope.profile,
        scope.model,
        ?scope.switching?.preference,
        GemmaSettings.instance.memory,
        ThemeSettings.instance.mode,
      ]),
      builder: (context, _) {
        final ShelterProfile profile = scope.profile.value;
        final name = profile.name?.trim() ?? '';
        final rows = [
          _Row(
            title: 'Skyddsrumsprofil',
            value: name.isEmpty ? 'Inte angiven' : name,
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const ProfileEditPage()),
            ),
          ),
          if (handover == null)
            const _Row(
              title: 'Överlämning med QR',
              subtitle: 'Kommer senare',
              value: 'Visa / skanna',
              enabled: false,
            )
          else ...[
            _Row(
              title: 'Visa QR-kod',
              value: 'Lämna över status',
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => ShowQrPage(service: handover.service),
                ),
              ),
            ),
            _Row(
              title: 'Skanna QR-kod',
              value: 'Ta emot status',
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => ScanQrPage(
                    service: handover.service,
                    onApplied: handover.onApplied,
                  ),
                ),
              ),
            ),
          ],
          _aiModeRow(context, scope.switching),
          _memoryRow(context),
          const _Row(title: 'Tankenivå', value: 'Snabb'),
          _Row(
            title: 'Modellstatus',
            value: modelStatusText(scope.model.value.phase),
          ),
          _ModelCard(model: scope.model),
          _themeRow(context),
          _Row(title: 'Biblioteksversion', value: scope.libraryVersion ?? '–'),
        ];
        // One paper sheet of settings on the concrete background.
        return SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(
              Space.l, Space.l, Space.l, Space.xl),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const StorageWarningBanner(
                padding: EdgeInsets.only(bottom: Space.m),
              ),
              Card(
                clipBehavior: Clip.antiAlias,
                child: Column(
                  children:
                      ListTile.divideTiles(context: context, tiles: rows)
                          .toList(),
                ),
              ),
            ],
          ),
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
    final Widget? chevron = onTap != null && enabled
        ? Icon(Icons.chevron_right, color: theme.colorScheme.onSurfaceVariant)
        : null;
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
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          ConstrainedBox(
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
          ?chevron,
        ],
      ),
      onTap: onTap,
    );
  }
}

/// The on-device model: status plus the actions that fit the state.
class _ModelCard extends StatelessWidget {
  const _ModelCard({required this.model});

  final ModelStatusController model;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final status = model.value;
    final phase = status.phase;
    // The "Modellstatus" row above already says it; no actions to offer.
    if (phase == ModelPhase.unsupported) return const SizedBox.shrink();
    final size = formatGb(model.downloadSizeGb);
    final canAct =
        phase == ModelPhase.notInstalled || phase == ModelPhase.failed;

    final (String text, IconData icon) = switch (phase) {
      ModelPhase.checking => ('Kontrollerar modellen …', Icons.hourglass_empty),
      ModelPhase.unsupported => ('Stöds inte på den här enheten', Icons.block),
      ModelPhase.notInstalled => (
        'AI-modellen är inte nedladdad. Med den kan du fråga källorna '
            'och använda kamerakoll även utan internet.',
        Icons.download_outlined,
      ),
      ModelPhase.downloading => ('Laddar ner AI-modellen', Icons.downloading),
      ModelPhase.failed => (
        modelProblemText(status.problem),
        Icons.error_outline,
      ),
      ModelPhase.installed => (
        'Modellen är installerad och klar',
        Icons.check_circle_outline,
      ),
    };
    final failed = phase == ModelPhase.failed;
    final wrongFile = failed && status.problem == ModelProblem.wrongFile;
    return Padding(
      padding: const EdgeInsets.fromLTRB(Space.m, Space.xs, Space.m, Space.m),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: ShelterTheme.insetColor(scheme),
          borderRadius: BorderRadius.circular(Radii.control),
        ),
        child: Padding(
          padding: const EdgeInsets.all(Space.l),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    icon,
                    color: failed
                        ? scheme.error
                        : phase == ModelPhase.installed
                            ? ShelterColors.of(context).success
                            : scheme.onSurfaceVariant,
                  ),
                  const SizedBox(width: Space.m),
                  Expanded(
                    child: Text(
                      text,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: failed ? scheme.error : null,
                      ),
                    ),
                  ),
                ],
              ),
              if (phase == ModelPhase.downloading) ...[
                const SizedBox(height: 12),
                LinearProgressIndicator(value: status.progress / 100),
                const SizedBox(height: 4),
                Text(
                  formatPercent(status.progress),
                  textAlign: TextAlign.end,
                  style: theme.textTheme.labelMedium,
                ),
              ],
              if (canAct) ...[
                const SizedBox(height: 12),
                if (wrongFile)
                  FilledButton.icon(
                    onPressed: model.installFromFile,
                    icon: const Icon(Icons.folder_open),
                    label: const Text('Välj fil igen'),
                  )
                else
                  FilledButton.icon(
                    onPressed: model.download,
                    icon: Icon(failed ? Icons.refresh : Icons.download),
                    label: Text(
                      failed ? 'Försök igen' : 'Ladda ner AI-modellen ($size)',
                    ),
                  ),
                if (wrongFile) ...[
                  const SizedBox(height: 8),
                  OutlinedButton(
                    onPressed: model.download,
                    child: Text('Ladda ner AI-modellen ($size)'),
                  ),
                ] else if (model.canInstallFromFile) ...[
                  const SizedBox(height: 8),
                  OutlinedButton(
                    onPressed: model.installFromFile,
                    child: const Text('Välj modellfil på telefonen'),
                  ),
                ],
              ],
            ],
          ),
        ),
      ),
    );
  }
}
