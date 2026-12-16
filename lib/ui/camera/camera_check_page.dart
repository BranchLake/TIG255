import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../../equipment/equipment_pickers.dart';
import '../../equipment/photo_sanitizer.dart';
import '../../library/library.dart';
import '../state/model_status.dart';
import '../../ai/analyzer.dart';
import '../../vision/camera_assessment.dart';
import '../../vision/figure_index.dart';
import '../../vision/own_photo_index.dart';
import '../ask/answer_view.dart';
import '../guide/source_passage_page.dart';
import '../state/app_scope.dart';
import '../widgets/ai_status_chip.dart';
import '../guide/guide_widgets.dart';
import '../guide/library_lookup.dart';
import '../guide/source_format.dart';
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
  static const noAiReason = 'Ingen AI är tillgänglig just nu. Anslut till '
      'internet eller ladda ner AI-modellen i Mer.';
  static const unsupportedText = 'Stöds inte på den här enheten';
  static const disclaimer =
      'Det här är en visuell jämförelse med bibliotekets bilder, inte ett '
      'godkännande. Kamerakoll bockar aldrig av något steg. Det gör du själv.';

  @override
  State<CameraCheckPage> createState() => _CameraCheckPageState();
}

enum _Phase {
  checking,
  unsupported,
  needsInstall,
  installing,
  preparing,
  ready,
  working,
  done,
  failed,
}

