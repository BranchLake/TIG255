import 'dart:convert';

import '../language.dart';

import 'package:flutter/services.dart' show AssetBundle;

/// The fixed, versioned step list for one edition (README §2 and §3).
///
/// Data only: phases → steps, each step linked to its source sections in
/// the bundled library. The list is the source of truth for the guide;
/// only these steps count as progress and go into the QR code (Issue #11),
/// so step ids must never change meaning once released.
///
/// [StepList.fromJson] checks the structure (types, unique ids, phase
/// references, `dependsOn` references, no cycles) and throws a
/// [FormatException] on bad input. Whether every source id exists in the
/// library is checked by the tests in `test/guide/`, against
/// `assets/library/library.sqlite`.
class StepList {
  StepList._({
    required this.edition,
    required this.version,
    required this.libraryVersion,
    required List<GuidePhase> phases,
    required List<GuideStep> steps,
    required List<GuideNote> notes,
  }) : phases = List.unmodifiable(phases),
       steps = List.unmodifiable(steps),
       notes = List.unmodifiable(notes),
       _stepsById = {for (final s in steps) s.id: s};

  /// The bundled step list for edition SR 15.
  static const sr15AssetPath = 'assets/guide/steps_sr15.json';

  /// Edition id, e.g. `SR15` (same id as in the library's `editions`).
  final String edition;

  /// Version of this step list. Bump it whenever a step is added, removed
  /// or changed.
  final int version;

  /// The library version the step list was checked against.
  final String libraryVersion;

  /// Phases sorted by [GuidePhase.order].
  final List<GuidePhase> phases;

  /// All steps in guide order: by phase order, then step order.
  final List<GuideStep> steps;

  /// Notes that are not steps (no checkmark), in file order.
  final List<GuideNote> notes;

  final Map<String, GuideStep> _stepsById;

  /// The step with [id], or null.
  GuideStep? step(String id) => _stepsById[id];

  /// The steps of [phaseId], sorted by order.
  List<GuideStep> stepsIn(String phaseId) =>
      steps.where((s) => s.phaseId == phaseId).toList(growable: false);

  /// Notes shown with [phaseId]; pass null for the notes that belong to the
  /// whole guide.
  List<GuideNote> notesFor(String? phaseId) =>
      notes.where((n) => n.phaseId == phaseId).toList(growable: false);

  /// Loads and parses the step list from [bundle] (e.g. `rootBundle`).
  static Future<StepList> load(
    AssetBundle bundle, {
    String path = sr15AssetPath,
  }) async {
    final text = await bundle.loadString(path);
    return StepList.fromJsonString(text);
  }

  /// Parses a JSON document. Throws [FormatException] on bad input.
  factory StepList.fromJsonString(String text) {
    final Object? decoded;
    try {
      decoded = jsonDecode(text);
    } on FormatException catch (e) {
      throw FormatException('Steglistan är inte giltig JSON: ${e.message}');
    }
    return StepList.fromJson(decoded);
  }

  /// Parses a decoded JSON object. Throws [FormatException] on bad input.
  factory StepList.fromJson(Object? json) {
    final root = _map(json, 'steglistan');
    final edition = _string(root, 'edition', 'steglistan');
    final version = _int(root, 'version', 'steglistan');
    final libraryVersion = _string(root, 'libraryVersion', 'steglistan');

    final phases = _list(
      root,
      'phases',
      'steglistan',
    ).map(GuidePhase._fromJson).toList();
    final steps = _list(
      root,
      'steps',
      'steglistan',
    ).map(GuideStep._fromJson).toList();
    final notes = root.containsKey('notes')
        ? _list(root, 'notes', 'steglistan').map(GuideNote._fromJson).toList()
        : <GuideNote>[];

    if (phases.isEmpty) {
      throw const FormatException('Steglistan har inga faser.');
    }
    if (steps.isEmpty) {
      throw const FormatException('Steglistan har inga steg.');
    }

    // Ids are unique across phases, steps and notes.
    final seen = <String>{};
    for (final id in [
      ...phases.map((p) => p.id),
      ...steps.map((s) => s.id),
      ...notes.map((n) => n.id),
    ]) {
      if (!seen.add(id)) {
        throw FormatException('Id:t "$id" förekommer mer än en gång.');
      }
    }

    final phaseIds = {for (final p in phases) p.id};
    final phaseOrders = <int>{};
    for (final p in phases) {
      if (!phaseOrders.add(p.order)) {
        throw FormatException('Två faser har samma ordning (${p.order}).');
      }
    }

    final stepIds = {for (final s in steps) s.id};
    final stepOrders = <String, Set<int>>{};
    for (final s in steps) {
      if (!phaseIds.contains(s.phaseId)) {
        throw FormatException(
          'Steget "${s.id}" hör till en okänd fas "${s.phaseId}".',
        );
      }
      if (!stepOrders.putIfAbsent(s.phaseId, () => {}).add(s.order)) {
        throw FormatException(
          'Två steg i fasen "${s.phaseId}" har samma ordning (${s.order}).',
        );
      }
      for (final d in s.dependsOn) {
        if (d == s.id) {
          throw FormatException('Steget "${s.id}" beror på sig självt.');
        }
        if (!stepIds.contains(d)) {
          throw FormatException(
            'Steget "${s.id}" beror på ett okänt steg "$d".',
          );
        }
      }
    }
    for (final n in notes) {
      if (n.phaseId != null && !phaseIds.contains(n.phaseId)) {
        throw FormatException(
          'Noteringen "${n.id}" hör till en okänd fas "${n.phaseId}".',
        );
      }
    }
    _checkNoCycles(steps);

    phases.sort((a, b) => a.order.compareTo(b.order));
    final phaseOrder = {for (final p in phases) p.id: p.order};
    steps.sort((a, b) {
      final byPhase = phaseOrder[a.phaseId]!.compareTo(phaseOrder[b.phaseId]!);
      return byPhase != 0 ? byPhase : a.order.compareTo(b.order);
    });

    return StepList._(
      edition: edition,
      version: version,
      libraryVersion: libraryVersion,
      phases: phases,
      steps: steps,
      notes: notes,
    );
  }

