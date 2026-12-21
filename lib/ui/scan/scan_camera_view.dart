import 'dart:async';

import 'package:camera/camera.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../diagnostics/diag_log.dart';
import 'scan_frame.dart';

/// Why the camera could not be opened.
enum ScanCameraProblem {
  /// The user said no to the camera (the camera package's
  /// `CameraAccessDenied` and its relatives).
  permissionDenied,

  /// The phone has no camera.
  noCamera,

  /// Anything else.
  failed,
}

class ScanCameraException implements Exception {
  const ScanCameraException(this.problem, [this.detail]);

  final ScanCameraProblem problem;
  final String? detail;

  @override
  String toString() => 'ScanCameraException($problem, $detail)';
}

/// The live camera for "Skanna skyddsrummet": the back camera at about
/// 640 × 480 (the `medium` preset), NV21 frames, and the torch.
///
/// It releases the camera when the app goes to the background and opens it
/// again, with the same torch and frame stream, when the app comes back.
/// [ScanCameraView] shows its preview.
///
/// The ScanController implementation owns it: it calls [open] for the
/// permission, listens to [frames], and calls [startFrames], [stopFrames]
/// and [setTorch].
class ScanCamera extends ChangeNotifier with WidgetsBindingObserver {
  ScanCamera({
    this.maxFramesPerSecond = 2,
    this.resolution = ResolutionPreset.medium,
    Future<List<CameraDescription>> Function()? cameras,
  }) : _cameras = cameras ?? availableCameras;

  /// At most this many frames a second reach [frames]; the rest are dropped.
  final int maxFramesPerSecond;
  final ResolutionPreset resolution;
  final Future<List<CameraDescription>> Function() _cameras;

  final _frames = StreamController<ScanFrame>.broadcast();
  late final _throttle = FrameThrottle(maxPerSecond: maxFramesPerSecond);

  CameraController? _controller;
  bool _wanted = false;
  bool _streaming = false;
  bool _torchOn = false;
  bool _observing = false;
  bool _disposed = false;
  Future<void> _queue = Future.value();

  /// The camera package's controller while the camera is open, else null.
  CameraController? get controller => _controller;

  /// Whether the camera is open and showing a preview.
  bool get isOpen => _controller?.value.isInitialized ?? false;

  bool get torchOn => _torchOn;

  /// Raw frames, at most [maxFramesPerSecond] a second, while
  /// [startFrames] is in effect.
  Stream<ScanFrame> get frames => _frames.stream;

  /// Runs [op] after the operations before it, so that opening, releasing
  /// and the stream never overlap.
  Future<T> _serial<T>(Future<T> Function() op) {
    final result = _queue.then((_) => op());
    _queue = result.then((_) {}, onError: (_) {});
    return result;
  }

  /// Asks for the camera permission (the first time) and opens the back
  /// camera. Throws a [ScanCameraException].
  Future<void> open() => _serial(() async {
        _wanted = true;
        if (!_observing) {
          WidgetsBinding.instance.addObserver(this);
          _observing = true;
        }
        await _init();
      });

  Future<void> _init() async {
    if (_controller != null || _disposed) return;
    final List<CameraDescription> all;
    try {
      all = await _cameras();
    } on CameraException catch (e) {
      throw _problem(e);
    }
    final back = all
            .where((c) => c.lensDirection == CameraLensDirection.back)
            .firstOrNull ??
        all.firstOrNull;
    if (back == null) {
      throw const ScanCameraException(ScanCameraProblem.noCamera);
    }
    final c = CameraController(
      back,
      resolution,
      enableAudio: false,
      imageFormatGroup: ImageFormatGroup.nv21,
    );
    try {
      await c.initialize();
    } on CameraException catch (e) {
      await c.dispose();
      throw _problem(e);
    }
    if (_disposed || !_wanted) {
      await c.dispose();
      return;
    }
    _controller = c;
    if (_torchOn) await _applyTorch(c, true);
    if (_streaming) await _startStream(c);
    notifyListeners();
  }

  static ScanCameraException _problem(CameraException e) {
    const deniedCodes = {
      'CameraAccessDenied',
      'CameraAccessDeniedWithoutPrompt',
      'CameraAccessRestricted',
    };
    return ScanCameraException(
        deniedCodes.contains(e.code)
            ? ScanCameraProblem.permissionDenied
            : ScanCameraProblem.failed,
        '${e.code}: ${e.description}');
  }

  /// Starts sending frames to [frames].
  Future<void> startFrames() => _serial(() async {
        _streaming = true;
        final c = _controller;
        if (c != null && !c.value.isStreamingImages) await _startStream(c);
      });

