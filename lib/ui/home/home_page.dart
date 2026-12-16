import 'package:material_ui/material_ui.dart';

import '../camera/camera_check_page.dart';
import '../design/progress.dart';
import '../design/tile.dart';
import '../guide/guide_page.dart';
import '../guide/phase_page.dart';
import '../handover/handover_scope.dart';
import '../handover/scan_qr_page.dart';
import '../handover/show_qr_page.dart';
import '../state/app_scope.dart';
import '../state/guide_controller.dart';
import '../theme.dart';
import '../widgets/empty_state.dart';
import '../widgets/info_banner.dart';
import '../widgets/storage_warning_banner.dart';

/// Figma 2.0 "Hem", the screen the app opens on: the shelter, how many
/// steps are ticked, the phase to go on with, two shortcuts and a note that
/// the guide works without AI.
///
/// Real progress only, and it never says the shelter is approved or safe.
class HomePage extends StatelessWidget {
  const HomePage({super.key});

  static const title = 'Hem';

  /// Figma's blue for the main button. Only Hem uses it: the rest of the
  /// app has ink and white buttons. White text passes AA on it, and it
  /// stands out on both the light and the black page.
  static const buttonColor = Color(0xFF2450E0);
  static const continueHeading = 'Fortsätt där du var';

  /// Instead of [continueHeading] while no step is ticked.
  static const startHeading = 'Börja här';
  static const shortcutsHeading = 'Genvägar';
  static const handoverTitle = 'Överlämning';
  static const worksWithoutAi =
      'Guiden med steg, bockar och källor fungerar fullt ut även utan AI.';

  /// "Fortsätt med fas 2", or "Börja med fas 1" before the first tick.
  static String buttonLabel(int phaseOrder, {required bool started}) =>
      '${started ? 'Fortsätt' : 'Börja'} med fas $phaseOrder';

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    final theme = Theme.of(context);
    return ListenableBuilder(
      listenable: Listenable.merge([scope.profile, scope.guide]),
      builder: (context, _) {
        final guide = scope.guide;
        final content = guide.content;
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
          children: [
            const StorageWarningBanner(padding: EdgeInsets.only(bottom: 16)),
            Text(
              GuidePage.profileLine(scope.profile.value),
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            if (guide.loading)
              const EmptyState(
                icon: Icons.checklist,
                title: GuidePage.loadingTitle,
              )
            else if (content == null)
              const EmptyState(
                icon: Icons.error_outline,
                title: GuidePage.libraryErrorTitle,
                message: GuidePage.libraryErrorMessage,
              )
            else
              ..._progress(context, content, guide),
            const SectionHeader(shortcutsHeading),
            const _Shortcuts(),
            const SizedBox(height: 16),
            const InfoBanner(worksWithoutAi),
          ],
        );
      },
    );
  }

  List<Widget> _progress(
    BuildContext context,
    GuideContent content,
    GuideController guide,
  ) {
    final theme = Theme.of(context);
    final steps = content.steps.steps;
    final done = guide.doneCount(steps);
    final next = GuidePage.nextStep(content, guide);
    final count = Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Text(
        GuidePage.totalLabel(done, steps.length),
        style: theme.textTheme.headlineMedium,
      ),
    );
    if (next == null) {
      return [count, const SizedBox(height: 20), const AllDoneCard()];
    }
    final phase = content.steps.phases.firstWhere((p) => p.id == next.phaseId);
    final inPhase = content.steps.stepsIn(phase.id);
    final phaseDone = guide.doneCount(inPhase);
    final started = done > 0;
    final phaseTitle = Text(
      GuidePage.phaseTitle(phase),
      style: theme.textTheme.titleMedium,
    );
    final phaseCount = Text(
      GuidePage.countLabel(phaseDone, inPhase.length),
      style: theme.textTheme.bodyMedium,
    );
    return [
      count,
      SectionHeader(started ? continueHeading : startHeading),
      // Only informs; the button below opens the phase.
      MergeSemantics(
        child: Tile(
          key: const ValueKey('home-phase'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (_largeText(context)) ...[
                phaseTitle,
                const SizedBox(height: 4),
                phaseCount,
              ] else
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: phaseTitle),
                    const SizedBox(width: 12),
                    phaseCount,
                  ],
                ),
              const SizedBox(height: 12),
              ProgressPill(
                value: phaseDone / inPhase.length,
                color: PhaseTone.forOrder(phase.order).on(context),
              ),
            ],
          ),
        ),
      ),
      const SizedBox(height: 12),
      Text(
        'Nästa steg: ${next.title}',
        style: theme.textTheme.bodyMedium?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
        ),
      ),
      const SizedBox(height: 12),
      FilledButton(
        key: const ValueKey('home-continue'),
        style: FilledButton.styleFrom(
          backgroundColor: buttonColor,
          foregroundColor: Colors.white,
          minimumSize: const Size.fromHeight(56),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(Radii.tag),
          ),
        ),
        onPressed: () => Navigator.of(context).push(
          MaterialPageRoute<void>(builder: (_) => PhasePage(phaseId: phase.id)),
        ),
        child: Text(buttonLabel(phase.order, started: started)),
      ),
    ];
  }
}

