import 'package:sqlite3/sqlite3.dart';

/// Current schema version, stored in SQLite's `PRAGMA user_version`.
const int schemaVersion = 3;

/// Migration steps. `migrations[i]` upgrades a database from version `i`
/// to version `i + 1`. To change the schema, append a step and bump
/// [schemaVersion]; never edit a step that has shipped.
final List<void Function(Database db)> migrations = [
  _createV1,
  _addChatHistoryV2,
  _addMediaSourceV3,
];

/// Brings [db] up to [schemaVersion] inside one transaction.
///
/// Throws a [StateError] if the file was written by a newer app version.
void migrate(Database db) {
  assert(migrations.length == schemaVersion);
  final current = db.userVersion;
  if (current > schemaVersion) {
    throw StateError(
        'Database schema version $current is newer than supported '
        'version $schemaVersion.');
  }
  if (current == schemaVersion) return;

  db.execute('BEGIN');
  try {
    for (var v = current; v < schemaVersion; v++) {
      migrations[v](db);
    }
    db.userVersion = schemaVersion;
    db.execute('COMMIT');
  } catch (_) {
    db.execute('ROLLBACK');
    rethrow;
  }
}

void _createV1(Database db) {
  db.execute('''
    CREATE TABLE profile (
      id INTEGER PRIMARY KEY CHECK (id = 1),
      name TEXT,
      places INTEGER CHECK (places IS NULL OR places >= 0),
      construction_year INTEGER,
      edition_id TEXT,
      setup_completed INTEGER NOT NULL DEFAULT 0
        CHECK (setup_completed IN (0, 1)),
      updated_at INTEGER NOT NULL
    ) STRICT;
  ''');
  db.execute('''
    CREATE TABLE progress (
      step_id TEXT NOT NULL PRIMARY KEY,
      done_at INTEGER NOT NULL
    ) STRICT;
  ''');
  db.execute('''
    CREATE TABLE media_refs (
      id INTEGER PRIMARY KEY,
      file_path TEXT NOT NULL,
      kind TEXT NOT NULL CHECK (kind IN ('photo', 'video')),
      step_id TEXT,
      label TEXT,
      created_at INTEGER NOT NULL
    ) STRICT;
  ''');
  db.execute('CREATE INDEX media_refs_step_id ON media_refs (step_id);');
  db.execute('''
    CREATE TABLE user_documents (
      id INTEGER PRIMARY KEY,
      file_path TEXT NOT NULL,
      title TEXT NOT NULL,
      created_at INTEGER NOT NULL
    ) STRICT;
  ''');
}

/// v2: the Fråga chat history. Everything stays on the phone.
void _addChatHistoryV2(Database db) {
  db.execute('''
    CREATE TABLE chat_conversations (
      id INTEGER PRIMARY KEY,
      title TEXT NOT NULL,
      pinned INTEGER NOT NULL DEFAULT 0 CHECK (pinned IN (0, 1)),
      created_at INTEGER NOT NULL,
      updated_at INTEGER NOT NULL
    ) STRICT;
  ''');
  db.execute('''
    CREATE TABLE chat_turns (
      id INTEGER PRIMARY KEY,
      conversation_id INTEGER NOT NULL
        REFERENCES chat_conversations (id) ON DELETE CASCADE,
      question TEXT NOT NULL,
      answer_json TEXT NOT NULL,
      answer_preview TEXT NOT NULL DEFAULT '',
      idea_mode INTEGER NOT NULL DEFAULT 0 CHECK (idea_mode IN (0, 1)),
      thinking_level TEXT NOT NULL,
      engine TEXT,
      photo_paths TEXT NOT NULL DEFAULT '[]',
      created_at INTEGER NOT NULL
    ) STRICT;
  ''');
  db.execute(
      'CREATE INDEX chat_turns_conversation ON chat_turns (conversation_id, id);');
}

/// v3: where a photo came from. NULL for photos the user added by hand
/// (all rows from before v3), `scan` for frames saved by the live scan.
void _addMediaSourceV3(Database db) {
  db.execute('ALTER TABLE media_refs ADD COLUMN source TEXT;');
}
