import 'package:flutter_test/flutter_test.dart';
import 'package:shelter/storage/storage.dart';

void main() {
  late ShelterDatabase db;
  setUp(() => db = ShelterDatabase.openInMemory());
  tearDown(() => db.close());

  test('commits and returns the result', () {
    final r = db.transaction(() {
      db.progress.markDone('a');
      return 7;
    });
    expect(r, 7);
    expect(db.progress.isDone('a'), isTrue);
  });

  test('rolls back and rethrows on error', () {
    db.progress.markDone('keep');
    expect(
      () => db.transaction(() {
        db.progress.clear();
        db.progress.markDone('x');
        throw StateError('boom');
      }),
      throwsStateError,
    );
    expect(db.progress.asMap().keys, ['keep']);
  });

  test('nested calls join the outer transaction', () {
    expect(
      () => db.transaction(() {
        db.transaction(() => db.progress.markDone('inner'));
        throw StateError('boom');
      }),
      throwsStateError,
    );
    expect(db.progress.isDone('inner'), isFalse);
  });

  test('usable again after a rollback', () {
    expect(() => db.transaction(() => throw StateError('x')), throwsStateError);
    db.transaction(() => db.progress.markDone('a'));
    expect(db.progress.isDone('a'), isTrue);
  });
}
