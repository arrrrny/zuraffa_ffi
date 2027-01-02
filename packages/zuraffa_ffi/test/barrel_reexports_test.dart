// Regression for arrrrny/zuraffa_ffi#28: the package barrel must re-export the
// README-promised FFI bindings and the platform envelope/taxonomy symbols, so a
// consumer depends on zuraffa_ffi alone — no direct
// zuraffa_ffi_platform_interface import for them.
import 'package:test/test.dart';
import 'package:zuraffa_ffi/zuraffa_ffi.dart';

Map<String, Object?> _echoInvoke(String method, Map<String, Object?> args) => {
  'method': method,
  ...args,
};

AppFailure _customMapper(String code, String message) =>
    AppFailure.policyDenied(message: 'mapped:$code/$message', code: 'mapped');

void main() {
  group('barrel re-exports (#28)', () {
    test('the README-promised FFI bindings resolve from the barrel alone', () {
      // Mirrors the issue's minimal repro: these names must resolve through
      // package:zuraffa_ffi/zuraffa_ffi.dart with no platform-interface import.
      final Type libraryType = FfiLibrary;
      final Type bufferType = FfiNativeBuffer;
      final Type nativePortType = NativeFfiPort;
      final Type computePoolType = FfiComputePool;

      expect(libraryType, same(FfiLibrary));
      expect(bufferType, same(FfiNativeBuffer));
      expect(nativePortType, same(NativeFfiPort));
      expect(computePoolType, same(FfiComputePool));
      expect(const FfiComputePool(), isA<FfiComputePool>());
    });

    test(
      'the envelope and taxonomy symbols resolve and behave from the barrel',
      () async {
        // typedefs in type position; the envelope constructible, callable, and
        // its mapNativeError seam invoked; the taxonomy static API callable —
        // all through the barrel alone, with no platform-interface import.
        final ChannelInvoke invoke = _echoInvoke;
        final PlatformErrorMapper mapper = _customMapper;

        final ok = await PlatformFfiEnvelope(invoke: invoke)
            .call('ping', {'n': 1});
        expect(ok, isA<Ok<Map<String, Object?>?, AppFailure>>());
        expect((ok as Ok).value, {'method': 'ping', 'n': 1});

        final nativeError = PlatformFfiEnvelope(
          invoke: (m, a) => {
            'error': {'code': 'weird_code', 'message': 'native boom'},
          },
          mapNativeError: mapper,
        );
        final mapped = await nativeError.call('x', const {});
        expect(mapped, isA<Err<Map<String, Object?>?, AppFailure>>());
        expect((mapped as Err).failure.code, 'mapped');
        expect(
          (mapped as Err).failure.message,
          'mapped:weird_code/native boom',
        );

        final failure = PlatformFfiErrorTaxonomy.map('weird_code', 'boom');
        expect(failure, isA<AppFailure>());
        expect(failure.code, 'weird_code');
        expect(failure.message, 'boom');
      },
    );
  });
}
