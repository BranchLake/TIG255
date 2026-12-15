import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:shelter/ai/model_installer.dart';
import 'package:shelter/ui/state/model_status.dart';

import '../fake_model_installer.dart';

class _FileInstaller extends FakeModelInstaller implements ModelFileInstaller {
  _FileInstaller({super.isSupportedHere});
  String? installedPath;
  @override
  int get expectedSizeBytes => 10;
  @override
  Future<void> installFromFile(String path) async {
    checkModelFile(name: path, sizeBytes: path.endsWith('bad') ? 5 : 10,
        expectedSizeBytes: expectedSizeBytes);
    installedPath = path;
    installed = true;
  }
}

void main() {
  test('installs from a picked file', () async {
    final i = _FileInstaller();
    final c = ModelStatusController(i, pickFile: () async => 'a.litertlm');
    await c.installFromFile();
    expect(c.value.phase, ModelPhase.installed);
    expect(i.installedPath, 'a.litertlm');
  });

  test('wrong file is rejected with a Swedish message', () async {
    final c = ModelStatusController(_FileInstaller(),
        pickFile: () async => 'x.litertlm.bad');
    await c.installFromFile();
    expect(c.value.phase, ModelPhase.failed);
    expect(c.value.problem, ModelProblem.wrongFile);
    expect(modelProblemText(c.value.problem), contains('rätt modellfil'));
  });

  test('cancelled picker changes nothing', () async {
    final c = ModelStatusController(_FileInstaller(), pickFile: () async => null);
    await c.refresh();
    await c.installFromFile();
    expect(c.value.phase, ModelPhase.notInstalled);
  });

  test('unsupported device cannot install from file', () async {
    final c = ModelStatusController(_FileInstaller(isSupportedHere: false));
    expect(c.canInstallFromFile, isFalse);
  });

  test('error classification', () {
    expect(classifyModelError(const SocketException('Failed host lookup')),
        ModelProblem.noInternet);
    expect(classifyModelError(Exception('ENOSPC no space left')),
        ModelProblem.noSpace);
    expect(classifyModelError(const HttpException('x')),
        ModelProblem.interrupted);
    expect(classifyModelError(Exception('boom')), ModelProblem.other);
    for (final p in ModelProblem.values) {
      expect(modelProblemText(p), isNotEmpty);
    }
  });
}
