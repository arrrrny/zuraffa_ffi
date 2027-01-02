# zuraffa_ffi_platform_interface Example

Runnable offline self-verifying example covering all 19 public symbols of `package:zuraffa_ffi_platform_interface/zuraffa_ffi_platform_interface.dart` (`REQ-02` through `REQ-06`).

## Run

```bash
cd packages/zuraffa_ffi_platform_interface/example
dart pub get
dart format --output=none --set-exit-if-changed .
dart analyze --fatal-infos
dart run
```

No code generation or live native shared libraries are required.

## Feature × Public Surface × Assertion

| REQ | Feature Area | Public Surface | Assertions | Status |
| --- | ------------ | -------------- | ---------- | ------ |
| REQ-02 | Core Port, Registry & Lifecycle | `FfiPort`, `FfiModule`, `FfiPluginModule`, `FfiRegistry`, `ffiPlatformPorts`, `FfiException` | Isolated registries, duplicate/missing `StateError`, `ffiPlatformPorts` override & reset, idempotent `stop()` before `start()` and double-stop, `FfiException` metadata & `toFailure()` | `PASS` |
| REQ-03 | Primitive `FfiValue` Union | `FfiValue`, `FfiI32`, `FfiI64`, `FfiF32`, `FfiF64` | Exhaustive switch, boundary values, encode/decode round-trip (`FfiI64` decimal string, `FfiF32` -> `FfiF64` double), `malformed_value` `FfiException` | `WORKAROUND(#29)` |
| REQ-04 | `dart:ffi` Bindings & Memory | `FfiLibrary`, `FfiNativeBuffer`, `NativeFfiPort` | Zeroed allocation, byte & UTF-8 round-trips, NUL-terminator range guard, zero-byte & double-`release()` safety, missing-library `library_not_found`, missing-symbol `symbol_not_found`, `unsupported_signature`, duplicate load, `port_disposed` | `PASS` |
| REQ-05 | Off-Main-Isolate Compute Pool | `FfiComputePool` | Executes off main isolate, nominal `Ok(42)`, pre-cancelled `CancelledFailure`, expired & in-flight `TimeoutFailure`, thrown callback `UnexpectedFailure`, deadline timer cancelled before exit | `PASS` |
| REQ-06 | Channel Envelope & Error Taxonomy | `ChannelInvoke`, `PlatformErrorMapper`, `PlatformFfiEnvelope`, `PlatformFfiErrorTaxonomy` | Full taxonomy code mapping + unknown fallback, null & non-map `malformed_response`, custom mapper, thrown transport error, timeout, pre- & post-call cancellation | `PASS` |

## Known Gaps & Workarounds

- [`arrrrny/zuraffa_ffi#29`](https://github.com/arrrrny/zuraffa_ffi/issues/29) — `FfiI32`, `FfiI64`, `FfiF32`, and `FfiF64` inherit `Object` identity equality instead of overriding `operator ==` and `hashCode`. Tracked in [`.workarounds/ffi-value-equality/workaround.md`](../../../.workarounds/ffi-value-equality/workaround.md).
