import 'package:zuraffa_core/zuraffa_core.dart';
import 'package:zuraffa_ffi_platform_interface/zuraffa_ffi_platform_interface.dart';

/// The app-facing lifecycle unit of the `zuraffa_ffi` federated plugin.
///
/// It owns the platform contract's process-wide [ffiPlatformPorts] slot: the
/// kernel drives [start] after store hydration and [stop] on teardown, and
/// [stop] releases the slot's port so a native handle never outlives the
/// module that handed it out. The registry itself stays open, so a later boot
/// in the same isolate starts into a live slot instead of one closed for good.
final class ZuraffaFfiModule extends ZfaModule {
  const ZuraffaFfiModule();

  @override
  String get id => 'zuraffa_ffi';

  @override
  Future<Result<void, AppFailure>> start(ZfaContext context) async {
    final abort = context.abortFailure;
    if (abort != null) return Err<void, AppFailure>(abort);
    return const Ok<void, AppFailure>(null);
  }

  @override
  Future<void> stop() async {
    await const _PlatformContractLifecycle().dispose();
  }
}

/// Releases the platform contract's registered port without closing the
/// process-wide registry: a later boot in the same isolate starts into a live
/// slot instead of one closed for good.
final class _PlatformContractLifecycle {
  const _PlatformContractLifecycle();

  Future<void> dispose() async {
    try {
      await ffiPlatformPorts.resetForTesting();
    } on StateError {
      // Another owner already closed the slot: nothing left to release.
    }
  }
}
