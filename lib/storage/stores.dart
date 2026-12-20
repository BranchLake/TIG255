import 'dart:convert';

import 'package:sqlite3/sqlite3.dart';

import 'models.dart';

/// Returns the current time. Injected so tests can control timestamps.
typedef Clock = DateTime Function();

/// Reads and writes the single shelter profile row.
class ProfileStore {
  ProfileStore(this._db, this._clock);

  final Database _db;
  final Clock _clock;

  /// The saved profile, or [ShelterProfile.empty] if nothing is saved yet.
  ShelterProfile read() {
    final rows = _db.select('SELECT * FROM profile WHERE id = 1');
    if (rows.isEmpty) return ShelterProfile.empty;
    final r = rows.first;
    return ShelterProfile(
      name: r['name'] as String?,
      places: r['places'] as int?,
      constructionYear: r['construction_year'] as int?,
      editionId: r['edition_id'] as String?,
      setupCompleted: (r['setup_completed'] as int) == 1,
      updatedAt: fromEpochMs(r['updated_at'] as int),
    );
  }

  /// Saves [profile] (insert or replace) and returns it with the new
  /// `updatedAt`. The incoming `updatedAt` is ignored.
  ShelterProfile save(ShelterProfile profile) {
    final now = _clock().toUtc();
    _db.execute(
      '''
      INSERT INTO profile (id, name, places, construction_year,
                           edition_id, setup_completed, updated_at)
      VALUES (1, ?, ?, ?, ?, ?, ?)
      ON CONFLICT (id) DO UPDATE SET
        name = excluded.name,
        places = excluded.places,
        construction_year = excluded.construction_year,
        edition_id = excluded.edition_id,
        setup_completed = excluded.setup_completed,
        updated_at = excluded.updated_at
      ''',
      [
        profile.name,
        profile.places,
        profile.constructionYear,
        profile.editionId,
        profile.setupCompleted ? 1 : 0,
        toEpochMs(now),
      ],
    );
    return read();
  }
}

/// Ticked library steps: step id -> doneAt (UTC).
///
/// Only library steps belong here. AI detail steps never count as
/// progress, so callers must not store them.
class ProgressStore {
  ProgressStore(this._db, this._clock);

  final Database _db;
  final Clock _clock;

  /// Ticks [stepId]. Sets doneAt to [at], or to now if [at] is null.
  /// Ticking an already ticked step overwrites its doneAt.
  void markDone(String stepId, {DateTime? at}) {
    _insert(stepId, at ?? _clock());
  }

  /// Unticks [stepId] by removing its row. Does nothing if not ticked.
  void markUndone(String stepId) {
    _db.execute('DELETE FROM progress WHERE step_id = ?', [stepId]);
  }

  /// True if [stepId] is ticked.
  bool isDone(String stepId) => _db
      .select('SELECT 1 FROM progress WHERE step_id = ?', [stepId])
      .isNotEmpty;

  /// All ticked steps, oldest first.
  List<ProgressEntry> all() {
    return _db
        .select('SELECT step_id, done_at FROM progress '
            'ORDER BY done_at, step_id')
        .map((r) => ProgressEntry(
              stepId: r['step_id'] as String,
              doneAt: fromEpochMs(r['done_at'] as int),
            ))
        .toList();
  }

  /// All ticked steps as a map from step id to doneAt (UTC).
  Map<String, DateTime> asMap() =>
      {for (final e in all()) e.stepId: e.doneAt};

  /// Removes all progress in one statement, e.g. when the user resets the
  /// guide.
  void clear() => _db.execute('DELETE FROM progress');

  /// Replaces all progress with [entries] in one transaction, e.g. when
  /// importing a QR handover. If a step id appears twice, the last wins.
  void replaceAll(Iterable<ProgressEntry> entries) {
    _db.execute('BEGIN');
    try {
      _db.execute('DELETE FROM progress');
      for (final e in entries) {
        _insert(e.stepId, e.doneAt);
      }
      _db.execute('COMMIT');
    } catch (_) {
      _db.execute('ROLLBACK');
      rethrow;
    }
  }

  void _insert(String stepId, DateTime doneAt) {
    if (stepId.isEmpty) {
      throw ArgumentError.value(stepId, 'stepId', 'must not be empty');
    }
    _db.execute(
      'INSERT OR REPLACE INTO progress (step_id, done_at) VALUES (?, ?)',
      [stepId, toEpochMs(doneAt)],
    );
  }
}

/// References to the user's reference photos and captured videos.
///
/// Deleting a reference does not delete the file on disk; the caller
/// owns the file.
class MediaStore {
  MediaStore(this._db, this._clock);

  final Database _db;
  final Clock _clock;

  /// Adds a reference and returns it with its new id. [source] marks
  /// where it came from (see [MediaRef.source]); null for the user's own.
  MediaRef add({
    required String filePath,
    required MediaKind kind,
    String? stepId,
    String? label,
    String? source,
  }) {
    final createdAt = _clock().toUtc();
    _db.execute(
      'INSERT INTO media_refs (file_path, kind, step_id, label, created_at, '
      'source) VALUES (?, ?, ?, ?, ?, ?)',
      [filePath, kind.dbValue, stepId, label, toEpochMs(createdAt), source],
    );
    return MediaRef(
      id: _db.lastInsertRowId,
      filePath: filePath,
      kind: kind,
      stepId: stepId,
      label: label,
      createdAt: fromEpochMs(toEpochMs(createdAt)),
      source: source,
    );
  }

