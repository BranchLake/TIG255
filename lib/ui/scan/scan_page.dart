import 'package:material_ui/material_ui.dart';

import '../../language.dart';
import '../format.dart';
import '../motion/animated_progress.dart';
import '../theme.dart';
import 'scan_overlay.dart';
import 'scan_view_state.dart';

/// "300 MB": megabytes (10^6 bytes), rounded, as Kamerakoll writes them.
String scanDownloadSize(int bytes) {
  final mb = bytes / 1000000;
  if (mb >= 10) return '${mb.round()} MB';
  final n = mb.toStringAsFixed(1);
  return '${isEnglish ? n : n.replaceAll('.', ',')} MB';
}

/// "Skanna skyddsrummet": a guided live scan. The user films the shelter;
/// the page shows the closest library figures, what has been found so far,
/// and a hint.
///
/// It is a visual comparison only. It never ticks a step.
///
/// The page renders [ScanController.state] and calls its actions; it owns
/// [controller] and disposes it when it closes. [preview] builds the live
/// camera (a `ScanCameraView`); tests pass a placeholder.
class ScanPage extends StatefulWidget {
  const ScanPage({super.key, required this.controller, required this.preview});

  final ScanController controller;
  final WidgetBuilder preview;

  static String get title => tr('Skanna skyddsrummet', 'Scan the shelter');
  static String get disclaimer => tr(
      'Skanningen jämför bara det du filmar med bibliotekets bilder. Den '
          'bockar aldrig av något steg. Det gör du själv.',
      'The scan only compares what you film with the library\'s pictures. '
          'It never ticks off a step. You do that yourself.');

  @override
  State<ScanPage> createState() => _ScanPageState();
}

