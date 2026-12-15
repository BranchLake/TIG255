import '../guide/step_list.dart';
import '../storage/storage.dart';
import 'handover_codec.dart';
import 'handover_errors.dart';

/// What a scanned handover code would do on this phone. Show it before
/// [HandoverService.apply].
class HandoverPreview {
  HandoverPreview._({
    required this.payload,
    required List<ProgressEntry> entries,
    required this.libraryVersionDiffers,
    required this.editionDiffers,
    required List<String> unknownStepIds,
    required this.addedCount,
    required this.changedCount,
    required this.lostCount,
  }) : entries = List.unmodifiable(entries),
       unknownStepIds = List.unmodifiable(unknownStepIds);

  /// The decoded code, as sent.
  final HandoverPayload payload;

  /// The sender's library version.
  String get libraryVersion => payload.libraryVersion;

  /// The sender's edition id, or null.
  String? get editionId => payload.editionId;

  /// The sender's construction year, or null.
  int? get constructionYear => payload.constructionYear;

  /// The progress this phone will have after [HandoverService.apply]: the
  /// sender's done steps that are in this phone's step list.
  final List<ProgressEntry> entries;

  /// Number of done steps that will be taken over ([entries]).
  int get doneCount => entries.length;

  /// True when the sender's library version differs from this phone's.
  /// Warn, but importing is still allowed.
  final bool libraryVersionDiffers;

  /// True when the code has an edition that differs from this phone's step
  /// list. Warn: the steps may not match. Importing is still allowed.
  final bool editionDiffers;

  /// Step ids in the code that this phone's step list does not have. They
  /// are dropped.
  final List<String> unknownStepIds;

  /// Number of dropped step ids.
  int get unknownStepCount => unknownStepIds.length;

  /// Steps done in the code but not on this phone.
  final int addedCount;

  /// Steps done on both phones, with a different doneAt (compared in whole
  /// seconds). This phone's time is replaced.
  final int changedCount;

  /// Steps done on this phone but not in the code. They become not done.
  final int lostCount;

  /// True when applying would change or remove any of this phone's
  /// progress.
  bool get overwritesProgress => changedCount > 0 || lostCount > 0;
}

/// Builds, previews and applies QR handovers (Issue #11).
///
/// Only steps in [stepList] are handed over or taken in: never AI detail
/// steps, notes or other ids found in the database or in a code.
class HandoverService {
  HandoverService({
    required this.database,
    required this.stepList,
    required this.libraryVersion,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  final ShelterDatabase database;
  final StepList stepList;

  /// This phone's library version (`library_version` in
  /// `assets/library/manifest.json`).
  final String libraryVersion;

  final DateTime Function() _clock;

  /// This phone's state as a payload: the profile's edition and year, and
  /// the done steps that are in [stepList], in guide order.
  HandoverPayload currentPayload() {
    final profile = database.profile.read();
    final done = database.progress.asMap();
    return HandoverPayload(
      libraryVersion: libraryVersion,
      editionId: profile.editionId,
      constructionYear: profile.constructionYear,
      steps: [
        for (final step in stepList.steps)
          if (done[step.id] case final doneAt?)
            ProgressEntry(stepId: step.id, doneAt: doneAt),
      ],
    );
  }

  /// The string to show as a QR code.
  String buildCode() =>
      HandoverCodec.encode(currentPayload(), now: _clock());

  /// Decodes [scanned] and compares it with this phone's state. Writes
  /// nothing. Throws [HandoverException] if the code can't be used.
  HandoverPreview preview(String scanned) =>
      previewPayload(HandoverCodec.decode(scanned, now: _clock()));

  /// Compares an already decoded [payload] with this phone's state.
  HandoverPreview previewPayload(HandoverPayload payload) {
    final known = <ProgressEntry>[];
    final unknown = <String>[];
    for (final e in payload.steps) {
      if (stepList.step(e.stepId) != null) {
        known.add(e);
      } else {
        unknown.add(e.stepId);
      }
    }

    final mine = {
      for (final MapEntry(:key, :value) in database.progress.asMap().entries)
        if (stepList.step(key) != null) key: value,
    };
    final incoming = {for (final e in known) e.stepId: e.doneAt};
    var added = 0;
    var changed = 0;
    for (final MapEntry(:key, :value) in incoming.entries) {
      final old = mine[key];
      if (old == null) {
        added++;
      } else if (_seconds(old) != _seconds(value)) {
        changed++;
      }
    }
    final lost = mine.keys.where((id) => !incoming.containsKey(id)).length;

    return HandoverPreview._(
      payload: payload,
      entries: known,
      libraryVersionDiffers: payload.libraryVersion != libraryVersion,
      editionDiffers:
          payload.editionId != null && payload.editionId != stepList.edition,
      unknownStepIds: unknown,
      addedCount: added,
      changedCount: changed,
      lostCount: lost,
    );
  }

  /// Makes this phone's progress equal to [preview.entries] and takes over
  /// the sender's construction year and edition when the code has them.
  /// Name, places and setup state are kept. Returns the saved profile.
  ///
  /// All or nothing: progress and profile are written in one database
  /// transaction, so if anything fails, this phone is left unchanged.
  ShelterProfile apply(HandoverPreview preview) {
    return database.transaction(() {
      database.progress.clear();
      for (final e in preview.entries) {
        database.progress.markDone(e.stepId, at: e.doneAt);
      }
      final year = preview.constructionYear;
      final edition = preview.editionId;
      final profile = database.profile.read();
      if (year == null && edition == null) return profile;
      return database.profile.save(
        profile.copyWith(
          constructionYear: year ?? profile.constructionYear,
          editionId: edition ?? profile.editionId,
        ),
      );
    });
  }

  static int _seconds(DateTime t) => t.millisecondsSinceEpoch ~/ 1000;
}
