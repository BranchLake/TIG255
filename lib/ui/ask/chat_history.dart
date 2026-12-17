import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';

import '../../agent/agent_answer.dart';
import '../../language.dart';
import '../../storage/storage.dart';

/// A saved turn, read back for the chat.
class SavedTurn {
  const SavedTurn({
    required this.question,
    required this.answer,
    required this.ideaMode,
    required this.thinkingLevel,
    required this.photoPaths,
    this.engine,
  });

  final String question;
  final AgentAnswer answer;
  final bool ideaMode;

  /// `ThinkingLevel.name`.
  final String thinkingLevel;
  final String? engine;
  final List<String> photoPaths;
}

/// The Fråga chat history on the phone: the [ChatStore] plus the local
/// photo copies. Nothing leaves the device (README §8).
class ChatHistory {
  ChatHistory(this.store, {Future<Directory> Function()? photoDirectory})
    : _photoDirectory = photoDirectory ?? _defaultPhotoDirectory;

  final ChatStore store;
  final Future<Directory> Function() _photoDirectory;

  static Future<Directory> _defaultPhotoDirectory() async {
    final support = await getApplicationSupportDirectory();
    return Directory('${support.path}${Platform.pathSeparator}chat_photos');
  }

  List<ChatConversation> list() => store.list();

  ChatConversation? latest() => store.latest();

  ChatConversation? get(int id) => store.get(id);

  /// The turns of [conversationId]. Turns that can't be read are skipped.
  List<SavedTurn> turns(int conversationId) => [
    for (final t in store.turns(conversationId))
      if (_decode(t.answerJson) case final answer?)
        SavedTurn(
          question: t.question,
          answer: answer,
          ideaMode: t.ideaMode,
          thinkingLevel: t.thinkingLevel,
          engine: t.engine,
          photoPaths: t.photoPaths,
        ),
  ];

  static AgentAnswer? _decode(String json) {
    try {
      return AgentAnswer.fromJson(jsonDecode(json) as Map<String, Object?>);
    } catch (_) {
      return null;
    }
  }

  /// Saves an answered turn. Starts a conversation, titled from
  /// [question], when [conversationId] is null. Returns the conversation id.
  ///
  /// [photos] are already stripped of EXIF and GPS; they are copied into
  /// the app's own folder. If that fails, the turn is saved without them.
  Future<int> saveTurn({
    required int? conversationId,
    required String question,
    required AgentAnswer answer,
    required bool ideaMode,
    required String thinkingLevel,
    String? engine,
    List<Uint8List> photos = const [],
  }) async {
    final paths = photos.isEmpty ? const <String>[] : await _savePhotos(photos);
    final id =
        conversationId ??
        store.create(title: ChatStore.titleFrom(question)).id;
    store.addTurn(
      id,
      question: question,
      answerJson: jsonEncode(answer.toJson()),
      answerPreview: ChatStore.previewFrom(answer.chatText),
      ideaMode: ideaMode,
      thinkingLevel: thinkingLevel,
      engine: engine,
      photoPaths: paths,
    );
    return id;
  }

  Future<List<String>> _savePhotos(List<Uint8List> photos) async {
    try {
      final dir = await _photoDirectory();
      await dir.create(recursive: true);
      final stamp = DateTime.now().microsecondsSinceEpoch;
      return [
        for (var i = 0; i < photos.length; i++)
          (await File(
            '${dir.path}${Platform.pathSeparator}chat_${stamp}_$i.png',
          ).writeAsBytes(photos[i], flush: true)).path,
      ];
    } catch (e) {
      debugPrint('Could not keep the chat photos: $e');
      return const [];
    }
  }

  bool rename(int id, String title) => store.rename(id, title);

  bool setPinned(int id, bool pinned) => store.setPinned(id, pinned);

  /// Deletes [id] and its photo copies.
  bool delete(int id) {
    final paths = store.photoPaths(id);
    final deleted = store.delete(id);
    _deleteFiles(paths);
    return deleted;
  }

  /// Deletes every conversation and every photo copy.
  void deleteAll() {
    final paths = store.photoPaths();
    store.deleteAll();
    _deleteFiles(paths);
  }

  static void _deleteFiles(List<String> paths) {
    for (final p in paths) {
      try {
        File(p).deleteSync();
      } catch (_) {
        // Already gone.
      }
    }
  }
}

/// Makes the chat history available to the Fråga tab. Without it, Fråga
/// works as before but keeps nothing.
class ChatHistoryScope extends InheritedWidget {
  ChatHistoryScope({
    super.key,
    required ChatStore store,
    Future<Directory> Function()? photoDirectory,
    required super.child,
  }) : history = ChatHistory(store, photoDirectory: photoDirectory);

  /// With a ready [history], e.g. one with a test photo folder.
  const ChatHistoryScope.withHistory({
    super.key,
    required this.history,
    required super.child,
  });

  final ChatHistory history;

  static ChatHistory? maybeOf(BuildContext context) => context
      .dependOnInheritedWidgetOfExactType<ChatHistoryScope>()
      ?.history;

  @override
  bool updateShouldNotify(ChatHistoryScope oldWidget) =>
      history.store != oldWidget.history.store;
}

/// Date for the history list, in the app's language: "I dag 14:05",
/// "I går 09:30", "3 dec. 14:05" this year, else "3 dec. 2025"; in English
/// "Today 14:05", "Yesterday 09:30", "3 Dec 14:05", "3 Dec 2025".
String formatChatDate(DateTime time, {DateTime? now}) {
  final t = time.toLocal();
  final n = (now ?? DateTime.now()).toLocal();
  String two(int v) => v.toString().padLeft(2, '0');
  final clock = '${two(t.hour)}:${two(t.minute)}';
  final day = DateTime(t.year, t.month, t.day);
  final today = DateTime(n.year, n.month, n.day);
  final diff = today.difference(day).inDays;
  if (diff == 0) return '${tr('I dag', 'Today')} $clock';
  if (diff == 1) return '${tr('I går', 'Yesterday')} $clock';
  const sv = [
    'jan.', 'feb.', 'mars', 'apr.', 'maj', 'juni',
    'juli', 'aug.', 'sep.', 'okt.', 'nov.', 'dec.',
  ];
  const en = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];
  final date = '${t.day} ${(isEnglish ? en : sv)[t.month - 1]}';
  return t.year == n.year ? '$date $clock' : '$date ${t.year}';
}
