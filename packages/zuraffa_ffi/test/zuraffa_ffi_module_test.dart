import 'package:test/test.dart';
import 'package:zuraffa_ffi/zuraffa_ffi.dart';

void main() {
  test('ZuraffaFfiModule has a stable id', () {
    expect(const ZuraffaFfiModule().id, 'zuraffa_ffi');
  });

  test('start succeeds with a live context', () async {
    final result = await const ZuraffaFfiModule().start(ZfaContext.root());
    expect(result.isOk, isTrue);
  });

  test('stop disposes the platform contract slot', () async {
    await const ZuraffaFfiModule().stop();
    expect(() => ffiPlatformPorts.port, throwsStateError);
  });
}
