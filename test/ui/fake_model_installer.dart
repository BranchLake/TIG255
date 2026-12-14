import 'dart:async';

import 'package:shelter/ai/model_installer.dart';

/// A [ModelInstaller] for widget and screenshot tests. No plugin calls.
class FakeModelInstaller implements ModelInstaller {
  FakeModelInstaller({
    this.isSupportedHere = true,
    this.installed = false,
    this.downloadSizeGb = 2.58,
    this.progressSteps = const [45],
    this.failWith,
    this.hang = false,
  });

  @override
  final bool isSupportedHere;

  @override
  final double downloadSizeGb;

  bool installed;

  /// Progress values reported by [install], in order.
  final List<int> progressSteps;

  /// When set, [install] throws this after reporting progress.
  final Object? failWith;

  /// When true, [install] never finishes (to show the downloading state).
  final bool hang;

  int installCalls = 0;

  @override
  Future<bool> isDownloaded() async => installed;

  @override
  Future<void> install({void Function(int percent)? onProgress}) async {
    installCalls++;
    for (final p in progressSteps) {
      onProgress?.call(p);
    }
    if (hang) return Completer<void>().future;
    if (failWith != null) throw failWith!;
    installed = true;
  }
}
