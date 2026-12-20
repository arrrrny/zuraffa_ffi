# zuraffa_ffi_android

Android adapter for the [zuraffa_ffi](https://github.com/arrrrny/zuraffa_ffi) federated monorepo:
the Ffi port over an injected platform channel, with the shared
envelope machinery from `zuraffa_ffi_platform_interface` and a typed failure taxonomy
as pure data.

The channel transport is injected — no Flutter plugin boilerplate, no
native code in this repo. The consuming app (or a native shell) supplies
the `ChannelInvoke` seam:

```dart
import 'package:zuraffa/zuraffa.dart';
import 'package:zuraffa_ffi_android/zuraffa_ffi_android.dart';

void register() {
  registerAndroidFfiDependencies(
    GetIt.instance,
    channel: AndroidFfiChannel(
      invoke: (method, args) => nativeBridge.call(method, args),
    ),
  );
}
```

Without an injected channel every call surfaces the typed
`channel_not_wired` failure instead of hanging.

## Develop

```bash
dart pub get
dart test
```
