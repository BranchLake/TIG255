import 'package:flutter_test/flutter_test.dart';
import 'package:shelter/ai/ai_mode_settings.dart';

class _SlowStore extends MemoryAiModeStore {
  _SlowStore(super.saved);

  @override
  Future<String?> read() async {
    await Future<void>.delayed(const Duration(milliseconds: 10));
    return saved;
  }
}

void main() {
  test('labels are Swedish and in picker order', () {
    expect(AiModePreference.values.map((p) => p.label), [
      'Automatiskt',
      'Online-AI',
      'AI på telefonen',
      'Ingen AI',
    ]);
  });

  test('default is Automatiskt without a saved value', () async {
    final s = AiModeSettings(store: MemoryAiModeStore());
    await s.load();
    expect(s.preference.value, AiModePreference.auto);
  });

  test('unknown saved value falls back to Automatiskt', () async {
    final s = AiModeSettings(store: MemoryAiModeStore('garbage'));
    await s.load();
    expect(s.preference.value, AiModePreference.auto);
  });

  test('a choice is saved and restored at the next start', () async {
    final store = MemoryAiModeStore();
    final first = AiModeSettings(store: store);
    await first.load();
    await first.select(AiModePreference.none);
    expect(first.preference.value, AiModePreference.none);
    expect(store.saved, 'none');

    final second = AiModeSettings(store: store);
    await second.load();
    expect(second.preference.value, AiModePreference.none);

    await second.select(AiModePreference.onDeviceOnly);
    final third = AiModeSettings(store: store);
    await third.load();
    expect(third.preference.value, AiModePreference.onDeviceOnly);
  });

  test('a choice made while loading wins over the saved one', () async {
    final s = AiModeSettings(store: _SlowStore('onlineOnly'));
    final loading = s.load();
    await s.select(AiModePreference.none);
    await loading;
    expect(s.preference.value, AiModePreference.none);
  });
}
