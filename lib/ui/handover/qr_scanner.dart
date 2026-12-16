import 'package:material_ui/material_ui.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../platform_features.dart';

/// Why the camera could not scan.
enum QrScanProblem { permissionDenied, unavailable }

/// Builds the camera view. Call [onCode] with the text of a scanned code and
/// [onProblem] if the camera can't be used. The real one uses
/// `mobile_scanner`; tests pass a fake.
typedef QrScannerBuilder =
    Widget Function(
      BuildContext context,
      ValueChanged<String> onCode,
      ValueChanged<QrScanProblem> onProblem,
    );

/// The camera scanner (needs a device). Where the platform can't scan
/// (Windows), it reports [QrScanProblem.unavailable] at once.
Widget cameraScannerBuilder(
  BuildContext context,
  ValueChanged<String> onCode,
  ValueChanged<QrScanProblem> onProblem,
) {
  if (!PlatformFeatures.qrScanner) {
    return _ReportProblem(
      problem: QrScanProblem.unavailable,
      onProblem: onProblem,
    );
  }
  return MobileScanner(
    onDetect: (capture) {
      for (final b in capture.barcodes) {
        final text = b.rawValue;
        if (text != null && text.isNotEmpty) {
          onCode(text);
          return;
        }
      }
    },
    errorBuilder: (context, error) => _ReportProblem(
      problem: error.errorCode == MobileScannerErrorCode.permissionDenied
          ? QrScanProblem.permissionDenied
          : QrScanProblem.unavailable,
      onProblem: onProblem,
    ),
  );
}

class _ReportProblem extends StatefulWidget {
  const _ReportProblem({required this.problem, required this.onProblem});

  final QrScanProblem problem;
  final ValueChanged<QrScanProblem> onProblem;

  @override
  State<_ReportProblem> createState() => _ReportProblemState();
}

class _ReportProblemState extends State<_ReportProblem> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.onProblem(widget.problem);
    });
  }

  @override
  Widget build(BuildContext context) => const SizedBox.expand();
}
