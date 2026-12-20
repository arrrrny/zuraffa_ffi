// Pins the module lifecycle the v8 kernel drives.
import 'package:test/test.dart';
import 'package:zuraffa_core/zuraffa_core.dart';
import 'package:zuraffa_ffi_platform_interface/zuraffa_ffi_platform_interface.dart';

class _StubPort implements FfiPort {
  final List<String> calls = [];

  @override
  Future<Result<bool, AppFailure>> isSupported(ZfaContext context) async {
    calls.add('isSupported');
    return const Ok(true);
  }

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
    calls.add('dispose');
  }
}

void main() {
  final context = ZfaContext.root();

  group('FfiPluginModule', () {
    test('is the kernel ZfaModule the bootstrap drives', () {
      final module = FfiPluginModule(port: _StubPort());

      expect(module, isA<ZfaModule>());
      expect(module.id, 'zuraffa_ffi');
      expect(module.dependsOn, isEmpty);
    });

    test('start succeeds on a live context', () async {
      final module = FfiPluginModule(port: _StubPort());

      final started = await module.start(context);

      expect(started.isOk, isTrue);
      expect(started.errorOrNull, isNull);
    });

    test('start on a cancelled context answers the typed abort', () async {
      final cancellation = CancellationToken()..cancel('stop');
      final module = FfiPluginModule(port: _StubPort());

      final started = await module.start(
        ZfaContext.root(cancellation: cancellation),
      );

      expect(started.errorOrNull, isA<CancelledFailure>());
    });

    test('stop unloads the native libraries once and is idempotent', () async {
      final port = _StubPort();
      final module = FfiPluginModule(port: port);

      await module.start(context);
      await module.stop();
      await module.stop();

      expect(port.calls.where((call) => call == 'dispose'), hasLength(1));
    });

    test('stop after a partial start still releases the port', () async {
      final port = _StubPort();
      final module = FfiPluginModule(port: port);

      await module.stop();

      expect(port.calls, contains('dispose'));
    });
  });
}
