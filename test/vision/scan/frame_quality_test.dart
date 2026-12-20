import 'package:flutter_test/flutter_test.dart';
import 'package:shelter/vision/scan/frame_quality.dart';

import 'scan_test_frames.dart';

void main() {
  test('a dim frame is too dark, and the reason suggests the torch', () {
    final q = assessFrame(darkFrame(1));
    expect(q.meanLuma, lessThan(tooDarkMeanLuma));
    expect(q.rejection, FrameRejection.tooDark);
    expect(q.rejection!.label, contains('ficklampan'));
  });

  test('a smooth gradient is blurry', () {
    final q = assessFrame(blurryFrame());
    expect(q.meanLuma, greaterThan(tooDarkMeanLuma));
    expect(q.sharpness, lessThan(minSharpness));
    expect(q.rejection, FrameRejection.blurry);
  });

  test('a sharp, bright frame is accepted', () {
    final q = assessFrame(sharpFrame(1));
    expect(q.sharpness, greaterThan(minSharpness));
    expect(q.accepted, isTrue);
  });

  test('the same view again is a duplicate; another view is not', () {
    final first = assessFrame(sharpFrame(1));
    final again = assessFrame(sharpFrame(1), lastEmbeddedHash: first.hash);
    expect(again.rejection, FrameRejection.duplicate);
    final other = assessFrame(sharpFrame(2), lastEmbeddedHash: first.hash);
    expect(hammingDistance(first.hash, other.hash),
        greaterThan(duplicateMaxHamming));
    expect(other.accepted, isTrue);
  });

  test('a slightly brighter copy of a view is still a duplicate', () {
    final original = sharpFrame(3);
    final first = assessFrame(original);
    final y = original.yPlane.bytes;
    final brighter = assessFrame(
      nv21Frame(640, 480, (x, yy) => y[yy * 640 + x] + 10),
      lastEmbeddedHash: first.hash,
    );
    expect(brighter.rejection, FrameRejection.duplicate);
  });

  test('darkness wins over blur', () {
    final q = assessFrame(nv21Frame(320, 240, (x, y) => 10));
    expect(q.rejection, FrameRejection.tooDark);
  });

  test('downscaleLuma keeps the aspect ratio and never upscales', () {
    final big = downscaleLuma(sharpFrame(1, w: 1280, h: 720));
    expect((big.width, big.height), (320, 180));
    final small = downscaleLuma(sharpFrame(1, w: 160, h: 120));
    expect((small.width, small.height), (160, 120));
  });

  test('hammingDistance counts differing bits, the sign bit too', () {
    expect(hammingDistance(0, 0), 0);
    expect(hammingDistance(0, 0xFF), 8);
    expect(hammingDistance(-1, 0), 64);
  });
}
