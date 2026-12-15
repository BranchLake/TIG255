import 'package:flutter_test/flutter_test.dart';
import 'package:shelter/library/library.dart';
import 'package:shelter/ui/guide/source_format.dart';

LibrarySection section(
  String id, {
  String? number,
  String title = 'Titel',
  int start = 1,
  int end = 1,
  String? labelStart,
  String? labelEnd,
}) =>
    LibrarySection(
      id: id,
      sourceId: id.split(':').first,
      number: number,
      title: title,
      level: 1,
      ordinal: 1,
      pageStart: start,
      pageEnd: end,
      pageLabelStart: labelStart,
      pageLabelEnd: labelEnd,
      text: '',
      sourceTitle: 'Källa',
      libraryVersion: '2026.12.0',
    );

void main() {
  test('short source names', () {
    expect(sourceShortName('SR15'), 'SR 15');
    expect(sourceShortName('SK16'), 'SK 16');
    expect(sourceShortName('MCF0197'), 'MCF0197');
    expect(sourceShortName('OKK'), 'OKK');
  });

  test('chip labels: number for numbered sections, page otherwise', () {
    expect(sourceChipLabel('SR15:7:41', section('SR15:7:41', number: '7:41')),
        'Källa: SR 15 · 7:41');
    expect(
        sourceChipLabel('SK16:4:14:03',
            section('SK16:4:14:03', number: '4:14:03', start: 34, labelStart: '32')),
        'Källa: SK 16 · 4:14:03');
    expect(
        sourceChipLabel('MCF0197:x', section('MCF0197:x', start: 14)),
        'Källa: MCF0197 · s. 14');
    expect(sourceChipLabel('OKK:y', section('OKK:y', start: 9, labelStart: '7')),
        'Källa: OKK · s. 7');
    // Missing section: only the source.
    expect(sourceChipLabel('SR15:9:99', null), 'Källa: SR 15');
  });

  test('more sources', () {
    expect(moreSourcesLabel(1), '+1 källa');
    expect(moreSourcesLabel(3), '+3 källor');
  });

  test('page ranges use printed page numbers and an en dash', () {
    expect(pageRangeLabel(section('SR15:7:41', start: 105, end: 107)),
        's. 105–107');
    expect(pageRangeLabel(section('a:b', start: 14, end: 14)), 's. 14');
    expect(
        pageRangeLabel(section('SK16:c',
            start: 34, end: 55, labelStart: '32', labelEnd: '53')),
        's. 32–53');
  });

  test('section heading', () {
    expect(sectionHeading(section('SR15:7:41', number: '7:41',
            title: 'Grundutrustning')),
        '7:41 Grundutrustning');
    expect(sectionHeading(section('MCF0197:x', title: 'TIPS!')), 'TIPS!');
  });

  test('figure label', () {
    const fig = LibraryFigure(
      id: 'SK16:fig03.1a',
      sourceId: 'SK16',
      sectionId: 'SK16:4:14:03',
      kind: FigureKind.figure,
      number: '03.1a',
      label: 'Figur 03.1a',
      page: 34,
      libraryVersion: '2026.12.0',
    );
    expect(figureLabel(fig), 'Biblioteksbild SK 16 fig. 03.1a');
    expect(libraryVersionLabel('2026.12.0'), 'Biblioteksversion 2026.12.0');
  });
}
