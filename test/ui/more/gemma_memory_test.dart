import 'package:flutter_test/flutter_test.dart';
import 'package:shelter/ai/gemma_settings.dart';

import '../test_app.dart';

class _MemStore implements GemmaMemoryStore {
  _MemStore([this.saved]);
  int? saved;
  @override
  Future<int?> read() async => saved;
  @override
  Future<void> write(int tokens) async => saved = tokens;
}

Future<void> _openDialog(WidgetTester tester, _MemStore store, int? ram) async {
  GemmaSettings.instance = GemmaSettings(
    store: store,
    readRam: () async => ram,
  );
  await GemmaSettings.instance.load();
  await pumpShelterApp(
    tester,
    database: openTestDatabase(profile: completedProfile),
  );
  await tester.tap(find.text('Mer'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('AI-minne (offline)'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('8 GB phone: Stort is selectable and saved', (tester) async {
    final store = _MemStore();
    await _openDialog(tester, store, 8000000000);
    expect(find.text(GemmaSettings.largeDisabledReason), findsNothing);
    await tester.tap(find.text('Stort (8 192)'));
    await tester.pumpAndSettle();
    expect(store.saved, 8192);
    expect(GemmaSettings.instance.contextTokens, 8192);
    expect(find.text('Stort (8 192)'), findsOneWidget);
  });

  testWidgets('4 GB phone: Stort is disabled with a reason', (tester) async {
    final store = _MemStore();
    await _openDialog(tester, store, 4000000000);
    expect(find.text(GemmaSettings.largeDisabledReason), findsOneWidget);
    await tester.tap(find.text('Stort (8 192)'));
    await tester.pumpAndSettle();
    expect(store.saved, isNull);
    expect(GemmaSettings.instance.contextTokens, 4096);
  });

  test('saved choice is restored, unless the phone cannot take it', () async {
    final ok = GemmaSettings(
      store: _MemStore(8192),
      readRam: () async => 8e9.toInt(),
    );
    await ok.load();
    expect(ok.contextTokens, 8192);
    final low = GemmaSettings(
      store: _MemStore(8192),
      readRam: () async => null,
    );
    await low.load();
    expect(low.contextTokens, 4096);
  });
}
