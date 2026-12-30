# zuraffa_ffi_android Example

Runnable offline self-verifying example covering all 3 public symbols of `package:zuraffa_ffi_android/zuraffa_ffi_android.dart` (`REQ-07`) with an injected fake `ChannelInvoke`.

## Run

```bash
cd packages/zuraffa_ffi_android/example
dart pub get
dart format --output=none --set-exit-if-changed .
dart analyze --fatal-infos
dart run
```

## Feature × Public Surface × Assertion

| REQ | Feature Area | Public Surface | Assertions | Status |
| --- | ------------ | -------------- | ---------- | ------ |
| REQ-07 | Android Adapter Offline | `registerAndroidFfiDependencies`, `AndroidFfiChannel`, `AndroidFfiPort` | Unwired `channel_not_wired`, wired registration & timeout override, exact method names & encoded args, `FfiValue` decode & malformed response errors, full `PlatformFfiErrorTaxonomy` parity, idempotent error-swallowing `dispose()` | `PASS` |

## Known Gaps & Workarounds

None.
