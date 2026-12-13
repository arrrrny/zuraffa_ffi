// Pins the module lifecycle shape the v8 kernel will drive.
import 'dart:typed_data';

import 'package:test/test.dart';
import 'package:zuraffa_core/zuraffa_core.dart';
import 'package:zuraffa_ffi_platform/zuraffa_ffi_platform.dart';

class _StubPort implements FfiPort {
  final List<String> calls = [];

  @override
  Future<Result<bool, AppFailure>> isSupported(ZfaContext context) async {
    calls.add('isSupported');
    return const Ok(true);
  }

  @override
  Future<Result<FfiModule, AppFailure>> compile({
    required String id,
    required Uint8List bytes,
    required ZfaContext context,
  }) async => Ok(FfiModule(id: id, byteLength: bytes.lengthInBytes));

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
}

void main() {
  final context = ZfaContext.root();

  group('FfiPluginModule', () {
    test('exposes a stable id with no dependencies', () {
      final module = FfiPluginModule(port: _StubPort());

      expect(module.id, 'zuraffa_ffi');
      expect(module.dependsOn, isEmpty);
    });

    test('start succeeds and stop is idempotent', () async {
      final module = FfiPluginModule(port: _StubPort());

      final started = await module.start(context);
      expect(started.isOk, isTrue);
      expect(started.errorOrNull, isNull);

      await module.stop();
      await module.stop();
    });
  });
}
