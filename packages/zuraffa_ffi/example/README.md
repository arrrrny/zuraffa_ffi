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
| REQ-01 | App-Facing Facade & DI | `FfiService`, `registerFfiDependencies`, `ZuraffaFfiModule`, re-exported `zuraffa_core` failures, platform adapter registration helpers, 11 `zuraffa_ffi_platform_interface` symbols | Unwired `port_not_wired` failure, duplicate registration `StateError`, full `load`/`call`/`unload`/`loadedModules` lifecycle, aborted-context `TimeoutFailure`, `ZuraffaFfiModule.start`/`stop` idempotent teardown closing `ffiPlatformPorts`, re-exported Android/iOS/macOS helpers | `WORKAROUND(#28)` |

## Known Gaps & Workarounds

- [`arrrrny/zuraffa_ffi#28`](https://github.com/arrrrny/zuraffa_ffi/issues/28) — `packages/zuraffa_ffi/lib/zuraffa_ffi.dart` omits 8 of 19 symbols from `zuraffa_ffi_platform_interface` (including the README-promised `FfiLibrary`, `FfiNativeBuffer`, `NativeFfiPort`, and `FfiComputePool`, plus `ChannelInvoke`, `PlatformErrorMapper`, `PlatformFfiEnvelope`, and `PlatformFfiErrorTaxonomy`). Tracked in [`.workarounds/missing-ffi-barrel-reexports/workaround.md`](../../../.workarounds/missing-ffi-barrel-reexports/workaround.md).