class _CameraCheckPageState extends State<CameraCheckPage> {
  _Phase _phase = _Phase.checking;
  Uint8List? _photo;
  List<FigureMatch> _matches = const [];
  List<OwnPhotoMatch> _ownMatches = const [];
  OwnPhotoIndex? _own;
  AgentAnswer? _answer;
  bool _assessing = false;
  bool _assessFailed = false;
  int _percent = 0;
  bool _installFailed = false;
  bool _prepareFailed = false;
  ModelProblem? _problem;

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
    _own = scope?.ownPhotos;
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
    if (ok) return _prepareFigures();
    setState(() =>
        _phase = canInstall ? _Phase.needsInstall : _Phase.unsupported);
  }

  /// Embeds the library figures once, right after the model is there, so
  /// that the first photo is compared at once.
  Future<void> _prepareFigures() async {
    final index = _index!;
    var prepared = false;
    try {
      prepared = await index.isPrepared();
    } catch (_) {}
    if (!mounted) return;
    if (prepared) {
      setState(() => _phase = _Phase.ready);
      return;
    }
    setState(() {
      _phase = _Phase.preparing;
      _prepareFailed = false;
    });
    try {
      await index.prepare();
      if (mounted) setState(() => _phase = _Phase.ready);
    } catch (e) {
      debugPrint('Kamerakoll: bibliotekets bilder kunde inte förberedas: $e');
      if (mounted) setState(() => _prepareFailed = true);
    }
  }

  static String _failedText(ModelProblem? p) => switch (p) {
        ModelProblem.noInternet =>
          'Ingen internetanslutning. Anslut till wifi och försök igen.',
        ModelProblem.noSpace =>
          'Det finns för lite ledigt utrymme på telefonen. Frigör lagring '
              'och försök igen.',
        ModelProblem.interrupted => 'Nedladdningen avbröts. Försök igen.',
        _ => 'Nedladdningen misslyckades. Försök igen.',
      };

  Future<void> _install() async {
    if (_phase == _Phase.installing) return;
    final e = _index!.embedder as InstallableEmbedder;
    setState(() {
      _phase = _Phase.installing;
      _percent = 0;
      _installFailed = false;
      _problem = null;
    });
    try {
      await e.install((p) {
        if (mounted) setState(() => _percent = p.clamp(0, 100));
      });
      if (!mounted) return;
      if (await _index!.isAvailable()) {
        if (mounted) await _prepareFigures();
        return;
      }
    } catch (err) {
      debugPrint('Kamerakoll: nedladdningen misslyckades: $err');
      _problem = classifyModelError(err);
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
      var own = <OwnPhotoMatch>[];
      try {
        own = await _own?.findSimilar(clean) ?? [];
      } catch (e) {
        debugPrint('Kamerakoll: egna bilder hoppades över: $e');
      }
      if (!mounted) return;
      setState(() {
        _photo = clean;
        _matches = matches;
        _ownMatches = own;
        _answer = null;
        _assessFailed = false;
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
      appBar: AppBar(title: const Text(CameraCheckPage.title)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            key: const ValueKey('camera-disclaimer'),
            margin: EdgeInsets.zero,
            elevation: 0,
            color: theme.colorScheme.surfaceContainerLow,
            child: const Padding(
              padding: EdgeInsets.all(12),
              child: Text(CameraCheckPage.disclaimer),
            ),
          ),
          const SizedBox(height: 16),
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
      case _Phase.preparing:
        if (_prepareFailed) {
          return [
            Text('Bibliotekets bilder kunde inte förberedas. Försök igen.',
                key: const ValueKey('camera-prepare-failed'),
                style: TextStyle(color: theme.colorScheme.error)),
            const SizedBox(height: 12),
            FilledButton.icon(
              key: const ValueKey('camera-prepare-retry'),
              onPressed: _prepareFigures,
              icon: const Icon(Icons.refresh),
              label: const Text('Försök igen'),
            ),
          ];
        }
        return [
          ValueListenableBuilder(
            valueListenable: _index!.progress,
            builder: (context, p, _) {
              final percent =
                  p == null || p.total == 0 ? 0 : p.done * 100 ~/ p.total;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('Förbereder bibliotekets bilder … $percent %',
                      key: const ValueKey('camera-prepare-progress')),
                  const SizedBox(height: 8),
                  LinearProgressIndicator(value: percent / 100),
                  const SizedBox(height: 8),
                  Text(
                      'Appen går igenom bibliotekets bilder en gång. Sedan '
                      'går jämförelsen snabbt och utan nätverk.',
                      style: theme.textTheme.bodySmall),
                ],
              );
            },
          ),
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
            Text(_failedText(_problem),
                key: const ValueKey('camera-install-failed'),
                style: TextStyle(color: theme.colorScheme.error)),
          ],
          const SizedBox(height: 12),
          FilledButton.icon(
            key: const ValueKey('camera-install'),
            onPressed: _install,
            icon: const Icon(Icons.download_outlined),
            label: Text(_installFailed ? 'Försök igen' : 'Ladda ner'),
          ),
        ];
      case _Phase.unsupported:
        return [
          Row(children: [
            const Icon(Icons.info_outline),
            const SizedBox(width: 8),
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
        return [
          ..._buttons(),
          const SizedBox(height: 16),
          ..._results(theme),
          ..._ownResults(theme),
          ..._assessment(theme),
        ];
    }
  }

  List<Widget> _buttons() => [
        FilledButton.icon(
          key: const ValueKey('camera-take'),
          onPressed: () => _pick(PhotoSource.camera),
          icon: const Icon(Icons.photo_camera_outlined),
          label: const Text('Ta foto'),
        ),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          key: const ValueKey('camera-gallery'),
          onPressed: () => _pick(PhotoSource.gallery),
          icon: const Icon(Icons.photo_library_outlined),
          label: const Text('Välj bild'),
        ),
      ];

  Future<void> _assess() async {
    final analyzer = context.dependOnInheritedWidgetOfExactType<AppScope>()?.analyzer;
    if (analyzer == null || _photo == null || _assessing) return;
    final scope = context.dependOnInheritedWidgetOfExactType<AppScope>();
    final title = widget.stepId == null
        ? null
        : scope?.guide.content?.steps.step(widget.stepId!)?.title;
    setState(() {
      _assessing = true;
      _assessFailed = false;
    });
    try {
      final answer = await CameraAssessment.assess(analyzer,
          photo: _photo!, matches: _matches, stepTitle: title);
      if (mounted) setState(() => _answer = answer);
    } catch (e) {
      debugPrint('Kamerakoll: bedömningen misslyckades: $e');
      if (mounted) setState(() => _assessFailed = true);
    }
    if (mounted) setState(() => _assessing = false);
  }

  List<Widget> _assessment(ThemeData theme) {
    final scope = context.dependOnInheritedWidgetOfExactType<AppScope>();
    if (scope?.analyzer == null || _matches.isEmpty) return const [];
    final library = _library;
    final noAi = AiStatusChip.currentMode(scope!) == AiMode.none;
    return [
      const SizedBox(height: 16),
      Row(children: [
        Expanded(
            child: Text('Bedömning', style: theme.textTheme.titleMedium)),
        const AiStatusChip(),
      ]),
      const SizedBox(height: 8),
      Text(CameraAssessment.note, style: theme.textTheme.bodySmall),
      Text(CameraAssessment.onlineNote, style: theme.textTheme.bodySmall),
      const SizedBox(height: 8),
      if (_assessing)
        const Row(children: [
          SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(strokeWidth: 2)),
          SizedBox(width: 12),
          Expanded(
              child: Text(CameraAssessment.loading,
                  key: ValueKey('assess-loading'))),
        ])
      else
        FilledButton.icon(
          key: const ValueKey('camera-assess'),
          onPressed: noAi ? null : _assess,
          icon: const Icon(Icons.auto_awesome_outlined),
          label: const Text(CameraAssessment.button),
        ),
      if (noAi && !_assessing) ...[
        const SizedBox(height: 8),
        Text(CameraCheckPage.noAiReason,
            key: const ValueKey('assess-no-ai'),
            style: theme.textTheme.bodySmall),
      ],
      if (_assessFailed) ...[
        const SizedBox(height: 8),
        Text(CameraAssessment.failed,
            key: const ValueKey('assess-failed'),
            style: TextStyle(color: theme.colorScheme.error)),
      ],
      if (_answer != null) ...[
        const SizedBox(height: 12),
        AnswerView(
          key: const ValueKey('assess-answer'),
          answer: _answer!,
          onOpen: (p) {
            if (library == null) return;
            Navigator.of(context).push(MaterialPageRoute<void>(
              builder: (_) =>
                  SourcePassagePage(library: library, sectionId: p.sectionId),
            ));
          },
        ),
      ],
    ];
  }

  List<Widget> _ownResults(ThemeData theme) {
    if (_own == null) return const [];
    return [
      const SizedBox(height: 16),
      Text('Dina bilder', style: theme.textTheme.titleMedium),
      const SizedBox(height: 8),
      if (_ownMatches.isEmpty)
        const Text('Inga egna bilder att jämföra med.',
            key: ValueKey('own-none')),
      for (final m in _ownMatches)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Card(
            key: ValueKey('own-${m.photo.id}'),
            margin: EdgeInsets.zero,
            elevation: 0,
            color: theme.colorScheme.surfaceContainerLow,
            child: ListTile(
              onTap: () => _openOwn(m.photo),
              leading: SizedBox(
                width: 56,
                height: 56,
                child: FutureBuilder<Uint8List>(
                  future: _own!.source.bytes(m.photo),
                  builder: (_, snap) => snap.hasData
                      ? Image.memory(snap.data!,
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) =>
                              const Icon(Icons.broken_image_outlined))
                      : const Icon(Icons.image_outlined),
                ),
              ),
              title: Text(m.level.label),
              subtitle: Text([
                if ((m.photo.label ?? '').isNotEmpty) m.photo.label!,
                if (m.photo.stepTitle != null) 'Steg: ${m.photo.stepTitle}',
              ].join('\n')),
              trailing: const Icon(Icons.open_in_full),
            ),
          ),
        ),
    ];
  }

  Future<void> _openOwn(OwnPhoto photo) async {
    final bytes = await _own!.source.bytes(photo);
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (_) => Dialog(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Flexible(
              child: InteractiveViewer(
                  child: Image.memory(bytes,
                      key: const ValueKey('own-photo-full')))),
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Stäng')),
        ]),
      ),
    );
  }

  List<Widget> _results(ThemeData theme) {
    final library = _library;
    if (_matches.isEmpty) {
      return [const Text('Hittade inget i källorna', key: ValueKey('camera-none'))];
    }
    return [
      Text('Bibliotekets bilder', style: theme.textTheme.titleMedium),
      const SizedBox(height: 8),
      for (final m in _matches)
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Card(
            key: ValueKey('match-${m.figureId}'),
            margin: EdgeInsets.zero,
            elevation: 0,
            color: theme.colorScheme.surfaceContainerLow,
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    height: 150,
                    child: Row(children: [
                      Expanded(
                        child: Column(children: [
                          Expanded(
                              child: Image.memory(_photo!, fit: BoxFit.contain)),
                          Text('Ditt foto', style: theme.textTheme.labelSmall),
                        ]),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(children: [
                          Expanded(
                            child: Image.asset(m.assetPath,
                                fit: BoxFit.contain,
                                semanticLabel: m.label,
                                errorBuilder: (_, _, _) => const Icon(
                                    Icons.broken_image_outlined)),
                          ),
                          Text(m.label, style: theme.textTheme.labelSmall),
                        ]),
                      ),
                    ]),
                  ),
                  const SizedBox(height: 8),
                  Text('Liknar ${m.label}: ${m.level.label}',
                      style: theme.textTheme.titleSmall),
                  if (m.caption != null && m.caption!.trim().isNotEmpty)
                    Text(m.caption!, style: theme.textTheme.bodySmall),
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
