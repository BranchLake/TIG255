import 'package:flutter_test/flutter_test.dart';
import 'package:shelter/handover/handover.dart';
import 'package:shelter/storage/storage.dart';

import 'handover_fixtures.dart';

void main() {
  test('a failing profile save leaves progress and profile unchanged', () {
    final now = DateTime.utc(2026, 12, 14, 12);
    var failSave = false;
    // Only profile.save reads the clock here (markDone is given `at`).
    final db = ShelterDatabase.openInMemory(clock: () {
      if (failSave) throw StateError('disk full');
      return now;
    });
    addTearDown(db.close);
    final steps = loadSr15();
    final service = HandoverService(
      database: db,
      stepList: steps,
      libraryVersion: bundledLibraryVersion(),
      clock: () => now,
    );
    final first = steps.steps[0].id;
    final second = steps.steps[1].id;
    db.progress.markDone(first, at: now);
    final before = db.profile.save(
      db.profile.read().copyWith(constructionYear: 1960),
    );

    final preview = service.preview(HandoverCodec.encode(
      HandoverPayload(
        libraryVersion: bundledLibraryVersion(),
        constructionYear: 1985,
        steps: [ProgressEntry(stepId: second, doneAt: now)],
      ),
      now: now,
    ));

    failSave = true;
    expect(() => service.apply(preview), throwsStateError);
    failSave = false;

    expect(db.progress.asMap().keys, [first]);
    expect(db.profile.read().constructionYear, 1960);
    expect(db.profile.read().updatedAt, before.updatedAt);
  });
}
