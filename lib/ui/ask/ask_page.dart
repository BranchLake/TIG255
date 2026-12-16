import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../../ai/analyzer.dart';
import '../../ai/switching_analyzer.dart';
import '../../equipment/equipment_pickers.dart';
import '../../equipment/photo_sanitizer.dart';
import '../../language.dart';
import '../guide/source_passage_page.dart';
import '../state/app_scope.dart';
import '../widgets/empty_state.dart';
import 'answer_view.dart';

/// The "Fråga källorna" tab (Figma 3.1): a chat where every answer cites
/// the library. The analyzer comes from [AppScope.analyzer], so tests use
/// a fake. Online AI only for now; the phone model comes in Issue #7.
class AskPage extends StatefulWidget {
  const AskPage({super.key, this.pickers});

  /// Camera and gallery. Defaults to the system pickers.
  final EquipmentPickers? pickers;

  static String get unavailableNotice => tr(
      'Online-AI är inte tillgänglig just nu. Guiden fungerar som vanligt, '
          'också utan internet.',
      'Online AI is not available right now. The guide works as usual, '
          'also without internet.');
  static String get hint => tr('Skriv din fråga', 'Write your question');
  static String get retry => tr('Försök igen', 'Try again');
  static String get loading =>
      tr('Söker i källorna …', 'Searching the sources …');
  static String get loadingGrundlig => tr(
      'Söker i källorna. Grundlig kan ta flera minuter.',
      'Searching the sources. Thorough can take several minutes.');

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

  /// The AI mode and the user's choice; a change re-checks availability.
  Listenable? _aiMode;

