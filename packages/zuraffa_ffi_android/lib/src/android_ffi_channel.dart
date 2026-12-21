import 'package:zuraffa_core/zuraffa_core.dart';
import 'package:zuraffa_ffi_platform_interface/zuraffa_ffi_platform_interface.dart';

/// The Android channel: the shared
/// [PlatformFfiEnvelope] machinery with the Android
/// taxonomy as a pure data set.
class AndroidFfiChannel {
  final ChannelInvoke invoke;
  final Duration timeout;

  const AndroidFfiChannel({
    required this.invoke,
    this.timeout = const Duration(seconds: 30),
  });

  Future<Result<Map<String, Object?>?, AppFailure>> call(
    String method,
    Map<String, Object?> args, {
    ZfaContext? context,
  }) => PlatformFfiEnvelope(
    invoke: invoke,
    timeout: timeout,
    mapNativeError: PlatformFfiErrorTaxonomy.map,
  ).call(method, args, context: context);
}
