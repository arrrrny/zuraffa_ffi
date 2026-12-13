import 'dart:async';

import 'package:zuraffa_core/zuraffa_core.dart';

/// The injected transport seam (moved from the adapters): the consuming
/// app (or native shell) supplies the actual channel call.
typedef ChannelInvoke = FutureOr<Object?> Function(
  String method,
  Map<String, Object?> args,
);

/// The adapter's taxonomy hook: map a native code to the typed failure, or
/// return null to fall through to the core default.
typedef PlatformErrorMapper = AppFailure? Function(String code, String message);

/// Sentinel for the envelope's own timeout: thrown by the `onTimeout`
/// callback and converted to a typed [AppFailure.timeout] — never
/// observable outside [call].
class _EnvelopeTimeout implements Exception {
  const _EnvelopeTimeout();
}

/// The shared channel envelope: every adapter platform call goes through
/// [call] — success payloads decode to the returned map, native error
/// payloads and thrown transport failures surface as typed [AppFailure]s,
/// and a call past [timeout] surfaces as a retryable timeout.
class PlatformFfiEnvelope {
  final ChannelInvoke invoke;
  final Duration timeout;
  final PlatformErrorMapper? mapNativeError;

  const PlatformFfiEnvelope({
    required this.invoke,
    this.mapNativeError,
    this.timeout = const Duration(seconds: 30),
  });

  Future<Result<Map<String, Object?>?, AppFailure>> call(
    String method,
    Map<String, Object?> args,
  ) async {
    Object? raw;
    try {
      raw = await Future.sync(() => invoke(method, args))
          .timeout(timeout, onTimeout: () => throw const _EnvelopeTimeout());
    } on _EnvelopeTimeout {
      return Err(
        AppFailure.timeout(
          message: 'The platform call "$method" exceeded the timeout window.',
          code: 'timeout',
        ),
      );
    } on AppFailure catch (failure) {
      return Err(failure);
    } catch (error, stackTrace) {
      return Err(AppFailure.from(error, stackTrace));
    }
    if (raw == null) return const Ok<Map<String, Object?>?, AppFailure>(null);
    if (raw is! Map) {
      return Err(
        AppFailure.unexpected(
          message:
              'The platform call "$method" returned a non-map payload: '
              '$raw',
          code: 'malformed_response',
        ),
      );
    }
    final result = Map<String, Object?>.from(raw);
    final error = result['error'];
    if (error is Map) {
      final failure = Map<String, Object?>.from(error);
      final code = (failure['code'] as String?) ?? 'unknown';
      final message = (failure['message'] as String?) ?? '';
      return Err(
        mapNativeError?.call(code, message) ??
            AppFailure.unexpected(message: message, code: code),
      );
    }
    return Ok<Map<String, Object?>?, AppFailure>(result);
  }
}
