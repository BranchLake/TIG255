import 'package:material_ui/material_ui.dart';

import '../../language.dart';
import '../format.dart';
import '../motion/animated_progress.dart';
import '../state/app_scope.dart';
import '../state/model_status.dart';
import '../widgets/info_banner.dart';
import 'step_layout.dart';

/// Step 1 of "Gör appen redo" (Figma 1.1): download the AI model.
class ModelStep extends StatelessWidget {
  const ModelStep({super.key, required this.onNext});

  /// Goes on to step 2 ("Hoppa över", or "Fortsätt" after the download).
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) {
    final model = AppScope.of(context).model;
    return ValueListenableBuilder<ModelStatus>(
      valueListenable: model,
      builder: (context, status, _) {
        final phase = status.phase;
        final size = formatGb(model.downloadSizeGb);
        final wrongFile = phase == ModelPhase.failed &&
            status.problem == ModelProblem.wrongFile;
        return StepLayout(
          stepLabel: tr('Steg 1 av 3', 'Step 1 of 3'),
          heading: tr('Ladda ner AI-modellen', 'Download the AI model'),
          content: [
            Text(
              tr(
                  'Med modellen kan du fråga källorna och använda kamerakoll '
                      'även utan internet. Den är ungefär $size, så använd wifi.',
                  'With the model you can ask the sources and use the camera '
                      'check even without internet. It is about $size, so '
                      'use wifi.'),
              style: Theme.of(context).textTheme.bodyLarge,
            ),
            _DownloadPanel(status: status),
            if (model.canInstallFromFile && phase != ModelPhase.installed)
              Text(
                tr(
                    'Utan wifi: ladda ner filen gemma-4-E2B-it.litertlm på en '
                        'dator från Hugging Face (litert-community/'
                        'gemma-4-E2B-it-litert-lm), kopiera den till telefonen '
                        'och välj den här.',
                    'Without wifi: download the file gemma-4-E2B-it.litertlm '
                        'on a computer from Hugging Face (litert-community/'
                        'gemma-4-E2B-it-litert-lm), copy it to the phone and '
                        'choose it here.'),
                style: Theme.of(context).textTheme.bodySmall,
              ),
            InfoBanner(
              tr(
                  'Guiden med steg, bockar och källor fungerar fullt ut även '
                      'utan AI.',
                  'The guide with steps, ticks and sources works fully even '
                      'without AI.'),
            ),
          ],
          actions: [
            if (phase == ModelPhase.installed)
              FilledButton(onPressed: onNext, child: Text(tr('Fortsätt', 'Continue')))
            else if (phase == ModelPhase.unsupported) ...[
              TextButton(onPressed: onNext, child: Text(tr('Hoppa över', 'Skip'))),
            ] else ...[
              if (wrongFile) ...[
                FilledButton(
                  onPressed: model.installFromFile,
                  child: Text(tr('Välj fil igen', 'Choose file again')),
                ),
                OutlinedButton(
                  onPressed: model.download,
                  child: Text(tr('Ladda ner nu', 'Download now')),
                ),
              ] else ...[
                FilledButton(
                  onPressed: phase == ModelPhase.notInstalled ||
                          phase == ModelPhase.failed
                      ? model.download
                      : null,
                  child: Text(switch (phase) {
                    ModelPhase.downloading => tr('Laddar ner …', 'Downloading …'),
                    ModelPhase.failed => tr('Försök igen', 'Try again'),
                    _ => tr('Ladda ner nu', 'Download now'),
                  }),
                ),
                if (model.canInstallFromFile)
                  OutlinedButton(
                    onPressed: phase == ModelPhase.notInstalled ||
                            phase == ModelPhase.failed
                        ? model.installFromFile
                        : null,
                    child: Text(tr(
                        'Välj modellfil på telefonen',
                        'Choose model file on the phone')),
                  ),
              ],
              TextButton(onPressed: onNext, child: Text(tr('Hoppa över', 'Skip'))),
            ],
          ],
        );
      },
    );
  }
}

/// "Bildplats" in Figma: shows the download state and progress.
class _DownloadPanel extends StatelessWidget {
  const _DownloadPanel({required this.status});

  final ModelStatus status;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final (String text, double? progress, IconData? icon) =
        switch (status.phase) {
      ModelPhase.checking => (
          tr('Kontrollerar modellen …', 'Checking the model …'),
          null,
          null,
        ),
      ModelPhase.unsupported =>
        (
          tr('Stöds inte på den här enheten', 'Not supported on this device'),
          null,
          Icons.block,
        ),
      ModelPhase.notInstalled =>
        (
          tr('AI-modellen är inte nedladdad ännu',
              'The AI model is not downloaded yet'),
          null,
          null,
        ),
      ModelPhase.downloading => (
          tr('Nedladdning ', 'Download ') + formatPercent(status.progress),
          status.progress / 100,
          null,
        ),
      ModelPhase.failed => (
          modelProblemText(status.problem),
          null,
          Icons.error_outline,
        ),
      ModelPhase.installed =>
        (
          tr('Modellen är nedladdad', 'The model is downloaded'),
          1,
          Icons.check_circle_outline,
        ),
    };
    return Card(
      margin: EdgeInsets.zero,
      elevation: 0,
      color: scheme.surfaceContainerHigh,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 120),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (icon != null) ...[
                Icon(
                  icon,
                  color: status.phase == ModelPhase.failed
                      ? scheme.error
                      : scheme.onSurfaceVariant,
                ),
                const SizedBox(height: 8),
              ],
              Text(
                text,
                textAlign: TextAlign.center,
                style: theme.textTheme.titleSmall?.copyWith(
                  color: status.phase == ModelPhase.failed
                      ? scheme.error
                      : scheme.onSurfaceVariant,
                ),
              ),
              if (progress != null) ...[
                const SizedBox(height: 12),
                AnimatedProgressBar(value: progress),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
