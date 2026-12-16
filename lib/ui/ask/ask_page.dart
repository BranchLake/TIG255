import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../../ai/analyzer.dart';
import '../../equipment/equipment_pickers.dart';
import '../../equipment/photo_sanitizer.dart';
import '../guide/source_passage_page.dart';
import '../state/app_scope.dart';
import '../theme.dart';
import '../widgets/empty_state.dart';
import 'answer_view.dart';

/// The "Fråga källorna" tab (Figma 3.1): a chat where every answer cites
/// the library. The analyzer comes from [AppScope.analyzer], so tests use
/// a fake. Online AI only for now; the phone model comes in Issue #7.
class AskPage extends StatefulWidget {
  const AskPage({super.key, this.pickers});

  /// Camera and gallery. Defaults to the system pickers.
  final EquipmentPickers? pickers;

  static const unavailableNotice =
      'Online-AI är inte tillgänglig just nu. Guiden fungerar som vanligt, '
      'också utan internet.';
  static const hint = 'Skriv din fråga';
  static const retry = 'Försök igen';
  static const loading = 'Söker i källorna …';
  static const loadingGrundlig =
      'Söker i källorna. Grundlig kan ta flera minuter.';

  @override
  State<AskPage> createState() => _AskPageState();
}

class _Turn {
  _Turn(this.question, this.photos, this.thinking, this.history);

  final String question;
  final List<AskPhoto> photos;
  final ThinkingLevel thinking;
  final List<ChatTurn> history;
  AgentAnswer? answer;
  AiException? error;
  bool get loading => answer == null && error == null;
}

class _AskPageState extends State<AskPage> {
  final _text = TextEditingController();
  final _scroll = ScrollController();
  final _turns = <_Turn>[];
  final _photos = <AskPhoto>[];
  ThinkingLevel _thinking = ThinkingLevel.snabb;
  EquipmentPickers? _pickers;

  Analyzer? _checked;
  bool _started = false;
  String? _unavailable;

