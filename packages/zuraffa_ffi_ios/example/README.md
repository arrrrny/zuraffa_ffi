# zuraffa_ffi_ios Example

Runnable offline self-verifying example covering all 3 public symbols of `package:zuraffa_ffi_ios/zuraffa_ffi_ios.dart` (`REQ-08`) with an injected fake `ChannelInvoke`.

## Run

```bash
cd packages/zuraffa_ffi_ios/example
dart pub get
dart format --output=none --set-exit-if-changed .
dart analyze --fatal-infos
dart run
```

## Feature × Public Surface × Assertion

| REQ | Feature Area | Public Surface | Assertions | Status |
| --- | ------------ | -------------- | ---------- | ------ |
| REQ-08 | iOS Adapter Offline | `registerIosFfiDependencies`, `IosFfiChannel`, `IosFfiPort` | Unwired `channel_not_wired`, wired registration & timeout override, exact method names & encoded args, `FfiValue` decode & malformed response errors, full `PlatformFfiErrorTaxonomy` parity, idempotent error-swallowing `dispose()` | `PASS` |

## Known Gaps & Workarounds

None.
