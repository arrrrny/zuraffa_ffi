// Matrix test for the one native-code taxonomy every adapter delegates to.
import 'package:test/test.dart';
import 'package:zuraffa_core/zuraffa_core.dart';
import 'package:zuraffa_ffi_platform_interface/zuraffa_ffi_platform_interface.dart';

void main() {
  group('PlatformFfiErrorTaxonomy', () {
    // One row per native code: the failure subtype AND the preserved code.
    const cases = <String, Type>{
      'timeout': TimeoutFailure,
      'user_cancelled': CancelledFailure,
      'not_supported': PolicyDeniedFailure,
      'api_unavailable': PolicyDeniedFailure,
      'permission_denied': PolicyDeniedFailure,
      'unauthenticated': UnauthenticatedFailure,
      'unauthorized': UnauthenticatedFailure,
      'something_new': UnexpectedFailure,
    };

    cases.forEach((code, expectedType) {
      test('$code maps to $expectedType', () {
        final failure = PlatformFfiErrorTaxonomy.map(code, 'native message');

        expect(failure.runtimeType, expectedType);
        expect(failure.code, code);
        expect(failure.message, 'native message');
      });
    });
  });
}
