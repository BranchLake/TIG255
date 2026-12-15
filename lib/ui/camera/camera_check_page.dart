import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../../equipment/equipment_pickers.dart';
import '../../equipment/photo_sanitizer.dart';
import '../../library/library.dart';
import '../../vision/figure_index.dart';
import '../guide/guide_widgets.dart';
import '../guide/library_lookup.dart';
import '../guide/source_format.dart';
import '../theme/shelter_theme.dart';
import '../widgets/ruled_panel.dart';
import '../widgets/shelter_app_bar.dart';
import '../widgets/source_chip.dart';
import 'camera_scope.dart';

/// An embedder whose model can be downloaded from inside the app. The
/// Kamerakoll page offers the download when the embedder is not available
/// but the device supports it.
abstract interface class InstallableEmbedder {
  /// Whether this device can run the model at all (false on x86).
  Future<bool> isSupported();

  /// Size of the download, in bytes.
  int get downloadBytes;

  /// Downloads and installs the model. [onProgress] gets 0 to 100.
  Future<void> install(void Function(int percent) onProgress);
}

/// "388 MB": megabytes (10^6 bytes), rounded, as the Swedish UI writes them.
String formatDownloadSize(int bytes) {
  final mb = bytes / 1000000;
  if (mb >= 10) return '${mb.round()} MB';
  return '${mb.toStringAsFixed(1).replaceAll('.', ',')} MB';
}

/// Figma 2.3 "Kamerakoll": compares a photo with the library figures.
/// It is a visual comparison only. It never ticks a step.
class CameraCheckPage extends StatefulWidget {
  const CameraCheckPage({super.key, this.stepId});

  final String? stepId;

  static const title = 'Kamerakoll';
  static const unsupportedText = 'Stöds inte på den här enheten';
  static const disclaimer =
      'Det här är en visuell jämförelse med bibliotekets bilder, inte ett '
      'godkännande. Kamerakoll bockar aldrig av något steg. Det gör du själv.';

  @override
  State<CameraCheckPage> createState() => _CameraCheckPageState();
}

enum _Phase { checking, unsupported, needsInstall, installing, ready, working, done, failed }

class _CameraCheckPageState extends State<CameraCheckPage> {
  _Phase _phase = _Phase.checking;
  Uint8List? _photo;
  List<FigureMatch> _matches = const [];
  int _percent = 0;
  bool _installFailed = false;