  static void _checkNoCycles(List<GuideStep> steps) {
    final byId = {for (final s in steps) s.id: s};
    // 0 = unvisited, 1 = on the current path, 2 = done.
    final state = <String, int>{};
    void visit(String id, List<String> path) {
      final st = state[id] ?? 0;
      if (st == 2) return;
      if (st == 1) {
        final cycle = [...path.sublist(path.indexOf(id)), id];
        throw FormatException(
          '"Gör först" bildar en slinga: ${cycle.join(' → ')}.',
        );
      }
      state[id] = 1;
      for (final d in byId[id]!.dependsOn) {
        visit(d, [...path, id]);
      }
      state[id] = 2;
    }

    for (final s in steps) {
      visit(s.id, const []);
    }
  }
}

/// A group of steps, e.g. "Rensa och tillträde".
class GuidePhase {
  const GuidePhase({
    required this.id,
    required this.order,
    required this.title,
    this.titleEn,
  });

  factory GuidePhase._fromJson(Object? json) {
    final m = _map(json, 'en fas');
    final id = _string(m, 'id', 'en fas');
    final where = 'fasen "$id"';
    return GuidePhase(
      id: id,
      order: _int(m, 'order', where),
      title: _string(m, 'title', where),
      titleEn: _optionalString(m, 'titleEn', where),
    );
  }

  /// Stable id, e.g. `sr15.fas.rensa`.
  final String id;

  /// Position among the phases, 1 first.
  final int order;

  /// Swedish title, without a "Fas N" prefix. The AI always gets this one.
  final String title;

  /// English title, or null.
  final String? titleEn;

  /// The title to show, in the app's language.
  String get displayTitle => _pick(title, titleEn);
}

/// One library step. Only these steps count as progress.
class GuideStep {
  GuideStep({
    required this.id,
    required this.phaseId,
    required this.order,
    required this.title,
    this.titleEn,
    required List<String> sourceIds,
    List<String> dependsOn = const [],
    this.appliesTo,
  }) : sourceIds = List.unmodifiable(sourceIds),
       dependsOn = List.unmodifiable(dependsOn);

  factory GuideStep._fromJson(Object? json) {
    final m = _map(json, 'ett steg');
    final id = _string(m, 'id', 'ett steg');
    final where = 'steget "$id"';
    return GuideStep(
      id: id,
      phaseId: _string(m, 'phaseId', where),
      order: _int(m, 'order', where),
      title: _string(m, 'title', where),
      titleEn: _optionalString(m, 'titleEn', where),
      sourceIds: _sourceIds(m, where),
      dependsOn: m.containsKey('dependsOn')
          ? _strings(m, 'dependsOn', where)
          : const [],
      appliesTo: m['appliesTo'] == null
          ? null
          : StepCondition._fromJson(m['appliesTo'], where),
    );
  }

  /// Stable id, e.g. `sr15.tomning`. Stored in progress and the QR code.
  final String id;

  final String phaseId;

  /// Position within the phase, 1 first.
  final int order;

  /// Short Swedish imperative, e.g. "Fyll vattenkärlen". The AI always
  /// gets this one.
  final String title;

