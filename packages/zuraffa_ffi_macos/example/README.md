# zuraffa_ffi_macos Example

Runnable offline self-verifying example covering all 3 public symbols of `package:zuraffa_ffi_macos/zuraffa_ffi_macos.dart` (`REQ-09`) with an injected fake `ChannelInvoke`.

## Run

```bash
cd packages/zuraffa_ffi_macos/example
dart pub get
dart format --output=none --set-exit-if-changed .
dart analyze --fatal-infos
dart run
```

## Feature × Public Surface × Assertion

| REQ | Feature Area | Public Surface | Assertions | Status |
| --- | ------------ | -------------- | ---------- | ------ |
| REQ-09 | macOS Adapter Offline | `registerMacosFfiDependencies`, `MacosFfiChannel`, `MacosFfiPort` | Unwired `channel_not_wired`, wired registration & timeout override, exact method names & encoded args, `FfiValue` decode & malformed response errors, missing-symbol & full `PlatformFfiErrorTaxonomy` parity, idempotent error-swallowing `dispose()` | `PASS` |

## Known Gaps & Workarounds

None.
