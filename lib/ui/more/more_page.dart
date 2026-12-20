import 'package:material_ui/material_ui.dart';

import '../../ai/ai_mode_settings.dart';
import '../../ai/gemma_settings.dart';
import '../../ai/online_ai.dart';
import '../../language.dart';
import '../../storage/storage.dart';
import '../handover/handover_scope.dart';
import '../handover/scan_qr_page.dart';
import '../handover/show_qr_page.dart';
import '../state/app_scope.dart';
import '../format.dart';
import '../motion/animated_progress.dart';
import '../state/model_status.dart';
import '../theme.dart';
import '../widgets/ai_mode_picker.dart';
import '../widgets/storage_warning_banner.dart';
import 'diag_log_page.dart';
import 'profile_edit_page.dart';

/// The Mer tab (Figma 5.1): profile, QR handover, AI mode, thinking
/// level, model status and library version, in that order, then the
/// diagnostic log. "Språk" (Swedish or English), "Online-tjänst" (Gemini or
/// Groq) and "Felsökningslogg" are not in Figma; Språk sits right before
/// AI-läge, Online-tjänst right after it.
class MorePage extends StatelessWidget {
  const MorePage({super.key});

  static String modelStatusText(ModelPhase phase) => switch (phase) {
    ModelPhase.installed => tr('Installerad', 'Installed'),
    ModelPhase.unsupported => tr(
      'Stöds inte på den här enheten',
      'Not supported on this device',
    ),
    ModelPhase.downloading => tr('Laddas ner', 'Downloading'),
    ModelPhase.checking => tr('Kontrollerar …', 'Checking …'),
    ModelPhase.notInstalled || ModelPhase.failed => tr(
      'Inte nedladdad',
      'Not downloaded',
    ),
  };

  /// The row's value: "Auto" as in Figma; the picker spells it out.
  static String valueText(AiModePreference p) =>
      p == AiModePreference.auto ? 'Auto' : p.label;

  /// Opens the same picker as the AI status chip.
  Widget _aiModeRow(BuildContext context, AiModeSettings settings) => _Row(
    title: AiModePicker.title,
    value: valueText(settings.preference.value),
    onTap: () => AiModePicker.show(context),
  );

  /// The title of the online service row and its dialog.
  static String get onlineServiceTitle =>
      tr('Online-tjänst', 'Online service');