class _ScanPageState extends State<ScanPage> {
  ScanController get _c => widget.controller;

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ScanViewState>(
      valueListenable: _c.state,
      builder: (context, state, _) => switch (state.phase) {
        ScanPhase.ready || ScanPhase.scanning => _live(context, state),
        _ => _setup(context, state),
      },
    );
  }

  Widget _live(BuildContext context, ScanViewState state) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        title: Text(ScanPage.title),
        actions: [
          IconButton(
            key: const ValueKey('scan-torch'),
            isSelected: state.torchOn,
            onPressed: _c.toggleTorch,
            tooltip: state.torchOn
                ? tr('Släck ficklampan', 'Turn off the torch')
                : tr('Tänd ficklampan', 'Turn on the torch'),
            icon: const Icon(Icons.flashlight_off_outlined),
            selectedIcon: const Icon(Icons.flashlight_on),
          ),
        ],
      ),
      body: Stack(
        fit: StackFit.expand,
        children: [
          Positioned.fill(
            child: KeyedSubtree(
              key: const ValueKey('scan-preview'),
              child: widget.preview(context),
            ),
          ),
          if (state.coverage.isNotEmpty)
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: ScanCoveragePanel(coverage: state.coverage),
            ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: ScanGuessPanel(
              state: state,
              onStart: _c.start,
              onStop: _c.stop,
            ),
          ),
        ],
      ),
    );
  }

  Widget _setup(BuildContext context, ScanViewState state) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(ScanPage.title)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            key: const ValueKey('scan-disclaimer'),
            margin: EdgeInsets.zero,
            elevation: 0,
            color: theme.colorScheme.surfaceContainerLow,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Text(ScanPage.disclaimer),
            ),
          ),
          const SizedBox(height: 16),
          ..._body(theme, state),
        ],
      ),
    );
  }

  Widget _error(ThemeData theme, String text, String key) => Text(text,
      key: ValueKey(key), style: TextStyle(color: theme.colorScheme.error));

  Widget _retry(String key, VoidCallback onPressed) => FilledButton.icon(
        key: ValueKey(key),
        onPressed: onPressed,
        icon: const Icon(Icons.refresh),
        label: Text(tr('Försök igen', 'Try again')),
      );

  List<Widget> _body(ThemeData theme, ScanViewState state) {
    switch (state.phase) {
      case ScanPhase.needsPermission:
        return [
          Text(
              tr(
                  'Skanningen filmar skyddsrummet och jämför bilderna med '
                      'bibliotekets bilder, direkt på telefonen. Ingenting '
                      'skickas iväg. Appen behöver få använda kameran.',
                  'The scan films the shelter and compares the pictures with '
                      'the library\'s pictures, right on the phone. Nothing '
                      'is sent anywhere. The app needs to use the camera.'),
              key: const ValueKey('scan-permission-prompt')),
          const SizedBox(height: 12),
          FilledButton.icon(
            key: const ValueKey('scan-permission'),
            onPressed: _c.requestPermission,
            icon: const Icon(Icons.videocam_outlined),
            label: Text(tr('Tillåt kameran', 'Allow the camera')),
          ),
        ];
      case ScanPhase.permissionDenied:
        return [
          _error(
              theme,
              state.message ??
                  tr(
                      'Appen får inte använda kameran. Tillåt kameran för '
                          'appen i telefonens inställningar och försök igen.',
                      'The app may not use the camera. Allow the camera for '
                          'the app in the phone\'s settings and try again.'),
              'scan-permission-denied'),
          const SizedBox(height: 12),
          _retry('scan-permission-retry', _c.requestPermission),
        ];
      case ScanPhase.needsModel:
        final bytes = state.downloadBytes;
        final failed = state.message != null;
        return [
          Text(
              bytes == null
                  ? tr(
                      'Skanningen behöver en bildmodell på telefonen. Den '
                          'laddas ner en gång. Därefter fungerar skanningen '
                          'utan nätverk.',
                      'The scan needs an image model on the phone. It is '
                          'downloaded once. After that the scan works '
                          'without a network.')
                  : tr(
                      'Skanningen behöver en bildmodell på telefonen. Den är '
                          '${scanDownloadSize(bytes)} och laddas ner en gång. '
                          'Därefter fungerar skanningen utan nätverk.',
                      'The scan needs an image model on the phone. It is '
                          '${scanDownloadSize(bytes)} and is downloaded once. '
                          'After that the scan works without a network.'),
              key: const ValueKey('scan-install-prompt')),
          if (failed) ...[
            const SizedBox(height: 8),
            _error(theme, state.message!, 'scan-install-failed'),
          ],
          const SizedBox(height: 12),
          FilledButton.icon(
            key: const ValueKey('scan-install'),
            onPressed: _c.installModel,
            icon: const Icon(Icons.download_outlined),
            label: Text(failed
                ? tr('Försök igen', 'Try again')
                : tr('Ladda ner', 'Download')),
          ),
        ];
      case ScanPhase.installing:
        final p = formatPercent(state.progress.clamp(0, 100));
        return [
          Text(tr('Laddar ner modellen … $p', 'Downloading the model … $p'),
              key: const ValueKey('scan-install-progress')),
          const SizedBox(height: 8),
          AnimatedProgressBar(value: state.progress.clamp(0, 100) / 100),
        ];
      case ScanPhase.preparing:
        final p = formatPercent(state.progress.clamp(0, 100));
        return [
          Text(
              tr('Förbereder bibliotekets bilder … $p',
                  'Preparing the library pictures … $p'),
              key: const ValueKey('scan-prepare-progress')),
          const SizedBox(height: 8),
          AnimatedProgressBar(value: state.progress.clamp(0, 100) / 100),
          const SizedBox(height: 8),
          Text(
              tr(
                  'Appen går igenom bibliotekets bilder en gång. Sedan går '
                      'jämförelsen snabbt och utan nätverk.',
                  'The app goes through the library pictures once. After '
                      'that, the comparison is fast and works without a '
                      'network.'),
              style: theme.textTheme.bodySmall),
        ];
      case ScanPhase.unsupported:
        return [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.videocam_off_outlined,
                  color: theme.colorScheme.onSurfaceVariant),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                    state.message ??
                        tr('Skanningen stöds inte på den här enheten.',
                            'The scan is not supported on this device.'),
                    key: const ValueKey('scan-unsupported'),
                    style: theme.textTheme.titleMedium),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(tr(
              'Den behöver en bildmodell som inte kan köras på den här '
                  'telefonen. Guiden fungerar som vanligt utan skanningen.',
              'It needs an image model that cannot run on this phone. The '
                  'guide works as usual without the scan.')),
          const SizedBox(height: 16),
          OutlinedButton.icon(
            key: const ValueKey('scan-unsupported-back'),
            onPressed: () => Navigator.of(context).maybePop(),
            icon: const Icon(Icons.arrow_back),
            label: Text(tr('Tillbaka', 'Back')),
          ),
        ];
      case ScanPhase.error:
        return [
          _error(
              theme,
              state.message ??
                  tr('Skanningen misslyckades. Försök igen.',
                      'The scan failed. Try again.'),
              'scan-error'),
          const SizedBox(height: 12),
          _retry('scan-error-retry', _c.requestPermission),
        ];
      case ScanPhase.stopped:
        return _summary(theme, state);
      case ScanPhase.ready:
      case ScanPhase.scanning:
        return const [];
    }
  }

  List<Widget> _summary(ThemeData theme, ScanViewState state) {
    final found = [
      for (final c in state.coverage)
        if (c.found) c.itemName
    ];
    final notSeen = [
      for (final c in state.coverage)
        if (!c.found) c.itemName
    ];
    Widget row(String name, bool isFound) => ListTile(
          key: ValueKey('scan-summary-${isFound ? 'found' : 'missing'}-$name'),
          contentPadding: EdgeInsets.zero,
          dense: true,
          leading: Icon(
              isFound ? Icons.check_circle : Icons.radio_button_unchecked,
              color: isFound
                  ? theme.colorScheme.primary
                  : theme.colorScheme.outline),
          title: Text(name),
        );
    return [
      Text(tr('Skanningen är klar', 'The scan is finished'),
          key: const ValueKey('scan-summary-title'),
          style: theme.textTheme.titleLarge),
      const SizedBox(height: 4),
      Text(
          tr('Hittat ${found.length} av ${state.coverage.length}',
              'Found ${found.length} of ${state.coverage.length}'),
          key: const ValueKey('scan-summary-count')),
      // What was saved, above the lists: with the whole catalog they are long.
      if (state.summary != null) ...[
        const SizedBox(height: 12),
        Card(
          key: const ValueKey('scan-summary'),
          margin: EdgeInsets.zero,
          elevation: 0,
          color: theme.colorScheme.surfaceContainerLow,
          child: ListTile(
            leading: const Icon(Icons.folder_outlined),
            title: Text(state.summary!),
          ),
        ),
      ],
      const SizedBox(height: 12),
      Text(tr('Hittat', 'Found'), style: theme.textTheme.titleMedium),
      if (found.isEmpty)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Text(tr('Inget hittades.', 'Nothing was found.'),
              key: const ValueKey('scan-summary-none')),
        ),
      for (final name in found) row(name, true),
      if (notSeen.isNotEmpty) ...[
        const SizedBox(height: 12),
        Text(tr('Inte sett', 'Not seen'), style: theme.textTheme.titleMedium),
        for (final name in notSeen) row(name, false),
      ],
      const SizedBox(height: 16),
      FilledButton.icon(
        key: const ValueKey('scan-again'),
        onPressed: _c.start,
        icon: const Icon(Icons.videocam_outlined),
        label: Text(tr('Skanna igen', 'Scan again')),
      ),
      const SizedBox(height: buttonSpacing),
      OutlinedButton(
        key: const ValueKey('scan-done'),
        onPressed: () => Navigator.of(context).maybePop(),
        child: Text(tr('Klar', 'Done')),
      ),
    ];
  }
}
