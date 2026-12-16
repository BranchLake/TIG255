import 'package:material_ui/material_ui.dart';

import '../../language.dart';
import '../../library/library.dart';
import '../state/app_scope.dart';
import '../widgets/shelter_app_bar.dart';
import '../camera/camera_check_page.dart';
import 'guide_widgets.dart';
import 'library_lookup.dart';
import 'source_format.dart';

/// Figma 2.2b "Stegdetalj (beslut)": one step with its library image,
/// "Gör först", its condition, all its sources and "Markera som klar".
///
/// Below the sources: AI-generated detail steps on request (Issue #8).
/// Kamerakoll (Issue #9) opens from the button under the sources.
class StepDetailPage extends StatelessWidget {
  const StepDetailPage({super.key, required this.stepId});

  final String stepId;

  static String get markDoneLabel => tr('Markera som klar', 'Mark as done');

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    final content = scope.guide.content;
    final step = content?.steps.step(stepId);
    final phase = step == null
        ? null
        : content!.steps.phases.where((p) => p.id == step.phaseId).firstOrNull;
    if (content == null || step == null || phase == null) {
      return Scaffold(
        appBar: const ShelterAppBar(title: 'Guide', showSymbol: false),
        body: Center(
            child: Text(tr('Steget finns inte.', 'The step does not exist.'))),
      );
    }
    final theme = Theme.of(context);
    final figure = content.library.firstFigureWithImage(step.sourceIds);
    final condition = step.appliesTo;
    return ListenableBuilder(
      listenable: scope.guide,
      builder: (context, _) {
        final guide = scope.guide;
        final done = guide.isDone(step.id);
        return Scaffold(
          appBar: ShelterAppBar(title: phase.displayTitle, showSymbol: false),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
            children: [
              Text(step.displayTitle, style: theme.textTheme.headlineSmall),
              if (figure != null) ...[
                const SizedBox(height: 16),
                _FigureView(
                  figure: figure,
                  onTap: () => openSourcePassage(
                      context, content.library, figure.sectionId),
                ),
              ],
              const SizedBox(height: 8),
              DependsOnHint(step: step, steps: content.steps, guide: guide),
              if (condition != null) ...[
                const SizedBox(height: 8),
                ConditionText(condition: condition),
              ],
              const SizedBox(height: 16),
              Text(tr('Källor', 'Sources'), style: theme.textTheme.titleSmall),
              const SizedBox(height: 6),
              SourceChips(
                library: content.library,
                sourceIds: step.sourceIds,
                showAll: true,
              ),
              const SizedBox(height: 16),
              OutlinedButton.icon(
                key: const ValueKey('open-camera-check'),
                onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
                  builder: (_) => CameraCheckPage(stepId: step.id),
                )),
                icon: const Icon(Icons.photo_camera_outlined),
                label: Text(tr('Kamerakoll', 'Camera check')),
              ),
              const SizedBox(height: 4),
              Text(
                tr(
                    'Resultatet är en jämförelse med bibliotekets bilder. '
                        'Kamerakoll bockar aldrig av själv.',
                    'The result is a comparison with the library\'s pictures. '
                        'The camera check never ticks off by itself.'),
                style: theme.textTheme.bodySmall,
              ),
              const SizedBox(height: 20),
              DetailStepsSection(
                key: ValueKey('detail-${step.id}'),
                step: step,
                library: content.library,
                analyzer: scope.analyzer,
              ),
            ],
          ),
          bottomNavigationBar: SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
              child: Card(
                margin: EdgeInsets.zero,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                  side: BorderSide(color: theme.colorScheme.outline),
                ),
                clipBehavior: Clip.antiAlias,
                child: CheckboxListTile(
                  key: const ValueKey('mark-done'),
                  value: done,
                  controlAffinity: ListTileControlAffinity.leading,
                  title: Text(markDoneLabel,
                      style: theme.textTheme.titleMedium),
                  onChanged: (v) =>
                      toggleStep(context, guide, step, v ?? false),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// The step's library figure with "Biblioteksbild …" under it.
class _FigureView extends StatelessWidget {
  const _FigureView({required this.figure, required this.onTap});

  final LibraryFigure figure;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final label = figureLabel(figure);
    return Card(
      margin: EdgeInsets.zero,
      elevation: 0,
      color: theme.colorScheme.surfaceContainerLow,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 220),
                child: Center(
                  child: Image.asset(
                    figure.assetPath!,
                    fit: BoxFit.contain,
                    semanticLabel: label,
                    errorBuilder: (_, _, _) => const SizedBox(
                      height: 80,
                      child: Center(child: Icon(Icons.broken_image_outlined)),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 6),
              Text(label, style: theme.textTheme.labelMedium),
            ],
          ),
        ),
      ),
    );
  }
}
