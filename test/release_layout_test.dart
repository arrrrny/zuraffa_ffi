import 'dart:io';

import 'package:test/test.dart';

void main() {
  test('the root package ships no spec subjects under lib/tdd', () {
    expect(
      Directory('lib/tdd').existsSync(),
      isFalse,
      reason:
          'Spec red-repro artifacts belong under specs/**/tdd/, never in the '
          'shipped lib/ tree.',
    );
  });
}
