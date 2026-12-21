import 'package:flutter_test/flutter_test.dart';
import 'package:shelter/guide/step_list.dart';
import 'package:shelter/language.dart';
import 'package:shelter/library/library.dart';
import 'package:shelter/vision/scan/equipment_catalog.dart';

import '../../ui/guide/guide_test_app.dart';

void main() {
  late Map<String, int> imagesBySection;
  late GuideContentForTest guide;

  setUp(() {
    final content = loadRealGuide();
    guide = (library: content.library, steps: content.steps.steps);
    imagesBySection = {};
    for (final f in content.library.allFigures()) {
      if (f.kind != FigureKind.figure || f.assetPath == null) continue;
      imagesBySection[f.sectionId] = (imagesBySection[f.sectionId] ?? 0) + 1;
    }
  });

  test('every catalog section is in the library and has a figure image', () {
    for (final item in equipmentCatalog) {
      expect(item.sectionIds, isNotEmpty, reason: item.id);
      for (final s in item.sectionIds) {
        expect(guide.library.section(s), isNotNull, reason: '$s (${item.id})');
        expect(imagesBySection[s] ?? 0, greaterThan(0),
            reason: '$s (${item.id}) has no figure image');
      }
    }
  });

  test('every section with figure images is in the catalog or excluded', () {
    final mapped = itemsBySection(equipmentCatalog);
    final unmapped = [
      for (final s in imagesBySection.keys)
        if (!mapped.containsKey(s) && !isExcludedFigureSection(s)) s,
    ];
    expect(unmapped, isEmpty);
  });

  test('no section belongs to two items, and ids are unique', () {
    final seen = <String>{};
    for (final item in equipmentCatalog) {
      for (final s in item.sectionIds) {
        expect(seen.add(s), isTrue, reason: '$s twice');
      }
    }
    final ids = equipmentCatalog.map((i) => i.id).toList();
    expect(ids.toSet(), hasLength(ids.length));
  });

  test('the SR15 construction drawings (23 figures) are left out', () {
    final sr15 = imagesBySection.entries
        .where((e) => e.key.startsWith('SR15:'))
        .fold<int>(0, (n, e) => n + e.value);
    expect(sr15, 23);
    expect(isExcludedFigureSection('SR15:6:42'), isTrue);
    for (final item in equipmentCatalog) {
      expect(item.sectionIds.where((s) => s.startsWith('SR15:')), isEmpty);
    }
  });

  test('step ids are real steps, and every step citing a catalog section '
      'is listed on its item', () {
    final stepIds = {for (final s in guide.steps) s.id};
    for (final item in equipmentCatalog) {
      for (final id in item.stepIds) {
        expect(stepIds, contains(id), reason: '${item.id}: $id');
      }
      for (final step in guide.steps) {
        if (step.sourceIds.any(item.sectionIds.contains)) {
          expect(item.stepIds, contains(step.id),
              reason: '${step.id} cites a section of ${item.id}');
        }
      }
    }
  });

  test('names come in Swedish and English', () {
    for (final item in equipmentCatalog) {
      expect(item.svName, isNotEmpty);
      expect(item.enName, isNotEmpty);
      expect(item.name, item.svName); // tests run in Swedish
    }
    expect(isEnglish, isFalse);
  });
}

typedef GuideContentForTest = ({
  LibraryRepository library,
  List<GuideStep> steps,
});
