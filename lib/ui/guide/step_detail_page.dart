import 'package:material_ui/material_ui.dart';

import '../../library/library.dart';
import '../state/app_scope.dart';
import '../widgets/shelter_app_bar.dart';
import '../design/celebrate.dart';
import '../design/slab.dart';
import '../theme.dart';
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

  static const markDoneLabel = 'Markera som klar';

  /// Under [markDoneLabel] once the step is ticked.
  static const doneNote = 'Klart! Tryck igen för att ångra.';

  /// "Steg 2 av 5", the step's place in its phase.
  static String positionLabel(int index, int total) =>
      'Steg ${index + 1} av $total';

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
        body: const Center(child: Text('Steget finns inte.')),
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
        final palette = ShelterPalette.of(context);
        final inPhase = content.steps.stepsIn(phase.id);
        final index = inPhase.indexWhere((s) => s.id == step.id);
        return Scaffold(
          appBar: ShelterAppBar(title: phase.title, showSymbol: false),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            children: [
              if (index >= 0)
                Text(
                  positionLabel(index, inPhase.length),
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              const SizedBox(height: 4),
              Text(step.title, style: theme.textTheme.headlineSmall),
              if (figure != null) ...[
                const SizedBox(height: 16),
                _FigureView(
                  figure: figure,
                  onTap: () => openSourcePassage(
                    context,
                    content.library,
                    figure.sectionId,
                  ),
                ),
              ],
              const SizedBox(height: 8),
              DependsOnHint(step: step, steps: content.steps, guide: guide),
              if (condition != null) ...[
                const SizedBox(height: 8),
                ConditionText(condition: condition),
              ],
              const SizedBox(height: 24),
              Row(
                children: [
                  Icon(
                    Icons.menu_book_rounded,
                    size: 22,
                    color: theme.colorScheme.secondary,
                  ),
                  const SizedBox(width: 8),
                  Text('Källor', style: theme.textTheme.titleLarge),
                ],
              ),
              const SizedBox(height: 10),
              SourceChips(
                library: content.library,
                sourceIds: step.sourceIds,
                showAll: true,
              ),
              const SizedBox(height: 24),
              OutlinedButton.icon(
                key: const ValueKey('open-camera-check'),
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => CameraCheckPage(stepId: step.id),
                  ),
                ),
                icon: const Icon(Icons.photo_camera_outlined),
                label: const Text('Kamerakoll'),
              ),
              const SizedBox(height: 6),
              Text(
                'Resultatet är en jämförelse med bibliotekets bilder. '
                'Kamerakoll bockar aldrig av själv.',
                style: theme.textTheme.bodySmall,
              ),
              const SizedBox(height: 24),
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
              // The page's main action, as a big chunky key: orange until
              // the step is ticked, then calm green, with a small burst
              // at the moment it is ticked.
              child: CelebrationBurst(
                active: done,
                origin: const Alignment(-0.82, 0),
                child: Material(
                  color: done ? palette.doneContainer : palette.action,
                  shape: KeycapBorder(
                    radius: 20,
                    lip: 6,
                    lipColor: done ? palette.done : palette.actionLip,
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: CheckboxListTile(
                      key: const ValueKey('mark-done'),
                      value: done,
                      controlAffinity: ListTileControlAffinity.leading,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 6,
                      ),
                      checkboxShape: const CircleBorder(),
                      checkColor: palette.onDone,
                      fillColor: WidgetStateProperty.resolveWith(
                        (states) => states.contains(WidgetState.selected)
                            ? palette.done
                            : Colors.transparent,
                      ),
                      side: BorderSide(color: palette.onAction, width: 2.5),
                      title: Text(
                        markDoneLabel,
                        style: theme.textTheme.titleMedium?.copyWith(
                          color: done
                              ? palette.onDoneContainer
                              : palette.onAction,
                          fontSize: 19,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      subtitle: done
                          ? Text(
                              doneNote,
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: palette.onDoneContainer,
                              ),
                            )
                          : null,
                      onChanged: (v) =>
                          toggleStep(context, guide, step, v ?? false),
                    ),
                  ),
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
    return Slab(
      onTap: onTap,
      padding: const EdgeInsets.all(10),
      child: Padding(
        padding: EdgeInsets.zero,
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
            const SizedBox(height: 8),
            Text(label, style: theme.textTheme.labelLarge),
          ],
        ),
      ),
    );
  }
}
