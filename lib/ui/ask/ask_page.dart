import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/rendering.dart' show ScrollDirection;
import 'package:material_ui/material_ui.dart';

import '../../agent/guardrails.dart';
import '../../ai/analyzer.dart';
import '../../ai/idea_mode_settings.dart';
import '../../ai/switching_analyzer.dart';
import '../../equipment/equipment_pickers.dart';
import '../../equipment/photo_sanitizer.dart';
import '../../language.dart';
import '../guide/source_passage_page.dart';
import '../motion/haptics.dart';
import '../motion/motion.dart';
import '../motion/reduced_motion.dart';
import '../motion/reveal.dart';
import '../motion/typing_dots.dart';
import '../state/app_scope.dart';
import '../widgets/ai_status_chip.dart';
import '../widgets/empty_state.dart';
import 'answer_view.dart';
import 'chat_history.dart';
import 'chat_history_page.dart';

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
  static String get ideaModeLabel => tr(
      'Idéläge – nödlösningar och idéer',
      'Idea mode – stopgaps and ideas');
  static String get ideaModeOn => tr(
      'Idéläge är på: AI:n kan även föreslå nödlösningar och idéer utanför '
          'källorna. De visas märkta som idéer från AI:n.',
      'Idea mode is on: the AI may also suggest stopgaps and ideas beyond '
          'the sources. They are shown marked as ideas from the AI.');
  static String get levelSnabbInfo => tr(
      'Snabb: AI:n gör några få sökningar i källorna och svarar snabbt. '
          'Passar de flesta frågor.',
      'Fast: the AI makes a few searches in the sources and answers '
          'quickly. Suits most questions.');
  static String get levelGrundligInfo => tr(
      'Grundlig: AI:n söker i källorna upp till 10 gånger och tänker längre. '
          'Det kan ta flera minuter och drar mer batteri på telefonen.',
      'Thorough: the AI searches the sources up to 10 times and thinks '
          'longer. It can take several minutes and uses more battery on the '
          'phone.');
  static String get closeBanner => tr('Stäng', 'Close');
  static String get newConversation =>
      tr('Ny konversation', 'New conversation');
  static String get historyTooltip => tr('Historik', 'History');
  static String get photoGone =>
      tr('Fotot finns inte längre', 'The photo is no longer there');
  static String get saveFailed => tr(
      'Konversationen kunde inte sparas på telefonen.',
      'The conversation could not be saved on the phone.');

  /// Under a saved answer from an older library version.
  static String olderVersion(String answer, String current) => tr(
      'Svaret bygger på biblioteksversion $answer. Appen har nu version '
          '$current, så en källa kan ha ändrats eller tagits bort.',
      'The answer is based on library version $answer. The app now has '
          'version $current, so a source may have changed or been removed.');

  @override
  State<AskPage> createState() => _AskPageState();
}

class _Turn {
  _Turn(
    this.question,
    this.photos,
    this.thinking,
    this.history, {
    this.ideaMode = false,
    this.savedPhotoPaths = const [],
    this.answer,
    this.saved = false,
  });

  /// Read back from the chat history, not asked in this session.
  final bool saved;

  /// A turn read back from the chat history.
  factory _Turn.saved(SavedTurn t) => _Turn(
    t.question,
    const [],
    ThinkingLevel.values.asNameMap()[t.thinkingLevel] ?? ThinkingLevel.snabb,
    const [],
    ideaMode: t.ideaMode,
    savedPhotoPaths: t.photoPaths,
    answer: t.answer,
    saved: true,
  );

  final String question;
  final bool ideaMode;
  final List<AskPhoto> photos;

  /// The local photo copies of a saved turn. The files may be gone.
  final List<String> savedPhotoPaths;
  final ThinkingLevel thinking;
  final List<ChatTurn> history;
  AgentAnswer? answer;
  AiException? error;
  bool get loading => answer == null && error == null;

