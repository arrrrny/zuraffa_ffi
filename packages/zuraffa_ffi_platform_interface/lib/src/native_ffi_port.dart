import 'dart:ffi';

import 'package:zuraffa_core/zuraffa_core.dart';

import 'ffi_exception.dart';
import 'ffi_library.dart';
import 'ffi_module.dart';
import 'ffi_port.dart';
import 'ffi_value.dart';

/// The in-process [FfiPort]: real `dart:ffi` bindings over [FfiLibrary].
///
/// [load] opens a dynamic library (the process image when no path is given),
/// [invoke] looks the symbol up and calls it, and [unload] closes the library.
/// The supported ABI subset is derived from the argument values: no argument
/// is an `i32()` call, one `i32`/`i64`/`f32`/`f64` argument is that type's
/// unary call, and two `i32` arguments are `i32(i32, i32)`. Anything else is
/// the typed `unsupported_signature` failure instead of a guessed call.
final class NativeFfiPort implements FfiPort {
  final Map<String, FfiLibrary> _libraries = <String, FfiLibrary>{};
  bool _disposed = false;

  @override
  Future<Result<bool, AppFailure>> isSupported(ZfaContext context) async {
    final abort = context.abortFailure;
    if (abort != null) return Err<bool, AppFailure>(abort);
    return const Ok<bool, AppFailure>(true);
  }

  @override
  Future<Result<FfiModule, AppFailure>> load({
    required String id,
    String? libraryPath,
    required ZfaContext context,
  }) async {
    final abort = context.abortFailure;
    if (abort != null) return Err<FfiModule, AppFailure>(abort);
    if (_disposed) return Err(_disposedFailure());
    if (_libraries.containsKey(id)) {
      return Err(
        AppFailure.conflict(
          message: 'Library "$id" is already loaded — unload it first.',
          code: 'already_loaded',
        ),
      );
    }
    try {
      final library = libraryPath == null
          ? FfiLibrary.process(id)
          : FfiLibrary.open(id, libraryPath);
      _libraries[id] = library;
      return Ok<FfiModule, AppFailure>(FfiModule(id: id));
    } on FfiException catch (error) {
      return Err<FfiModule, AppFailure>(error.toFailure());
    }
  }

  @override
  Future<Result<List<FfiValue>, AppFailure>> invoke({
    required String id,
    required String export,
    List<FfiValue> args = const [],
    required ZfaContext context,
  }) async {
    final abort = context.abortFailure;
    if (abort != null) return Err<List<FfiValue>, AppFailure>(abort);
    final library = _libraries[id];
    if (library == null) return Err(_notLoaded(id));
    try {
      final value = _call(library, export, args);
      final postAbort = context.abortFailure;
      if (postAbort != null) return Err<List<FfiValue>, AppFailure>(postAbort);
      return Ok<List<FfiValue>, AppFailure>(<FfiValue>[value]);
    } on FfiException catch (error) {
      return Err<List<FfiValue>, AppFailure>(error.toFailure());
    } on Object catch (error, stackTrace) {
      return Err<List<FfiValue>, AppFailure>(
        AppFailure.from(error, stackTrace),
      );
    }
  }

  @override
  Future<Result<void, AppFailure>> unload({
    required String id,
    required ZfaContext context,
  }) async {
    final abort = context.abortFailure;
    if (abort != null) return Err<void, AppFailure>(abort);
    final library = _libraries.remove(id);
    if (library == null) return Err<void, AppFailure>(_notLoaded(id));
    library.close();
    return const Ok<void, AppFailure>(null);
  }

  @override
  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    for (final library in _libraries.values) {
      library.close();
    }
    _libraries.clear();
  }

  FfiValue _call(FfiLibrary library, String export, List<FfiValue> args) {
    switch (args) {
      case []:
        final function = library
            .lookup<NativeFunction<Int32 Function()>>(export)
            .asFunction<int Function()>();
        return FfiI32(function());
      case [FfiI32 value]:
        final function = library
            .lookup<NativeFunction<Int32 Function(Int32)>>(export)
            .asFunction<int Function(int)>();
        return FfiI32(function(value.value));
      case [FfiI32 first, FfiI32 second]:
        final function = library
            .lookup<NativeFunction<Int32 Function(Int32, Int32)>>(export)
            .asFunction<int Function(int, int)>();
        return FfiI32(function(first.value, second.value));
      case [FfiI64 value]:
        final function = library
            .lookup<NativeFunction<Int64 Function(Int64)>>(export)
            .asFunction<int Function(int)>();
        return FfiI64(BigInt.from(function(value.value.toInt())));
      case [FfiF32 value]:
        final function = library
            .lookup<NativeFunction<Float Function(Float)>>(export)
            .asFunction<double Function(double)>();
        return FfiF32(function(value.value));
      case [FfiF64 value]:
        final function = library
            .lookup<NativeFunction<Double Function(Double)>>(export)
            .asFunction<double Function(double)>();
        return FfiF64(function(value.value));
      default:
        throw FfiException(
          'unsupported_signature',
          'No native call shape matches the arguments '
              '${args.map((arg) => arg.runtimeType).toList()}.',
          recoverable: false,
        );
    }
  }

  AppFailure _notLoaded(String id) => AppFailure.notFound(
    message: 'Library "$id" is not loaded — call load() first.',
    code: 'not_loaded',
  );

  AppFailure _disposedFailure() => AppFailure.unexpected(
    message: 'This NativeFfiPort was already disposed.',
    code: 'port_disposed',
  );
}
