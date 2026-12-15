import 'package:flutter_test/flutter_test.dart';
import 'package:shelter/storage/storage.dart';

void main() {
  late ShelterDatabase db;
  setUp(() => db = ShelterDatabase.openInMemory());
  tearDown(() => db.close());

  test('MediaStore.update keeps id and createdAt', () {
    final a = db.media.add(filePath: '/a.png', kind: MediaKind.photo);
    expect(db.media.update(a.id, label: 'Ficklampa', stepId: 'x'), isTrue);
    final r = db.media.list().single;
    expect(r.id, a.id);
    expect(r.createdAt, a.createdAt);
    expect(r.label, 'Ficklampa');
    expect(r.stepId, 'x');
    expect(r.filePath, '/a.png');
    db.media.update(a.id);
    expect(db.media.list().single.stepId, isNull);
  });

  test('MediaStore.update returns false for a missing id', () {
    expect(db.media.update(99, label: 'x'), isFalse);
  });

  test('UserDocumentStore.update keeps id and createdAt', () {
    final d = db.documents.add(filePath: '/d.pdf', title: 'Gammal');
    expect(db.documents.update(d.id, title: 'Ny'), isTrue);
    final r = db.documents.list().single;
    expect(r.id, d.id);
    expect(r.createdAt, d.createdAt);
    expect(r.title, 'Ny');
    expect(db.documents.update(99, title: 'x'), isFalse);
  });
}
