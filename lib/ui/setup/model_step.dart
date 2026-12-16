import 'package:material_ui/material_ui.dart';

import '../format.dart';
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
          stepLabel: 'Steg 1 av 3',
          heading: 'Ladda ner AI-modellen',
          content: [
            Text(
              'Med modellen kan du fråga källorna och använda kamerakoll '
              'även utan internet. Den är ungefär $size, så använd wifi.',
              style: Theme.of(context).textTheme.bodyLarge,
            ),
            _DownloadPanel(status: status),
            if (model.canInstallFromFile && phase != ModelPhase.installed)
              Text(
                'Utan wifi: ladda ner filen gemma-4-E2B-it.litertlm på en '
                'dator från Hugging Face (litert-community/'
                'gemma-4-E2B-it-litert-lm), kopiera den till telefonen och '
                'välj den här.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            const InfoBanner(
              'Guiden med steg, bockar och källor fungerar fullt ut även '
              'utan AI.',
            ),
          ],
          actions: [
            if (phase == ModelPhase.installed)
              FilledButton(onPressed: onNext, child: const Text('Fortsätt'))
            else if (phase == ModelPhase.unsupported) ...[
              TextButton(onPressed: onNext, child: const Text('Hoppa över')),
            ] else ...[
              if (wrongFile) ...[
                FilledButton(
                  onPressed: model.installFromFile,
                  child: const Text('Välj fil igen'),
                ),
                OutlinedButton(
                  onPressed: model.download,
                  child: const Text('Ladda ner nu'),
                ),
              ] else ...[
                FilledButton(
                  onPressed: phase == ModelPhase.notInstalled ||
                          phase == ModelPhase.failed
                      ? model.download
                      : null,
                  child: Text(switch (phase) {
                    ModelPhase.downloading => 'Laddar ner …',
                    ModelPhase.failed => 'Försök igen',
                    _ => 'Ladda ner nu',
                  }),
                ),
                if (model.canInstallFromFile)
                  OutlinedButton(
                    onPressed: phase == ModelPhase.notInstalled ||
                            phase == ModelPhase.failed
                        ? model.installFromFile
                        : null,
                    child: const Text('Välj modellfil på telefonen'),
                  ),
              ],
              TextButton(onPressed: onNext, child: const Text('Hoppa över')),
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
    final (String text, double? progress, IconData icon) =
        switch (status.phase) {
      ModelPhase.checking =>
        ('Kontrollerar modellen …', null, Icons.hourglass_empty),
      ModelPhase.unsupported =>
        ('Stöds inte på den här enheten', null, Icons.block),
      ModelPhase.notInstalled =>
        ('AI-modellen är inte nedladdad ännu', null, Icons.download),
      ModelPhase.downloading => (
          'Nedladdning ${formatPercent(status.progress)}',
          status.progress / 100,
          Icons.downloading,
        ),
      ModelPhase.failed => (
          modelProblemText(status.problem),
          null,
          Icons.error_outline,
        ),
      ModelPhase.installed =>
        ('Modellen är nedladdad', 1, Icons.check_circle_outline),
    };
    // The AI model: violet, like everything AI in the app.
    final failed = status.phase == ModelPhase.failed;
    final fg = failed ? scheme.error : scheme.onTertiaryContainer;
    return Card(
      margin: EdgeInsets.zero,
      elevation: 0,
      color: scheme.tertiaryContainer,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 120),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              DecoratedBox(
                decoration: BoxDecoration(
                  color: scheme.surfaceContainerLow,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: SizedBox.square(
                  dimension: 56,
                  child: Icon(icon, size: 30, color: fg),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                text,
                textAlign: TextAlign.center,
                style: theme.textTheme.titleMedium?.copyWith(color: fg),
              ),
              if (progress != null) ...[
                const SizedBox(height: 12),
                // The AI model's download: violet, like everything AI.
                LinearProgressIndicator(
                  value: progress,
                  color: scheme.tertiary,
                  backgroundColor: scheme.surfaceContainerLow,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
