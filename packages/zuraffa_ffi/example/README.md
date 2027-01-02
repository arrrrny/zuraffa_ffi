# zuraffa_ffi Example

Runnable offline self-verifying example covering `zuraffa_ffi` and verifying all federated sibling registration helpers (`zuraffa_ffi_android`, `zuraffa_ffi_ios`, `zuraffa_ffi_macos`, and `zuraffa_ffi_platform_interface`).

## Run

```bash
cd packages/zuraffa_ffi/example
dart pub get
dart format --output=none --set-exit-if-changed .
dart analyze --fatal-infos
dart run
```

No code generation or live native shared libraries are required.

## Feature × Public Surface × Assertion

| REQ | Feature Area | Public Surface | Assertions | Status |
| --- | ------------ | -------------- | ---------- | ------ |
| REQ-01 | App-Facing Facade & DI | `FfiService`, `registerFfiDependencies`, `ZuraffaFfiModule`, re-exported `zuraffa_core` failures, platform adapter registration helpers, 19 `zuraffa_ffi_platform_interface` symbols (barrel re-export per #28) | Unwired `port_not_wired` failure, duplicate registration `StateError`, full `load`/`call`/`unload`/`loadedModules` lifecycle, aborted-context `TimeoutFailure`, `ZuraffaFfiModule.start`/`stop` idempotent teardown closing `ffiPlatformPorts`, re-exported Android/iOS/macOS helpers | `Resolved (#28)` |

## Known Gaps & Workarounds

- [`arrrrny/zuraffa_ffi#28`](https://github.com/arrrrny/zuraffa_ffi/issues/28) — RESOLVED: `packages/zuraffa_ffi/lib/zuraffa_ffi.dart` now re-exports all 19 `zuraffa_ffi_platform_interface` symbols (including `FfiLibrary`, `FfiNativeBuffer`, `NativeFfiPort`, `FfiComputePool`, `ChannelInvoke`, `PlatformErrorMapper`, `PlatformFfiEnvelope`, and `PlatformFfiErrorTaxonomy`) via its `show` list. See the [resolution note](../../../.workarounds/missing-ffi-barrel-reexports/workaround.md).
