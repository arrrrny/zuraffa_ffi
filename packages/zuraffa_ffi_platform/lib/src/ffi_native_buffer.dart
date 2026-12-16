import 'dart:convert';
import 'dart:ffi';
import 'dart:io' show Platform;
import 'dart:typed_data';

/// The process C runtime, the one owner of `malloc`/`calloc`/`free`.
///
/// Allocation and finalization MUST come from the same runtime: freeing a
/// pointer from `package:ffi`'s allocator with a `free` resolved from another
/// CRT is a heap corruption, not a leak. On POSIX the symbols are in the
/// process image; on Windows they live in the Universal CRT.
abstract final class _Libc {
  static final DynamicLibrary _library = _open();

  static DynamicLibrary _open() {
    if (Platform.isWindows) {
      for (final name in const ['ucrtbase.dll', 'msvcrt.dll']) {
        try {
          return DynamicLibrary.open(name);
        } on Object {
          // Try the next CRT; the last failure surfaces from _open's caller
          // when the first lookup below runs.
        }
      }
    }
    return DynamicLibrary.process();
  }

  static final Pointer<Void> Function(int, int) calloc = _library
      .lookupFunction<
        Pointer<Void> Function(IntPtr, IntPtr),
        Pointer<Void> Function(int, int)
      >('calloc');

  static final void Function(Pointer<Void>) free = _library
      .lookupFunction<
        Void Function(Pointer<Void>),
        void Function(Pointer<Void>)
      >('free');

  /// The native `free` address a [NativeFinalizer] requires: finalizer
  /// callbacks run without a Dart isolate, so a Dart trampoline is not
  /// allowed.
  static final Pointer<NativeFinalizerFunction> freeAddress = _library
      .lookup<NativeFinalizerFunction>('free');
}

/// Native memory owned by Dart, released exactly once.
///
/// The allocation is `calloc`-zeroed, and a [NativeFinalizer] frees it if the
/// object becomes unreachable before [release] runs. [release] detaches that
/// finalizer first and frees eagerly, so an explicit release and a collected
/// one can never double-free.
final class FfiNativeBuffer implements Finalizable {
  FfiNativeBuffer.allocate(this.lengthInBytes) {
    if (lengthInBytes < 0) {
      throw RangeError.range(lengthInBytes, 0, null, 'lengthInBytes');
    }
    _pointer = _Libc.calloc(lengthInBytes, 1).cast();
    if (lengthInBytes > 0 && _pointer == nullptr) {
      throw StateError('calloc($lengthInBytes) returned a null pointer.');
    }
    if (lengthInBytes > 0) {
      _finalizer.attach(
        this,
        _pointer.cast(),
        detach: this,
        externalSize: lengthInBytes,
      );
    }
  }

  static final NativeFinalizer _finalizer = NativeFinalizer(_Libc.freeAddress);

  late final Pointer<Uint8> _pointer;
  final int lengthInBytes;
  bool _released = false;

  /// The native address this buffer owns.
  ///
  /// Throws a [StateError] once released: a stale pointer is exactly the
  /// use-after-free the finalizer exists to prevent.
  Pointer<Uint8> get pointer {
    _ensureLive();
    return _pointer;
  }

  /// Whether [release] already freed the allocation.
  bool get isReleased => _released;

  /// Copies the first [count] bytes out of native memory.
  List<int> readBytes(int count) {
    _ensureLive();
    _checkRange(0, count);
    return List<int>.of(_view().sublist(0, count));
  }

  /// Copies [bytes] into native memory at offset zero.
  void writeBytes(List<int> bytes) {
    _ensureLive();
    _checkRange(0, bytes.length);
    _view().setRange(0, bytes.length, bytes);
  }

  /// Decodes the NUL-terminated UTF-8 text at offset zero.
  String readUtf8() {
    _ensureLive();
    final view = _view();
    var end = 0;
    while (end < view.length && view[end] != 0) {
      end++;
    }
    return utf8.decode(view.sublist(0, end));
  }

  /// Encodes [text] as NUL-terminated UTF-8 at offset zero.
  ///
  /// The buffer must hold the text plus its NUL terminator.
  void writeUtf8(String text) {
    final encoded = utf8.encode(text);
    _checkRange(0, encoded.length + 1);
    writeBytes(encoded);
    _view()[encoded.length] = 0;
  }

  /// Frees the allocation now and detaches the finalizer.
  ///
  /// Idempotent: the second call is a no-op, matching [NativeFinalizer]'s
  /// exactly-once contract.
  void release() {
    if (_released) return;
    _released = true;
    _finalizer.detach(this);
    _Libc.free(_pointer.cast());
  }

  Uint8List _view() => _pointer.asTypedList(lengthInBytes);

  void _checkRange(int start, int count) {
    if (start < 0 || count < 0 || start + count > lengthInBytes) {
      throw RangeError.range(
        start + count,
        0,
        lengthInBytes,
        'count',
        'FfiNativeBuffer holds $lengthInBytes byte(s).',
      );
    }
  }

  void _ensureLive() {
    if (_released) {
      throw StateError('FfiNativeBuffer was already released.');
    }
  }
}
