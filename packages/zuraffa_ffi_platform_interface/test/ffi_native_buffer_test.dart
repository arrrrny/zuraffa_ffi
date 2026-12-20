import 'package:test/test.dart';
import 'package:zuraffa_ffi_platform_interface/zuraffa_ffi_platform_interface.dart';

void main() {
  group('FfiNativeBuffer', () {
    test('allocates zeroed native memory and round-trips bytes', () {
      final buffer = FfiNativeBuffer.allocate(8);
      addTearDown(buffer.release);

      expect(buffer.lengthInBytes, 8);
      expect(buffer.pointer.address, isNonZero);
      expect(buffer.readBytes(8), everyElement(0));

      buffer.writeBytes(const [1, 2, 3]);

      expect(buffer.readBytes(3), const [1, 2, 3]);
    });

    test('writes and reads NUL-terminated UTF-8 text', () {
      final buffer = FfiNativeBuffer.allocate(16);
      addTearDown(buffer.release);

      buffer.writeUtf8('héllo');

      expect(buffer.readUtf8(), 'héllo');
    });

    test('release frees once and makes the buffer unusable', () {
      final buffer = FfiNativeBuffer.allocate(4);

      buffer.release();

      expect(buffer.isReleased, isTrue);
      expect(buffer.release, returnsNormally);
      expect(() => buffer.pointer, throwsStateError);
      expect(() => buffer.readBytes(1), throwsStateError);
      expect(() => buffer.writeBytes(const [1]), throwsStateError);
      expect(() => buffer.writeUtf8('a'), throwsStateError);
    });

    test('writeUtf8 needs one spare byte for the NUL terminator', () {
      final buffer = FfiNativeBuffer.allocate(3);
      addTearDown(buffer.release);

      expect(
        () => buffer.writeUtf8('abc'),
        throwsA(
          isA<RangeError>().having((error) => error.name, 'name', 'count'),
        ),
      );

      buffer.writeUtf8('ab');
      expect(buffer.readUtf8(), 'ab');
    });

    test('a zero-length buffer refuses even an empty UTF-8 write', () {
      final buffer = FfiNativeBuffer.allocate(0);
      addTearDown(buffer.release);

      expect(
        () => buffer.writeUtf8(''),
        throwsA(
          isA<RangeError>().having((error) => error.name, 'name', 'count'),
        ),
      );
    });

    test('a negative length is rejected before allocating', () {
      expect(() => FfiNativeBuffer.allocate(-1), throwsRangeError);
    });

    test('an allocation the C runtime refuses is a typed failure', () {
      // 2^62 bytes cannot be mapped on any 64-bit host: calloc answers null,
      // which must surface as a StateError instead of a live-looking buffer
      // over address zero.
      expect(
        () => FfiNativeBuffer.allocate(1 << 62),
        throwsA(isA<StateError>()),
      );
    });

    test('an oversized write is a RangeError, not memory corruption', () {
      final buffer = FfiNativeBuffer.allocate(2);
      addTearDown(buffer.release);

      expect(() => buffer.writeBytes(const [1, 2, 3]), throwsRangeError);
      expect(() => buffer.writeUtf8('abc'), throwsRangeError);
    });
  });
}
