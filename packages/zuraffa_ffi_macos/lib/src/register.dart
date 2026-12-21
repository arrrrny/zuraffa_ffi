import 'package:zuraffa_core/zuraffa_core.dart';
import 'package:zuraffa_ffi_platform_interface/zuraffa_ffi_platform_interface.dart';

import 'macos_ffi_channel.dart';
import 'macos_ffi_port.dart';

/// Registers the macOS adapter on [registry]: the [FfiPort] over an
/// injected channel. An injected [timeout] is applied to the wired channel.
/// Without a channel every call surfaces the typed `channel_not_wired`
/// failure.
void registerMacosFfiDependencies(
  FfiRegistry registry, {
  MacosFfiChannel? channel,
  Duration? timeout,
}) {
  final wired = (channel == null)
      ? MacosFfiChannel(
          invoke: (_, _) => throw AppFailure.unexpected(
            message:
                'No macOS channel was injected — pass one to '
                'registerMacosFfiDependencies.',
            code: 'channel_not_wired',
          ),
        )
      : (timeout == null)
      ? channel
      : MacosFfiChannel(invoke: channel.invoke, timeout: timeout);
  registry.register<FfiPort>(MacosFfiPort(channel: wired));
}