  /// All references, oldest first. If [stepId] is given, only the
  /// references for that step.
  List<MediaRef> list({String? stepId}) => stepId == null
      ? _query('SELECT * FROM media_refs ORDER BY created_at, id')
      : _query(
          'SELECT * FROM media_refs WHERE step_id = ? '
          'ORDER BY created_at, id',
          [stepId]);

  /// References not linked to any step, oldest first.
  List<MediaRef> listUnassigned() => _query(
      'SELECT * FROM media_refs WHERE step_id IS NULL '
      'ORDER BY created_at, id');

  List<MediaRef> _query(String sql, [List<Object?> params = const []]) {
    return _db
        .select(sql, params)
        .map((r) => MediaRef(
              id: r['id'] as int,
              filePath: r['file_path'] as String,
              kind: MediaKind.fromDb(r['kind'] as String),
              stepId: r['step_id'] as String?,
              label: r['label'] as String?,
              createdAt: fromEpochMs(r['created_at'] as int),
              source: r['source'] as String?,
            ))
        .toList();
  }

  /// Changes the label and the linked step of reference [id] in place.
  /// The id, `createdAt` and `source` stay. Null clears the value. Returns false if
  /// it did not exist.
  bool update(int id, {String? label, String? stepId}) {
    _db.execute(
      'UPDATE media_refs SET label = ?, step_id = ? WHERE id = ?',
      [label, stepId, id],
    );
    return _db.updatedRows > 0;
  }

  /// Removes the reference with [id]. Returns false if it did not exist.
  bool delete(int id) {
    _db.execute('DELETE FROM media_refs WHERE id = ?', [id]);
    return _db.updatedRows > 0;
  }
}

/// The user's own documents. User content (data only), kept apart from
/// the checked library.
///
/// Deleting a document does not delete the file on disk; the caller
/// owns the file.
class UserDocumentStore {
  UserDocumentStore(this._db, this._clock);

  final Database _db;
  final Clock _clock;

  /// Adds a document and returns it with its new id.
  UserDocument add({required String filePath, required String title}) {
    final createdAt = _clock().toUtc();
    _db.execute(
      'INSERT INTO user_documents (file_path, title, created_at) '
      'VALUES (?, ?, ?)',
      [filePath, title, toEpochMs(createdAt)],
    );
    return UserDocument(
      id: _db.lastInsertRowId,
      filePath: filePath,
      title: title,
      createdAt: fromEpochMs(toEpochMs(createdAt)),
    );
  }

  /// All documents, oldest first.
  List<UserDocument> list() {
    return _db
        .select('SELECT * FROM user_documents ORDER BY created_at, id')
        .map((r) => UserDocument(
              id: r['id'] as int,
              filePath: r['file_path'] as String,
              title: r['title'] as String,
              createdAt: fromEpochMs(r['created_at'] as int),
            ))
        .toList();
  }

  /// Changes the title of document [id] in place. The id and `createdAt`
  /// stay. Returns false if it did not exist.
  bool update(int id, {required String title}) {
    _db.execute(
        'UPDATE user_documents SET title = ? WHERE id = ?', [title, id]);
    return _db.updatedRows > 0;
  }

  /// Removes the document with [id]. Returns false if it did not exist.
  bool delete(int id) {
    _db.execute('DELETE FROM user_documents WHERE id = ?', [id]);
    return _db.updatedRows > 0;
  }
}

/// The Fråga chat history: conversations and their turns. Everything
/// stays on the phone.
///
/// Deleting a conversation does not delete its photo files; read
/// [photoPaths] first and remove them, the caller owns the files.
class ChatStore {
  ChatStore(this._db, this._clock);

  final Database _db;
  final Clock _clock;

  /// Longest auto title, in characters (before the ellipsis).
  static const titleLength = 60;

  /// Longest preview, in characters (before the ellipsis).
  static const previewLength = 120;

  /// A title from the first question: whitespace collapsed, cut at a word
  /// boundary with "…" when longer than [titleLength].
  static String titleFrom(String question) => _shorten(question, titleLength);

  /// A one-line preview of [text], at most [previewLength] long.
  static String previewFrom(String text) => _shorten(text, previewLength);

  static String _shorten(String text, int max) {
    final flat = text.replaceAll(RegExp(r'\s+'), ' ').trim();
    if (flat.length <= max) return flat;
    var cut = flat.substring(0, max);
    final space = cut.lastIndexOf(' ');
    if (space > max ~/ 2) cut = cut.substring(0, space);
    return '${cut.trimRight()}…';
  }

  /// Starts a conversation and returns it.
  ChatConversation create({required String title}) {
    final now = toEpochMs(_clock());
    _db.execute(
      'INSERT INTO chat_conversations (title, pinned, created_at, updated_at) '
      'VALUES (?, 0, ?, ?)',
      [title.trim(), now, now],
    );
    return get(_db.lastInsertRowId)!;
  }

