import 'package:flutter_edge_ai/flutter_edge_ai.dart';
import 'package:material_ui/material_ui.dart';

import '../ai/gemma_service.dart';

/// AI chat with Gemma 4 E2B running on the phone.
class ChatPage extends StatefulWidget {
  const ChatPage({super.key});

  @override
  State<ChatPage> createState() => _ChatPageState();
}

enum _Status { checking, unsupported, needsDownload, downloading, loading, ready, error }

class _ChatMessage {
  _ChatMessage({required this.isUser, this.text = ''});

  final bool isUser;
  String text;
}

class _ChatPageState extends State<ChatPage> {
  final _service = GemmaService.instance;
  final _input = TextEditingController();
  final _scroll = ScrollController();
  final _messages = <_ChatMessage>[];

  _Status _status = _Status.checking;
  int _progress = 0;
  String? _error;
  InferenceChat? _chat;
  bool _generating = false;

  @override
  void initState() {
    super.initState();
    _check();
  }

  @override
  void dispose() {
    _chat?.close();
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _check() async {
    if (!_service.isSupportedHere) {
      setState(() => _status = _Status.unsupported);
      return;
    }
    try {
      final downloaded = await _service.isDownloaded();
      if (!mounted) return;
      if (downloaded) {
        await _load();
      } else {
        setState(() => _status = _Status.needsDownload);
      }
    } catch (e) {
      _fail(e);
    }
  }

  Future<void> _download() async {
    setState(() {
      _status = _Status.downloading;
      _progress = 0;
    });
    try {
      await _service.install(
        onProgress: (p) {
          if (mounted) setState(() => _progress = p);
        },
      );
      await _load();
    } catch (e) {
      _fail(e);
    }
  }

  Future<void> _load() async {
    setState(() => _status = _Status.loading);
    try {
      final chat = await _service.openChat();
      if (!mounted) {
        await chat.close();
        return;
      }
      setState(() {
        _chat = chat;
        _status = _Status.ready;
      });
    } catch (e) {
      _fail(e);
    }
  }

  void _fail(Object e) {
    if (!mounted) return;
    setState(() {
      _status = _Status.error;
      _error = e.toString();
    });
  }

  Future<void> _send() async {
    final chat = _chat;
    final text = _input.text.trim();
    if (chat == null || text.isEmpty || _generating) return;

    final reply = _ChatMessage(isUser: false);
    setState(() {
      _messages
        ..add(_ChatMessage(isUser: true, text: text))
        ..add(reply);
      _generating = true;
      _input.clear();
    });
    _scrollToEnd();

    try {
      await chat.addQueryChunk(Message(text: text, isUser: true));
      await for (final response in chat.generateChatResponseAsync()) {
        if (!mounted) return;
        if (response case TextResponse(:final token)) {
          setState(() => reply.text += token);
          _scrollToEnd();
        }
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => reply.text += '\n[Fel: $e]');
    } finally {
      if (mounted) setState(() => _generating = false);
    }
  }

  Future<void> _stop() async {
    await _chat?.stopGeneration();
  }

  void _scrollToEnd() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.jumpTo(_scroll.position.maxScrollExtent);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return switch (_status) {
      _Status.checking => const Center(child: CircularProgressIndicator()),
      _Status.unsupported => const _Notice(
        icon: Icons.phonelink_erase_outlined,
        title: 'Stöds inte på den här enheten',
        body:
            'AI-chatten körs på själva telefonen och kräver en Android-telefon '
            'med ARM64-processor. Den fungerar inte i en x86_64-emulator '
            'på en dator.',
      ),
      _Status.needsDownload => _Notice(
        icon: Icons.download_outlined,
        title: 'Ladda ner AI-modellen',
        body:
            'Chatten använder Gemma 4 E2B, som körs helt på din telefon. '
            'Modellen laddas ner en gång och är '
            "${_service.downloadSizeGb.toStringAsFixed(1).replaceAll('.', ',')} GB. "
            'Använd wifi om du kan.',
        action: FilledButton.icon(
          onPressed: _download,
          icon: const Icon(Icons.download),
          label: const Text('Ladda ner'),
        ),
      ),
      _Status.downloading => _Notice(
        icon: Icons.downloading_outlined,
        title: 'Laddar ner… $_progress %',
        body:
            'Du kan använda andra appar eller stänga av skärmen under tiden. '
            'Nedladdningen fortsätter och visar förloppet i en '
            'avisering.',
        action: LinearProgressIndicator(value: _progress / 100),
      ),
      _Status.loading => const _Notice(
        icon: Icons.memory_outlined,
        title: 'Läser in modellen…',
        body: 'Det kan ta en stund första gången.',
        action: CircularProgressIndicator(),
      ),
      _Status.error => _Notice(
        icon: Icons.error_outline,
        title: 'Något gick fel',
        body: _error ?? '',
        action: FilledButton(onPressed: _check, child: const Text('Försök igen')),
      ),
      _Status.ready => _buildChat(context),
    };
  }

  Widget _buildChat(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Column(
      children: [
        Expanded(
          child: _messages.isEmpty
              ? const Center(child: Text('Ställ en fråga.'))
              : ListView.builder(
                  controller: _scroll,
                  padding: const EdgeInsets.all(12),
                  itemCount: _messages.length,
                  itemBuilder: (context, i) {
                    final m = _messages[i];
                    final waiting = !m.isUser && m.text.isEmpty;
                    return Align(
                      alignment: m.isUser
                          ? Alignment.centerRight
                          : Alignment.centerLeft,
                      child: Container(
                        margin: const EdgeInsets.symmetric(vertical: 4),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        constraints: BoxConstraints(
                          maxWidth: MediaQuery.sizeOf(context).width * 0.8,
                        ),
                        decoration: BoxDecoration(
                          color: m.isUser
                              ? colors.primaryContainer
                              : colors.surfaceContainerHighest,
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: waiting
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              )
                            : SelectableText(m.text),
                      ),
                    );
                  },
                ),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 4, 8, 8),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _input,
                    enabled: !_generating,
                    minLines: 1,
                    maxLines: 4,
                    textInputAction: TextInputAction.send,
                    onSubmitted: (_) => _send(),
                    decoration: const InputDecoration(
                      hintText: 'Meddelande',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                _generating
                    ? IconButton.filledTonal(
                        onPressed: _stop,
                        tooltip: 'Stoppa',
                        icon: const Icon(Icons.stop),
                      )
                    : IconButton.filled(
                        onPressed: _send,
                        tooltip: 'Skicka',
                        icon: const Icon(Icons.send),
                      ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// A centered icon, title, explanation and optional action.
class _Notice extends StatelessWidget {
  const _Notice({
    required this.icon,
    required this.title,
    required this.body,
    this.action,
  });

  final IconData icon;
  final String title;
  final String body;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 56, color: Theme.of(context).colorScheme.primary),
            const SizedBox(height: 16),
            Text(title, style: textTheme.titleLarge, textAlign: TextAlign.center),
            const SizedBox(height: 8),
            Text(body, style: textTheme.bodyMedium, textAlign: TextAlign.center),
            if (action != null) ...[const SizedBox(height: 24), action!],
          ],
        ),
      ),
    );
  }
}
