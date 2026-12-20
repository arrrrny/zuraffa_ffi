import 'package:zuraffa_core/zuraffa_core.dart';
import 'package:zuraffa_ffi_platform_interface/zuraffa_ffi_platform_interface.dart';

/// The app-facing lifecycle unit of the `zuraffa_ffi` federated plugin.
///
/// It owns the platform contract's process-wide [ffiPlatformPorts] slot: the
/// kernel drives [start] after store hydration and [stop] on teardown, and
/// [stop] disposes the slot so a native port never outlives the module that
/// handed it out.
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
    await ffiPlatformPorts.dispose();
  }
}