/// With large system text, things side by side go under each other.
bool _largeText(BuildContext context) =>
    MediaQuery.textScalerOf(context).scale(1) > 1.3;

/// Kamerakoll and Överlämning side by side, or under each other with large
/// system text. Överlämning needs the step list, so it is left out when
/// that didn't load.
class _Shortcuts extends StatelessWidget {
  const _Shortcuts();

  @override
  Widget build(BuildContext context) {
    final handover = HandoverScope.maybeOf(context);
    final tiles = [
      _Shortcut(
        key: const ValueKey('home-camera'),
        icon: Icons.photo_camera_outlined,
        title: CameraCheckPage.title,
        description: 'Jämför ditt foto med biblioteket',
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(builder: (_) => const CameraCheckPage()),
        ),
      ),
      if (handover != null)
        _Shortcut(
          key: const ValueKey('home-handover'),
          icon: Icons.qr_code_rounded,
          title: HomePage.handoverTitle,
          description: 'Visa eller skanna\nQR-kod',
          onTap: () => _chooseHandover(context, handover),
        ),
    ];
    if (_largeText(context)) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 12,
        children: tiles,
      );
    }
    // Equally tall side by side.
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 12,
        children: [for (final t in tiles) Expanded(child: t)],
      ),
    );
  }

  /// Asks whether to show or scan a code, with the same texts as in Mer.
  static Future<void> _chooseHandover(
    BuildContext context,
    HandoverScope handover,
  ) async {
    final page = await showModalBottomSheet<Widget>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (context) => SafeArea(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.qr_code_rounded),
                title: const Text('Visa QR-kod'),
                subtitle: const Text('Lämna över status'),
                onTap: () => Navigator.of(
                  context,
                ).pop(ShowQrPage(service: handover.service)),
              ),
              ListTile(
                leading: const Icon(Icons.qr_code_scanner_rounded),
                title: const Text('Skanna QR-kod'),
                subtitle: const Text('Ta emot status'),
                onTap: () => Navigator.of(context).pop(
                  ScanQrPage(
                    service: handover.service,
                    onApplied: handover.onApplied,
                  ),
                ),
              ),
              const SizedBox(height: 12),
            ],
          ),
        ),
      ),
    );
    if (page == null || !context.mounted) return;
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));
  }
}

class _Shortcut extends StatelessWidget {
  const _Shortcut({
    super.key,
    required this.icon,
    required this.title,
    required this.description,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String description;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return MergeSemantics(
      child: Semantics(
        button: true,
        child: Tile(
          onTap: onTap,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, size: 28, color: theme.colorScheme.onSurface),
              const SizedBox(height: 10),
              Text(title, style: theme.textTheme.titleMedium),
              const SizedBox(height: 2),
              Text(description, style: theme.textTheme.bodySmall),
            ],
          ),
        ),
      ),
    );
  }
}
