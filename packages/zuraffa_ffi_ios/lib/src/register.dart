import 'package:zuraffa_core/zuraffa_core.dart';
import 'package:zuraffa_ffi_platform_interface/zuraffa_ffi_platform_interface.dart';

import 'ios_ffi_channel.dart';
import 'ios_ffi_port.dart';

/// Registers the iOS adapter on [registry]: the [FfiPort] over an
/// injected channel. An injected [timeout] is applied to the wired channel.
/// Without a channel every call surfaces the typed `channel_not_wired`
/// failure.
void registerIosFfiDependencies(
  FfiRegistry registry, {
  IosFfiChannel? channel,
  Duration? timeout,
}) {
  final wired = (channel == null)
      ? IosFfiChannel(
          invoke: (_, _) => throw AppFailure.unexpected(
            message:
                'No iOS channel was injected — pass one to '
                'registerIosFfiDependencies.',
            code: 'channel_not_wired',
          ),
        )
      : (timeout == null)
      ? channel
      : IosFfiChannel(invoke: channel.invoke, timeout: timeout);
  registry.register<FfiPort>(IosFfiPort(channel: wired));
}
