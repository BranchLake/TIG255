import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shelter/equipment/equipment_controller.dart';
import 'package:shelter/equipment/equipment_pickers.dart';
import 'package:shelter/storage/storage.dart';
import 'package:shelter/ui/equipment/equipment_page.dart';

class FakePickers implements EquipmentPickers {
  FakePickers({this.docPath});
  String? docPath;

  @override
  Future<Uint8List?> pickPhoto(PhotoSource source) async =>
      Uint8List.fromList([1, 2, 3]);

  @override
  Future<PickedFile?> pickDocument() async =>
      docPath == null ? null : PickedFile(name: 'plan.pdf', path: docPath!);
}

void main() {
  late ShelterDatabase db;
  late Directory dir;
  late FakePickers pickers;

  EquipmentController make() => EquipmentController(
        media: db.media,
        documents: db.documents,
        pickers: pickers,
        directory: dir,
        steps: const [StepOption('s1', 'Rensa utrymmet')],
        sanitize: (b) async => b,
      );

  setUp(() {
    db = ShelterDatabase.openInMemory();
    dir = Directory.systemTemp.createTempSync('equip');
    final src = File('${dir.path}/src.pdf')..writeAsBytesSync(List.filled(2048, 7));
    pickers = FakePickers(docPath: src.path);
    addTearDown(() {
      db.close();
      dir.deleteSync(recursive: true);
    });
  });

  Future<void> pump(WidgetTester tester, EquipmentController? c) =>
      tester.pumpWidget(MaterialApp(
        home: Scaffold(body: EquipmentPage(controller: c)),
      ));

  testWidgets('empty state in Swedish', (tester) async {
    await pump(tester, make());
    expect(find.text('Inga referensfoton än'), findsOneWidget);
    expect(find.text('Inga egna dokument än'), findsOneWidget);
  });

  testWidgets('lists added photo and document', (tester) async {
    final c = make();
    await pump(tester, c);
    await tester.runAsync(() async {
      await c.addPhoto(PhotoSource.gallery);
      await c.addDocument();
    });
    await tester.pump();
    expect(find.text('Foto'), findsOneWidget);
    expect(find.text('Ej kopplad till något steg'), findsOneWidget);
    expect(find.text('plan.pdf'), findsOneWidget);
    expect(find.textContaining('2,0 kB'), findsOneWidget);
    expect(db.media.listUnassigned(), hasLength(1));
  });

  testWidgets('delete asks for confirmation', (tester) async {
    final c = make();
    await pump(tester, c);
    await tester.runAsync(c.addDocument);
    await tester.pump();

    Future<void> startDelete() async {
      await tester.tap(find.byIcon(Icons.more_vert));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ta bort'));
      await tester.pumpAndSettle();
    }

    await startDelete();
    expect(find.textContaining('Vill du ta bort'), findsOneWidget);
    await tester.tap(find.text('Avbryt'));
    await tester.pumpAndSettle();
    expect(db.documents.list(), hasLength(1));

    await startDelete();
    await tester.tap(find.widgetWithText(TextButton, 'Ta bort'));
    await tester.pumpAndSettle();
    expect(db.documents.list(), isEmpty);
    expect(find.text('Inga egna dokument än'), findsOneWidget);
  });
}
