import 'dart:async';

import 'package:flutter/foundation.dart';

import '../ai/gemma_settings.dart';
import 'device_report.dart';
import 'diag_log.dart';

/// Sends uncaught Flutter and platform errors to [log]. Flutter's own
/// error handling still runs.
void installErrorHooks(DiagLog log) {
  final previous = FlutterError.onError;
  FlutterError.onError = (details) {
    final where = details.context?.toDescription() ?? details.library ?? '';
    log.error(
      'flutter',
      'Fel i Flutter${where.isEmpty ? '' : ' ($where)'}',
      error: details.exception,
      stack: details.stack,
    );
    previous?.call(details);
  };
  PlatformDispatcher.instance.onError = (error, stack) {
    log.error('plattform', 'Ofångat fel', error: error, stack: stack);
    return true;
  };
}

/// Logs the app start with the device facts, and puts them and the
/// AI-minne setting in the export summary. Never throws.
Future<void> logAppStart(DiagLog log) async {
  log.info('app', '=== Appen startar ===');
  // Registered now, in this order, so they come first in the summary.
  for (final label in DeviceReport.labels) {
    log.setSummary(
      label,
      () async => (await DeviceReport.collect()).lines[label],
    );
  }
  log.setSummary(
    'AI-minne',
    () => GemmaSettings.label(GemmaSettings.instance.memory.value),
  );
  try {
    final report = await DeviceReport.collect();
    log.info('app', report.oneLine());
  } catch (e, s) {
    log.error('app', 'Kunde inte läsa enhetsinfo', error: e, stack: s);
  }
}
