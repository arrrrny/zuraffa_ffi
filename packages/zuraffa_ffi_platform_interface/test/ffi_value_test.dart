// Value-equality regression for arrrrny/zuraffa_ffi#29: FfiI32, FfiI64,
// FfiF32 and FfiF64 are immutable scalar wrappers and must compare by
// (runtimeType, value) with a consistent hashCode, so equal non-const
// instances compare equal and the codec round-trips through ==.
import 'package:test/test.dart';
import 'package:zuraffa_ffi_platform_interface/zuraffa_ffi_platform_interface.dart';

void main() {
  group('FfiI32 value equality (#29)', () {
    test('equal non-const instances compare equal and share hashCode', () {
      final a = FfiI32(42);
      final b = FfiI32(42);

      expect(a == b, isTrue);
      expect(b == a, isTrue);
      expect(a.hashCode, b.hashCode);
    });

    test('different int values are unequal', () {
      expect(FfiI32(42) == FfiI32(43), isFalse);
      expect(FfiI32(0) == FfiI32(1), isFalse);
      expect(FfiI32(-1) == FfiI32(1), isFalse);
    });

    test('const instances compare equal and share hashCode', () {
      expect(const FfiI32(7) == const FfiI32(7), isTrue);
      expect(const FfiI32(7).hashCode, const FfiI32(7).hashCode);
    });

    test('cross-variant inequality even with the same payload', () {
      expect(FfiI32(42) == FfiI64(BigInt.from(42)), isFalse);
      expect(FfiI32(1) == FfiF32(1.0), isFalse);
      expect(FfiI64(BigInt.zero) == FfiI32(0), isFalse);
    });
  });

  group('FfiI64 value equality (#29)', () {
    test('equal non-const instances compare equal and share hashCode', () {
      final a = FfiI64(
        BigInt.parse('9007199254740993'),
      ); // > 2^53: int/double traps
      final b = FfiI64(BigInt.parse('9007199254740993'));

      expect(a == b, isTrue);
      expect(a.hashCode, b.hashCode);
    });

    test('different BigInt values are unequal, including large bounds', () {
      expect(
        FfiI64(BigInt.parse('9007199254740993')) ==
            FfiI64(BigInt.parse('9007199254740992')),
        isFalse,
      );
      expect(FfiI64(BigInt.zero) == FfiI64(BigInt.zero), isTrue);
      expect(FfiI64(BigInt.zero) == FfiI64(BigInt.one), isFalse);
      expect(
        FfiI64(BigInt.parse('-12345678901234567890')) ==
            FfiI64(BigInt.parse('-12345678901234567890')),
        isTrue,
      );
    });

    test('cross-variant inequality', () {
      expect(FfiI64(BigInt.from(7)) == FfiI32(7), isFalse);
    });
  });

  group('FfiF32 value equality (#29)', () {
    test('equal non-const instances compare equal and share hashCode', () {
      final a = FfiF32(1.5);
      final b = FfiF32(1.5);

      expect(a == b, isTrue);
      expect(a.hashCode, b.hashCode);
    });

    test('different doubles are unequal', () {
      expect(FfiF32(1.5) == FfiF32(1.6), isFalse);
      expect(FfiF32(-0.5) == FfiF32(0.5), isFalse);
    });

    test(
      'infinity and -infinity are equal to themselves, unequal across signs',
      () {
        expect(FfiF32(double.infinity) == FfiF32(double.infinity), isTrue);
        expect(
          FfiF32(double.negativeInfinity) == FfiF32(double.negativeInfinity),
          isTrue,
        );
        expect(
          FfiF32(double.infinity) == FfiF32(double.negativeInfinity),
          isFalse,
        );
      },
    );

    test(
      'NaN is unequal to NaN (IEEE 754 pinned) but hashes deterministically',
      () {
        const nan = double.nan;
        expect(FfiF32(nan) == FfiF32(nan), isFalse);
        expect(FfiF32(nan).hashCode, FfiF32(nan).hashCode);
      },
    );

    test('-0.0 equals 0.0 (IEEE) and shares hashCode', () {
      expect(FfiF32(-0.0) == FfiF32(0.0), isTrue);
      expect(FfiF32(-0.0).hashCode, FfiF32(0.0).hashCode);
    });

    test('cross-variant inequality against the same double', () {
      expect(FfiF32(2.5) == FfiF64(2.5), isFalse);
    });
  });

  group('FfiF64 value equality (#29)', () {
    test('equal non-const instances compare equal and share hashCode', () {
      final a = FfiF64(-3.25);
      final b = FfiF64(-3.25);

      expect(a == b, isTrue);
      expect(a.hashCode, b.hashCode);
    });

    test('different doubles are unequal', () {
      expect(FfiF64(0.1) == FfiF64(0.2), isFalse);
    });

    test('infinity and NaN edge values behave per IEEE 754', () {
      expect(FfiF64(double.infinity) == FfiF64(double.infinity), isTrue);
      expect(FfiF64(double.nan) == FfiF64(double.nan), isFalse);
      expect(FfiF64(double.nan).hashCode, FfiF64(double.nan).hashCode);
      expect(FfiF64(-0.0) == FfiF64(0.0), isTrue);
      expect(FfiF64(-0.0).hashCode, FfiF64(0.0).hashCode);
    });
  });

  group('codec round-trip through == (#29)', () {
    test('decode(encode(FfiI32(42))) == FfiI32(42)', () {
      expect(FfiValue.decode(FfiI32(42).encode()), FfiI32(42));
    });

    test('decode(encode(FfiI64(big))) == FfiI64(big)', () {
      final big = FfiI64(BigInt.parse('9007199254740993'));

      expect(FfiValue.decode(big.encode()), big);
    });

    test('decode(encode(FfiF64(0.5))) == FfiF64(0.5)', () {
      expect(FfiValue.decode(FfiF64(0.5).encode()), FfiF64(0.5));
    });

    test('equal payloads through the codec share hashCode', () {
      expect(
        FfiValue.decode(FfiI32(-9).encode()).hashCode,
        FfiI32(-9).hashCode,
      );
    });
  });
}
