/// Plain data classes for the local storage layer.
///
/// All timestamps are UTC. In the database they are stored as epoch
/// milliseconds (INTEGER), see [toEpochMs] and [fromEpochMs].
library;

/// Converts [time] to UTC epoch milliseconds for storage.
int toEpochMs(DateTime time) => time.toUtc().millisecondsSinceEpoch;

/// Reads a stored epoch-milliseconds value back as a UTC [DateTime].
DateTime fromEpochMs(int ms) =>
    DateTime.fromMillisecondsSinceEpoch(ms, isUtc: true);

const Object _unset = Object();

/// The single shelter this phone is set up for (one shelter per phone).
class ShelterProfile {
  const ShelterProfile({
    this.name,
    this.places,
    this.constructionYear,
    this.editionId,
    this.setupCompleted = false,
    this.updatedAt,
  });

  /// The profile before anything has been saved.
  static const empty = ShelterProfile();

  /// "Namn eller adress": one free-text field for the shelter's name or
  /// address, as on the Figma screen "Om ert skyddsrum".
  final String? name;

  /// "Antal platser": number of places in the shelter.
  final int? places;

  /// "Byggår": construction year.
  final int? constructionYear;

  /// The library edition the guide follows, e.g. `SR15`.
  final String? editionId;

  /// True once the first-launch screen "Gör appen redo" is done.
  final bool setupCompleted;

  /// When the profile was last saved (UTC). Null if it was never saved.
  final DateTime? updatedAt;

