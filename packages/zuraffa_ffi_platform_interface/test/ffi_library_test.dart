import 'dart:ffi';
import 'dart:io' show Platform;

import 'package:test/test.dart';
import 'package:zuraffa_ffi_platform_interface/zuraffa_ffi_platform_interface.dart';

void main() {
  group('FfiLibrary', () {
    test('opens a real shared library by path', () {
      final path = Platform.isWindows
          ? 'ucrtbase.dll'
          : Platform.isMacOS
          ? '/usr/lib/libSystem.B.dylib'
          : 'libc.so.6';
      final library = FfiLibrary.open('crt', path);
      addTearDown(library.close);

      expect(library.id, 'crt');
      expect(library.isClosed, isFalse);
      expect(
        library.lookup<NativeFunction<IntPtr Function(Pointer<Uint8>)>>(
          'strlen',
        ),
        isNotNull,
      );
    });

    test('executable binds to the running image', () {
      final library = FfiLibrary.executable('exe');
      addTearDown(library.close);

      expect(library.id, 'exe');
      expect(library.isClosed, isFalse);
      expect(
        () => library.lookup<IntPtr>('this_symbol_is_not_in_the_executable_5'),
        throwsA(
          isA<FfiException>().having(
            (error) => error.code,
            'code',
            'symbol_not_found',
          ),
        ),
      );
    });
    test('opens the process image and calls a real libc symbol', () {
      final library = FfiLibrary.process('libc');
      addTearDown(library.close);
      final strlen = library
          .lookup<NativeFunction<IntPtr Function(Pointer<Uint8>)>>('strlen')
          .asFunction<int Function(Pointer<Uint8>)>();
      final buffer = FfiNativeBuffer.allocate(8);
      addTearDown(buffer.release);
      buffer.writeUtf8('hello');

      expect(strlen(buffer.pointer), 5);
    });

    test('close is idempotent and a closed library refuses lookups', () {
      final library = FfiLibrary.process('libc');

      library.close();

      expect(library.isClosed, isTrue);
      expect(library.close, returnsNormally);
      expect(
        () => library.lookup<NativeFunction<IntPtr Function(Pointer<Uint8>)>>(
          'strlen',
        ),
        throwsStateError,
      );
    });

    test('an unknown symbol surfaces as a typed FfiException', () {
      final library = FfiLibrary.process('libc');
      addTearDown(library.close);

      expect(
        () => library.lookup<IntPtr>('this_symbol_does_not_exist_in_libc_5'),
        throwsA(
          isA<FfiException>().having(
            (error) => error.code,
            'code',
            'symbol_not_found',
          ),
        ),
      );
    });

    test('a missing library path surfaces as a typed FfiException', () {
      expect(
        () => FfiLibrary.open('missing', '/no/such/libzuraffa_ffi.so'),
        throwsA(
          isA<FfiException>().having(
            (error) => error.code,
            'code',
            'library_not_found',
          ),
        ),
      );
    });
  });
}
