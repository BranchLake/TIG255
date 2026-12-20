import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:shelter/storage/schema.dart' as schema;
import 'package:shelter/storage/storage.dart';
import 'package:sqlite3/sqlite3.dart';

void main() {
  late DateTime now;
  late ShelterDatabase db;

  setUp(() {
    now = DateTime.utc(2026, 12, 1, 12);
    db = ShelterDatabase.openInMemory(clock: () => now);
  });

  tearDown(() => db.close());

  String tempPath() {
    final dir = Directory.systemTemp.createTempSync('shelter_chat_test');
    addTearDown(() => dir.deleteSync(recursive: true));
    return '${dir.path}/${ShelterDatabase.fileName}';
  }

  ChatConversation conversation(String q, {String answer = '{}'}) {
    final c = db.chats.create(title: ChatStore.titleFrom(q));
    db.chats.addTurn(
      c.id,
      question: q,
      answerJson: answer,
      answerPreview: 'Svar på $q',
      thinkingLevel: 'snabb',
    );
    return db.chats.get(c.id)!;
  }

  test('a v1 database migrates to v2 and keeps its data', () {
    final path = tempPath();
    final raw = sqlite3.open(path);
    schema.migrations[0](raw);
    raw.userVersion = 1;
    raw.execute(
      'INSERT INTO profile (id, name, setup_completed, updated_at) '
      "VALUES (1, 'Källaren', 1, 0)",
    );
    raw.execute("INSERT INTO progress VALUES ('SR15:1', 5)");
    raw.close();

    final migrated = ShelterDatabase.openFile(path, clock: () => now);
    addTearDown(migrated.close);
    // Migrates all the way to the current version (2 added the chats).
    expect(migrated.schemaVersionOnDisk, schemaVersion);
    expect(schemaVersion, greaterThanOrEqualTo(2));
    expect(migrated.profile.read().name, 'Källaren');
    expect(migrated.profile.read().setupCompleted, isTrue);
    expect(migrated.progress.isDone('SR15:1'), isTrue);
    expect(migrated.chats.list(), isEmpty);
    final c = migrated.chats.create(title: 'Första');
    expect(migrated.chats.get(c.id)!.title, 'Första');
  });

  test('history survives a fresh app start on the same file', () {
    final path = tempPath();
    final first = ShelterDatabase.openFile(path, clock: () => now);
    final c = first.chats.create(title: 'Vad ska finnas?');
    first.chats.addTurn(
      c.id,
      question: 'Vad ska finnas?',
      answerJson: '{"status":"answered"}',
      answerPreview: 'Grundutrustning',
      ideaMode: true,
      thinkingLevel: 'grundlig',
      engine: 'online',
      photoPaths: const ['/a.png'],
    );
    first.chats.setPinned(c.id, true);
    first.close();

    final second = ShelterDatabase.openFile(path, clock: () => now);
    addTearDown(second.close);
    final restored = second.chats.latest()!;
    expect(restored.id, c.id);
    expect(restored.title, 'Vad ska finnas?');
    expect(restored.pinned, isTrue);
    expect(restored.turnCount, 1);
    expect(restored.preview, 'Grundutrustning');
    final t = second.chats.turns(c.id).single;
    expect(t.question, 'Vad ska finnas?');
    expect(t.answerJson, '{"status":"answered"}');
    expect(t.ideaMode, isTrue);
    expect(t.thinkingLevel, 'grundlig');
    expect(t.engine, 'online');
    expect(t.photoPaths, ['/a.png']);
  });

  test('pinned first, then newest first; latest ignores pins', () {
    final a = conversation('A');
    now = now.add(const Duration(minutes: 1));
    final b = conversation('B');
    now = now.add(const Duration(minutes: 1));
    final c = conversation('C');
    expect([for (final x in db.chats.list()) x.title], ['C', 'B', 'A']);

    db.chats.setPinned(a.id, true);
    expect([for (final x in db.chats.list()) x.title], ['A', 'C', 'B']);
    expect(db.chats.latest()!.id, c.id);

    // A new turn makes B the newest unpinned one.
    now = now.add(const Duration(minutes: 1));
    db.chats.addTurn(b.id,
        question: 'Mer', answerJson: '{}', thinkingLevel: 'snabb');
    expect([for (final x in db.chats.list()) x.title], ['A', 'B', 'C']);
    expect(db.chats.latest()!.id, b.id);

    db.chats.setPinned(a.id, false);
    expect([for (final x in db.chats.list()) x.title], ['B', 'C', 'A']);
  });

  test('rename trims and keeps the place in the list', () {
    final a = conversation('A');
    now = now.add(const Duration(minutes: 1));
    conversation('B');
    expect(db.chats.rename(a.id, '  Dörren  '), isTrue);
    expect(db.chats.get(a.id)!.title, 'Dörren');
    expect([for (final x in db.chats.list()) x.title], ['B', 'Dörren']);
    expect(db.chats.rename(999, 'X'), isFalse);
  });

  test('delete one removes its turns, and only them', () {
    final a = conversation('A');
    final b = conversation('B');
    db.chats.addTurn(a.id,
        question: 'Foto',
        answerJson: '{}',
        thinkingLevel: 'snabb',
        photoPaths: const ['/x.png']);
    expect(db.chats.photoPaths(a.id), ['/x.png']);
    expect(db.chats.delete(a.id), isTrue);
    expect(db.chats.get(a.id), isNull);
    expect(db.chats.turns(a.id), isEmpty);
    expect(db.chats.photoPaths(), isEmpty);
    expect(db.chats.turns(b.id), hasLength(1));
    expect(db.chats.delete(a.id), isFalse);
  });

  test('delete all empties the history and nothing else', () {
    db.profile.save(const ShelterProfile(name: 'Kvar'));
    conversation('A');
    conversation('B');
    db.chats.deleteAll();
    expect(db.chats.list(), isEmpty);
    expect(db.chats.latest(), isNull);
    expect(db.profile.read().name, 'Kvar');
  });

  test('titles and previews are short and on one line', () {
    expect(ChatStore.titleFrom('  Vad ska\nfinnas?  '), 'Vad ska finnas?');
    final long = ChatStore.titleFrom('ord ' * 40);
    expect(long.length, lessThanOrEqualTo(ChatStore.titleLength + 1));
    expect(long, endsWith('…'));
    expect(ChatStore.previewFrom('a\n\nb'), 'a b');
  });
}
