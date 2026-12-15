import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:shelter/guide/step_list.dart';

/// Tester's content checks on the bundled SR 15 list (Issue #3 and the
/// README rules): titles, ids, "Gör först" hints and notes.
void main() {
  late StepList list;

  setUpAll(() {
    list = StepList.fromJsonString(
      File(StepList.sr15AssetPath).readAsStringSync(),
    );
  });

  List<String> allTexts() => [
    ...list.phases.map((p) => p.title),
    ...list.steps.map((s) => s.title),
    ...list.steps.map((s) => s.appliesTo?.text).whereType<String>(),
    ...list.notes.map((n) => n.title),
  ];

  test('18 steps in 5 phases, 4 notes; notes are not steps', () {
    expect(list.phases, hasLength(5));
    expect(list.steps, hasLength(18));
    expect(list.notes, hasLength(4));
    final stepIds = list.steps.map((s) => s.id).toSet();
    for (final n in list.notes) {
      expect(stepIds, isNot(contains(n.id)));
      expect(list.step(n.id), isNull, reason: n.id);
    }
  });

  test('step titles start with a Swedish imperative', () {
    const verbs = {
      'Töm', 'Ta', 'Se', 'Montera', 'Sätt', 'Koppla', 'Fyll', 'Stäng', //
    };
    for (final s in list.steps) {
      expect(verbs, contains(s.title.split(' ').first), reason: s.title);
    }
  });

  test('titles are short and do not end with a full stop', () {
    for (final s in list.steps) {
      expect(s.title.length, lessThanOrEqualTo(70), reason: s.title);
      expect(s.title.endsWith('.'), isFalse, reason: s.title);
    }
  });

  test('no text claims approval, safety or compliance (word stems)', () {
    final forbidden = RegExp(
      r'godk[äa]n|säker|uppfyll|ofarlig|garanter|approved|safe|compliant',
      caseSensitive: false,
    );
    for (final t in allTexts()) {
      expect(forbidden.hasMatch(t), isFalse, reason: t);
    }
  });

  test('no English words in any text', () {
    final english = RegExp(
      r'\b(the|and|or|of|to|with|mount|remove|open|close|check|fill|water|'
      r'door|step|phase|note|todo|tbd|lorem)\b',
      caseSensitive: false,
    );
    for (final t in allTexts()) {
      expect(english.hasMatch(t), isFalse, reason: t);
    }
  });

  test('step titles and ids are unambiguous', () {
    final titles = list.steps.map((s) => s.title.toLowerCase()).toList();
    expect(titles.toSet(), hasLength(titles.length));
    // The last id segment alone is also unique, so two steps cannot be
    // confused even if one is moved to another phase.
    final tails = list.steps.map((s) => s.id.split('.').last).toList();
    expect(tails.toSet(), hasLength(tails.length), reason: '$tails');
  });

  test('steps and notes are grouped as the source orders them', () {
    // MCF0197 p. 14 bullets, in order, mapped to the step ids that use them.
    final byPrimary = <String, List<String>>{};
    for (final s in list.steps) {
      byPrimary.putIfAbsent(s.primarySourceId, () => []).add(s.id);
    }
    expect(byPrimary.keys.toList(), [
      'MCF0197:iordningstallande:tomning',
      'MCF0197:iordningstallande:fredsinredning',
      'MCF0197:iordningstallande:in-och-utrymningsvagar',
      'MCF0197:iordningstallande:skyddsrumsdorrar',
      'MCF0197:iordningstallande:montera-utrustning',
      'MCF0197:iordningstallande:elcentral',
      'MCF0197:iordningstallande:vattenkarl',
      'MCF0197:iordningstallande:golvbrunn',
      'MCF0197:iordningstallande:toalettutrymmen',
    ]);
    expect(byPrimary['MCF0197:iordningstallande:montera-utrustning'],
        hasLength(10));
    // The p. 15 paragraphs are notes, not steps.
    expect(list.notes.map((n) => n.sourceIds.first).toSet(), {
      'MCF0197:iordningstallande:ritning',
      'MCF0197:iordningstallande:tips',
      'MCF0197:iordningstallande:tathet',
      'MCF0197:iordningstallande:avbrott',
    });
  });
}
