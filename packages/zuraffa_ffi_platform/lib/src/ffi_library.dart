import 'dart:ffi';

import 'ffi_exception.dart';

/// A loaded dynamic library, with the lifecycle the module owns.
///
/// It wraps [DynamicLibrary] so the family has one typed way to open, look up
/// and close a native library: an open failure or a missing symbol surfaces
/// as [FfiException], and [close] is idempotent so `FfiPluginModule.stop()`
/// can unload a library it may already have unloaded.
final class FfiLibrary {
  FfiLibrary._(this.id, this._handle);

  /// Opens the shared library at [path].
  ///
  /// Throws [FfiException] with `library_not_found` when the loader cannot
  /// open it.
  factory FfiLibrary.open(String id, String path) {
    try {
      return FfiLibrary._(id, DynamicLibrary.open(path));
    } on ArgumentError catch (error) {
      throw FfiException(
        'library_not_found',
        'Cannot open the native library "$path": ${error.message}',
        recoverable: false,
      );
    }
  }

  /// Binds to the symbols already loaded in this process image.
  factory FfiLibrary.process(String id) =>
      FfiLibrary._(id, DynamicLibrary.process());

  /// Binds to the symbols of the running executable.
  factory FfiLibrary.executable(String id) =>
      FfiLibrary._(id, DynamicLibrary.executable());

  /// Stable identifier this library is registered under.
  final String id;

  final DynamicLibrary _handle;
  bool _closed = false;

  /// Whether [close] already released the library.
  bool get isClosed => _closed;

  /// The address of the native [symbolName].
  ///
  /// Throws [FfiException] with `symbol_not_found` when the library does not
  /// export it, and a [StateError] once the library is closed.
  Pointer<T> lookup<T extends NativeType>(String symbolName) {
    _ensureOpen();
    try {
      return _handle.lookup<T>(symbolName);
    } on Object {
      throw FfiException(
        'symbol_not_found',
        'The native library "$id" does not export "$symbolName".',
        recoverable: false,
      );
    }
  }

  /// Releases the library.
  ///
  /// Idempotent, and never throws: it runs from a module teardown, where a
  /// failed unload must not turn into an uncaught error. The loader keeps the
  /// image mapped while other handles still reference it, so closing early is
  /// safe by the loader's own reference counting.
  void close() {
    if (_closed) return;
    _closed = true;
    try {
      _handle.close();
    } on Object {
      // A teardown must not throw; the loader has already released the handle
      // or refuses because it is the process image.
    }
  }

  void _ensureOpen() {
    if (_closed) {
      throw StateError('The native library "$id" was already closed.');
    }
  }
}
