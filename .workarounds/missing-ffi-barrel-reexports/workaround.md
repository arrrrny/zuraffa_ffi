# Workaround: missing-ffi-barrel-reexports

- **Issue**: https://github.com/arrrrny/zuraffa_ffi/issues/28
- **Status**: Active
- **Package**: `zuraffa_ffi@8.0.0-dev.66`
- **Requirement**: `REQ-01` (`EXAMPLE_PLAN.md`)

## Why (Misfire + Root Cause)

Root `README.md` states that a single `import 'package:zuraffa_ffi/zuraffa_ffi.dart';` exposes `FfiLibrary`, `FfiNativeBuffer`, `NativeFfiPort`, and `FfiComputePool`. However, `packages/zuraffa_ffi/lib/zuraffa_ffi.dart` lines 45-57 restrict its `show(...)` re-export of `package:zuraffa_ffi_platform_interface/zuraffa_ffi_platform_interface.dart` to only 11 of 19 symbols, omitting `FfiLibrary`, `FfiNativeBuffer`, `NativeFfiPort`, `FfiComputePool`, `ChannelInvoke`, `PlatformErrorMapper`, `PlatformFfiEnvelope`, and `PlatformFfiErrorTaxonomy`.

Running `dart analyze --fatal-infos packages/zuraffa_ffi/example` against those four symbols fails with `undefined_identifier` (exit code 3).

## What (Workaround Applied)

- `packages/zuraffa_ffi/example/bin/zuraffa_ffi_example.dart`: imports `package:zuraffa_ffi_platform_interface/zuraffa_ffi_platform_interface.dart` directly (with `show FfiComputePool, FfiLibrary, FfiNativeBuffer, NativeFfiPort`) solely to verify reachability of those four symbols, tagged with an inline `WORKAROUND(missing-ffi-barrel-reexports)` comment.

No package `lib/`, `bin/`, or `test/` files were modified.

## Proper Implementation Plan

1. Decide in `arrrrny/zuraffa_ffi` whether `zuraffa_ffi.dart` should export the remaining `zuraffa_ffi_platform_interface` symbols (and regenerate `packages/zuraffa_ffi/api.txt`), or narrow `README.md` to match the 11 exported symbols.
2. Update root `README.md`'s stale `^8.0.0-dev.41` snippet to match the current release version.

## Exit Criteria

- `arrrrny/zuraffa_ffi#28` is resolved and merged.
- `packages/zuraffa_ffi/example/bin/zuraffa_ffi_example.dart` removes the direct `zuraffa_ffi_platform_interface` workaround import (or narrows its probe to match the updated README contract) and passes `dart analyze --fatal-infos` and `dart run`.
- This workaround directory is deleted.
