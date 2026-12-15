import 'package:flutter_test/flutter_test.dart';
import 'package:shelter/handover/handover.dart';
import 'package:shelter/storage/storage.dart';

import 'handover_fixtures.dart';

void main() {
  final now = DateTime.utc(2026, 12, 14, 12);

  HandoverService service(ShelterDatabase db, {String? library}) =>
      HandoverService(
        database: db,
        stepList: loadSr15(),
        libraryVersion: library ?? bundledLibraryVersion(),
        clock: () => now,
      );

  ShelterDatabase mem() {
    final db = ShelterDatabase.openInMemory(clock: () => now);
    addTearDown(db.close);
    return db;
  }

  test('preview flags an edition that differs from the step list', () {
    final code = HandoverCodec.encode(
      HandoverPayload(
        libraryVersion: bundledLibraryVersion(),
        editionId: 'SR99',
        steps: const [],
      ),
      now: now,
    );
    final preview = service(mem()).preview(code);
    expect(preview.editionDiffers, isTrue);
  });

  test('same edition, or none, is not flagged', () {
    for (final edition in ['SR15', null]) {
      final code = HandoverCodec.encode(
        HandoverPayload(
          libraryVersion: bundledLibraryVersion(),
          editionId: edition,
          steps: const [],
        ),
        now: now,
      );
      expect(service(mem()).preview(code).editionDiffers, isFalse);
    }
  });

  test('encode clamps a doneAt before 1970', () {
    final step = loadSr15().steps.first.id;
    final code = HandoverCodec.encode(
      HandoverPayload(
        libraryVersion: '1',
        steps: [ProgressEntry(stepId: step, doneAt: DateTime.utc(1960))],
      ),
      now: now,
    );
    final back = HandoverCodec.decode(code, now: now);
    expect(back.steps.single.doneAt, DateTime.utc(1970));
  });

  test('encode clamps a sender clock far ahead to the sender now', () {
    final step = loadSr15().steps.first.id;
    final code = HandoverCodec.encode(
      HandoverPayload(
        libraryVersion: '1',
        steps: [
          ProgressEntry(stepId: step, doneAt: now.add(const Duration(days: 9))),
        ],
      ),
      now: now,
    );
    final back = HandoverCodec.decode(code, now: now);
    expect(back.steps.single.doneAt, now);
  });

  test('encode leaves out a construction year decode would refuse', () {
    for (final year in [1500, 2999]) {
      final code = HandoverCodec.encode(
        HandoverPayload(
          libraryVersion: '1',
          constructionYear: year,
          steps: const [],
        ),
        now: now,
      );
      expect(HandoverCodec.decode(code, now: now).constructionYear, isNull);
    }
  });
}
