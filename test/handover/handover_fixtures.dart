import 'dart:convert';
import 'dart:io';

import 'package:shelter/guide/step_list.dart';

/// The bundled SR 15 step list, read from disk.
StepList loadSr15() => StepList.fromJsonString(
  File('assets/guide/steps_sr15.json').readAsStringSync(),
);

/// `library_version` from the bundled manifest.
String bundledLibraryVersion() =>
    (jsonDecode(File('assets/library/manifest.json').readAsStringSync())
            as Map<String, Object?>)['library_version']
        as String;

/// Builds a code around arbitrary [json], to test the decoder's checks.
String rawCode(Object? json, {int version = 1}) =>
    'SR48H$version:${packBody(utf8.encode(jsonEncode(json)))}';

/// base64url(zlib(bytes)) without padding.
String packBody(List<int> bytes) =>
    base64Url.encode(zlib.encode(bytes)).replaceAll('=', '');
