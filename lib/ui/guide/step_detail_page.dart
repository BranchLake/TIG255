import 'package:material_ui/material_ui.dart';

import '../../library/library.dart';
import '../state/app_scope.dart';
import '../widgets/shelter_app_bar.dart';
import '../design/celebrate.dart';
import '../design/tile.dart';
import '../theme.dart';
import '../camera/camera_check_page.dart';
import 'guide_widgets.dart';
import 'library_lookup.dart';
import 'source_format.dart';

/// Figma 2.2b "Stegdetalj (beslut)": one step with its library image,
/// "Gör först", its condition, all its sources and "Markera som klar".
///
/// Laid out like a listing page: the library image large on top, the
/// step's title under it, then sources and actions, and the main action
/// in a bar that stays at the bottom while the page scrolls.
///
/// Below the sources: AI-generated detail steps on request (Issue #8).
/// Kamerakoll (Issue #9) opens from the button under the sources.
class StepDetailPage extends StatelessWidget {
  const StepDetailPage({super.key, required this.stepId});

  final String stepId;

  static const markDoneLabel = 'Markera som klar';

  /// The headings and the camera row.
  static const sourcesHeading = 'Källor';
  static const cameraTitle = 'Kamerakoll';
  static const cameraNote =
      'Resultatet är en jämförelse med bibliotekets bilder. '
      'Kamerakoll bockar aldrig av själv.';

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
        final inPhase = content.steps.stepsIn(phase.id);
        final index = inPhase.indexWhere((s) => s.id == step.id);
        final tone = PhaseTone.forOrder(phase.order);
        return Scaffold(
          appBar: ShelterAppBar(
            title: phase.title,
            showSymbol: false,
            backgroundColor: tone.wash(context),
          ),
          body: ListView(
            padding: const EdgeInsets.only(bottom: 24),
            children: [
              // The phase's light falls over the top of the step.
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [tone.wash(context), theme.colorScheme.surface],
                    stops: const [0, 0.85],
                  ),
                ),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (figure != null) ...[
                        _FigureView(
                          figure: figure,
                          onTap: () => openSourcePassage(
                            context,
                            content.library,
                            figure.sectionId,
                          ),
                        ),
                        const SizedBox(height: 20),
                      ],
                      if (index >= 0)
                        Text(
                          positionLabel(index, inPhase.length),
                          style: theme.textTheme.labelLarge?.copyWith(
                            color: tone.on(context),
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      const SizedBox(height: 6),
                      // Follows the system text size in full; long Swedish
                      // compounds wrap whole.
                      Text(step.title, style: theme.textTheme.headlineMedium),
                    ],
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const SizedBox(height: 4),
                    DependsOnHint(
                      step: step,
                      steps: content.steps,
                      guide: guide,
                    ),
                    if (condition != null) ...[
                      const SizedBox(height: 4),
                      ConditionText(condition: condition),
                    ],
                    SectionHeader(
                      sourcesHeading,
                      trailing: Icon(
                        Icons.menu_book_rounded,
                        size: 24,
                        color: theme.colorScheme.secondary,
                      ),
                    ),
                    SourceChips(
                      library: content.library,
                      sourceIds: step.sourceIds,
                      showAll: true,
                    ),
                    const SizedBox(height: 24),
                    Tile(
                      key: const ValueKey('open-camera-check'),
                      padding: const EdgeInsets.fromLTRB(16, 16, 8, 16),
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => CameraCheckPage(stepId: step.id),
                        ),
                      ),
                      child: MergeSemantics(
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            DecoratedBox(
                              decoration: BoxDecoration(
                                color: theme.colorScheme.surfaceContainerHigh,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: const SizedBox.square(
                                dimension: 48,
                                child: Icon(
                                  Icons.photo_camera_outlined,
                                  size: 26,
                                ),
                              ),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    cameraTitle,
                                    style: theme.textTheme.titleMedium,
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    cameraNote,
                                    style: theme.textTheme.bodySmall,
                                  ),
                                ],
                              ),
                            ),
                            Icon(
                              Icons.chevron_right_rounded,
                              size: 28,
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ],
                        ),
                      ),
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
              ),
            ],
          ),
          bottomNavigationBar: _MarkDoneBar(
            done: done,
            onChanged: (v) => toggleStep(context, guide, step, v),
          ),
        );
      },
    );
  }
}

/// The bar at the bottom with the page's main action: the bright
/// capsule until the step is ticked, then a green one, with a ripple at
/// the moment it is ticked.
class _MarkDoneBar extends StatelessWidget {
  const _MarkDoneBar({required this.done, required this.onChanged});

  final bool done;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = ShelterPalette.of(context);
    final radius = BorderRadius.circular(Radii.hero);
    final ink = done ? palette.onDone : palette.onAction;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: palette.glass,
        border: Border(top: BorderSide(color: palette.hairline)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
          child: CelebrationBurst(
            active: done,
            origin: const Alignment(-0.8, 0),
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: radius,
                color: done ? palette.done : null,
                gradient: done ? null : palette.actionGradient,
              ),
              child: Material(
                type: MaterialType.transparency,
                borderRadius: radius,
                clipBehavior: Clip.antiAlias,
                child: CheckboxListTile(
                  key: const ValueKey('mark-done'),
                  value: done,
                  controlAffinity: ListTileControlAffinity.leading,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 4,
                  ),
                  checkboxShape: const CircleBorder(),
                  checkColor: palette.done,
                  fillColor: WidgetStateProperty.resolveWith(
                    (states) => states.contains(WidgetState.selected)
                        ? palette.onDone
                        : Colors.transparent,
                  ),
                  side: BorderSide(color: ink, width: 2.5),
                  title: Text(
                    StepDetailPage.markDoneLabel,
                    style: theme.textTheme.titleMedium?.copyWith(
                      color: ink,
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  subtitle: done
                      ? Text(
                          StepDetailPage.doneNote,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: ink,
                          ),
                        )
                      : null,
                  onChanged: (v) => onChanged(v ?? false),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The step's library figure, large on top like a listing's photo, with
/// "Biblioteksbild …" on a tag over its corner. Library drawings are made
/// for paper, so they stay on paper also at night, a little dimmed.
class _FigureView extends StatelessWidget {
  const _FigureView({required this.figure, required this.onTap});

  final LibraryFigure figure;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final label = figureLabel(figure);
    // At night the white paper is dimmed a little, so it doesn't glare in
    // a dark room; the drawing keeps its contrast.
    final dark = theme.brightness == Brightness.dark;
    const dimmed = Color(0xFFD6D9DE);
    return Tile(
      onTap: onTap,
      radius: Radii.hero,
      color: dark ? dimmed : Colors.white,
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 240),
              child: Center(
                child: _dim(
                  dark,
                  dimmed,
                  Image.asset(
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
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
            child: Align(
              alignment: Alignment.centerLeft,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: ShelterPalette.light.citation,
                  borderRadius: BorderRadius.circular(Radii.tag),
                ),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(10, 6, 12, 6),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.image_outlined,
                        size: 18,
                        color: ShelterPalette.light.onCitation,
                      ),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          label,
                          style: theme.textTheme.labelMedium?.copyWith(
                            color: ShelterPalette.light.onCitation,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  static Widget _dim(bool dark, Color tint, Widget child) => dark
      ? ColorFiltered(
          colorFilter: ColorFilter.mode(tint, BlendMode.multiply),
          child: child,
        )
      : child;
}
