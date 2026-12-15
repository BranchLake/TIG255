// ignore_for_file: avoid_print
import 'package:flutter_test/flutter_test.dart';
import 'package:shelter/agent/guardrails.dart';

void main() {
  group('normal BRF questions are not structural', () {
    for (final q in [
      'hur borrar jag fast hyllan i förrådet utanför skyddsrummet',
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
    ]) {
      test(q, () => expect(Guardrails.asksStructural(q), isTrue));
    }
  });
  test('probe: borra fast en krok i skyddsrummets vägg', () {
    final r = Guardrails.asksStructural(
      'borra fast en krok i skyddsrummets vägg',
    );
    print('PROBE borra fast krok i vägg -> structural=$r');
  });
}
