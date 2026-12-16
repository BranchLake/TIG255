import 'package:material_ui/material_ui.dart';

import '../../storage/storage.dart';
import '../widgets/empty_state.dart';
import '../widgets/shelter_app_bar.dart';
import 'chat_history.dart';

/// "Historik": the saved Fråga conversations on this phone. Pinned ones
/// ("Fästa") first, then the rest, newest first. Tapping one pops the
/// page with its id, so Fråga opens it.
class ChatHistoryPage extends StatefulWidget {
  const ChatHistoryPage({
    super.key,
    required this.history,
    this.currentId,
    this.now,
  });

  final ChatHistory history;

  /// The conversation open in Fråga, marked in the list.
  final int? currentId;

  /// "Now" for the dates. For tests and screenshots.
  final DateTime Function()? now;

  static const title = 'Historik';
  static const pinnedHeading = 'Fästa';
  static const otherHeading = 'Tidigare';
  static const emptyTitle = 'Ingen historik ännu';
  static const emptyMessage =
      'Dina frågor och svar sparas här, bara på telefonen. Ställ en fråga '
      'under Fråga så visas konversationen här.';
  static const pin = 'Fäst';
  static const unpin = 'Lossa';
  static const rename = 'Byt namn';
  static const delete = 'Radera';
  static const deleteAll = 'Radera all historik';
  static const menuTooltip = 'Fler val';
  static const cancel = 'Avbryt';
  static const save = 'Spara';
  static const renameLabel = 'Namn på konversationen';
  static const deleteTitle = 'Radera konversationen?';
  static const deleteAllTitle = 'Radera all historik?';
  static const deleteAllMessage =
      'Alla sparade konversationer och deras foton tas bort från telefonen. '
      'Det går inte att ångra.';
  static const deleted = 'Konversationen är raderad.';
  static const allDeleted = 'All historik är raderad.';
  static const failed = 'Det gick inte att spara ändringen.';

  static String deleteMessage(String title) =>
      '”$title” och dess foton tas bort från telefonen. Det går inte att '
      'ångra.';

  @override
  State<ChatHistoryPage> createState() => _ChatHistoryPageState();
}

enum _Action { pin, rename, delete }

class _ChatHistoryPageState extends State<ChatHistoryPage> {
  late List<ChatConversation> _items = _load();

  List<ChatConversation> _load() {
    try {
      return widget.history.list();
    } catch (e) {
      debugPrint('Could not read the chat history: $e');
      return const [];
    }
  }

  void _reload() => setState(() => _items = _load());

  void _say(String text) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  /// Runs a store change; reports failures instead of throwing.
  bool _change(bool Function() body) {
    try {
      body();
      return true;
    } catch (e) {
      debugPrint('Chat history change failed: $e');
      _say(ChatHistoryPage.failed);
      return false;
    } finally {
      _reload();
    }
  }

  Future<void> _act(ChatConversation c, _Action action) async {
    switch (action) {
      case _Action.pin:
        _change(() => widget.history.setPinned(c.id, !c.pinned));
      case _Action.rename:
        final name = await showDialog<String>(
          context: context,
          builder: (_) => _RenameDialog(initial: c.title),
        );
        if (name == null || name.trim().isEmpty || !mounted) return;
        _change(() => widget.history.rename(c.id, name));
      case _Action.delete:
        final ok = await _confirm(
          ChatHistoryPage.deleteTitle,
          ChatHistoryPage.deleteMessage(c.title),
        );
        if (!ok || !mounted) return;
        if (_change(() => widget.history.delete(c.id))) {
          _say(ChatHistoryPage.deleted);
        }
    }
  }

  Future<void> _deleteAll() async {
    final ok = await _confirm(
      ChatHistoryPage.deleteAllTitle,
      ChatHistoryPage.deleteAllMessage,
    );
    if (!ok || !mounted) return;
    if (_change(() {
      widget.history.deleteAll();
      return true;
    })) {
      _say(ChatHistoryPage.allDeleted);
    }
  }