  /// Whether the gas warning stands above the response: from the moment the
  /// question is sent, and also when the AI fails. An answer brings its own
  /// notices, so a saved one looks as it did.
  bool get gasLeak =>
      answer?.notices.contains(AnswerTexts.gasLeak) ?? _asksGasLeak;
  late final bool _asksGasLeak = Guardrails.asksGasLeak(question);

  /// Whether the turn has been on screen. A new turn slides in once; a
  /// saved one, or one the list builds again, does not.
  late bool shown = saved;
}

/// The conversation on screen. [id] is null until its first answer is
/// saved. A turn keeps its session, so an answer that arrives after the
/// user switched conversation is still saved in the right one.
class _Session {
  _Session({this.id, this.title, List<_Turn>? turns}) : turns = turns ?? [];

  int? id;
  String? title;
  final List<_Turn> turns;
}

class _AskPageState extends State<AskPage> {
  /// How long new content takes to scroll into view.
  static const _scrollDuration = Duration(milliseconds: 300);

  /// Within this many dp of the bottom, new content scrolls into view.
  static const _nearBottom = 72.0;

  final _text = TextEditingController();
  final _scroll = ScrollController();

  /// Keep new content in view: set when a question is sent, cleared when
  /// the user scrolls by hand.
  bool _follow = false;

  /// Counts the user's own scrolls, so an auto-scroll stops on one.
  int _userScrolls = 0;

  /// Counts auto-scrolls; only the latest one may correct itself.
  int _autoScrolls = 0;

  /// The last unavailability text, kept while its banner fades out.
  String _lastUnavailable = '';
  _Session _session = _Session();
  List<_Turn> get _turns => _session.turns;
  ChatHistory? _history;
  bool _restored = false;
  final _photos = <AskPhoto>[];
  ThinkingLevel _thinking = ThinkingLevel.snabb;

  /// Whether the banner that explains [_thinking] is open. Not saved.
  bool _levelInfo = false;
  EquipmentPickers? _pickers;

  Analyzer? _checked;
  bool _started = false;
  String? _unavailable;

  /// The AI mode and the user's choice; a change re-checks availability.
  Listenable? _aiMode;

  IdeaModeSettings get _ideas => IdeaModeSettings.instance;

  @override
  void initState() {
    super.initState();
    _ideas.enabled.addListener(_onIdeaMode);
    _ideas.load();
  }

  void _onIdeaMode() {
    if (mounted) setState(() {});
  }

  EquipmentPickers get pickers =>
      widget.pickers ?? (_pickers ??= PluginEquipmentPickers());

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _history = ChatHistoryScope.maybeOf(context);
    if (!_restored && _history != null) {
      _restored = true;
      _restoreLatest();
    }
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

  /// Opens the most recently used conversation, as the user left it.
  void _restoreLatest() {
    try {
      final latest = _history!.latest();
      if (latest != null) _show(latest.id);
    } catch (e) {
      debugPrint('Could not restore the chat: $e');
    }
  }

  /// Shows saved conversation [id], ready for more questions.
  void _show(int id) {
    final history = _history;
    if (history == null) return;
    final c = history.get(id);
    if (c == null) return;
    final turns = [for (final t in history.turns(id)) _Turn.saved(t)];
    _session = _Session(id: id, title: c.title, turns: turns);
    // Opening a conversation shows its end at once; no animation.
    _scrollDown(force: true, animate: false);
  }

  void _newConversation() {
    setState(() => _session = _Session());
  }

  Future<void> _openHistory() async {
    final history = _history;
    if (history == null) return;
    final picked = await Navigator.of(context).push<int>(
      MaterialPageRoute(
        builder: (_) =>
            ChatHistoryPage(history: history, currentId: _session.id),
      ),
    );
    if (!mounted) return;
    if (picked != null) {
      try {
        setState(() => _show(picked));
      } catch (e) {
        debugPrint('Could not open the conversation: $e');
      }
      return;
    }
    // The open conversation may have been renamed or deleted meanwhile.
    final id = _session.id;
    if (id == null) return;
    try {
      final c = history.get(id);
      setState(() {
        if (c == null) {
          _session = _Session();
        } else {
          _session.title = c.title;
        }
      });
    } catch (_) {}
  }

