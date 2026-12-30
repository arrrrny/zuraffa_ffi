import 'dart:io';

import 'package:test/test.dart';

// The example has no library under test/ — its contract is the self-verifying
// bin script, so running it is the smoke test. The nested `dart run` compiles
// the script (the zuraffa_ffi example additionally checks all siblings), so
// the timeout is generous.
void main() {
  test('example bin script self-verifies', () async {
    final result = await Process.run('dart', [
      'run',
      'bin/zuraffa_ffi_android_example.dart',
    ]);
    expect(result.exitCode, 0, reason: '${result.stdout}\n${result.stderr}');
    expect(result.stdout, contains('ALL CHECKS PASSED'));
  }, timeout: const Timeout(Duration(seconds: 300)));
}