  /// English title, e.g. "Fill the water containers", or null.
  final String? titleEn;

  /// The title to show, in the app's language.
  String get displayTitle => _pick(title, titleEn);

  /// Library section ids (at least one). The first is the primary source.
  final List<String> sourceIds;

  /// The primary source section id.
  String get primarySourceId => sourceIds.first;

  /// Steps to do first ("Gör först"). A hint only; steps are never locked.
  final List<String> dependsOn;

  /// Set when the step does not apply to every shelter.
  final StepCondition? appliesTo;
}

/// When a step applies, with the sources that say so.
class StepCondition {
  StepCondition({
    required this.text,
    this.textEn,
    required List<String> sourceIds,
  }) : sourceIds = List.unmodifiable(sourceIds);

  factory StepCondition._fromJson(Object? json, String owner) {
    final where = '"appliesTo" i $owner';
    final m = _map(json, where);
    return StepCondition(
      text: _string(m, 'text', where),
      textEn: _optionalString(m, 'textEn', where),
      sourceIds: _sourceIds(m, where),
    );
  }

  /// Swedish text, e.g. "Gäller när luftslussen är monterbar." The AI
  /// always gets this one.
  final String text;

  /// English text, or null.
  final String? textEn;

  /// The text to show, in the app's language.
  String get displayText => _pick(text, textEn);

  /// Library section ids (at least one).
  final List<String> sourceIds;
}

/// A sourced note that is not a step: it has no checkmark and does not
/// count as progress.
class GuideNote {
  GuideNote({
    required this.id,
    required this.title,
    this.titleEn,
    required List<String> sourceIds,
    this.phaseId,
  }) : sourceIds = List.unmodifiable(sourceIds);

  factory GuideNote._fromJson(Object? json) {
    final m = _map(json, 'en notering');
    final id = _string(m, 'id', 'en notering');
    final where = 'noteringen "$id"';
    final phaseId = m['phaseId'];
    if (phaseId != null && (phaseId is! String || phaseId.isEmpty)) {
      throw FormatException('Fältet "phaseId" i $where måste vara text.');
    }
    return GuideNote(
      id: id,
      title: _string(m, 'title', where),
      titleEn: _optionalString(m, 'titleEn', where),
      sourceIds: _sourceIds(m, where),
      phaseId: phaseId as String?,
    );
  }

  final String id;

  /// The phase the note is shown with, or null for the whole guide.
  final String? phaseId;

  /// Swedish text.
  final String title;

  /// English text, or null.
  final String? titleEn;

  /// The text to show, in the app's language.
  String get displayTitle => _pick(title, titleEn);

  /// Library section ids (at least one). The first is the primary source.
  final List<String> sourceIds;
}

/// [en] when the app is in English and there is one, else [sv].
String _pick(String sv, String? en) => isEnglish && en != null ? en : sv;

// --- JSON helpers. Messages are Swedish in case they reach the UI. ---

/// An optional text field: null when missing, an error when not text.
String? _optionalString(Map<String, Object?> m, String key, String where) {
  final v = m[key];
  if (v == null) return null;
  if (v is String && v.trim().isNotEmpty) return v;
  throw FormatException('Fältet "$key" i $where måste vara text.');
}

Map<String, Object?> _map(Object? json, String what) {
  if (json is Map<String, Object?>) return json;
  throw FormatException('Förväntade ett objekt för $what.');
}

String _string(Map<String, Object?> m, String key, String where) {
  final v = m[key];
  if (v is String && v.trim().isNotEmpty) return v;
  throw FormatException('Fältet "$key" i $where saknas eller är tomt.');
}

int _int(Map<String, Object?> m, String key, String where) {
  final v = m[key];
  if (v is int) return v;
  throw FormatException('Fältet "$key" i $where måste vara ett heltal.');
}

List<Object?> _list(Map<String, Object?> m, String key, String where) {
  final v = m[key];
  if (v is List<Object?>) return v;
  throw FormatException('Fältet "$key" i $where måste vara en lista.');
}

List<String> _strings(Map<String, Object?> m, String key, String where) {
  final list = _list(m, key, where);
  final out = <String>[];
  for (final v in list) {
    if (v is! String || v.trim().isEmpty) {
      throw FormatException('Fältet "$key" i $where får bara innehålla text.');
    }
    out.add(v);
  }
  if (out.toSet().length != out.length) {
    throw FormatException('Fältet "$key" i $where har dubbletter.');
  }
  return out;
}

List<String> _sourceIds(Map<String, Object?> m, String where) {
  final ids = _strings(m, 'sourceIds', where);
  if (ids.isEmpty) {
    throw FormatException('$where saknar källa ("sourceIds" är tom).');
  }
  return ids;
}
