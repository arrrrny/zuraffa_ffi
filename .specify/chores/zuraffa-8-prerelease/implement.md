# Chore Implementation: zuraffa-8-prerelease

- **Status**: applied
- **Branch**: `chore/zuraffa-8-prerelease`
- **Base**: master

## Changes

1. **Version mono-alignment** to `8.0.0-dev.23` in the workspace root and all
   five packages; `zuraffa: ^8.0.0-dev.23` and in-family constraints
   `^8.0.0-dev.23`.
2. **`get_it` workaround** (arrrrny/zuraffa#2414): zuraffa 8 no longer
   depends on or re-exports `get_it`. Added `get_it: ^9.3.0` to the packages
   that use `GetIt` (and the root dev dependencies), imported it explicitly,
   and dropped the now-unused `package:zuraffa/zuraffa.dart` imports.
3. **Pre-release-aware TDD harness**: `family_manifest._parts` strips
   `-prerelease` / `+build` before parsing; the A1 "missing member" fixture
   derives its constraint from the family's own version instead of the
   hard-coded `^7.2.0`.
4. **CHANGELOG** entries for the root and every package.

## Checks

- `dart pub get` — resolves zuraffa 8.0.0-dev.23, zuraffa_core 8.0.0-dev.23,
  zorphy_annotation 3.3.9, and the family members from the workspace.
- `dart analyze` — No issues found.
- `dart test -j 2` — 22/22 tests passed.
- `scripts/test_all.sh` — every member suite passed (this change also edits
  member-package test suites, which only that family-wide gate runs).

## Deviations from Assessment

- `N = 23`: the user did not pin N; 23 is the latest published zuraffa core
  dev at the time of the change, matching the fleet mono-version policy.