  EquipmentPickers get pickers =>
      widget.pickers ?? (_pickers ??= PluginEquipmentPickers());

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final scope = AppScope.of(context);
    final analyzer = scope.analyzer;
    if (!_started || !identical(analyzer, _checked)) {
      _started = true;
      _checked = analyzer;
      _unavailable = analyzer == null ? AskPage.unavailableNotice : null;
      if (analyzer != null) _checkAvailability(analyzer);
      _aiMode?.removeListener(_recheck);
      final switching = scope.switching;
      _aiMode = switching == null
          ? null
          : (Listenable.merge([switching.mode, switching.preference])
              ..addListener(_recheck));
    }
  }

  void _recheck() {
    final analyzer = _checked;
    if (analyzer != null && mounted) _checkAvailability(analyzer);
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
    _aiMode?.removeListener(_recheck);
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

  /// The user turned AI off ("Ingen AI"): a choice, not a failure.
  bool get _aiOff =>
      AppScope.of(context).switching?.preference.value ==
      AiModePreference.none;

  Widget _banner() => _UnavailableBanner(_unavailable!, neutral: _aiOff);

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
      setState(
        () => turn.error = const AiException(AiErrorKind.badResponse),
      );
    }
    _scrollDown();
  }

  void _retry(_Turn turn) {
    if (_unavailable != null || _busy) return;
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
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) =>
            SourcePassagePage(library: library, sectionId: p.sectionId),
      ),
    );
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
              title: Text(tr('Ta foto', 'Take photo')),
              onTap: () => Navigator.pop(context, PhotoSource.camera),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: Text(tr('Välj från galleriet', 'Choose from the gallery')),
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
      setState(() => _photos.add(AskPhoto(bytes: clean, mimeType: 'image/png')));
    } catch (_) {
      messenger.showSnackBar(
        SnackBar(
            content: Text(
                tr('Kunde inte läsa bilden.', 'Could not read the picture.'))),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      children: [
        Expanded(
          child: _turns.isEmpty
              ? ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    if (_unavailable != null) _banner(),
                    const SizedBox(height: 16),
                    EmptyState(
                      icon: Icons.forum_outlined,
                      title: tr('Fråga källorna', 'Ask the sources'),
                      message: tr(
                          'Ställ en fråga om ert skyddsrum. Svaret bygger på '
                              'handböckerna i appen och visar var det står.',
                          'Ask a question about your shelter. The answer is '
                              'based on the handbooks in the app and shows '
                              'where it says so.'),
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
                      if (i == 0) return _banner();
                      i -= 1;
                    }
                    return _TurnView(
                      turn: _turns[i],
                      onOpen: _open,
                      // No retry while no AI can answer.
                      onRetry: _unavailable != null
                          ? null
                          : () => _retry(_turns[i]),
                    );
                  },
                ),
        ),
        Material(
          elevation: 2,
          color: theme.colorScheme.surface,
          child: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _LevelToggle(
                    value: _thinking,
                    onChanged: (v) => setState(() => _thinking = v),
                  ),
                  if (_photos.isNotEmpty)
                    SizedBox(
                      height: 64,
                      child: ListView(
                        scrollDirection: Axis.horizontal,
                        children: [
                          for (var i = 0; i < _photos.length; i++)
                            _Thumb(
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
                      IconButton(
                        tooltip: tr('Lägg till foto', 'Add photo'),
                        icon: const Icon(Icons.add_a_photo_outlined),
                        onPressed: _unavailable != null ? null : _attach,
                      ),
                      Expanded(
                        child: TextField(
                          controller: _text,
                          enabled: _unavailable == null,
                          minLines: 1,
                          maxLines: 4,
                          textInputAction: TextInputAction.newline,
                          decoration: InputDecoration(
                            hintText: AskPage.hint,
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                        ),
                      ),
                      IconButton.filled(
                        tooltip: tr('Skicka', 'Send'),
                        icon: const Icon(Icons.send),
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
      style: ButtonStyle(visualDensity: VisualDensity.compact),
      segments: [
        ButtonSegment(value: ThinkingLevel.snabb, label: Text(tr('Snabb', 'Fast'))),
        ButtonSegment(value: ThinkingLevel.grundlig, label: Text(tr('Grundlig', 'Thorough'))),
      ],
      selected: {value},
      onSelectionChanged: (s) => onChanged(s.first),
    );
  }
}

class _Thumb extends StatelessWidget {
  const _Thumb({required this.bytes, required this.onRemove});

  final Uint8List bytes;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 8, top: 4),
      child: Stack(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: Image.memory(
              bytes,
              width: 56,
              height: 56,
              fit: BoxFit.cover,
              semanticLabel: tr('Bifogat foto', 'Attached photo'),
              errorBuilder: (_, _, _) =>
                  const SizedBox(width: 56, height: 56, child: Icon(Icons.image)),
            ),
          ),
          Positioned(
            right: 0,
            top: 0,
            child: InkWell(
              onTap: onRemove,
              child: Tooltip(
                message: tr('Ta bort foto', 'Remove photo'),
                child: Icon(
                  Icons.cancel,
                  size: 20,
                  color: Theme.of(context).colorScheme.error,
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
  const _UnavailableBanner(this.text, {this.neutral = false});

  final String text;

  /// Informational look, for a deliberate choice rather than a failure.
  final bool neutral;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final fg = neutral ? scheme.onSurfaceVariant : scheme.onErrorContainer;
    return Container(
      key: const ValueKey('ask-unavailable'),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: neutral ? scheme.surfaceContainerHigh : scheme.errorContainer,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(neutral ? Icons.info_outline : Icons.cloud_off, color: fg),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              text,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: neutral ? scheme.onSurface : fg,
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
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Align(
          alignment: Alignment.centerRight,
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: theme.colorScheme.primaryContainer,
              borderRadius: BorderRadius.circular(12),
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
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onPrimaryContainer,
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

  /// Null: retry is disabled (no AI can answer now).
  final VoidCallback? onRetry;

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
                Icon(Icons.error_outline,
                    color: theme.colorScheme.onErrorContainer),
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
              label: Text(AskPage.retry),
            ),
          ],
        ),
      ),
    );
  }
}
