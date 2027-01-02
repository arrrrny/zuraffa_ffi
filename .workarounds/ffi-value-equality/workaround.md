# Workaround: ffi-value-equality

- **Issue**: https://github.com/arrrrny/zuraffa_ffi/issues/29
- **Status**: Active
- **Package**: `zuraffa_ffi_platform_interface@8.0.0-dev.66`
- **Requirement**: `REQ-03` (`EXAMPLE_PLAN.md`)

## Why (Misfire + Root Cause)

`packages/zuraffa_ffi_platform_interface/lib/src/ffi_value.dart` lines 48-75 define `FfiI32`, `FfiI64`, `FfiF32`, and `FfiF64` without overriding `operator ==` or `hashCode`. They inherit identity equality from `Object`, so non-const instances with identical values compare unequal (`FfiI32(42) == FfiI32(42)` is `false`).

Running the REQ-03 probe in `packages/zuraffa_ffi_platform_interface/example` failed with exit code 255: `Bad state: Assertion failed: FfiI32 value equality & hash`.

## What (Workaround Applied)

- `packages/zuraffa_ffi_platform_interface/example/bin/zuraffa_ffi_platform_interface_example.dart`: compares `FfiValue` instances using a local `_ffiValuesEqual` helper that pattern-matches `runtimeType` and underlying `value` (plus explicitly verifies `identical` / non-equal identity caveat) instead of `a == b` and `a.hashCode == b.hashCode`, tagged with an inline `WORKAROUND(ffi-value-equality)` comment.

No package `lib/`, `bin/`, or `test/` files were modified.

## Proper Implementation Plan

1. Override `operator ==` and `hashCode` (and optionally `toString`) on `FfiI32`, `FfiI64`, `FfiF32`, and `FfiF64` in `packages/zuraffa_ffi_platform_interface/lib/src/ffi_value.dart`.
2. Add unit tests covering value equality, `hashCode` consistency, cross-variant inequality, and floating-point edge values.
3. Regenerate `api.txt` goldens for `zuraffa_ffi_platform_interface` and `zuraffa_ffi`.

## Exit Criteria

- `arrrrny/zuraffa_ffi#29` is resolved and merged.
- `packages/zuraffa_ffi_platform_interface/example/bin/zuraffa_ffi_platform_interface_example.dart` asserts `==` and `hashCode` directly on non-const `FfiI32`, `FfiI64`, `FfiF32`, and `FfiF64` instances and removes `_ffiValuesEqual`.
- This workaround directory is deleted.
