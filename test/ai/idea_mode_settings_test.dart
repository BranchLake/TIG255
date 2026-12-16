import 'package:flutter_test/flutter_test.dart';
import 'package:shelter/ai/idea_mode_settings.dart';

class MemoryStore implements IdeaModeStore {
  MemoryStore([this.value]);
  bool? value;

  @override
  Future<bool?> read() async => value;

  @override
  Future<void> write(bool enabled) async => value = enabled;
}

void main() {
  test('Idéläge is off by default', () async {
    final s = IdeaModeSettings(store: MemoryStore());
    await s.load();
    expect(s.enabled.value, isFalse);
  });

  test('the choice is saved and read back by a new instance', () async {
    final store = MemoryStore();
    await IdeaModeSettings(store: store).set(true);
    expect(store.value, isTrue);
    final again = IdeaModeSettings(store: store);
    await again.load();
    expect(again.enabled.value, isTrue);
    await again.set(false);
    final third = IdeaModeSettings(store: store);
    await third.load();
    expect(third.enabled.value, isFalse);
  });
}