  FigureIndex? _index;
  LibraryRepository? _library;
  EquipmentPickers? _pickers;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_phase != _Phase.checking) return;
    final scope = CameraScope.maybeOf(context);
    _index = scope?.index;
    _pickers = scope?.pickers;
    _library = scope?.library;
    _checkSupport();
  }

  Future<void> _checkSupport() async {
    var ok = false;
    try {
      ok = await _index?.isAvailable() ?? false;
    } catch (_) {}
    var canInstall = false;
    if (!ok) {
      final e = _index?.embedder;
      try {
        canInstall = e is InstallableEmbedder && await (e as InstallableEmbedder).isSupported();
      } catch (_) {}
    }
    if (!mounted) return;
    setState(() => _phase = ok
        ? _Phase.ready
        : canInstall
            ? _Phase.needsInstall
            : _Phase.unsupported);
  }

  Future<void> _install() async {
    final e = _index!.embedder as InstallableEmbedder;
    setState(() {
      _phase = _Phase.installing;
      _percent = 0;
      _installFailed = false;
    });
    try {
      await e.install((p) {
        if (mounted) setState(() => _percent = p.clamp(0, 100));
      });
      if (!mounted) return;
      if (await _index!.isAvailable()) {
        if (mounted) setState(() => _phase = _Phase.ready);
        return;
      }
    } catch (err) {
      debugPrint('Kamerakoll: nedladdningen misslyckades: $err');
    }
    if (mounted) {
      setState(() {
        _installFailed = true;
        _phase = _Phase.needsInstall;
      });
    }
  }

  Future<void> _pick(PhotoSource source) async {
    final raw = await _pickers!.pickPhoto(source);
    if (raw == null || !mounted) return;
    setState(() => _phase = _Phase.working);
    try {
      final clean = await stripPhotoMetadata(raw);
      final matches = await _index!.findSimilar(clean, stepId: widget.stepId);
      if (!mounted) return;
      setState(() {
        _photo = clean;
        _matches = matches;
        _phase = _Phase.done;
      });
    } catch (e) {
      debugPrint('Kamerakoll failed: $e');
      if (mounted) setState(() => _phase = _Phase.failed);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text(CameraCheckPage.title),
        bottom: const SignalBand(),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
            Space.l, Space.l, Space.l, Space.xl),
        children: [
          RuledPanel(
            key: const ValueKey('camera-disclaimer'),
            voice: PanelVoice.app,
            child: Text(
              CameraCheckPage.disclaimer,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSecondaryContainer,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          const SizedBox(height: Space.l),
          ..._body(theme),
        ],
      ),
    );
  }

  List<Widget> _body(ThemeData theme) {
    switch (_phase) {
      case _Phase.checking:
      case _Phase.working:
        return const [Center(child: CircularProgressIndicator())];
      case _Phase.installing:
        return [
          Text('Laddar ner modellen … $_percent %',
              key: const ValueKey('camera-install-progress')),
          const SizedBox(height: 8),
          LinearProgressIndicator(value: _percent / 100),
        ];
      case _Phase.needsInstall:
        final size = formatDownloadSize(
            (_index!.embedder as InstallableEmbedder).downloadBytes);
        return [
          Text(
              'Kamerakoll behöver en bildmodell på telefonen. '
              'Den är $size och laddas ner en gång. Därefter fungerar '
              'jämförelsen utan nätverk.',
              key: const ValueKey('camera-install-prompt')),
          if (_installFailed) ...[
            const SizedBox(height: 8),
            Text('Nedladdningen misslyckades. Försök igen.',
                key: const ValueKey('camera-install-failed'),
                style: TextStyle(color: theme.colorScheme.error)),
          ],
          const SizedBox(height: 12),
          FilledButton.icon(
            key: const ValueKey('camera-install'),
            onPressed: _install,
            icon: const Icon(Icons.download_outlined),
            label: const Text('Ladda ner'),
          ),
        ];
      case _Phase.unsupported:
        return [
          Row(children: [
            Icon(Icons.info_outline, color: theme.colorScheme.onSurfaceVariant),
            const SizedBox(width: Space.m),
            Expanded(
              child: Text(CameraCheckPage.unsupportedText,
                  key: const ValueKey('camera-unsupported'),
                  style: theme.textTheme.titleMedium),
            ),
          ]),
        ];
      case _Phase.failed:
        return [
          const Text('Jämförelsen misslyckades. Försök med ett annat foto.',
              key: ValueKey('camera-failed')),
          const SizedBox(height: 12),
          ..._buttons(),
        ];
      case _Phase.ready:
        return _buttons();
      case _Phase.done:
        return [..._buttons(), const SizedBox(height: Space.xl), ..._results(theme)];
    }
  }

  List<Widget> _buttons() => [
        FilledButton.icon(
          key: const ValueKey('camera-take'),
          onPressed: () => _pick(PhotoSource.camera),
          icon: const Icon(Icons.photo_camera_outlined),
          label: const Text('Ta foto'),
        ),
        const SizedBox(height: Space.s),
        OutlinedButton.icon(
          key: const ValueKey('camera-gallery'),
          onPressed: () => _pick(PhotoSource.gallery),
          icon: const Icon(Icons.photo_library_outlined),
          label: const Text('Välj bild'),
        ),
      ];

  List<Widget> _results(ThemeData theme) {
    final library = _library;
    if (_matches.isEmpty) {
      return [const Text('Hittade inget i källorna', key: ValueKey('camera-none'))];
    }
    return [
      Text('Liknar', style: theme.textTheme.titleLarge),
      const SizedBox(height: Space.s),
      for (final m in _matches)
        Padding(
          padding: const EdgeInsets.only(bottom: Space.m),
          child: Card(
            key: ValueKey('match-${m.figureId}'),
            child: Padding(
              padding: const EdgeInsets.all(Space.m),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    height: 150,
                    child: Row(children: [
                      Expanded(
                        child: Column(children: [
                          Expanded(
                              child: _frame(theme,
                                  Image.memory(_photo!, fit: BoxFit.contain))),
                          const SizedBox(height: Space.xs),
                          Text('Ditt foto', style: theme.textTheme.labelMedium),
                        ]),
                      ),
                      const SizedBox(width: Space.s),
                      Expanded(
                        child: Column(children: [
                          Expanded(
                            child: _frame(
                              theme,
                              Image.asset(m.assetPath,
                                  fit: BoxFit.contain,
                                  semanticLabel: m.label,
                                  errorBuilder: (_, _, _) => const Icon(
                                      Icons.broken_image_outlined,
                                      color: ShelterPalette.inkMuted)),
                            ),
                          ),
                          const SizedBox(height: Space.xs),
                          Text(m.label, style: theme.textTheme.labelMedium),
                        ]),
                      ),
                    ]),
                  ),
                  const SizedBox(height: Space.m),
                  Text('Liknar ${m.label}: ${m.level.label}',
                      style: theme.textTheme.titleMedium),
                  if (m.caption != null && m.caption!.trim().isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 2, bottom: Space.xs),
                      child: Text(m.caption!,
                          style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant)),
                    ),
                  if (library != null)
                    SourceChip(
                      label: sourceChipLabel(
                          m.sectionId, library.sectionOrNull(m.sectionId)),
                      onPressed: () =>
                          openSourcePassage(context, library, m.sectionId),
                    ),
                ],
              ),
            ),
          ),
        ),
    ];
  }
}

/// A white frame for a photo or library figure: figures are drawn black on
/// white, so the frame stays white in the dark theme too.
Widget _frame(ThemeData theme, Widget image) => DecoratedBox(
      decoration: BoxDecoration(
        color: ShelterPalette.paper,
        borderRadius: BorderRadius.circular(Radii.chip),
        border: Border.all(color: theme.colorScheme.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.all(Space.xs),
        child: SizedBox.expand(child: image),
      ),
    );
