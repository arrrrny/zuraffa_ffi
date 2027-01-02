import 'ffi_exception.dart';

/// A primitive scalar value crossing the platform boundary.
///
/// The scaffold ships the four numeric types; the migration extends the
/// family (reference types, vectors) without breaking the contract.
sealed class FfiValue {
  const FfiValue();

  /// Encodes this value into the primitive representation transported over
  /// the platform channel. i64 travels as a decimal string — channel
  /// payloads cannot carry a BigInt losslessly.
  Object encode() => switch (this) {
    FfiI32(:final value) => value,
    FfiI64(:final value) => value.toString(),
    FfiF32(:final value) => value,
    FfiF64(:final value) => value,
  };

  /// Decodes a channel payload into a [FfiValue]: ints decode as
  /// i32, doubles as f64, and decimal strings as i64.
  ///
  /// Every payload the codec cannot represent surfaces as a
  /// [FfiException] with the `malformed_value` code — a non-decimal
  /// string included, so a malformed i64 never escapes as a raw
  /// [FormatException].
  static FfiValue decode(Object? raw) {
    if (raw is int) return FfiI32(raw);
    if (raw is double) return FfiF64(raw);
    if (raw is String) {
      final value = BigInt.tryParse(raw);
      if (value == null) {
        throw FfiException(
          'malformed_value',
          'Cannot decode "$raw" into an i64 FfiValue.',
          recoverable: false,
        );
      }
      return FfiI64(value);
    }
    throw FfiException(
      'malformed_value',
      'Cannot decode "$raw" into a FfiValue.',
      recoverable: false,
    );
  }
}

/// A 32-bit integer value.
class FfiI32 extends FfiValue {
  final int value;

  const FfiI32(this.value);

  @override
  bool operator ==(Object other) =>
      other is FfiI32 &&
      other.runtimeType == runtimeType &&
      other.value == value;

  @override
  int get hashCode => Object.hash(runtimeType, value);
}

/// A 64-bit integer value (transported as a decimal string).
class FfiI64 extends FfiValue {
  final BigInt value;

  const FfiI64(this.value);

  @override
  bool operator ==(Object other) =>
      other is FfiI64 &&
      other.runtimeType == runtimeType &&
      other.value == value;

  @override
  int get hashCode => Object.hash(runtimeType, value);
}

/// A 32-bit float value.
class FfiF32 extends FfiValue {
  final double value;

  const FfiF32(this.value);

  @override
  bool operator ==(Object other) =>
      other is FfiF32 &&
      other.runtimeType == runtimeType &&
      other.value == value;

  @override
  int get hashCode => Object.hash(runtimeType, value);
}

/// A 64-bit float value.
class FfiF64 extends FfiValue {
  final double value;

  const FfiF64(this.value);

  @override
  bool operator ==(Object other) =>
      other is FfiF64 &&
      other.runtimeType == runtimeType &&
      other.value == value;

  @override
  int get hashCode => Object.hash(runtimeType, value);
}