  /// Stops sending frames.
  Future<void> stopFrames() => _serial(() async {
        _streaming = false;
        final c = _controller;
        if (c != null && c.value.isStreamingImages) await c.stopImageStream();
      });

  Future<void> _startStream(CameraController c) async {
    _throttle.reset();
    await c.startImageStream((image) {
      if (!_frames.hasListener || !_throttle.admit()) return;
      _frames.add(ScanFrame(
        planes: [
          for (final p in image.planes)
            ScanFramePlane(
                bytes: p.bytes,
                bytesPerRow: p.bytesPerRow,
                bytesPerPixel: p.bytesPerPixel),
        ],
        width: image.width,
        height: image.height,
        rotationDegrees:
            rotationFor(c.description, c.value.deviceOrientation),
      ));
    });
  }

  /// Turns the torch on or off. Returns whether it is on afterwards: a
  /// phone without a torch stays off.
  Future<bool> setTorch(bool on) => _serial(() async {
        final c = _controller;
        if (c == null) {
          _torchOn = on;
        } else {
          await _applyTorch(c, on);
        }
        notifyListeners();
        return _torchOn;
      });

  Future<void> _applyTorch(CameraController c, bool on) async {
    try {
      await c.setFlashMode(on ? FlashMode.torch : FlashMode.off);
      _torchOn = on;
    } on CameraException catch (e) {
      DiagLog.instance.warn('Skanna', 'torch failed: ${e.code}');
      _torchOn = false;
    }
  }

  /// Releases the camera, but remembers the torch and the stream.
  Future<void> _release() async {
    final c = _controller;
    if (c == null) return;
    _controller = null;
    notifyListeners();
    try {
      if (c.value.isStreamingImages) await c.stopImageStream();
    } catch (_) {}
    await c.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.hidden:
      case AppLifecycleState.paused:
      case AppLifecycleState.detached:
        _serial(_release);
      case AppLifecycleState.resumed:
        if (_wanted) {
          _serial(_init).catchError((Object e) {
            DiagLog.instance.warn('Skanna', 'camera did not reopen: $e');
          });
        }
      case AppLifecycleState.inactive:
        // Also the permission dialog and the notification shade: keep the
        // camera.
        break;
    }
  }

  /// Releases the camera and forgets the torch and the stream.
  Future<void> close() => _serial(() async {
        _wanted = false;
        _streaming = false;
        _torchOn = false;
        if (_observing) {
          WidgetsBinding.instance.removeObserver(this);
          _observing = false;
        }
        await _release();
      });

  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    unawaited(close().whenComplete(_frames.close));
    super.dispose();
  }

  @override
  void notifyListeners() {
    if (!_disposed) super.notifyListeners();
  }

  /// Clockwise rotation that turns a frame from [camera] upright when the
  /// phone is held in [orientation].
  static int rotationFor(
      CameraDescription camera, DeviceOrientation orientation) {
    final device = switch (orientation) {
      DeviceOrientation.portraitUp => 0,
      DeviceOrientation.landscapeLeft => 90,
      DeviceOrientation.portraitDown => 180,
      DeviceOrientation.landscapeRight => 270,
    };
    final sensor = camera.sensorOrientation;
    return camera.lensDirection == CameraLensDirection.front
        ? (sensor + device) % 360
        : (sensor - device + 360) % 360;
  }
}

/// The live preview of a [ScanCamera], filling the space it gets (cropped,
/// not stretched). Black while the camera opens.
class ScanCameraView extends StatelessWidget {
  const ScanCameraView({super.key, required this.camera});

  final ScanCamera camera;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: camera,
      builder: (context, _) {
        final c = camera.controller;
        if (c == null || !c.value.isInitialized) {
          return const ColoredBox(
            color: Colors.black,
            child: Center(child: CircularProgressIndicator()),
          );
        }
        final landscape = const {
          DeviceOrientation.landscapeLeft,
          DeviceOrientation.landscapeRight,
        }.contains(c.value.deviceOrientation);
        // previewSize is in the sensor's (landscape) orientation.
        final ratio =
            landscape ? c.value.aspectRatio : 1 / c.value.aspectRatio;
        return ColoredBox(
          color: Colors.black,
          child: ClipRect(
            child: SizedBox.expand(
              child: FittedBox(
                fit: BoxFit.cover,
                child: SizedBox(
                  width: 1000 * ratio,
                  height: 1000,
                  child: CameraPreview(c),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
