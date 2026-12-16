import 'dart:ffi' show Abi;
import 'dart:io';

import 'package:device_info_plus/device_info_plus.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../ai/gemma_settings.dart';

/// Facts about the app and the phone that matter when the AI fails:
/// versions, model, Android, ABI, RAM and free storage. No personal data.
class DeviceReport {
  const DeviceReport(this.lines);

  /// Label → value, in the order to show them.
  final Map<String, String> lines;

  /// Every label [lines] can have, in order.
  static const labels = [
    'Appversion',
    'Dart',
    'Enhet',
    'Android',
    'System',
    'Fysisk enhet',
    'ABI',
    'Enhetens ABI:er',
    'RAM (Android)',
    'RAM (MemTotal)',
    'Lagring',
    'Språk',
  ];

  static Future<DeviceReport>? _cached;

  /// Collected once per app run. Never throws.
  static Future<DeviceReport> collect() => _cached ??= _collect();

  static Future<DeviceReport> _collect() async {
    final out = <String, String>{};
    try {
      final p = await PackageInfo.fromPlatform();
      out['Appversion'] = '${p.version} (bygge ${p.buildNumber})';
    } catch (e) {
      out['Appversion'] = 'okänd (${e.runtimeType})';
    }
    out['Dart'] = Platform.version.split(' ').first;
    out['ABI'] = Abi.current().toString();
    out['Språk'] = Platform.localeName;
    if (Platform.isAndroid) {
      try {
        final a = await DeviceInfoPlugin().androidInfo;
        out['Enhet'] = '${a.manufacturer} ${a.model} (${a.device}, '
            '${a.hardware}, ${a.board})';
        out['Android'] = '${a.version.release} (API ${a.version.sdkInt})';
        out['Fysisk enhet'] = a.isPhysicalDevice ? 'ja' : 'nej (emulator)';
        out['Enhetens ABI:er'] = a.supportedAbis.join(', ');
        out['RAM (Android)'] = '${formatBytes(a.physicalRamSize * 1024 * 1024)}'
            ', ledigt ${formatBytes(a.availableRamSize * 1024 * 1024)}'
            '${a.isLowRamDevice ? ', lågminnesenhet' : ''}';
        out['Lagring'] = 'ledigt ${formatBytes(a.freeDiskSize)} av '
            '${formatBytes(a.totalDiskSize)}';
      } catch (e) {
        out['Enhet'] = 'okänd (${e.runtimeType})';
      }
    } else {
      out['System'] = '${Platform.operatingSystem} '
          '${Platform.operatingSystemVersion}';
    }
    final ram = await GemmaSettings.readTotalRam();
    out['RAM (MemTotal)'] = ram == null ? 'okänt' : formatBytes(ram);
    return DeviceReport(out);
  }

  /// Bytes in Swedish style: `7,6 GB`, `512 MB`.
  static String formatBytes(int bytes) {
    if (bytes <= 0) return 'okänt';
    const gb = 1024 * 1024 * 1024;
    const mb = 1024 * 1024;
    if (bytes >= gb) {
      return '${(bytes / gb).toStringAsFixed(1).replaceAll('.', ',')} GB';
    }
    return '${(bytes / mb).round()} MB';
  }

  /// One line, for the start entry in the log.
  String oneLine() =>
      lines.entries.map((e) => '${e.key}: ${e.value}').join('; ');
}
