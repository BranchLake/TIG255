import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:shelter/vision/embedder_install_runner.dart';

void main() {
  test('concurrent calls share one download and all get progress', () async {
    var starts = 0;
    final done = Completer<void>();
    void Function(int)? report;
    final runner = EmbedderInstallRunner((p) {
      starts++;
      report = p;
      return done.future;
    });
    final a = <int>[], b = <int>[];
    final f1 = runner.run(a.add);
    report!(10);
    final f2 = runner.run(b.add);
    final f3 = runner.run((_) {});
    report!(50);
    expect(starts, 1);
    expect(runner.isRunning, isTrue);
    done.complete();
    await Future.wait([f1, f2, f3]);
    expect(a, [10, 50]);
    expect(b, [10, 50]);
    expect(runner.isRunning, isFalse);
  });

  test('a failure reaches everyone and a retry starts cleanly', () async {
    var starts = 0;
    final runner = EmbedderInstallRunner((p) async {
      starts++;
      if (starts == 1) throw StateError('stoppad av systemet');
      p(100);
    });
    final f1 = runner.run((_) {});
    final f2 = runner.run((_) {});
    await expectLater(f1, throwsStateError);
    await expectLater(f2, throwsStateError);
    expect(runner.isRunning, isFalse);

    final got = <int>[];
    await runner.run(got.add);
    expect(starts, 2);
    expect(got, [0, 100].sublist(1));
  });
}
