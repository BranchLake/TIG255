import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shelter/ui/theme.dart';
import 'package:shelter/equipment/equipment_controller.dart';
import 'package:shelter/equipment/equipment_pickers.dart';
import 'package:shelter/storage/storage.dart';
import 'package:shelter/ui/equipment/equipment_page.dart';

import 'screenshot_helper.dart';

class _Pickers implements EquipmentPickers {
  @override
  Future<Uint8List?> pickPhoto(PhotoSource source) async =>
      Uint8List.fromList([1]);
  @override
  Future<PickedFile?> pickDocument() async => null;
}

void main() {
  setUpAll(loadAppFonts);

  Widget page(EquipmentController? c) => MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: buildShelterTheme(),
        darkTheme: buildShelterDarkTheme(),
        home: Scaffold(
          appBar: AppBar(title: const Text('Dokument')),
          body: EquipmentPage(controller: c),
        ),
      );

  testWidgets('4.1 Dokument – tom', (tester) async {
    await pumpPhone(tester, page(null));
    await saveScreenshot(tester, '4_1_dokument_tom');
  });

  testWidgets('4.1 Dokument – med innehåll', (tester) async {
    final db = ShelterDatabase.openInMemory();
    final dir = Directory.systemTemp.createTempSync('equip');
    addTearDown(() {
      db.close();
      dir.deleteSync(recursive: true);
    });
    final pdf = File('${dir.path}/ventilation.pdf')
      ..writeAsBytesSync(List.filled(1500 * 1024, 1));
    db.media.add(filePath: '${dir.path}/a.png', kind: MediaKind.photo, label: 'Dörr mot trapphuset', stepId: 's1');
    db.media.add(filePath: '${dir.path}/b.png', kind: MediaKind.photo);
    db.documents.add(filePath: pdf.path, title: 'ventilation.pdf');
    final c = EquipmentController(
      media: db.media,
      documents: db.documents,
      pickers: _Pickers(),
      directory: dir,
      steps: const [StepOption('s1', 'Täta dörrar')],
    );
    await pumpPhone(tester, page(c));
    await saveScreenshot(tester, '4_1_dokument_med_innehall');
  });
}
