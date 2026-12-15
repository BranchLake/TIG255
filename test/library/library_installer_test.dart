import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart' show FlutterError;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shelter/library/library.dart';

/// Serves assets from memory, like the app's bundle would.
class FakeBundle extends CachingAssetBundle {
  FakeBundle(this.assets);

  final Map<String, Uint8List> assets;
  int loads = 0;

  @override
  Future<ByteData> load(String key) async {
    loads++;
    final bytes = assets[key];
    if (bytes == null) throw FlutterError('Unable to load asset: "$key".');
    return ByteData.sublistView(bytes);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final realDb = File('assets/library/library.sqlite').readAsBytesSync();

  Uint8List manifest(String version) =>
      utf8.encode(jsonEncode({'library_version': version}));

  FakeBundle bundle({String version = '2026.12.0', Uint8List? db}) =>
      FakeBundle({
        LibraryInstaller.manifestAsset: manifest(version),
        LibraryInstaller.databaseAsset: db ?? realDb,
      });

  late Directory base;
  setUp(() => base = Directory.systemTemp.createTempSync('library_install_'));
  tearDown(() => base.deleteSync(recursive: true));

  String versionDir(String v) => '${base.path}/library/$v';
  List<String> installedVersions() =>
      Directory('${base.path}/library')
          .listSync()
          .map((e) => e.path.split(Platform.pathSeparator).last)
          .toList()
        ..sort();

  test('copies the package the first time', () async {
    final result = await LibraryInstaller.install(bundle(), base);
    expect(result.reused, isFalse);
    expect(result.version, '2026.12.0');
    expect(result.path, '${versionDir('2026.12.0')}/library.sqlite');
    expect(File(result.path).readAsBytesSync(), realDb);
    expect(File('${result.path}.tmp').existsSync(), isFalse);
    expect(File('${result.path}.stamp').existsSync(), isTrue);
  });

  test('reuses the copy on the second call', () async {
    final first = await LibraryInstaller.install(bundle(), base);
    final modified = File(first.path).lastModifiedSync();
    final second = await LibraryInstaller.install(bundle(), base);
    expect(second.reused, isTrue);
    expect(second.path, first.path);
    expect(File(second.path).lastModifiedSync(), modified);
  });

  test('installs again when the version changes, and cleans up', () async {
    final old = await LibraryInstaller.install(bundle(), base);
    final next = await LibraryInstaller.install(
      bundle(version: '2027.01.0'),
      base,
    );
    expect(next.reused, isFalse);
    expect(next.path, '${versionDir('2027.01.0')}/library.sqlite');
    expect(installedVersions(), ['2026.12.0', '2027.01.0']);

    await LibraryInstaller.deleteOtherVersions(base, keep: next.version);
    expect(installedVersions(), ['2027.01.0']);
    expect(File(old.path).existsSync(), isFalse);
  });

  test('installs again when the bytes change under the same version', () async {
    await LibraryInstaller.install(bundle(), base);
    final changed = Uint8List.fromList(realDb)..[realDb.length - 1] ^= 0xff;
    final again = await LibraryInstaller.install(bundle(db: changed), base);
    expect(again.reused, isFalse);
    expect(File(again.path).readAsBytesSync(), changed);
    // And back.
    final back = await LibraryInstaller.install(bundle(), base);
    expect(back.reused, isFalse);
    expect(File(back.path).readAsBytesSync(), realDb);
  });

  test('survives a half-written temp file from a crash', () async {
    final dir = Directory(versionDir('2026.12.0'))..createSync(recursive: true);
    File('${dir.path}/library.sqlite.tmp')
        .writeAsBytesSync(realDb.sublist(0, 1000));
    final result = await LibraryInstaller.install(bundle(), base);
    expect(result.reused, isFalse);
    expect(File('${dir.path}/library.sqlite.tmp').existsSync(), isFalse);
    final repo = LibraryRepository.openFile(result.path);
    addTearDown(repo.close);
    expect(repo.section('SR15:7:41'), isNotNull);
  });

  test('replaces a partial file that has no stamp', () async {
    final dir = Directory(versionDir('2026.12.0'))..createSync(recursive: true);
    File('${dir.path}/library.sqlite')
        .writeAsBytesSync(realDb.sublist(0, realDb.length ~/ 2));
    final result = await LibraryInstaller.install(bundle(), base);
    expect(result.reused, isFalse);
    expect(File(result.path).readAsBytesSync(), realDb);
  });

  test('openBundled installs, opens and deletes old versions', () async {
    Directory(versionDir('2025.01.0')).createSync(recursive: true);
    File('${versionDir('2025.01.0')}/library.sqlite').writeAsStringSync('old');
    final repo = await LibraryInstaller.openBundled(
      bundle: bundle(),
      baseDir: base,
    );
    addTearDown(repo.close);
    expect(repo.libraryVersion, '2026.12.1');
    expect(repo.section('SK16:4:14:03')?.title, 'Skyddsdörr');
    expect(installedVersions(), ['2026.12.0']);
  });

  test(
    'openBundled works with the real rootBundle (assets declared)',
    () async {
      final repo = await LibraryInstaller.openBundled(
        bundle: rootBundle,
        baseDir: base,
      );
      addTearDown(repo.close);
      expect(repo.libraryVersion, '2026.12.1');
      // A figure image and a source PDF are bundled too.
      final fig = repo.figure('SR15:fig7:43a')!;
      expect(
        (await rootBundle.load(repo.figureAssetPath(fig)!)).lengthInBytes,
        greaterThan(0),
      );
      final pdf = repo.source('MCF0197')!.assetPath!;
      expect((await rootBundle.load(pdf)).lengthInBytes, greaterThan(0));
    },
  );

  group('errors', () {
    test('a missing database asset', () async {
      final b = FakeBundle({
        LibraryInstaller.manifestAsset: manifest('2026.12.0'),
      });
      expect(
        LibraryInstaller.install(b, base),
        throwsA(
          isA<LibraryException>().having(
            (e) => e.kind,
            'kind',
            LibraryErrorKind.missing,
          ),
        ),
      );
    });

    test('a missing manifest', () async {
      final b = FakeBundle({LibraryInstaller.databaseAsset: realDb});
      expect(
        LibraryInstaller.install(b, base),
        throwsA(isA<LibraryException>()),
      );
    });

    for (final bad in ['', '../evil', 'a/b', '..', '.hidden']) {
      test('an unsafe version "$bad" is rejected', () async {
        expect(
          LibraryInstaller.install(bundle(version: bad), base),
          throwsA(
            isA<LibraryException>().having(
              (e) => e.kind,
              'kind',
              LibraryErrorKind.corrupt,
            ),
          ),
        );
      });
    }

    test('a corrupt bundled database fails to open, in Swedish', () async {
      expect(
        LibraryInstaller.openBundled(
          bundle: bundle(db: utf8.encode('skräp ' * 1000)),
          baseDir: base,
        ),
        throwsA(
          isA<LibraryException>()
              .having((e) => e.kind, 'kind', LibraryErrorKind.corrupt)
              .having(
                (e) => e.message,
                'message',
                'Biblioteket kunde inte öppnas.',
              ),
        ),
      );
    });
  });
}
