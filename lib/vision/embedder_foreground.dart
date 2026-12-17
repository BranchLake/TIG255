// background_downloader is flutter_edge_ai's own download engine. It is only
// a direct dependency here so its foreground settings can be applied.
import 'package:background_downloader/background_downloader.dart';

import '../language.dart';
import '../platform_features.dart';

/// Makes flutter_edge_ai's downloads run as an Android foreground service
/// with a notification. flutter_edge_ai only offers that switch for LLM
/// installs (`foreground: true`); the embedder builder has none, so the
/// download was a plain background job that the system stopped. These are the
/// same settings flutter_edge_ai applies for `foreground: true`, for its
/// download group. Best effort: never throws.
Future<void> enableForegroundDownloads() async {
  if (!PlatformFeatures.foregroundDownloads) return;
  try {
    final downloader = FileDownloader();
    await downloader.configure(
      androidConfig: [(Config.runInForeground, Config.always)],
    );
    downloader.configureNotificationForGroup(
      'smart_downloads',
      running: TaskNotification(
        tr('Laddar ner modellen', 'Downloading the model'),
        '{filename}',
      ),
      progressBar: true,
    );
    await downloader.permissions
        .request(PermissionType.notifications)
        .timeout(const Duration(seconds: 10));
  } catch (_) {}
}
