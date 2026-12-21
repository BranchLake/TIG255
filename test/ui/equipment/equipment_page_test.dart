import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shelter/equipment/equipment_controller.dart';
import 'package:shelter/equipment/equipment_pickers.dart';
import 'package:shelter/language.dart';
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
    steps: const [
      StepOption('s1', 'Rensa utrymmet', enTitle: 'Clear the space'),
      StepOption(
        's2',
        'Kontrollera ventilationen',
        enTitle: 'Check the ventilation',
      ),
    ],
    sanitize: (b) async => b,
  );

  setUp(() {
    db = ShelterDatabase.openInMemory();
    dir = Directory.systemTemp.createTempSync('equip');
    final src = File('${dir.path}/src.pdf')
      ..writeAsBytesSync(List.filled(2048, 7));
    pickers = FakePickers(docPath: src.path);
    addTearDown(() {
      db.close();
      dir.deleteSync(recursive: true);
    });
  });

  Future<void> pump(WidgetTester tester, EquipmentController? c) =>
      tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: EquipmentPage(controller: c)),
        ),
      );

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

  // "Koppla till steg": the picker and its feedback.
  group('Koppla till steg', () {
    Future<EquipmentController> withPhoto(
      WidgetTester tester, {
      String? linkedTo,
    }) async {
      final c = make();
      await pump(tester, c);
      await tester.runAsync(() => c.addPhoto(PhotoSource.gallery));
      if (linkedTo != null) c.linkPhoto(c.photos.single, linkedTo);
      await tester.pump();
      return c;
    }

    Future<void> openPicker(WidgetTester tester, String menuText) async {
      await tester.tap(find.byIcon(Icons.more_vert));
      await tester.pumpAndSettle();
      await tester.tap(find.text(menuText));
      await tester.pumpAndSettle();
    }

    ListTile row(WidgetTester tester, String id) => tester.widget<ListTile>(
      find.descendant(
        of: find.byKey(ValueKey('step-option-$id')),
        matching: find.byType(ListTile),
      ),
    );

    testWidgets('dividers, Ingen koppling first, current step selected', (
      tester,
    ) async {
      await withPhoto(tester, linkedTo: 's2');
      await openPicker(tester, 'Koppla till steg');

      final dialog = find.byType(AlertDialog);
      expect(
        find.descendant(of: dialog, matching: find.text('Koppla till steg')),
        findsOneWidget,
      );
      // A line above and below the list, one under "Ingen koppling" and one
      // between the two steps.
      expect(
        find.descendant(of: dialog, matching: find.byType(Divider)),
        findsNWidgets(4),
      );

      final none = tester.getTopLeft(find.text('Ingen koppling')).dy;
      final first = tester.getTopLeft(find.text('Rensa utrymmet')).dy;
      final second = tester
          .getTopLeft(find.text('Kontrollera ventilationen'))
          .dy;
      expect(none, lessThan(first));
      expect(first, lessThan(second));
      expect(find.byIcon(Icons.link_off), findsOneWidget);

      expect(row(tester, 's2').selected, isTrue);
      expect(row(tester, 's1').selected, isFalse);
      expect(row(tester, 'none').selected, isFalse);
      expect(find.byIcon(Icons.radio_button_checked), findsOneWidget);
      expect(find.byIcon(Icons.radio_button_unchecked), findsNWidgets(2));
      for (final id in ['none', 's1', 's2']) {
        expect(
          tester.getSize(find.byKey(ValueKey('step-option-$id'))).height,
          greaterThanOrEqualTo(48),
        );
      }
    });

    testWidgets('an unlinked photo has Ingen koppling selected', (
      tester,
    ) async {
      await withPhoto(tester);
      await openPicker(tester, 'Koppla till steg');
      expect(row(tester, 'none').selected, isTrue);
      expect(row(tester, 's1').selected, isFalse);
    });

    testWidgets('tapping a step links it and confirms', (tester) async {
      final c = await withPhoto(tester);
      await openPicker(tester, 'Koppla till steg');
      await tester.tap(find.text('Rensa utrymmet'));
      await tester.pumpAndSettle();

      expect(find.byType(AlertDialog), findsNothing);
      expect(c.photos.single.stepId, 's1');
      expect(find.text('Kopplad till: Rensa utrymmet'), findsOneWidget);
      expect(find.text('Steg: Rensa utrymmet'), findsOneWidget);
    });

    testWidgets('Ingen koppling removes the link and confirms', (tester) async {
      final c = await withPhoto(tester, linkedTo: 's1');
      expect(find.text('Steg: Rensa utrymmet'), findsOneWidget);
      await openPicker(tester, 'Koppla till steg');
      await tester.tap(find.text('Ingen koppling'));
      await tester.pumpAndSettle();

      expect(find.byType(AlertDialog), findsNothing);
      expect(c.photos.single.stepId, isNull);
      expect(find.text('Kopplingen togs bort'), findsOneWidget);
      expect(find.text('Ej kopplad till något steg'), findsOneWidget);
    });

    testWidgets('choosing the current step again just closes', (tester) async {
      final c = await withPhoto(tester, linkedTo: 's2');
      await openPicker(tester, 'Koppla till steg');
      await tester.tap(find.text('Kontrollera ventilationen'));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.byType(AlertDialog), findsNothing);
      expect(c.photos.single.stepId, 's2');
      expect(
        find.text('Kopplad till: Kontrollera ventilationen'),
        findsOneWidget,
      );
    });

    testWidgets('Avbryt keeps the link', (tester) async {
      final c = await withPhoto(tester, linkedTo: 's1');
      await openPicker(tester, 'Koppla till steg');
      await tester.tap(find.text('Avbryt'));
      await tester.pumpAndSettle();
      expect(c.photos.single.stepId, 's1');
      expect(find.byType(SnackBar), findsNothing);
    });

    testWidgets('English texts', (tester) async {
      LanguageSettings.instance = LanguageSettings(store: _MemStore());
      addTearDown(() => LanguageSettings.instance = LanguageSettings());
      await LanguageSettings.instance.select(AppLanguage.en);

      final c = await withPhoto(tester, linkedTo: 's1');
      await tester.tap(find.byIcon(Icons.more_vert));
      await tester.pumpAndSettle();
      for (final t in ['Open', 'Rename', 'Link to step', 'Delete']) {
        expect(find.text(t), findsOneWidget);
      }
      await tester.tap(find.text('Link to step'));
      await tester.pumpAndSettle();
      expect(find.text('No link'), findsOneWidget);
      expect(find.text('The photo belongs to no step'), findsOneWidget);
      expect(find.text('Clear the space'), findsOneWidget);
      expect(find.text('Cancel'), findsOneWidget);

      await tester.tap(find.text('Check the ventilation'));
      await tester.pumpAndSettle();
      expect(c.photos.single.stepId, 's2');
      expect(find.text('Linked to: Check the ventilation'), findsOneWidget);

      await tester.tap(find.byIcon(Icons.more_vert));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Link to step'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('No link'));
      await tester.pumpAndSettle();
      expect(find.text('Link removed'), findsOneWidget);
    });
  });

  group('item menu', () {
    testWidgets('icons, a line before Ta bort, Ta bort in the error colour', (
      tester,
    ) async {
      final c = make();
      await pump(tester, c);
      await tester.runAsync(() => c.addPhoto(PhotoSource.gallery));
      await tester.pump();
      await tester.tap(find.byIcon(Icons.more_vert));
      await tester.pumpAndSettle();

      for (final icon in [
        Icons.open_in_new,
        Icons.edit_outlined,
        Icons.link,
        Icons.delete_outline,
      ]) {
        expect(find.byIcon(icon), findsOneWidget);
      }
      expect(find.byType(PopupMenuDivider), findsOneWidget);
      expect(
        tester.getTopLeft(find.byType(PopupMenuDivider)).dy,
        allOf(
          greaterThan(tester.getTopLeft(find.text('Koppla till steg')).dy),
          lessThan(tester.getTopLeft(find.text('Ta bort')).dy),
        ),
      );

      final context = tester.element(find.text('Ta bort'));
      final error = Theme.of(context).colorScheme.error;
      expect(tester.widget<Text>(find.text('Ta bort')).style?.color, error);
      expect(
        tester.widget<Icon>(find.byIcon(Icons.delete_outline)).color,
        error,
      );
      for (final key in ['open', 'rename', 'link', 'delete']) {
        expect(
          tester.getSize(find.byKey(ValueKey('menu-$key'))).height,
          greaterThanOrEqualTo(48),
        );
      }
    });

    testWidgets('a document has no Koppla till steg', (tester) async {
      final c = make();
      await pump(tester, c);
      await tester.runAsync(c.addDocument);
      await tester.pump();
      await tester.tap(find.byIcon(Icons.more_vert));
      await tester.pumpAndSettle();
      expect(find.text('Öppna'), findsOneWidget);
      expect(find.text('Byt namn'), findsOneWidget);
      expect(find.text('Koppla till steg'), findsNothing);
      expect(find.text('Ta bort'), findsOneWidget);
    });

    testWidgets('Byt namn renames the photo', (tester) async {
      final c = make();
      await pump(tester, c);
      await tester.runAsync(() => c.addPhoto(PhotoSource.gallery));
      await tester.pump();
      await tester.tap(find.byIcon(Icons.more_vert));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Byt namn'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'Dörren');
      await tester.tap(find.text('Spara'));
      await tester.pumpAndSettle();
      expect(c.photos.single.label, 'Dörren');
      expect(find.text('Dörren'), findsOneWidget);
    });

    testWidgets('Öppna opens the document details', (tester) async {
      final c = make();
      await pump(tester, c);
      await tester.runAsync(c.addDocument);
      await tester.pump();
      await tester.tap(find.byIcon(Icons.more_vert));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Öppna'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Storlek:'), findsOneWidget);
    });
  });
}

class _MemStore implements LanguageStore {
  @override
  Future<String?> read() async => null;
  @override
  Future<void> write(String language) async {}
}
