// Pins the zuraffa_core platform-port contracts the family adopts.
import 'package:test/test.dart';
import 'package:zuraffa_core/zuraffa_core.dart';
import 'package:zuraffa_ffi_platform_interface/zuraffa_ffi_platform_interface.dart';

final class _FakePort implements FfiPort {
  int disposeCount = 0;

  @override
  Future<Result<bool, AppFailure>> isSupported(ZfaContext context) async =>
      const Ok(true);

  @override
  Future<Result<FfiModule, AppFailure>> load({
    required String id,
    String? libraryPath,
    required ZfaContext context,
  }) async => Ok(FfiModule(id: id));

  @override
  Future<Result<List<FfiValue>, AppFailure>> invoke({
    required String id,
    required String export,
    List<FfiValue> args = const [],
    required ZfaContext context,
  }) async => const Ok(<FfiValue>[FfiI32(1)]);

  @override
  Future<Result<void, AppFailure>> unload({
    required String id,
    required ZfaContext context,
  }) async => const Ok<void, AppFailure>(null);

  @override
  Future<void> dispose() async {
    disposeCount++;
  }
}

void main() {
  group('platform port contracts', () {
    test('FfiPort is the kernel ZfaPlatformPort', () {
      expect(_FakePort(), isA<ZfaPlatformPort>());
    });

    test('the process-wide registry caches one NativeFfiPort', () {
      addTearDown(ffiPlatformPorts.resetForTesting);
      expect(ffiPlatformPorts.port, isA<NativeFfiPort>());
      expect(identical(ffiPlatformPorts.port, ffiPlatformPorts.port), isTrue);
    });

    test('a registry slot is resettable and disposable', () async {
      final ports = ZfaPlatformPortRegistry<FfiPort>(_FakePort.new);
      final _FakePort first = ports.port as _FakePort;

      await ports.resetForTesting();

      expect(first.disposeCount, 1);
      expect(ports.port, isNot(same(first)));

      await ports.dispose();
      expect(() => ports.port, throwsStateError);
    });
  });
}
