import 'package:test/test.dart';
import 'package:zuraffa_ffi/zuraffa_ffi.dart';

void main() {
  // stop() closes the process-wide ffiPlatformPorts registry for good, so
  // this test lives in its own file: the isolate boundary contains the
  // irreversible dispose.
  test('stop disposes the platform contract slot and closes it', () async {
    final port = ffiPlatformPorts.port;
    expect(ffiPlatformPorts.port, same(port));

    await const ZuraffaFfiModule().stop();
    expect(() => ffiPlatformPorts.port, throwsStateError);

    // ZfaModule.stop is contractually callable twice: the closed registry
    // makes the second dispose a no-op instead of a throw.
    await const ZuraffaFfiModule().stop();
  });
}
