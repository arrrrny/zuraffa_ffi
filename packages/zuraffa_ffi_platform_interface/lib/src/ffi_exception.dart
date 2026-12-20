import 'package:zuraffa_core/zuraffa_core.dart';

/// The typed codec failure surfaced by [FfiValue.decode].
///
/// Transport and platform failures never use this type: the ports return
/// `Result<T, AppFailure>` and the envelope maps native codes onto the
/// kernel's [AppFailure] vocabulary. This exception is reserved for malformed
/// channel payloads the codec cannot represent.
class FfiException implements Exception {
  final String code;
  final String message;
  final bool recoverable;

  const FfiException(this.code, this.message, {required this.recoverable});

  /// The kernel failure this codec error normalizes to.
  AppFailure toFailure() => AppFailure.unexpected(message: message, code: code);

  @override
  String toString() =>
      'FfiException($code, recoverable: $recoverable): $message';
}