  /// Returns a copy with the given fields replaced. Pass `null` to clear
  /// a nullable field.
  ShelterProfile copyWith({
    Object? name = _unset,
    Object? places = _unset,
    Object? constructionYear = _unset,
    Object? editionId = _unset,
    bool? setupCompleted,
  }) {
    return ShelterProfile(
      name: identical(name, _unset) ? this.name : name as String?,
      places: identical(places, _unset) ? this.places : places as int?,
      constructionYear: identical(constructionYear, _unset)
          ? this.constructionYear
          : constructionYear as int?,
      editionId:
          identical(editionId, _unset) ? this.editionId : editionId as String?,
      setupCompleted: setupCompleted ?? this.setupCompleted,
      updatedAt: updatedAt,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is ShelterProfile &&
      other.name == name &&
      other.places == places &&
      other.constructionYear == constructionYear &&
      other.editionId == editionId &&
      other.setupCompleted == setupCompleted &&
      other.updatedAt == updatedAt;

  @override
  int get hashCode => Object.hash(name, places, constructionYear,
      editionId, setupCompleted, updatedAt);

  @override
  String toString() => 'ShelterProfile(name: $name, places: $places, '
      'year: $constructionYear, edition: $editionId, '
      'setupCompleted: $setupCompleted, updatedAt: $updatedAt)';
}

/// One ticked library step. AI detail steps are never stored as progress.
class ProgressEntry {
  ProgressEntry({required this.stepId, required DateTime doneAt})
      : doneAt = doneAt.toUtc();

  /// Library step id, e.g. `SR15:7:41`.
  final String stepId;

  /// When the step was ticked (UTC).
  final DateTime doneAt;

  @override
  bool operator ==(Object other) =>
      other is ProgressEntry &&
      other.stepId == stepId &&
      other.doneAt == doneAt;

  @override
  int get hashCode => Object.hash(stepId, doneAt);

  @override
  String toString() => 'ProgressEntry($stepId, $doneAt)';
}

/// Kind of a user-captured media file.
enum MediaKind {
  photo,
  video;

  /// Value stored in the database.
  String get dbValue => name;

  static MediaKind fromDb(String value) => MediaKind.values.firstWhere(
        (k) => k.name == value,
        orElse: () => throw FormatException('Unknown media kind: $value'),
      );
}

/// A reference to a photo or video the user captured. The file itself
/// lives on disk; only the reference is stored in the database.
class MediaRef {
  MediaRef({
    required this.id,
    required this.filePath,
    required this.kind,
    this.stepId,
    this.label,
    required DateTime createdAt,
    this.source,
  }) : createdAt = createdAt.toUtc();

  /// [source] of a frame saved by the live scan.
  static const scanSource = 'scan';

  final int id;
  final String filePath;
  final MediaKind kind;

  /// Library step the media belongs to, if any.
  final String? stepId;
  final String? label;
  final DateTime createdAt;

  /// Where the media came from: null if the user added it by hand,
  /// [scanSource] if the live scan saved it.
  final String? source;

  /// True for a frame the live scan saved. Kamerakoll's own-photo matching
  /// leaves these out.
  bool get isScanPhoto => source == scanSource;

  @override
  bool operator ==(Object other) =>
      other is MediaRef &&
      other.id == id &&
      other.filePath == filePath &&
      other.kind == kind &&
      other.stepId == stepId &&
      other.label == label &&
      other.createdAt == createdAt &&
      other.source == source;

  @override
  int get hashCode =>
      Object.hash(id, filePath, kind, stepId, label, createdAt, source);

  @override
  String toString() => 'MediaRef($id, $kind, $filePath, step: $stepId, '
      'label: $label${source == null ? '' : ', source: $source'})';
}

/// A document the user added. User content: data only, never part of the
/// checked library.
class UserDocument {
  UserDocument({
    required this.id,
    required this.filePath,
    required this.title,
    required DateTime createdAt,
  }) : createdAt = createdAt.toUtc();

  final int id;
  final String filePath;
  final String title;
  final DateTime createdAt;

  @override
  bool operator ==(Object other) =>
      other is UserDocument &&
      other.id == id &&
      other.filePath == filePath &&
      other.title == title &&
      other.createdAt == createdAt;

  @override
  int get hashCode => Object.hash(id, filePath, title, createdAt);

  @override
  String toString() => 'UserDocument($id, $title, $filePath)';
}

/// One saved conversation from "Fråga källorna". Stays on the phone.
class ChatConversation {
  ChatConversation({
    required this.id,
    required this.title,
    this.pinned = false,
    required DateTime createdAt,
    required DateTime updatedAt,
    this.preview = '',
    this.turnCount = 0,
  })  : createdAt = createdAt.toUtc(),
        updatedAt = updatedAt.toUtc();

  final int id;

  /// From the first question, or set by the user ("Byt namn").
  final String title;

  /// "Fäst": shown at the top of the history list.
  final bool pinned;
  final DateTime createdAt;

  /// When the last turn was added (or the conversation was created).
  final DateTime updatedAt;

  /// Short plain text from the latest answer, for the history list.
  final String preview;
  final int turnCount;

  @override
  bool operator ==(Object other) =>
      other is ChatConversation &&
      other.id == id &&
      other.title == title &&
      other.pinned == pinned &&
      other.createdAt == createdAt &&
      other.updatedAt == updatedAt &&
      other.preview == preview &&
      other.turnCount == turnCount;

  @override
  int get hashCode => Object.hash(
      id, title, pinned, createdAt, updatedAt, preview, turnCount);

  @override
  String toString() =>
      'ChatConversation($id, $title, pinned: $pinned, turns: $turnCount)';
}

/// One question and its answer in a [ChatConversation]. Error turns are
/// not saved.
class ChatTurnRecord {
  ChatTurnRecord({
    required this.id,
    required this.conversationId,
    required this.question,
    required this.answerJson,
    this.answerPreview = '',
    this.ideaMode = false,
    required this.thinkingLevel,
    this.engine,
    this.photoPaths = const [],
    required DateTime createdAt,
  }) : createdAt = createdAt.toUtc();

  final int id;
  final int conversationId;
  final String question;

  /// The structured answer as JSON (`AgentAnswer.toJson`). The storage
  /// layer does not read it.
  final String answerJson;
  final String answerPreview;
  final bool ideaMode;

  /// `ThinkingLevel.name`, e.g. `snabb`.
  final String thinkingLevel;

  /// Which AI answered, e.g. `online` or `onDevice`, or null.
  final String? engine;

  /// Local copies of the attached photos (metadata already stripped).
  /// The files may have been removed since.
  final List<String> photoPaths;
  final DateTime createdAt;

  @override
  String toString() => 'ChatTurnRecord($id, conversation: $conversationId, '
      '$question)';
}
