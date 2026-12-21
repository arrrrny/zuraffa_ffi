import 'package:zuraffa_core/zuraffa_core.dart';
import 'package:zuraffa_ffi_platform_interface/zuraffa_ffi_platform_interface.dart';

/// The app-facing lifecycle unit of the `zuraffa_ffi` federated plugin.
///
/// It owns the platform contract's process-wide [ffiPlatformPorts] slot: the
/// kernel drives [start] after store hydration and [stop] on teardown, and
/// [stop] disposes the slot so a native handle never outlives the module that
/// handed it out. The registry closes with the port: a stopped module hands
/// out nothing, and a later read throws instead of resurrecting a released
/// native handle.
final class ZuraffaFfiModule extends ZfaModule {
  const ZuraffaFfiModule();

  @override
  String get id => 'zuraffa_ffi_app';

  @override
  Future<Result<void, AppFailure>> start(ZfaContext context) async {
    final abort = context.abortFailure;
    if (abort != null) return Err<void, AppFailure>(abort);
    return const Ok<void, AppFailure>(null);
  }

  @override
  Future<void> stop() async {
    // Releases the cached port and closes the registry: nothing can hand out
    // the disposed native handle again. Idempotent by the registry contract.
    await ffiPlatformPorts.dispose();
  }
}