  /// Saves an answered turn. Error turns are never saved.
  Future<void> _persist(_Session session, _Turn turn) async {
    final history = _history;
    final answer = turn.answer;
    if (history == null || answer == null) return;
    final messenger = ScaffoldMessenger.maybeOf(context);
    try {
      final scope = AppScope.of(context);
      final id = await history.saveTurn(
        conversationId: session.id,
        question: turn.question,
        answer: answer,
        ideaMode: turn.ideaMode,
        thinkingLevel: turn.thinking.name,
        engine: AiStatusChip.currentMode(scope).name,
        photos: [for (final p in turn.photos) p.bytes],
      );
      if (session.id == null) {
        session.id = id;
        session.title = history.get(id)?.title;
        if (mounted) setState(() {});
      }
    } catch (e) {
      debugPrint('Could not save the chat turn: $e');
      messenger?.showSnackBar(
        SnackBar(content: Text(AskPage.saveFailed)),
      );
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
    _ideas.enabled.removeListener(_onIdeaMode);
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
    final session = _session;
    final turn = _Turn(
      q,
      List.of(_photos),
      _thinking,
      _historyBefore(_turns.length),
      ideaMode: _ideas.enabled.value,
    );
    Haptics.light();
    _follow = true;
    setState(() {
      _turns.add(turn);
      _text.clear();
      _photos.clear();
    });
    _run(session, turn);
  }

  bool get _busy => _turns.isNotEmpty && _turns.last.loading;

  /// The user turned AI off ("Ingen AI"): a choice, not a failure.
  bool get _aiOff =>
      AppScope.of(context).switching?.preference.value ==
      AiModePreference.none;

  /// The "AI not available" banner, fading in and out with [_unavailable].
  Widget _banner({double gapBelow = 0}) {
    final text = _unavailable;
    if (text != null) _lastUnavailable = text;
    return Reveal(
      visible: text != null,
      child: Padding(
        padding: EdgeInsets.only(bottom: gapBelow),
        child: _UnavailableBanner(_lastUnavailable, neutral: _aiOff),
      ),
    );
  }

  Future<void> _run(_Session session, _Turn turn) async {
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
          ideaMode: turn.ideaMode,
        ),
      );
      if (!mounted) return;
      setState(() => turn.answer = answer);
      // Before the answer is laid out, while "near the bottom" still
      // describes what the user sees. A gas warning is not scrolled away
      // by a long answer.
      if (!turn.gasLeak) _scrollDown();
      await _persist(session, turn);
    } on AiException catch (e) {
      if (!mounted) return;
      setState(() => turn.error = e);
      _scrollDown();
    } catch (_) {
      if (!mounted) return;
      setState(
        () => turn.error = const AiException(AiErrorKind.badResponse),
      );
      _scrollDown();
    }
  }

  void _retry(_Turn turn) {
    if (_unavailable != null || _busy) return;
    setState(() => turn.error = null);
    _run(_session, turn);
  }

  /// True when the chat is scrolled to, or close to, its end.
  bool get _atBottom {
    if (!_scroll.hasClients) return true;
    final p = _scroll.position;
    return p.maxScrollExtent - p.pixels <= _nearBottom;
  }

  /// Brings the end of the chat into view after the next frame: glides
  /// there (instantly with reduced motion, or unless [animate]). Does
  /// nothing when the user has scrolled up to read, unless [force] or a
  /// question was just sent. Call it before the new content is laid out.
  void _scrollDown({bool force = false, bool animate = true}) {
    if (force) _follow = true;
    if (!_follow && !_atBottom) return;
    final scrolls = _userScrolls;
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => _toBottom(animate: animate, userScrolls: scrolls),
    );
  }

  Future<void> _toBottom({
    required bool animate,
    required int userScrolls,
    int tries = 3,
  }) async {
    if (!mounted || !_scroll.hasClients || userScrolls != _userScrolls) {
      return;
    }
    final run = ++_autoScrolls;
    final target = _scroll.position.maxScrollExtent;
    if ((target - _scroll.position.pixels).abs() < 0.5) return;
    if (!animate || reduceMotion(context)) {
      _scroll.jumpTo(target);
    } else {
      await _scroll.animateTo(
        target,
        duration: _scrollDuration,
        curve: Motion.enter,
      );
    }
    // A long list may learn its real length only on the way down.
    if (tries > 1 && run == _autoScrolls) {
      await _toBottom(
        animate: animate,
        userScrolls: userScrolls,
        tries: tries - 1,
      );
    }
  }

  bool _onUserScroll(UserScrollNotification n) {
    if (n.direction != ScrollDirection.idle) {
      _follow = false;
      _userScrolls++;
    }
    return false;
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
        _ConversationBar(
          title: _session.title,
          onNew: _busy || _turns.isEmpty ? null : _newConversation,
          onHistory: _history == null ? null : _openHistory,
        ),
        Reveal(
          visible: _levelInfo,
          child: _LevelBanner(
            level: _thinking,
            onClose: () => setState(() => _levelInfo = false),
          ),
        ),
        Reveal(visible: _ideas.enabled.value, child: const _IdeaModeBanner()),
        Expanded(
          child: _turns.isEmpty
              ? ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    _banner(),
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
              : NotificationListener<UserScrollNotification>(
                  onNotification: _onUserScroll,
                  child: ListView.separated(
                    key: const ValueKey('ask-turns'),
                    controller: _scroll,
                    padding: const EdgeInsets.all(16),
                    // Item 0 is the banner; it takes no space while hidden
                    // and brings its own gap below.
                    itemCount: _turns.length + 1,
                    separatorBuilder: (_, i) =>
                        SizedBox(height: i == 0 ? 0 : 16),
                    itemBuilder: (context, i) {
                      if (i == 0) return _banner(gapBelow: 16);
                      final turn = _turns[i - 1];
                      final fresh = !turn.shown;
                      turn.shown = true;
                      return _TurnView(
                        turn: turn,
                        animateIn: fresh,
                        libraryVersion: AppScope.of(context).libraryVersion,
                        onOpen: _open,
                        // No retry while no AI can answer.
                        onRetry: _unavailable != null
                            ? null
                            : () => _retry(turn),
                      );
                    },
                  ),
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
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      _LevelToggle(
                        value: _thinking,
                        onChanged: (v) => setState(() {
                          _thinking = v;
                          _levelInfo = true;
                        }),
                      ),
                      FilterChip(
                        key: const ValueKey('idea-mode'),
                        avatar: const Icon(Icons.lightbulb_outline, size: 18),
                        showCheckmark: false,
                        label: Text(AskPage.ideaModeLabel),
                        selected: _ideas.enabled.value,
                        onSelected: _ideas.set,
                      ),
                    ],
                  ),
                  Reveal(
                    visible: _photos.isNotEmpty,
                    child: SizedBox(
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
                      _SendButton(
                        busy: _busy,
                        // Disabled while an answer is on its way: no
                        // double sends, and there is no cancel.
                        onPressed: _unavailable != null || _busy ? null : _send,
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

/// The open conversation's name, with "Historik" and "Ny konversation".
/// Fråga is a tab under the shared top bar, so these sit in the tab.
class _ConversationBar extends StatelessWidget {
  const _ConversationBar({
    required this.title,
    required this.onNew,
    required this.onHistory,
  });

  final String? title;
  final VoidCallback? onNew;
  final VoidCallback? onHistory;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      key: const ValueKey('ask-conversation-bar'),
      color: theme.colorScheme.surfaceContainer,
      child: Padding(
        padding: const EdgeInsets.only(left: 16, right: 4),
        child: Row(
          children: [
            Expanded(
              child: Text(
                title ?? AskPage.newConversation,
                key: const ValueKey('ask-conversation-title'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.titleSmall,
              ),
            ),
            if (onHistory != null)
              IconButton(
                key: const ValueKey('ask-history'),
                tooltip: AskPage.historyTooltip,
                icon: const Icon(Icons.history),
                onPressed: onHistory,
              ),
            IconButton(
              key: const ValueKey('ask-new-conversation'),
              tooltip: AskPage.newConversation,
              icon: const Icon(Icons.add_comment_outlined),
              onPressed: onNew,
            ),
          ],
        ),
      ),
    );
  }
}

/// A short explanation over the chat: an icon, a small text and, if
/// [onClose] is set, a close button.
class _InfoBanner extends StatelessWidget {
  const _InfoBanner({
    super.key,
    required this.icon,
    required this.text,
    required this.color,
    required this.onColor,
    this.onClose,
    this.closeKey,
  });

  final IconData icon;
  final String text;
  final Color color;
  final Color onColor;
  final VoidCallback? onClose;
  final Key? closeKey;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      color: color,
      child: Padding(
        padding: EdgeInsets.only(
          left: 16,
          right: onClose == null ? 16 : 4,
          top: onClose == null ? 8 : 0,
          bottom: onClose == null ? 8 : 0,
        ),
        child: Row(
          children: [
            Icon(icon, size: 18, color: onColor),
            const SizedBox(width: 8),
            Expanded(
              child: Padding(
                padding: EdgeInsets.symmetric(vertical: onClose == null ? 0 : 8),
                child: Text(
                  text,
                  style: theme.textTheme.bodySmall?.copyWith(color: onColor),
                ),
              ),
            ),
            if (onClose != null)
              IconButton(
                key: closeKey,
                tooltip: AskPage.closeBanner,
                icon: Icon(Icons.close, size: 18, color: onColor),
                constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                onPressed: onClose,
              ),
          ],
        ),
      ),
    );
  }
}

/// Shown over the chat while Idéläge is on.
class _IdeaModeBanner extends StatelessWidget {
  const _IdeaModeBanner();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return _InfoBanner(
      key: const ValueKey('idea-mode-on'),
      icon: Icons.lightbulb,
      text: AskPage.ideaModeOn,
      color: scheme.tertiaryContainer,
      onColor: scheme.onTertiaryContainer,
    );
  }
}

