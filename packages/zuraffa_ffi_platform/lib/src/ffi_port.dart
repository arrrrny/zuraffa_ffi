import 'package:zuraffa_core/zuraffa_core.dart';

import 'ffi_module.dart';
import 'ffi_value.dart';

/// The platform-neutral port every adapter implements. Pure Dart — the
/// transport is injected behind the platform envelope, so tests run
/// offline with fake channels.
///
/// It is the family's [ZfaPlatformPort] (zuraffa_core#362): the lifecycle
/// contract for a federated platform implementation, so a
/// `ZfaPlatformPortRegistry<FfiPort>` can own its creation and release.
///
/// Every operation takes the ambient [ZfaContext] as its trailing argument
/// and returns a typed [Result]: a platform failure crosses the boundary as
/// an [AppFailure], never as a raw exception.
abstract class FfiPort implements ZfaPlatformPort {
  const FfiPort();

  /// Whether the host platform can bind native code at all.
  Future<Result<bool, AppFailure>> isSupported(ZfaContext context);

  /// Opens the native library [libraryPath] (the process image when omitted)
  /// and binds it to [id].
  Future<Result<FfiModule, AppFailure>> load({
    required String id,
    String? libraryPath,
    required ZfaContext context,
  });

  /// Invokes [export] on the loaded library [id].
  Future<Result<List<FfiValue>, AppFailure>> invoke({
    required String id,
    required String export,
    List<FfiValue> args = const [],
    required ZfaContext context,
  });

  /// Releases the loaded library [id].
  Future<Result<void, AppFailure>> unload({
    required String id,
    required ZfaContext context,
  });

  /// Releases every module and native resource this port holds.
  ///
  /// The [ZfaPlatformPort] lifecycle (zuraffa_core#362): idempotent, and it
  /// never throws, so a module teardown can call it after a partial setup and
  /// more than once.
  @override
  Future<void> dispose();
}
