import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shelter/ui/scan/scan_page.dart';
import 'package:shelter/ui/scan/scan_session_controller.dart'
    show missingItemsHint;
import 'package:shelter/ui/scan/scan_view_state.dart';
import 'package:shelter/ui/theme.dart';
import 'package:shelter/vision/scan/equipment_catalog.dart';

import '../test/ui/scan/fake_scan_controller.dart';

/// A library figure from assets, as a guess thumbnail.
Uint8List figureBytes(String file) =>
    File('assets/library/figures/$file').readAsBytesSync();

/// The items found in the scan screenshots.
const scanShotFound = {'skyddsdorr', 'ventilationsaggregat', 'filter'};

ScanItem _item(String id) => equipmentCatalog.firstWhere((i) => i.id == id);

/// The real catalog (22 items), with [found] ticked, as the controller
/// builds it.
List<ScanCoverageItem> catalogCoverage([Set<String> found = scanShotFound]) =>
    [
      for (final i in equipmentCatalog)
        ScanCoverageItem(itemName: i.name, found: found.contains(i.id)),
    ];

/// A live scan as the controller shows it: catalog names in the top 3 and
/// the chips, and the controller's own hint for what is missing.
ScanViewState realScanning({
  Set<String> found = scanShotFound,
  bool checking = true,
  bool torchOn = false,
}) =>
    ScanViewState(
      phase: ScanPhase.scanning,
      checking: checking,
      torchOn: torchOn,
      coaching: missingItemsHint(equipmentCatalog, found),
      top3: [
        ScanGuess(
            itemName: _item('skyddsdorr').name,
            percent: 78,
            figureThumb: figureBytes('MCFU-bild-skyddsrumsdorr-ty3.jpg')),
        ScanGuess(
            itemName: _item('ventilationsaggregat').name,
            percent: 64,
            figureThumb: figureBytes('MCFU-bild-ventilationsaggregatny.jpg')),
        ScanGuess(
            itemName: _item('gastat-dorr').name,
            percent: 51,
            figureThumb: figureBytes('MCFU-bild-gastat-dorr.jpg')),
      ],
      coverage: catalogCoverage(found),
    );

/// The scan page with [state] over a painted stand-in for the camera.
/// Animations are frozen, so the "checking" spinner lets the screen settle.
Widget scanScreen(ScanViewState state, {bool bright = false}) => TickerMode(
    enabled: false,
    child: MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: buildShelterTheme(),
      home: ScanPage(
        controller: FakeScanController(state),
        preview: (_) => CustomPaint(
            painter: _RoomPainter(bright: bright), child: const SizedBox.expand()),
      ),
    ));

/// Decodes the Image.memory thumbnails, which a widget test does not do on
/// its own.
Future<void> decodeImages(WidgetTester tester) async {
  await tester.runAsync(() async {
    for (final e in find.byType(Image).evaluate()) {
      await precacheImage((e.widget as Image).image, e);
    }
  });
  await tester.pumpAndSettle();
}

/// A rough shelter room: a wall, a floor, a door and a ventilation unit.
/// Dark (a dim cellar) or bright (a lit, pale wall), to check that the
/// overlay reads over both.
class _RoomPainter extends CustomPainter {
  _RoomPainter({required this.bright});

  final bool bright;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final wall = bright ? const Color(0xFFE8E4DC) : const Color(0xFF2B2A28);
    final floor = bright ? const Color(0xFFC9C3B8) : const Color(0xFF1A1918);
    canvas.drawRect(Offset.zero & size, Paint()..color = wall);
    canvas.drawRect(Rect.fromLTRB(0, h * 0.72, w, h), Paint()..color = floor);
    // A lamp's light on the wall.
    canvas.drawCircle(
        Offset(w * 0.7, h * 0.25),
        w * 0.45,
        Paint()
          ..shader = RadialGradient(colors: [
            (bright ? Colors.white : const Color(0xFF6B655A)),
            wall,
          ]).createShader(Rect.fromCircle(
              center: Offset(w * 0.7, h * 0.25), radius: w * 0.45)));
    // The shelter door, with its levers.
    final door = Rect.fromLTWH(w * 0.08, h * 0.22, w * 0.42, h * 0.5);
    canvas.drawRect(door,
        Paint()..color = bright ? const Color(0xFF8A9199) : const Color(0xFF4A4F55));
    final lever = Paint()
      ..color = bright ? const Color(0xFFB03A2E) : const Color(0xFF7A2820)
      ..strokeWidth = 10;
    canvas.drawLine(Offset(door.right - 30, door.top + 60),
        Offset(door.right - 30, door.top + 140), lever);
    canvas.drawLine(Offset(door.right - 30, door.bottom - 140),
        Offset(door.right - 30, door.bottom - 60), lever);
    // The ventilation unit on the wall.
    canvas.drawRRect(
        RRect.fromRectAndRadius(
            Rect.fromLTWH(w * 0.58, h * 0.36, w * 0.32, h * 0.16),
            const Radius.circular(6)),
        Paint()..color = bright ? const Color(0xFF3D6B4F) : const Color(0xFF24402F));
  }

  @override
  bool shouldRepaint(_RoomPainter old) => old.bright != bright;
}
