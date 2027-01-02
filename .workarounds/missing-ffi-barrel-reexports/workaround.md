# Workaround: missing-ffi-barrel-reexports

- **Issue**: https://github.com/arrrrny/zuraffa_ffi/issues/28
- **Status**: Resolved
- **Package**: `zuraffa_ffi@8.0.0-dev.66`
- **Requirement**: `REQ-01` (`EXAMPLE_PLAN.md`)

## Why (Misfire + Root Cause)

Root `README.md` stated that a single `import 'package:zuraffa_ffi/zuraffa_ffi.dart';` exposes `FfiLibrary`, `FfiNativeBuffer`, `NativeFfiPort`, and `FfiComputePool`. However, `packages/zuraffa_ffi/lib/zuraffa_ffi.dart` restricted its `show(...)` re-export of `package:zuraffa_ffi_platform_interface/zuraffa_ffi_platform_interface.dart` to 11 of 19 symbols, omitting `FfiLibrary`, `FfiNativeBuffer`, `NativeFfiPort`, `FfiComputePool`, `ChannelInvoke`, `PlatformErrorMapper`, `PlatformFfiEnvelope`, and `PlatformFfiErrorTaxonomy`.

Running `dart analyze --fatal-infos packages/zuraffa_ffi/example` against those symbols failed with `undefined_identifier` (exit code 3).

## Resolution (barrel gap closed)

`packages/zuraffa_ffi/lib/zuraffa_ffi.dart` now re-exports the platform_interface barrel with a `show` list covering all 19 symbols (including the 8 above), so a single barrel import reaches the full vocabulary. The example bin's direct `zuraffa_ffi_platform_interface` workaround import and its `[WORKAROUND #28]` stdout line were removed by the #36 review-fixes round; `dart analyze --fatal-infos packages/zuraffa_ffi/example` is clean and the bin prints `ALL CHECKS PASSED`. Issue #28 is closed (2027-01-02).

## What (Workaround Applied, superseded)

- Previously: `packages/zuraffa_ffi/example/bin/zuraffa_ffi_example.dart` imported `package:zuraffa_ffi_platform_interface/...` directly (with `show FfiComputePool, FfiLibrary, FfiNativeBuffer, NativeFfiPort`) solely to verify reachability, tagged with an inline `WORKAROUND(missing-ffi-barrel-reexports)` comment. That import and the workaround are superseded by the barrel re-export above.

## Exit Criteria (all met)

- `arrrrny/zuraffa_ffi#28` is resolved and merged. (CLOSED 2027-01-02)
- `packages/zuraffa_ffi/example/bin/zuraffa_ffi_example.dart` no longer carries the direct workaround import; `dart analyze --fatal-infos` and `dart run` pass. (fixes round)