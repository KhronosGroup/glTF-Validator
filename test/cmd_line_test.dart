// SPDX-License-Identifier: Apache-2.0

import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:test/test.dart';

void main() {
  Directory directory;

  setUp(() {
    directory = Directory.systemTemp.createTempSync('gltf_validator_');
  });

  tearDown(() {
    directory.deleteSync(recursive: true);
  });

  File asset(String name, String json) =>
      File(p.join(directory.path, name))..writeAsStringSync(json);

  Future<ProcessResult> validate(List<String> args) => Process.run(
      Platform.resolvedExecutable, ['bin/gltf_validator.dart', ...args]);

  test('an unwritable report does not hide a validation error', () async {
    final invalid =
        asset('invalid.gltf', '{"asset":{"version":"2.0"},"scene":0}');
    // A directory at the report path fails on all platforms, even as root.
    Directory('${invalid.path}.report.json').createSync();

    final result = await validate([invalid.path]);
    expect(result.stderr, contains('Errors: 1'));
    expect(result.exitCode, 1);
  });

  test('directory summary includes assets whose report could not be written',
      () async {
    final valid = asset('valid.gltf', '{"asset":{"version":"2.0"}}');
    Directory('${valid.path}.report.json').createSync();

    final result = await validate(['--threads', '1', directory.path]);
    expect(result.stderr, contains('Errors: 0'));
    expect(result.stderr, contains('Assets with errors:\n\t${valid.path}\n'));
    expect(result.exitCode, 1);
  });
}
