import 'package:zuraffa_core/zuraffa_core.dart';
import 'package:zuraffa_ffi_platform_interface/zuraffa_ffi_platform_interface.dart';

import 'android_ffi_channel.dart';
import 'android_ffi_port.dart';

/// Registers the Android adapter on [registry]: the [FfiPort] over an
/// injected channel. An injected [timeout] is applied to the wired channel.
/// Without a channel every call surfaces the typed `channel_not_wired`
/// failure.
void registerAndroidFfiDependencies(
  FfiRegistry registry, {
  AndroidFfiChannel? channel,
  Duration? timeout,
}) {
  final wired = (channel == null)
      ? AndroidFfiChannel(
          invoke: (_, _) => throw AppFailure.unexpected(
            message:
                'No Android channel was injected — pass one to '
                'registerAndroidFfiDependencies.',
            code: 'channel_not_wired',
          ),
        )
      : (timeout == null)
      ? channel
      : AndroidFfiChannel(invoke: channel.invoke, timeout: timeout);
  registry.register<FfiPort>(AndroidFfiPort(channel: wired));
}
