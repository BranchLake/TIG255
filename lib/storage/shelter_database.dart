import 'dart:io';

import 'package:path_provider/path_provider.dart';
import 'package:sqlite3/sqlite3.dart';

import 'schema.dart';
import 'stores.dart';

/// The app's local SQLite database: profile, progress, media refs,
/// user documents and the Fråga chat history. One shelter per phone, nothing leaves the device.
///
/// Uses `package:sqlite3`, which bundles its own SQLite (with FTS5) through
/// build hooks, on Android as well as on the host in `flutter test`.
///
/// The API is synchronous. The data is small, so calls are fast enough to
/// run on the UI isolate.
class ShelterDatabase {
  ShelterDatabase._(this._db, Clock clock)
      : profile = ProfileStore(_db, clock),
        progress = ProgressStore(_db, clock),
        media = MediaStore(_db, clock),
        documents = UserDocumentStore(_db, clock),
        chats = ChatStore(_db, clock);

  /// File name inside the app support directory.
  static const fileName = 'shelter.db';

  final Database _db;

  final ProfileStore profile;
  final ProgressStore progress;
  final MediaStore media;
  final UserDocumentStore documents;

  /// The Fråga chat history.
  final ChatStore chats;

  /// Opens (or creates) the database at [path] and migrates it.
  factory ShelterDatabase.openFile(String path, {Clock? clock}) =>
      _init(sqlite3.open(path), clock);

  /// Opens a fresh database in memory. For tests.
  factory ShelterDatabase.openInMemory({Clock? clock}) =>
      _init(sqlite3.openInMemory(), clock);

  /// Opens the app's database file in the application support directory.
  static Future<ShelterDatabase> openDefault({Clock? clock}) async {
    final dir = await getApplicationSupportDirectory();
    await dir.create(recursive: true);
    return ShelterDatabase.openFile(
      '${dir.path}${Platform.pathSeparator}$fileName',
      clock: clock,
    );
  }

  static ShelterDatabase _init(Database db, Clock? clock) {
    try {
      db.execute('PRAGMA foreign_keys = ON');
      // Wait up to 5 s for a lock held by another connection (e.g. a later
      // background isolate) instead of failing at once with SQLITE_BUSY.
      db.execute('PRAGMA busy_timeout = 5000');
      // The bundled SQLite is built without HAVE_USLEEP, so its own busy
      // handler sleeps in whole seconds and, on the Linux CI runner, gave up
      // after ~60 ms. Install our own handler (it replaces the pragma's
      // handler) that sleeps in short steps and retries for the same 5 s.
      db.busyHandler = _waitForLock;
      migrate(db);
    } catch (_) {
      db.close();
      rethrow;
    }
    return ShelterDatabase._(db, clock ?? DateTime.now);
  }

  static const _busyLimit = Duration(milliseconds: 5000);
  static const _busyStep = Duration(milliseconds: 10);

  /// Called by SQLite while another connection holds a lock. Returning true
  /// makes SQLite retry; [count] is the number of earlier retries.
  static bool _waitForLock(int count) {
    if (_busyStep * count >= _busyLimit) return false;
    sleep(_busyStep);
    return true;
  }

  /// The schema version of the open database.
  int get schemaVersionOnDisk => _db.userVersion;

  /// Runs [body] as one all-or-nothing transaction (BEGIN IMMEDIATE). It
  /// commits when [body] returns and rolls back when it throws, then
  /// rethrows. Nested calls just run [body] in the outer transaction.
  ///
  /// Do not call store methods that start their own transaction inside
  /// [body] (for example `progress.replaceAll`).
  T transaction<T>(T Function() body) {
    if (_inTransaction) return body();
    _db.execute('BEGIN IMMEDIATE');
    _inTransaction = true;
    try {
      final result = body();
      _db.execute('COMMIT');
      return result;
    } catch (_) {
      try {
        _db.execute('ROLLBACK');
      } catch (_) {
        // Keep the original error.
      }
      rethrow;
    } finally {
      _inTransaction = false;
    }
  }

  bool _inTransaction = false;

  /// Closes the database. The object must not be used afterwards.
  void close() => _db.close();
}
