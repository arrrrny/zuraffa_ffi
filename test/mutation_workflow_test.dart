import 'dart:io';

import 'package:test/test.dart';

void main() {
  final workflow = File('.github/workflows/mutation.yml').readAsStringSync();

  test('the mutation gate sweeps the auto-generated federated scope', () {
    expect(
      workflow,
      contains('auto-scope: true'),
      reason:
          'auto-scope is what makes the gate discover hand-written sources '
          'instead of reading the kernel-only committed manifest.',
    );
    expect(
      workflow,
      contains('auto-workspace: true'),
      reason:
          'without it auto-scope discovers the root lib/ only, and this '
          'workspace keeps every member under packages/.',
    );
  });
}