/// Explains the answer level after a tap on Snabb or Grundlig.
class _LevelBanner extends StatelessWidget {
  const _LevelBanner({required this.level, required this.onClose});

  final ThinkingLevel level;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final grundlig = level == ThinkingLevel.grundlig;
    return _InfoBanner(
      key: const ValueKey('level-banner'),
      closeKey: const ValueKey('level-banner-close'),
      icon: grundlig ? Icons.manage_search : Icons.bolt,
      text: grundlig ? AskPage.levelGrundligInfo : AskPage.levelSnabbInfo,
      color: scheme.secondaryContainer,
      onColor: scheme.onSecondaryContainer,
      onClose: onClose,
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
      // A tap on the selected segment gives an empty set: report it as the
      // same level, so the explanation can be opened again.
      emptySelectionAllowed: true,
      onSelectionChanged: (s) => onChanged(s.isEmpty ? value : s.first),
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

/// The send button. While an answer is on its way it is disabled and its
/// icon turns into a small progress ring; its colours change smoothly.
class _SendButton extends StatelessWidget {
  const _SendButton({required this.busy, required this.onPressed});

  final bool busy;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final still = reduceMotion(context);
    final duration = motionDuration(context, Motion.tick);
    return TweenAnimationBuilder<double>(
      tween: Tween(end: onPressed == null ? 0 : 1),
      duration: duration,
      curve: Curves.easeInOut,
      builder: (context, on, _) {
        // The filled icon button's own enabled and disabled colours.
        final bg = Color.lerp(
          scheme.onSurface.withValues(alpha: 0.12),
          scheme.primary,
          on,
        );
        final fg = Color.lerp(
          scheme.onSurface.withValues(alpha: 0.38),
          scheme.onPrimary,
          on,
        )!;
        return IconButton.filled(
          key: const ValueKey('ask-send'),
          tooltip: tr('Skicka', 'Send'),
          style: IconButton.styleFrom(
            backgroundColor: bg,
            disabledBackgroundColor: bg,
            foregroundColor: fg,
            disabledForegroundColor: fg,
            // The colour is already animated above; none with reduced motion.
            animationDuration: duration,
          ),
          onPressed: onPressed,
          icon: AnimatedSwitcher(
            duration: duration,
            transitionBuilder: (child, animation) => FadeTransition(
              opacity: animation,
              child: ScaleTransition(scale: animation, child: child),
            ),
            child: !busy
                ? const Icon(Icons.send, key: ValueKey('ask-send-icon'))
                : still
                // A spinning ring is motion too; stand still instead.
                ? const Icon(
                    Icons.hourglass_top,
                    key: ValueKey('ask-send-busy'),
                  )
                : SizedBox(
                    key: const ValueKey('ask-send-busy'),
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2, color: fg),
                  ),
          ),
        );
      },
    );
  }
}