  EquipmentPickers get pickers =>
      widget.pickers ?? (_pickers ??= PluginEquipmentPickers());

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final analyzer = AppScope.of(context).analyzer;
    if (!_started || !identical(analyzer, _checked)) {
      _started = true;
      _checked = analyzer;
      _unavailable = analyzer == null ? AskPage.unavailableNotice : null;
      if (analyzer != null) _checkAvailability(analyzer);
    }
  }

  Future<void> _checkAvailability(Analyzer analyzer) async {
    final a = await analyzer.availability();
    if (!mounted || !identical(analyzer, _checked)) return;
    setState(() {
      _unavailable = a.isAvailable
          ? null
          : (a.reason ?? AskPage.unavailableNotice);
    });
  }

  @override
  void dispose() {
    _text.dispose();
    _scroll.dispose();
    super.dispose();
  }

  List<ChatTurn> _historyBefore(int index) => [
    for (final t in _turns.take(index))
      if (t.answer != null) ...[
        ChatTurn(ChatRole.user, t.question),
        ChatTurn(ChatRole.assistant, t.answer!.text),
      ],
  ];

  void _send() {
    final q = _text.text.trim();
    if (q.isEmpty || _unavailable != null || _busy) return;
    final turn = _Turn(
      q,
      List.of(_photos),
      _thinking,
      _historyBefore(_turns.length),
    );
    setState(() {
      _turns.add(turn);
      _text.clear();
      _photos.clear();
    });
    _run(turn);
  }

  bool get _busy => _turns.isNotEmpty && _turns.last.loading;

  Future<void> _run(_Turn turn) async {
    final analyzer = AppScope.of(context).analyzer;
    if (analyzer == null) return;
    _scrollDown();
    try {
      final answer = await analyzer.ask(
        AskRequest(
          question: turn.question,
          thinkingLevel: turn.thinking,
          mode: AnalyzerMode.online,
          photos: turn.photos,
          history: turn.history,
        ),
      );
      if (!mounted) return;
      setState(() => turn.answer = answer);
    } on AiException catch (e) {
      if (!mounted) return;
      setState(() => turn.error = e);
    } catch (_) {
      if (!mounted) return;
      setState(() => turn.error = const AiException(AiErrorKind.badResponse));
    }
    _scrollDown();
  }

  void _retry(_Turn turn) {
    setState(() => turn.error = null);
    _run(turn);
  }

  void _scrollDown() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.jumpTo(_scroll.position.maxScrollExtent);
      }
    });
  }

  void _open(Passage p) {
    final library = AppScope.of(context).guide.content?.library;
    if (library == null) return;
    showSourcePassage(context, library, p.sectionId);
  }

  Future<void> _attach() async {
    final source = await showModalBottomSheet<PhotoSource>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined),
              title: const Text('Ta foto'),
              onTap: () => Navigator.pop(context, PhotoSource.camera),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Välj från galleriet'),
              onTap: () => Navigator.pop(context, PhotoSource.gallery),
            ),
          ],
        ),
      ),
    );
    if (source == null || !mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    try {
      final raw = await pickers.pickPhoto(source);
      if (raw == null || !mounted) return;
      // EXIF and GPS are removed before the photo goes anywhere (README §8).
      final clean = await stripPhotoMetadata(raw);
      if (!mounted) return;
      setState(
        () => _photos.add(AskPhoto(bytes: clean, mimeType: 'image/png')),
      );
    } catch (_) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Kunde inte läsa bilden.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Expanded(
          child: _turns.isEmpty
              ? ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    if (_unavailable != null) _UnavailableBanner(_unavailable!),
                    const SizedBox(height: 16),
                    const EmptyState(
                      icon: Icons.forum_outlined,
                      title: 'Fråga källorna',
                      message:
                          'Ställ en fråga om ert skyddsrum. Svaret bygger på '
                          'handböckerna i appen och visar var det står.',
                    ),
                  ],
                )
              : ListView.separated(
                  controller: _scroll,
                  padding: const EdgeInsets.all(16),
                  itemCount: _turns.length + (_unavailable != null ? 1 : 0),
                  separatorBuilder: (_, _) => const SizedBox(height: 16),
                  itemBuilder: (context, i) {
                    if (_unavailable != null) {
                      if (i == 0) return _UnavailableBanner(_unavailable!);
                      i -= 1;
                    }
                    return _TurnView(
                      turn: _turns[i],
                      onOpen: _open,
                      onRetry: () => _retry(_turns[i]),
                    );
                  },
                ),
        ),
        // The composer: a frosted tray above the tabs, like a sheet that
        // is always half open.
        DecoratedBox(
          decoration: BoxDecoration(
            color: ShelterPalette.of(context).glass,
            borderRadius:
                const BorderRadius.vertical(top: Radius.circular(28)),
            border: Border(
              top: BorderSide(color: ShelterPalette.of(context).hairline),
            ),
          ),
          child: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _LevelToggle(
                    value: _thinking,
                    onChanged: (v) => setState(() => _thinking = v),
                  ),
                  const SizedBox(height: 8),
                  if (_photos.isNotEmpty)
                    SizedBox(
                      height: 76,
                      child: ListView(
                        scrollDirection: Axis.horizontal,
                        children: [
                          for (var i = 0; i < _photos.length; i++)
                            PhotoThumb(
                              bytes: _photos[i].bytes,
                              onRemove: () =>
                                  setState(() => _photos.removeAt(i)),
                            ),
                        ],
                      ),
                    ),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      IconButton.outlined(
                        tooltip: 'Lägg till foto',
                        icon: const Icon(Icons.add_a_photo_outlined),
                        onPressed: _unavailable != null ? null : _attach,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: _text,
                          enabled: _unavailable == null,
                          minLines: 1,
                          maxLines: 4,
                          textInputAction: TextInputAction.newline,
                          decoration: const InputDecoration(
                            hintText: AskPage.hint,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      IconButton.filled(
                        iconSize: 26,
                        style: roundActionStyle(context),
                        tooltip: 'Skicka',
                        icon: const Icon(Icons.arrow_upward_rounded),
                        onPressed: _unavailable != null ? null : _send,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _LevelToggle extends StatelessWidget {
  const _LevelToggle({required this.value, required this.onChanged});

  final ThinkingLevel value;
  final ValueChanged<ThinkingLevel> onChanged;

  @override
  Widget build(BuildContext context) {
    return SegmentedButton<ThinkingLevel>(
      showSelectedIcon: false,
      style: const ButtonStyle(
        visualDensity: VisualDensity.compact,
        tapTargetSize: MaterialTapTargetSize.padded,
      ),
      segments: const [
        ButtonSegment(value: ThinkingLevel.snabb, label: Text('Snabb')),
        ButtonSegment(value: ThinkingLevel.grundlig, label: Text('Grundlig')),
      ],
      selected: {value},
      onSelectionChanged: (s) => onChanged(s.first),
    );
  }
}

/// A small attached photo with its remove button.
class PhotoThumb extends StatelessWidget {
  const PhotoThumb({super.key, required this.bytes, required this.onRemove});

  final Uint8List bytes;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 4, top: 4),
      child: Stack(
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 8, right: 16),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: Image.memory(
                bytes,
                width: 56,
                height: 56,
                fit: BoxFit.cover,
                semanticLabel: 'Bifogat foto',
                errorBuilder: (_, _, _) => const SizedBox(
                  width: 56,
                  height: 56,
                  child: Icon(Icons.image),
                ),
              ),
            ),
          ),
          // A 48 dp target over the photo's corner.
          Positioned(
            right: 0,
            top: 0,
            child: Tooltip(
              message: 'Ta bort foto',
              child: InkResponse(
                onTap: onRemove,
                radius: 24,
                child: SizedBox(
                  width: 48,
                  height: 48,
                  child: Center(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: Theme.of(context).colorScheme.inverseSurface,
                        shape: BoxShape.circle,
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(3),
                        child: Icon(
                          Icons.close,
                          size: 18,
                          color: Theme.of(context).colorScheme.onInverseSurface,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _UnavailableBanner extends StatelessWidget {
  const _UnavailableBanner(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      key: const ValueKey('ask-unavailable'),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: theme.colorScheme.errorContainer,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.cloud_off, color: theme.colorScheme.onErrorContainer),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              text,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onErrorContainer,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TurnView extends StatelessWidget {
  const _TurnView({
    required this.turn,
    required this.onOpen,
    required this.onRetry,
  });

  final _Turn turn;
  final PassageOpener onOpen;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Align(
          alignment: Alignment.centerRight,
          child: Container(
            margin: const EdgeInsets.only(left: 40),
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
            // The user's own words: an ink bubble on the right, its tail
            // corner tucked in, like a message you sent.
            decoration: BoxDecoration(
              color: theme.colorScheme.inverseSurface,
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(24),
                topRight: Radius.circular(24),
                bottomLeft: Radius.circular(24),
                bottomRight: Radius.circular(6),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (turn.photos.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Wrap(
                      spacing: 4,
                      children: [
                        for (final p in turn.photos)
                          ClipRRect(
                            borderRadius: BorderRadius.circular(6),
                            child: Image.memory(
                              p.bytes,
                              width: 48,
                              height: 48,
                              fit: BoxFit.cover,
                              errorBuilder: (_, _, _) => const SizedBox(
                                width: 48,
                                height: 48,
                                child: Icon(Icons.image),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                Text(
                  turn.question,
                  style: theme.textTheme.bodyLarge?.copyWith(
                    color: theme.colorScheme.onInverseSurface,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        if (turn.loading)
          Row(
            key: const ValueKey('ask-loading'),
            children: [
              const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  turn.thinking == ThinkingLevel.grundlig
                      ? AskPage.loadingGrundlig
                      : AskPage.loading,
                ),
              ),
            ],
          )
        else if (turn.error != null)
          _ErrorCard(message: turn.error!.message, onRetry: onRetry)
        else
          AnswerView(answer: turn.answer!, onOpen: onOpen),
      ],
    );
  }
}

class _ErrorCard extends StatelessWidget {
  const _ErrorCard({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      key: const ValueKey('ask-error'),
      margin: EdgeInsets.zero,
      color: theme.colorScheme.errorContainer,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.error_outline,
                  color: theme.colorScheme.onErrorContainer,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    message,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onErrorContainer,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            TextButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh),
              label: const Text(AskPage.retry),
            ),
          ],
        ),
      ),
    );
  }
}