  static const _select = 'SELECT c.*, '
      '(SELECT COUNT(*) FROM chat_turns t WHERE t.conversation_id = c.id) '
      'AS turn_count, '
      "COALESCE((SELECT t.answer_preview FROM chat_turns t "
      "WHERE t.conversation_id = c.id ORDER BY t.id DESC LIMIT 1), '') "
      'AS preview '
      'FROM chat_conversations c';

  ChatConversation _conversation(Row r) => ChatConversation(
        id: r['id'] as int,
        title: r['title'] as String,
        pinned: (r['pinned'] as int) == 1,
        createdAt: fromEpochMs(r['created_at'] as int),
        updatedAt: fromEpochMs(r['updated_at'] as int),
        preview: r['preview'] as String,
        turnCount: r['turn_count'] as int,
      );

  /// The conversation with [id], or null.
  ChatConversation? get(int id) {
    final rows = _db.select('$_select WHERE c.id = ?', [id]);
    return rows.isEmpty ? null : _conversation(rows.first);
  }

  /// All conversations: pinned first, then the rest; newest first in each.
  List<ChatConversation> list() => _db
      .select('$_select ORDER BY c.pinned DESC, c.updated_at DESC, c.id DESC')
      .map(_conversation)
      .toList();

  /// The most recently used conversation (pinned or not), or null.
  ChatConversation? latest() {
    final rows =
        _db.select('$_select ORDER BY c.updated_at DESC, c.id DESC LIMIT 1');
    return rows.isEmpty ? null : _conversation(rows.first);
  }

  /// Adds a turn to [conversationId] and marks the conversation as used.
  ChatTurnRecord addTurn(
    int conversationId, {
    required String question,
    required String answerJson,
    String answerPreview = '',
    bool ideaMode = false,
    required String thinkingLevel,
    String? engine,
    List<String> photoPaths = const [],
  }) {
    final now = toEpochMs(_clock());
    _db.execute('BEGIN');
    try {
      _db.execute(
        'INSERT INTO chat_turns (conversation_id, question, answer_json, '
        'answer_preview, idea_mode, thinking_level, engine, photo_paths, '
        'created_at) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)',
        [
          conversationId,
          question,
          answerJson,
          answerPreview,
          ideaMode ? 1 : 0,
          thinkingLevel,
          engine,
          jsonEncode(photoPaths),
          now,
        ],
      );
      final id = _db.lastInsertRowId;
      _db.execute('UPDATE chat_conversations SET updated_at = ? WHERE id = ?',
          [now, conversationId]);
      _db.execute('COMMIT');
      return _turns('WHERE id = ?', [id]).single;
    } catch (_) {
      _db.execute('ROLLBACK');
      rethrow;
    }
  }

  /// The turns of [conversationId], oldest first.
  List<ChatTurnRecord> turns(int conversationId) =>
      _turns('WHERE conversation_id = ? ORDER BY id', [conversationId]);

  List<ChatTurnRecord> _turns(String where, List<Object?> params) => _db
      .select('SELECT * FROM chat_turns $where', params)
      .map((r) => ChatTurnRecord(
            id: r['id'] as int,
            conversationId: r['conversation_id'] as int,
            question: r['question'] as String,
            answerJson: r['answer_json'] as String,
            answerPreview: r['answer_preview'] as String,
            ideaMode: (r['idea_mode'] as int) == 1,
            thinkingLevel: r['thinking_level'] as String,
            engine: r['engine'] as String?,
            photoPaths: _paths(r['photo_paths'] as String),
            createdAt: fromEpochMs(r['created_at'] as int),
          ))
      .toList();

  static List<String> _paths(String json) =>
      [for (final p in jsonDecode(json) as List) p as String];

  /// Renames [id]. Returns false if it did not exist.
  bool rename(int id, String title) {
    _db.execute('UPDATE chat_conversations SET title = ? WHERE id = ?',
        [title.trim(), id]);
    return _db.updatedRows > 0;
  }

  /// Pins or unpins [id]. Does not change its place in time.
  bool setPinned(int id, bool pinned) {
    _db.execute('UPDATE chat_conversations SET pinned = ? WHERE id = ?',
        [pinned ? 1 : 0, id]);
    return _db.updatedRows > 0;
  }

  /// The photo files of [conversationId], or of all conversations when
  /// it is null.
  List<String> photoPaths([int? conversationId]) => [
        for (final r in conversationId == null
            ? _db.select('SELECT photo_paths FROM chat_turns')
            : _db.select(
                'SELECT photo_paths FROM chat_turns WHERE conversation_id = ?',
                [conversationId]))
          ..._paths(r['photo_paths'] as String),
      ];

  /// Deletes [id] and its turns. Returns false if it did not exist.
  bool delete(int id) {
    _db.execute('DELETE FROM chat_conversations WHERE id = ?', [id]);
    return _db.updatedRows > 0;
  }

  /// Deletes every conversation and turn.
  void deleteAll() => _db.execute('DELETE FROM chat_conversations');
}
