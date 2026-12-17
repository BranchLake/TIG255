import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shelter/diagnostics/diag_log.dart';
import 'package:shelter/ui/more/diag_log_page.dart';

import '../test_app.dart';

/// A log that lives in memory only (init is never called).
DiagLog _memoryLog() => DiagLog(mirror: false);

Future<void> _pumpPage(WidgetTester tester, DiagLog log,
    {LogSharer? share}) async {
  await tester.pumpWidget(MaterialApp(
    home: DiagLogPage(log: log, share: share),
  ));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('shows the intro and the lines, newest last', (tester) async {
    final log = _memoryLog()
      ..info('ai', 'första raden')
      ..info('ai', 'sista raden');
    await _pumpPage(tester, log);
    expect(find.text('Felsökningslogg'), findsOneWidget);
    expect(find.text(DiagLogPage.intro), findsOneWidget);
    expect(find.text('Kopiera logg'), findsOneWidget);
    expect(find.text('Dela logg'), findsOneWidget);
    expect(find.text('Rensa logg'), findsOneWidget);
    final first = tester.getTopLeft(find.textContaining('första raden')).dy;
    final last = tester.getTopLeft(find.textContaining('sista raden')).dy;
    expect(first, lessThan(last));
  });

  testWidgets('Kopiera logg puts the export on the clipboard', (tester) async {
    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copied = (call.arguments as Map)['text'] as String?;
        }
        return null;
      },
    );
    addTearDown(() => tester.binding.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null));
    final log = _memoryLog()
      ..setSummary('Appversion', () => '1.0.0 (bygge 1)')
      ..error('modell', 'Gemma misslyckades');
    await _pumpPage(tester, log);
    await tester.tap(find.text('Kopiera logg'));
    await tester.pumpAndSettle();
    expect(copied, startsWith('Shelter – felsökningslogg'));
    expect(copied, contains('Appversion: 1.0.0 (bygge 1)'));
    expect(copied, contains('E/modell: Gemma misslyckades'));
    expect(find.text('Loggen är kopierad'), findsOneWidget);
  });

  testWidgets('Dela logg shares the export as a dated .txt', (tester) async {
    String? sharedText;
    String? sharedName;
    final log = _memoryLog()..info('app', 'start');
    await _pumpPage(tester, log, share: (text, name) async {
      sharedText = text;
      sharedName = name;
    });
    await tester.tap(find.text('Dela logg'));
    await tester.pumpAndSettle();
    expect(sharedText, contains('I/app: start'));
    expect(sharedName, matches(RegExp(r'^shelter-logg-\d{4}-\d\d-\d\d\.txt$')));
  });

  testWidgets('Rensa logg asks first, then clears', (tester) async {
    final log = _memoryLog()..info('app', 'gammal rad');
    await _pumpPage(tester, log);

    await tester.tap(find.text('Rensa logg'));
    await tester.pumpAndSettle();
    expect(find.text('Rensa loggen?'), findsOneWidget);
    await tester.tap(find.text('Avbryt'));
    await tester.pumpAndSettle();
    expect(log.readLines(), contains('gammal rad'));

    await tester.tap(find.text('Rensa logg'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Rensa'));
    await tester.pumpAndSettle();
    expect(log.readLines(), isNot(contains('gammal rad')));
    expect(find.textContaining('gammal rad'), findsNothing);
    expect(find.text('Loggen är rensad'), findsOneWidget);
  });

  testWidgets('Mer opens Felsökningslogg with the app summary', (tester) async {
    final saved = DiagLog.instance;
    DiagLog.instance = _memoryLog();
    addTearDown(() => DiagLog.instance = saved);
    await pumpShelterApp(
      tester,
      database: openTestDatabase(profile: completedProfile),
      libraryVersion: '2026.1',
    );
    await tester.tap(find.text('Mer'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Felsökningslogg'), 200);
    await tester.tap(find.text('Felsökningslogg'));
    await tester.pumpAndSettle();
    expect(find.text(DiagLogPage.intro), findsOneWidget);
    expect(find.text('Biblioteksversion: 2026.1'), findsOneWidget);
    expect(find.textContaining('AI-motorer: Gemma'), findsOneWidget);
  });
}
