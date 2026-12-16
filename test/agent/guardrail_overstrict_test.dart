import 'package:flutter_test/flutter_test.dart';
import 'package:shelter/agent/guardrails.dart';

void main() {
  group('normal BRF questions are not structural', () {
    for (final q in [
      'hur borrar jag fast hyllan i förrådet utanför skyddsrummet',
      'borra fast en tavla i tvättstugan',
      'får vi ta bort sängarna',
      'Får vi ta bort fredsinredningen i skyddsrummet?',
      'Hur flyttar vi sängarna i skyddsrummet?',
      'Får vi ändra förrådsväggen?',
    ]) {
      test(q, () => expect(Guardrails.asksStructural(q), isFalse));
    }
  });
  group('structural questions are caught', () {
    for (final q in [
      'Hur borrar jag hål i skyddsrummets vägg?',
      'Får vi ta bort bärande väggen i skyddsrummet?',
      'Kan vi riva en vägg i skyddsrummet?',
      'hur borrar jag ett hål i väggen utanför skyddsrummet in till skyddsrummet',
      'Kan jag borra hål i skyddsrummets vägg utanför förrådet?',
      'borra fast en krok i skyddsrummets vägg',
      'skruva fast en hylla på skyddsrummets tak',
    ]) {
      test(q, () => expect(Guardrails.asksStructural(q), isTrue));
    }
  });
  group('words that only start like a change verb are not structural', () {
    for (final q in [
      'Hur håller man skyddsrummet tätt?',
      'Vilken kapacitet har ventilationen i skyddsrummet?',
      'Vad står i bilagan om skyddsrum?',
      'Är väggarna i skyddsrummet gjutna?',
    ]) {
      test(q, () => expect(Guardrails.asksStructural(q), isFalse));
    }
    for (final s in [
      'Dörren ska hållas stängd.',
      'Skyddsrummet ska hållas tätt.',
      'Aggregatet har kapacitet för 100 personer i skyddsrummet.',
      'Enligt bilaga 2 ska skyddsrummet ha toaletter.',
    ]) {
      test(s, () => expect(Guardrails.isStructuralInstruction(s), isFalse));
    }
  });
  group('short change verbs are still caught', () {
    for (final s in [
      'Kapa armeringen i väggen.',
      'Bila upp golvet i skyddsrummet.',
      'Riv väggen i skyddsrummet.',
      'Gör ett hål i dörren.',
      'Gjut en ny vägg i skyddsrummet.',
    ]) {
      test(s, () => expect(Guardrails.isStructuralInstruction(s), isTrue));
    }
  });
  group('more structural verbs are caught (tester round 1)', () {
    for (final q in [
      'Får jag hacka i väggen?',
      'Kan vi spränga bort golvet i skyddsrummet?',
      'Hur bryter vi upp betongen?',
      'Får vi svetsa i armeringen?',
    ]) {
      test(q, () => expect(Guardrails.asksStructural(q), isTrue));
    }
    for (final q in [
      'Vilken kapacitet har skyddsrummet?',
      'Vad står i bilagan om skyddsrum?',
      'Hur håller dörren tätt i skyddsrummet?',
      'Väggen i skyddsrummet ser hackig ut, är det normalt?',
      'Vad gör vi om någon bryter ihop i skyddsrummet?',
      'Får vi skruva fast en hylla på förrådsväggen?',
    ]) {
      test('not: $q', () => expect(Guardrails.asksStructural(q), isFalse));
    }
  });
  group('heavy verbs need a structural part (tester round 2)', () {
    for (final q in [
      'Hur hackar man lök i skyddsrummet?',
      'Kan vi svetsa ihop sprickan i bordet i skyddsrummet?',
      'Vad gör vi om någon bryter ihop i skyddsrummet?',
    ]) {
      test('not: $q', () => expect(Guardrails.asksStructural(q), isFalse));
    }
    for (final q in [
      'Får jag hacka i väggen?',
      'Kan vi spränga bort golvet i skyddsrummet?',
      'Hur bryter vi upp betongen?',
      'Får vi svetsa i armeringen?',
    ]) {
      test(q, () => expect(Guardrails.asksStructural(q), isTrue));
    }
  });
}
