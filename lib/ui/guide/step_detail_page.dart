import 'package:material_ui/material_ui.dart';

import '../../library/library.dart';
import '../state/app_scope.dart';
import '../theme/shelter_theme.dart';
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

  static const markDoneLabel = 'Markera som klar';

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
        return Scaffold(
          appBar: ShelterAppBar(title: phase.title, showSymbol: false),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(
                Space.l, Space.l, Space.l, Space.xl),
            children: [
              Text(step.title, style: theme.textTheme.headlineSmall),
              if (figure != null) ...[
                const SizedBox(height: Space.l),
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
              const SizedBox(height: Space.xl),
              Text('Källor', style: theme.textTheme.titleMedium),
              const SizedBox(height: Space.xs),
              SourceChips(
                library: content.library,
                sourceIds: step.sourceIds,
                showAll: true,
              ),
              const SizedBox(height: Space.xl),
              OutlinedButton.icon(
                key: const ValueKey('open-camera-check'),
                onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
                  builder: (_) => CameraCheckPage(stepId: step.id),
                )),
                icon: const Icon(Icons.photo_camera_outlined),
                label: const Text('Kamerakoll'),
              ),
              const SizedBox(height: Space.s),
              Text(
                'Resultatet är en jämförelse med bibliotekets bilder. '
                'Kamerakoll bockar aldrig av själv.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: Space.l),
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
              padding: const EdgeInsets.fromLTRB(
                  Space.l, Space.s, Space.l, Space.m),
              child: Card(
                // Ticked: the success colors. Open: an outlined action.
                color: done
                    ? ShelterColors.of(context).successContainer
                    : null,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(Radii.control),
                  side: BorderSide(
                    color: done
                        ? ShelterColors.of(context).success
                        : theme.colorScheme.primary,
                    width: 1.5,
                  ),
                ),
                clipBehavior: Clip.antiAlias,
                child: CheckboxListTile(
                  key: const ValueKey('mark-done'),
                  value: done,
                  minTileHeight: Targets.primary + 8,
                  activeColor: done ? ShelterColors.of(context).success : null,
                  checkColor: done ? ShelterColors.of(context).successContainer : null,
                  controlAffinity: ListTileControlAffinity.leading,
                  title: Text(markDoneLabel,
                      style: theme.textTheme.titleMedium?.copyWith(
                        color: done
                            ? ShelterColors.of(context).onSuccessContainer
                            : null,
                      )),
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
    // Library figures are drawn black on white, so the frame stays white
    // in the dark theme too.
    return Card(
      color: ShelterPalette.paper,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(Space.s),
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
              const SizedBox(height: Space.s),
              Text(label,
                  style: theme.textTheme.labelMedium
                      ?.copyWith(color: ShelterPalette.ink)),
            ],
          ),
        ),
      ),
    );
  }
}
