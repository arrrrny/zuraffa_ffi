import 'package:test/test.dart';
import 'package:zuraffa_ffi_platform/zuraffa_ffi_platform.dart';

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
      expect(() => buffer.readBytes(1), throwsStateError);
      expect(() => buffer.writeBytes(const [1]), throwsStateError);
    });

    test('an oversized write is a RangeError, not memory corruption', () {
      final buffer = FfiNativeBuffer.allocate(2);
      addTearDown(buffer.release);

      expect(() => buffer.writeBytes(const [1, 2, 3]), throwsRangeError);
      expect(() => buffer.writeUtf8('abc'), throwsRangeError);
    });
  });
}
