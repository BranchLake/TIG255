import 'package:camera/camera.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shelter/ui/scan/scan_camera_view.dart';
import 'package:shelter/ui/scan/scan_frame.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('FrameThrottle', () {
    test('lets through at most 2 frames a second', () {
      var now = Duration.zero;
      final t = FrameThrottle(maxPerSecond: 2, clock: () => now);
      var admitted = 0;
      // 30 fps for 3 seconds.
      for (var i = 0; i < 90; i++) {
        now = Duration(microseconds: i * 1000000 ~/ 30);
        if (t.admit()) admitted++;
      }
      expect(admitted, inInclusiveRange(5, 6));
    });

    test('the first frame always passes, and reset lets the next pass', () {
      var now = const Duration(seconds: 10);
      final t = FrameThrottle(clock: () => now);
      expect(t.admit(), isTrue);
      now += const Duration(milliseconds: 100);
      expect(t.admit(), isFalse);
      t.reset();
      expect(t.admit(), isTrue);
      now += const Duration(milliseconds: 500);
      expect(t.admit(), isTrue);
    });
  });

  group('ScanCamera.rotationFor', () {
    const back = CameraDescription(
        name: '0',
        lensDirection: CameraLensDirection.back,
        sensorOrientation: 90);
    const front = CameraDescription(
        name: '1',
        lensDirection: CameraLensDirection.front,
        sensorOrientation: 270);

    test('back camera', () {
      expect(ScanCamera.rotationFor(back, DeviceOrientation.portraitUp), 90);
      expect(ScanCamera.rotationFor(back, DeviceOrientation.landscapeLeft), 0);
      expect(
          ScanCamera.rotationFor(back, DeviceOrientation.portraitDown), 270);
      expect(
          ScanCamera.rotationFor(back, DeviceOrientation.landscapeRight), 180);
    });

    test('front camera', () {
      expect(ScanCamera.rotationFor(front, DeviceOrientation.portraitUp), 270);
      expect(
          ScanCamera.rotationFor(front, DeviceOrientation.landscapeLeft), 0);
    });
  });

  test('no cameras is a noCamera problem', () async {
    final camera = ScanCamera(cameras: () async => []);
    await expectLater(
        camera.open(),
        throwsA(isA<ScanCameraException>().having(
            (e) => e.problem, 'problem', ScanCameraProblem.noCamera)));
    camera.dispose();
  });

  test('a denied permission from the camera package is permissionDenied',
      () async {
    final camera = ScanCamera(
        cameras: () async =>
            throw CameraException('CameraAccessDenied', 'nej'));
    await expectLater(
        camera.open(),
        throwsA(isA<ScanCameraException>().having((e) => e.problem, 'problem',
            ScanCameraProblem.permissionDenied)));
    camera.dispose();
  });
}
