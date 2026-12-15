import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shelter/equipment/equipment_controller.dart';
import 'package:shelter/equipment/equipment_pickers.dart';
import 'package:shelter/storage/storage.dart';
import 'package:shelter/ui/equipment/equipment_page.dart';

class _P implements EquipmentPickers {
  _P(this.doc);
  final String doc;
  @override
  Future<Uint8List?> pickPhoto(PhotoSource s) async => Uint8List.fromList([1]);
  @override
  Future<PickedFile?> pickDocument() async =>
      PickedFile(name: 'a.pdf', path: doc);
}

void main() {
  test('relink/rename keep id, delete removes file and row, size format', () async {
    final db = ShelterDatabase.openInMemory();
    final dir = Directory.systemTemp.createTempSync('eq2');
    final src = File('${dir.path}/src.pdf')..writeAsBytesSync([1, 2]);
    final store = Directory('${dir.path}/equipment');
    final c = EquipmentController(
        media: db.media, documents: db.documents, pickers: _P(src.path),
        directory: store, steps: const [StepOption('s1', 'Ett')],
        sanitize: (b) async => b);
    await c.addPhoto(PhotoSource.gallery);
    await c.addDocument();
    expect(c.unassignedPhotos.length, 1);
    final p = c.photos.single;
    c.linkPhoto(p, 's1');
    c.renamePhoto(c.photos.single, 'Namn');
    expect(c.photos.single.id, p.id);
    expect(c.photos.single.stepId, 's1');
    expect(c.photos.single.label, 'Namn');
    expect(c.unassignedPhotos, isEmpty);
    c.linkPhoto(c.photos.single, null);
    expect(c.unassignedPhotos.length, 1);
    expect(c.documents.single.filePath.startsWith(store.path), isTrue);
    expect(src.existsSync(), isTrue);
    final paths = [c.photos.single.filePath, c.documents.single.filePath];
    c.deletePhoto(c.photos.single);
    c.deleteDocument(c.documents.single);
    expect(c.photos, isEmpty);
    expect(c.documents, isEmpty);
    expect(paths.any((x) => File(x).existsSync()), isFalse);
    expect(formatFileSize(2516582), '2,4\u00A0MB');
    expect(formatFileSize(1536), '1,5\u00A0kB');
    c.dispose();
    db.close();
    dir.deleteSync(recursive: true);
  });

  testWidgets('null controller, 360 dp, scale 1.3: no overflow', (t) async {
    t.view.physicalSize = const Size(360, 700);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(
      home: MediaQuery(
        data: const MediaQueryData(size: Size(360, 700), textScaler: TextScaler.linear(1.3)),
        child: const Scaffold(body: EquipmentPage()),
      ),
    ));
    expect(find.text('Inga referensfoton än'), findsOneWidget);
    expect(find.text('Inga egna dokument än'), findsOneWidget);
    expect(t.takeException(), isNull);
  });
}
