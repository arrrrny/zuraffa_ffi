import 'package:zuraffa_core/zuraffa_core.dart';
import 'package:zuraffa_ffi_platform/zuraffa_ffi_platform.dart';

/// The macOS channel: the shared
/// [PlatformFfiEnvelope] machinery with the macOS
/// taxonomy as a pure data set.
class MacosFfiChannel {
  /// Native codes the platform may retry; everything else (including
  /// unknown codes) is non-retryable, preserved verbatim.
  static const Set<String> recoverableCodes = {
    'user_cancelled',
    'api_unavailable',
    'not_supported',
    'timeout',
  };

  final ChannelInvoke invoke;
  final Duration timeout;

  const MacosFfiChannel({
    required this.invoke,
    this.timeout = const Duration(seconds: 30),
  });

  Future<Result<Map<String, Object?>?, AppFailure>> call(
    String method,
    Map<String, Object?> args,
  ) => PlatformFfiEnvelope(
    invoke: invoke,
    timeout: timeout,
    mapNativeError: _mapNativeError,
  ).call(method, args);

  static AppFailure _mapNativeError(String code, String message) =>
      switch (code) {
        'timeout' => AppFailure.timeout(message: message, code: code),
        'user_cancelled' => AppFailure.cancelled(message: message, code: code),
        'not_supported' || 'api_unavailable' || 'permission_denied' =>
          AppFailure.policyDenied(message: message, code: code),
        'unauthenticated' || 'unauthorized' => AppFailure.unauthenticated(
          message: message,
          code: code,
        ),
        _ =>
          recoverableCodes.contains(code)
              ? AppFailure.network(message: message, code: code)
              : AppFailure.unexpected(message: message, code: code),
      };
}