  Widget _languageRow(BuildContext context) {
    final settings = LanguageSettings.instance;
    final current = settings.language.value;
    return _Row(
      title: tr('Språk', 'Language'),
      value: current.nativeName,
      onTap: () async {
        final chosen = await showDialog<AppLanguage>(
          context: context,
          builder: (context) => SimpleDialog(
            title: Text(tr('Språk', 'Language')),
            children: [
              RadioGroup<AppLanguage>(
                groupValue: current,
                onChanged: (v) => Navigator.of(context).pop(v),
                child: Column(
                  children: [
                    for (final l in AppLanguage.values)
                      RadioListTile<AppLanguage>(
                        value: l,
                        title: Text(l.nativeName),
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

  Widget _onlineAiRow(BuildContext context) {
    final settings = OnlineAiSettings.instance;
    final current = settings.choice.value;
    final stale = settings.staleChoice;
    if (!settings.hasAnyKey) {
      return _Row(
        title: onlineServiceTitle,
        value: tr('Saknas', 'Missing'),
        subtitle: OnlineAiSettings.noKeyReason,
        enabled: false,
      );
    }
    return _Row(
      title: onlineServiceTitle,
      value: OnlineAiSettings.label(current),
      // The saved service lost its key in this build: say so until the
      // user picks another. The saved choice is never changed silently.
      subtitle: stale == null ? null : OnlineAiSettings.staleWarning(stale),
      subtitleIsError: stale != null,
      onTap: () async {
        final chosen = await showDialog<OnlineAiChoice>(
          context: context,
          builder: (context) => SimpleDialog(
            title: Text(onlineServiceTitle),
            children: [
              RadioGroup<OnlineAiChoice>(
                groupValue: current,
                onChanged: (v) => Navigator.of(context).pop(v),
                child: Column(
                  children: [
                    for (final c in OnlineAiChoice.values)
                      RadioListTile<OnlineAiChoice>(
                        value: c,
                        enabled: settings.canChoose(c),
                        title: Text(OnlineAiSettings.label(c)),
                        subtitle: Text(
                          settings.canChoose(c)
                              ? OnlineAiSettings.description(c)
                              : OnlineAiSettings.noKeyReason,
                        ),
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

  Widget _memoryRow(BuildContext context) {
    final settings = GemmaSettings.instance;
    return _Row(
      title: tr('AI-minne (offline)', 'AI memory (offline)'),
      value: GemmaSettings.label(settings.memory.value),
      onTap: () async {
        final largeAllowed = await settings.largeAllowed();
        if (!context.mounted) return;
        final chosen = await showDialog<GemmaMemory>(
          context: context,
          builder: (context) => SimpleDialog(
            title: Text(tr('AI-minne (offline)', 'AI memory (offline)')),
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
                            ? Text(GemmaSettings.largeDisabledReason)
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

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    final handover = HandoverScope.maybeOf(context);
    return ListenableBuilder(
      listenable: Listenable.merge([
        scope.profile,
        scope.model,
        AiModePicker.settingsOf(scope).preference,
        GemmaSettings.instance.memory,
        OnlineAiSettings.instance.choice,
        LanguageSettings.instance.language,
      ]),
      builder: (context, _) {
        final ShelterProfile profile = scope.profile.value;
        final name = profile.name?.trim() ?? '';
        final rows = [
          _Row(
            title: tr('Skyddsrumsprofil', 'Shelter profile'),
            value: name.isEmpty ? tr('Inte angiven', 'Not given') : name,
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const ProfileEditPage()),
            ),
          ),
          if (handover == null)
            _Row(
              title: tr('Överlämning med QR', 'Handover with QR'),
              subtitle: tr('Kommer senare', 'Coming later'),
              value: tr('Visa / skanna', 'Show / scan'),
              enabled: false,
            )
          else ...[
            _Row(
              title: tr('Visa QR-kod', 'Show QR code'),
              value: tr('Lämna över status', 'Hand over status'),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => ShowQrPage(service: handover.service),
                ),
              ),
            ),
            _Row(
              title: tr('Skanna QR-kod', 'Scan QR code'),
              value: tr('Ta emot status', 'Receive status'),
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
          _languageRow(context),
          _aiModeRow(context, AiModePicker.settingsOf(scope)),
          _onlineAiRow(context),
          _memoryRow(context),
          _Row(
            title: tr('Tankenivå', 'Thinking level'),
            value: tr('Snabb', 'Fast'),
          ),
          _Row(
            title: tr('Modellstatus', 'Model status'),
            value: modelStatusText(scope.model.value.phase),
          ),
          _ModelCard(model: scope.model),
          _Row(
            title: tr('Biblioteksversion', 'Library version'),
            value: scope.libraryVersion ?? '–',
          ),
          _Row(
            title: tr('Felsökningslogg', 'Troubleshooting log'),
            value: tr('Visa och dela', 'View and share'),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const DiagLogPage()),
            ),
          ),
        ];
        return SingleChildScrollView(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Column(
            children: [
              const StorageWarningBanner(
                padding: EdgeInsets.fromLTRB(16, 8, 16, 8),
              ),
              ...ListTile.divideTiles(context: context, tiles: rows),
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
    this.subtitleIsError = false,
  });

  final String title;
  final String value;
  final String? subtitle;
  final VoidCallback? onTap;
  final bool enabled;

  /// Shows [subtitle] in the error colour, as a warning.
  final bool subtitleIsError;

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
    final subtitleStyle = subtitleIsError
        ? TextStyle(color: theme.colorScheme.error)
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
            if (subtitle != null) Text(subtitle!, style: subtitleStyle),
          ],
        ),
        onTap: onTap,
      );
    }
    return ListTile(
      enabled: enabled,
      title: Text(title),
      subtitle: subtitle == null
          ? null
          : Text(subtitle!, style: subtitleStyle),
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
      ModelPhase.checking => (
        tr('Kontrollerar modellen …', 'Checking the model …'),
        Icons.hourglass_empty,
      ),
      ModelPhase.unsupported => (
        tr('Stöds inte på den här enheten', 'Not supported on this device'),
        Icons.block,
      ),
      ModelPhase.notInstalled => (
        tr(
          'AI-modellen är inte nedladdad. Med den kan du fråga källorna '
              'och använda kamerakoll även utan internet.',
          'The AI model is not downloaded. With it you can ask the sources '
              'and use the camera check even without internet.',
        ),
        Icons.download_outlined,
      ),
      ModelPhase.downloading => (
        tr('Laddar ner AI-modellen', 'Downloading the AI model'),
        Icons.downloading,
      ),
      ModelPhase.failed => (
        modelProblemText(status.problem),
        Icons.error_outline,
      ),
      ModelPhase.installed => (
        tr('Modellen är installerad och klar', 'The model is installed and ready'),
        Icons.check_circle_outline,
      ),
    };
    final failed = phase == ModelPhase.failed;
    final wrongFile = failed && status.problem == ModelProblem.wrongFile;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      child: Card(
        margin: EdgeInsets.zero,
        elevation: 0,
        color: scheme.surfaceContainerHigh,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    icon,
                    color: failed ? scheme.error : scheme.onSurfaceVariant,
                  ),
                  const SizedBox(width: 12),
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
                AnimatedProgressBar(value: status.progress / 100),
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
                    label: Text(tr('Välj fil igen', 'Choose file again')),
                  )
                else
                  FilledButton.icon(
                    onPressed: model.download,
                    icon: Icon(failed ? Icons.refresh : Icons.download),
                    label: Text(
                      failed
                          ? tr('Försök igen', 'Try again')
                          : tr(
                              'Ladda ner AI-modellen ($size)',
                              'Download the AI model ($size)',
                            ),
                    ),
                  ),
                if (wrongFile) ...[
                  const SizedBox(height: buttonSpacing),
                  OutlinedButton(
                    onPressed: model.download,
                    child: Text(
                      tr(
                        'Ladda ner AI-modellen ($size)',
                        'Download the AI model ($size)',
                      ),
                    ),
                  ),
                ] else if (model.canInstallFromFile) ...[
                  const SizedBox(height: buttonSpacing),
                  OutlinedButton(
                    onPressed: model.installFromFile,
                    child: Text(
                      tr('Välj modellfil på telefonen', 'Choose model file on the phone'),
                    ),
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