  Future<bool> _confirm(String title, String message) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text(ChatHistoryPage.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text(ChatHistoryPage.delete),
          ),
        ],
      ),
    );
    return ok ?? false;
  }

  Future<void> _sheet(ChatConversation c) async {
    final action = await showModalBottomSheet<_Action>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final a in _Action.values)
              ListTile(
                leading: Icon(_icon(a, c)),
                title: Text(_label(a, c)),
                onTap: () => Navigator.pop(context, a),
              ),
          ],
        ),
      ),
    );
    if (action != null && mounted) await _act(c, action);
  }

  static String _label(_Action a, ChatConversation c) => switch (a) {
    _Action.pin => c.pinned ? ChatHistoryPage.unpin : ChatHistoryPage.pin,
    _Action.rename => ChatHistoryPage.rename,
    _Action.delete => ChatHistoryPage.delete,
  };

  static IconData _icon(_Action a, ChatConversation c) => switch (a) {
    _Action.pin => c.pinned ? Icons.push_pin : Icons.push_pin_outlined,
    _Action.rename => Icons.edit_outlined,
    _Action.delete => Icons.delete_outline,
  };

  @override
  Widget build(BuildContext context) {
    final pinned = [for (final c in _items) if (c.pinned) c];
    final other = [for (final c in _items) if (!c.pinned) c];
    return Scaffold(
      appBar: const ShelterAppBar(
        title: ChatHistoryPage.title,
        showSymbol: false,
      ),
      body: _items.isEmpty
          ? ListView(
              padding: const EdgeInsets.all(16),
              children: const [
                SizedBox(height: 32),
                EmptyState(
                  icon: Icons.history,
                  title: ChatHistoryPage.emptyTitle,
                  message: ChatHistoryPage.emptyMessage,
                ),
              ],
            )
          : ListView(
              key: const ValueKey('chat-history-list'),
              padding: const EdgeInsets.symmetric(vertical: 8),
              children: [
                if (pinned.isNotEmpty) ...[
                  const _Heading(ChatHistoryPage.pinnedHeading),
                  for (final c in pinned) _tile(c),
                  if (other.isNotEmpty)
                    const _Heading(ChatHistoryPage.otherHeading),
                ],
                for (final c in other) _tile(c),
                const Divider(height: 32),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                  child: Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: OutlinedButton.icon(
                      key: const ValueKey('chat-history-delete-all'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Theme.of(context).colorScheme.error,
                        minimumSize: const Size(48, 48),
                      ),
                      onPressed: _deleteAll,
                      icon: const Icon(Icons.delete_sweep_outlined),
                      label: const Text(ChatHistoryPage.deleteAll),
                    ),
                  ),
                ),
              ],
            ),
    );
  }

  Widget _tile(ChatConversation c) {
    final theme = Theme.of(context);
    final date = formatChatDate(c.updatedAt, now: widget.now?.call());
    final subtitle = c.preview.isEmpty ? date : '$date · ${c.preview}';
    return Semantics(
      key: ValueKey('chat-history-${c.id}'),
      label: c.pinned ? 'Fäst konversation' : 'Konversation',
      child: ListTile(
        minVerticalPadding: 8,
        selected: c.id == widget.currentId,
        leading: Icon(
          c.pinned ? Icons.push_pin : Icons.chat_bubble_outline,
          color: c.pinned ? theme.colorScheme.primary : null,
        ),
        title: Text(c.title, maxLines: 2, overflow: TextOverflow.ellipsis),
        subtitle: Text(
          subtitle,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
        onTap: () => Navigator.pop(context, c.id),
        onLongPress: () => _sheet(c),
        trailing: PopupMenuButton<_Action>(
          tooltip: ChatHistoryPage.menuTooltip,
          onSelected: (a) => _act(c, a),
          itemBuilder: (_) => [
            for (final a in _Action.values)
              PopupMenuItem(
                value: a,
                child: ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(_icon(a, c)),
                  title: Text(_label(a, c)),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _Heading extends StatelessWidget {
  const _Heading(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
      child: Semantics(
        header: true,
        child: Text(
          text,
          style: theme.textTheme.titleSmall?.copyWith(
            color: theme.colorScheme.primary,
          ),
        ),
      ),
    );
  }
}

class _RenameDialog extends StatefulWidget {
  const _RenameDialog({required this.initial});

  final String initial;

  @override
  State<_RenameDialog> createState() => _RenameDialogState();
}

class _RenameDialogState extends State<_RenameDialog> {
  late final _text = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text(ChatHistoryPage.rename),
      content: TextField(
        key: const ValueKey('chat-rename-field'),
        controller: _text,
        autofocus: true,
        maxLength: 80,
        decoration: const InputDecoration(
          labelText: ChatHistoryPage.renameLabel,
        ),
        onSubmitted: (v) => Navigator.pop(context, v),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text(ChatHistoryPage.cancel),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, _text.text),
          child: const Text(ChatHistoryPage.save),
        ),
      ],
    );
  }
}
