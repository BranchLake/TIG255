import 'package:flutter_test/flutter_test.dart';
import 'package:shelter/agent/passage.dart';

Passage _p(int pageIndex, String page) => Passage(
  chunkId: 'X#1',
  sectionId: 'X',
  sectionTitle: 'Titel',
  sourceId: 'S',
  sourceTitle: 'Källa',
  page: page,
  pageIndex: pageIndex,
  text: 't',
  libraryVersion: 'v',
);

void main() {
  test('citation has the page for PDF sources', () {
    expect(_p(12, '10').citation, 'Källa, Titel, s. 10');
    expect(_p(12, '10').toToolJson()['page'], '10');
  });

  test('web passages are cited without a page', () {
    expect(_p(0, '0').citation, 'Källa, Titel');
    expect(_p(0, '0').toToolJson().containsKey('page'), isFalse);
  });
}
