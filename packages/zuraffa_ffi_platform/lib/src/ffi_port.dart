import 'dart:typed_data';

import 'package:zuraffa_core/zuraffa_core.dart';

import 'ffi_module.dart';
import 'ffi_value.dart';

/// The platform-neutral port every adapter implements. Pure Dart — the
/// transport is injected behind the platform envelope, so tests run
/// offline with fake channels.
///
/// Every operation takes the ambient [ZfaContext] as its trailing argument
/// and returns a typed [Result]: a platform failure crosses the boundary as
/// an [AppFailure], never as a raw exception.
abstract class FfiPort {
  const FfiPort();

  /// Whether the host platform can run WebAssembly at all.
  Future<Result<bool, AppFailure>> isSupported(ZfaContext context);

  /// Compiles [bytes] and binds the result to [id].
  Future<Result<FfiModule, AppFailure>> compile({
    required String id,
    required Uint8List bytes,
    required ZfaContext context,
  });

  /// Invokes [export] on the compiled module [id].
  Future<Result<List<FfiValue>, AppFailure>> invoke({
    required String id,
    required String export,
    List<FfiValue> args = const [],
    required ZfaContext context,
  });

  /// Releases the compiled module [id].
  Future<Result<void, AppFailure>> unload({
    required String id,
    required ZfaContext context,
  });
}
