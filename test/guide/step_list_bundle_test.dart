import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shelter/guide/step_list.dart';

/// The step list must ship inside the app so the guide works offline from
/// the first launch (README §2, §3). Loading it from the real rootBundle
/// only works if the asset is declared in pubspec.yaml.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('StepList.load(rootBundle) loads the bundled SR 15 list', () async {
    final list = await StepList.load(rootBundle);
    expect(list.edition, 'SR15');
    expect(list.steps, hasLength(18));
  });
}
