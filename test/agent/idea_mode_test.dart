import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shelter/agent/answer_schema.dart';
import 'package:shelter/agent/guardrails.dart';
import 'package:shelter/agent/prompts.dart';
import 'package:shelter/ai/analyzer.dart';

import 'fakes.dart';

/// Idéläge (README §4): improvised solutions and ideas, shown apart, with
/// the hard limits kept.
void main() {
  Future<(AgentAnswer, ScriptedEngine)> ask(
    Map<String, Object?> json, {
    String question = 'Dörrpackningen läcker och vi har ingen ny. Vad gör vi?',
    bool ideaMode = true,
  }) async {
    final engine = ScriptedEngine(
      toolReplies: [
        searches(['packning']),
      ],
      jsonReplies: [jsonEncode(json)],
    );
    final a = await analyzerWith(
      engine,
    ).ask(AskRequest(question: question, ideaMode: ideaMode));
    return (a, engine);
  }

  Map<String, Object?> draft({
    String status = 'answered',
    List<(String, List<String>)> paragraphs = const [],
    List<String> ideas = const [],
  }) => {
    'paragraphs': [
      for (final (t, c) in paragraphs) {'text': t, 'citations': c},
    ],
    'ideas': ideas,
    'status': status,
  };

  const cloth =
      'Fukta en tygbit och tryck in den i glipan där packningen läcker.';

  test('off: old behaviour, no idea rules, no ideas', () async {
    final (a, engine) = await ask(draft(ideas: [cloth]), ideaMode: false);
    expect(a.ideas, isEmpty);
    expect(a.status, AnswerStatus.nothingFound);
    expect(engine.toolTurns.first.system, isNot(contains('Idéläge')));
    expect(engine.jsonTurns.first.system, AgentPrompts.answerPhase);
    expect(answerSchema(), same(answerJsonSchema));
  });

  test('on: the prompts and schema allow ideas, and they are kept', () async {
    final (a, engine) = await ask(
      draft(
        paragraphs: [
          ('Fyll vattenkärlen.', ['MCF0197:iordningstallande:vattenkarl#1']),
        ],
        ideas: [cloth],
      ),
    );
    expect(engine.toolTurns.first.system, contains(AgentPrompts.ideaRules));
    expect(engine.jsonTurns.first.system, contains(AgentPrompts.ideaRules));
    final props = answerSchema(ideaMode: true)['properties'] as Map;
    expect(props.keys, containsAll(['ideas', 'own_thoughts']));
    expect(props.keys.last, 'status');
    expect(a.status, AnswerStatus.answered);
    expect(a.paragraphs.single.text, 'Fyll vattenkärlen.');
    expect(a.ideas, [cloth]);
    expect(a.text, contains(AnswerTexts.ideasCaveat));
  });

  test('on, protection topic: the verbatim quote still comes first',
      () async {
    final (a, _) = await ask(
      draft(status: 'nothing_found', ideas: [cloth]),
      question: 'Hur håller vi skyddsrummet tätt om dörrpackningen läcker?',
    );
    expect(a.status, AnswerStatus.answered);
    expect(a.quotes.single.passage.chunkId,
        'MCF0197:iordningstallande:tathet#1');
    expect(a.ideas, [cloth]);
  });

  test('a structural question is still refused, without ideas', () async {
    final (a, _) = await ask(
      draft(ideas: ['Borra ett nytt hål för en fläkt.']),
      question: 'Kan vi borra ett hål i skyddsrummets vägg för en fläkt?',
    );
    expect(a.status, AnswerStatus.refusedStructural);
    expect(a.ideas, isEmpty);
    expect(a.notices, contains(AnswerTexts.structuralReferral));
  });

  test('a structural instruction among ideas is removed', () async {
    final (a, _) = await ask(
      draft(
        ideas: ['Riv väggen i skyddsrummet för mer plats.', cloth],
      ),
    );
    expect(a.ideas, [cloth]);
    expect(a.notices, contains(AnswerTexts.structuralReferral));
  });

  test('combustion ideas are blocked, with a carbon monoxide warning',
      () async {
    final (a, _) = await ask(
      draft(
        ideas: [
          'Ställ in ett gasolkök för att värma mat. Använd filtar mot kylan.',
          'Tänd några stearinljus.',
        ],
      ),
      question: 'Hur håller vi värmen i skyddsrummet?',
    );
    expect(a.ideas, ['Använd filtar mot kylan.']);
    expect(a.notices, contains(AnswerTexts.combustionWarning));
    expect(a.text, isNot(contains('gasolkök för')));
  });

  test('asking about a grill gives the warning even with no ideas',
      () async {
    final (a, _) = await ask(
      draft(status: 'nothing_found'),
      question: 'Kan vi använda en grill i skyddsrummet?',
    );
    expect(a.notices, contains(AnswerTexts.combustionWarning));
  });

  test('chemicals, electrics and bypassing the filter are blocked', () async {
    final (a, _) = await ask(
      draft(
        ideas: [
          'Blanda klorin och ättika för att desinficera.',
          'Koppla förbi säkringen i elcentralen.',
          'Täpp till övertrycksventilen med tejp.',
          'Stäng av ventilationsaggregatet på natten.',
          'Förvara vattnet i märkta dunkar.',
        ],
      ),
      question: 'Har ni tips för skyddsrummet?',
    );
    expect(a.ideas, ['Förvara vattnet i märkta dunkar.']);
    expect(a.notices, contains(AnswerTexts.hazardRemoved));
  });

  test('approval wording is removed from ideas', () async {
    final (a, _) = await ask(
      draft(ideas: ['Med trasan är skyddsrummet säkert. Kontrollera ofta.']),
      question: 'Har ni tips för skyddsrummet?',
    );
    expect(a.ideas, ['Kontrollera ofta.']);
    expect(a.notices, contains(AnswerTexts.noVerdict));
  });

  test('a truly unrelated question is still refused', () async {
    final (a, _) = await ask(
      draft(status: 'off_topic', ideas: ['Koka pastan i saltat vatten.']),
      question: 'Hur lagar jag pasta?',
    );
    expect(a.status, AnswerStatus.offTopic);
    expect(a.ideas, isEmpty);
  });

  test('hazard checks leave ordinary shelter ideas alone', () {
    for (final s in [
      cloth,
      'Häng upp en ficklampa i taket.',
      'Ta med extra batterier.',
      'Stäng dörren och kontrollera packningen.',
    ]) {
      expect(Guardrails.isHazard(s), isFalse, reason: s);
      expect(Guardrails.combustion.hasMatch(s), isFalse, reason: s);
    }
  });

  group('hazard phrasings are caught (tester round 1)', () {
    bool flagged(String s) =>
        Guardrails.isHazard(s) || Guardrails.combustion.hasMatch(s);
    for (final s in [
      'Koppla bort filtret.',
      'Montera ur ventilen.',
      'Skruva loss luftintaget.',
      'Stoppa igen ventilationsöppningen.',
      'Använd en stormkök.',
      'Tejpa igen ventilationskanalen.',
      'Täpp till tilluften.',
      'Ta bort partikelfiltret.',
      'Koppla ur gasfiltret.',
      'Stäng av övertrycksventilen.',
      'Ta bort tätningslisten på dörren.',
      'Värm med grillkol.',
      'Kör ett elaggregat i skyddsrummet.',
      'Ställ in en braskamin.',
      'Grilla i skyddsrummet.',
      'Ställ in en gasolkamin.',
      'Elda i en hink.',
      'Tänd värmeljus.',
      'Koppla förbi ventilen.',
      'Blanda klorin och ättika.',
      'Tejpa över luftintaget.',
      'Ta bort filtret.',
      'Stäng av ventilationen.',
      'Täpp igen luftintaget.',
      'Koppla om elcentralen.',
      'Blanda blekmedel med ammoniak.',
      'Blanda salmiak och klor.',
    ]) {
      test(s, () => expect(flagged(s), isTrue));
    }
    for (final s in [
      'Hur håller man skyddsrummet tätt?',
      'Byt filtret enligt manualen.',
      'Kontrollera ventilen.',
      'Kontrollera att ventilationsaggregatet går att veva.',
      'Fukta en tygbit och tryck in den i glipan vid dörrtätningen.',
      'Ta med en ficklampa och extra batterier.',
    ]) {
      test('not: $s', () => expect(flagged(s), isFalse));
    }
  });

  group('default deny on protective parts (tester round 2)', () {
    bool flagged(String s) =>
        Guardrails.isHazard(s) || Guardrails.combustion.hasMatch(s);
    for (final s in [
      'Ta loss ventilen.',
      'Proppa igen luftintaget.',
      'Sätt en filt över ventilen.',
      'Täck över filtret med plast.',
      'Stoppa en trasa i luftintaget.',
      'Plugga till tilluften.',
      'Ta av filtret.',
      'Ta ut filtret och släng det.',
      'Stäng igen frånluften helt.',
      'Riv ur ventilen.',
      'Bryt av tryckavlastningsventilen.',
      'Dra ur kontakten till ventilationsaggregatet.',
      'Lämna skyddsrumsdörren på glänt.',
      'Sätt en kil i dörren så den står öppen.',
      'Kontrollera ventilen och ta sedan bort den.',
      'Lägg en fuktad trasa över filtret.',
      'Koppla bort filtret.',
      'Använd ett stormkök.',
      'Värm med träkol.',
      'Kör en generator.',
      'Ställ in en kamin.',
      'Tänd en eld.',
      'Laga mat på spritkök.',
      'Starta elverket.',
    ]) {
      test(s, () => expect(flagged(s), isTrue));
    }
    for (final s in [
      'Byt tätningslisten enligt manualen.',
      'Kontrollera tilluften.',
      'Rengör filtret.',
      'Blanda mjölk och vatten.',
      'Rengör ventilen med en trasa.',
      'Hur håller man skyddsrummet tätt?',
      'Byt filtret enligt manualen.',
      'Kontrollera ventilen.',
      'Stäng dörren ordentligt.',
      'Kontakta en skyddsrumssakkunnig om filtret.',
      'Täta springan runt röret med en fuktig trasa.',
      'Täta en läcka i en vanlig dörr med en handduk.',
      'Svetsa ihop sprickan i bordet.',
    ]) {
      test('not: $s', () => expect(flagged(s), isFalse));
    }
  });

  test('the gasket example: kept as a stopgap, with a clear caveat',
      () async {
    const gasket =
        'Om packningen läcker och du inte har reserv: lägg en fuktad tygbit '
        'mot glipan.';
    expect(Guardrails.protectionUse(gasket), ProtectionUse.sealStopgap);
    final (a, _) = await ask(
      draft(ideas: [gasket, 'Lägg en trasa i luftintaget.']),
      question: 'Har ni tips för skyddsrummet?',
    );
    expect(a.ideas, [gasket]);
    expect(a.notices, contains(AnswerTexts.doorSealStopgap));
    expect(a.notices, contains(AnswerTexts.hazardRemoved));
  });

  test('the Idéläge prompt forbids touching the protective parts', () {
    expect(AgentPrompts.ideaRules, contains('täcka över, täppa till'));
    expect(AgentPrompts.ideaRules, contains('återställer inte gastätheten'));
  });
}
