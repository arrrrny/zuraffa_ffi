import 'package:zuraffa_core/zuraffa_core.dart';

/// The native-error taxonomy shared by every adapter platform.
///
/// The adapters all report the same native error vocabulary over their
/// channel, so the code-to-[AppFailure] mapping is defined once here and the
/// channels delegate to it. Every code is matched explicitly: there is no
/// fallback set, so a new code is a visible edit to the switch plus a row in
/// the matrix test (`platform_ffi_taxonomy_test.dart`).
abstract final class PlatformFfiErrorTaxonomy {
  /// Maps a native error [code] to the kernel failure it represents.
  ///
  /// Unknown codes map to [UnexpectedFailure], preserving the code verbatim.
  static AppFailure map(String code, String message) => switch (code) {
    'timeout' => AppFailure.timeout(message: message, code: code),
    'user_cancelled' => AppFailure.cancelled(message: message, code: code),
    'not_supported' || 'api_unavailable' || 'permission_denied' =>
      AppFailure.policyDenied(message: message, code: code),
    'unauthenticated' || 'unauthorized' => AppFailure.unauthenticated(
      message: message,
      code: code,
    ),
    _ => AppFailure.unexpected(message: message, code: code),
  };
}
