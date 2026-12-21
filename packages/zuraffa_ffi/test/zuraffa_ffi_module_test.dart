import 'package:test/test.dart';
import 'package:zuraffa_ffi/zuraffa_ffi.dart';

void main() {
  test('ZuraffaFfiModule has a stable id', () {
    expect(const ZuraffaFfiModule().id, 'zuraffa_ffi_app');
  });

  test('start succeeds with a live context', () async {
    final result = await const ZuraffaFfiModule().start(ZfaContext.root());
    expect(result.isOk, isTrue);
  });

  test(
    'stop releases the platform contract slot and leaves it bootable',
    () async {
      final before = ffiPlatformPorts.port;
      await const ZuraffaFfiModule().stop();
      final after = ffiPlatformPorts.port;
      expect(after, isNot(same(before)));
    },
  );
}