class _TurnView extends StatelessWidget {
  const _TurnView({
    required this.turn,
    required this.animateIn,
    required this.libraryVersion,
    required this.onOpen,
    required this.onRetry,
  });

  final _Turn turn;

  /// Slide in: the turn was just asked and is shown for the first time.
  final bool animateIn;

  /// The bundled library's version now, or null if unknown.
  final String? libraryVersion;
  final PassageOpener onOpen;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return EntranceReveal(
      animate: animateIn,
      child: Column(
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
                  if (turn.savedPhotoPaths.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Wrap(
                        spacing: 4,
                        children: [
                          for (final p in turn.savedPhotoPaths) _SavedPhoto(p),
                        ],
                      ),
                    ),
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
          // Outside the cross-fade below: it must not fade or move when the
          // answer or an error arrives.
          if (turn.gasLeak) GasLeakNotice(announce: !turn.saved),
          // Thinking, then the answer or an error: a cross-fade, the new
          // part sliding up a little.
          RevealSwitcher(child: _response(theme)),
        ],
      ),
    );
  }

  Widget _response(ThemeData theme) {
    if (turn.loading) {
      return Row(
        key: const ValueKey('ask-loading'),
        children: [
          const TypingDots(),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              turn.thinking == ThinkingLevel.grundlig
                  ? AskPage.loadingGrundlig
                  : AskPage.loading,
            ),
          ),
        ],
      );
    }
    if (turn.error != null) {
      return _ErrorCard(message: turn.error!.message, onRetry: onRetry);
    }
    return Column(
      key: const ValueKey('ask-answer'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (turn.saved &&
            libraryVersion != null &&
            turn.answer!.libraryVersion != libraryVersion)
          Padding(
            key: const ValueKey('ask-older-version'),
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
              AskPage.olderVersion(
                turn.answer!.libraryVersion,
                libraryVersion!,
              ),
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        AnswerView(answer: turn.answer!, onOpen: onOpen, showGasLeak: false),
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

/// A photo kept with a saved question, or a placeholder when the file is
/// gone.
class _SavedPhoto extends StatelessWidget {
  const _SavedPhoto(this.path);

  final String path;

  @override
  Widget build(BuildContext context) {
    final placeholder = Semantics(
      label: AskPage.photoGone,
      child: Tooltip(
        message: AskPage.photoGone,
        child: SizedBox(
          width: 48,
          height: 48,
          child: Icon(
            Icons.hide_image_outlined,
            color: Theme.of(context).colorScheme.onPrimaryContainer,
          ),
        ),
      ),
    );
    final file = File(path);
    if (!file.existsSync()) return placeholder;
    return ClipRRect(
      borderRadius: BorderRadius.circular(6),
      child: Image.file(
        file,
        width: 48,
        height: 48,
        fit: BoxFit.cover,
        semanticLabel: tr('Bifogat foto', 'Attached photo'),
        errorBuilder: (_, _, _) => placeholder,
      ),
    );
  }
}
