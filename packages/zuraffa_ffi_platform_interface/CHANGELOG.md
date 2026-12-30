## 8.0.0-dev.72 - 2026-12-30

Release 8.0.0-dev.72: core/codegen 8.0.0-dev.72, zorphy 3.11.8, zuraffa_ci 1.5.13, mutation_test 2.0.11, mutation_gate 0.20.2

## 8.0.0-dev.70 - 2026-12-28

Mono-version alignment to 8.0.0-dev.70 (zuraffa_core ^8.0.0-dev.70, zorphy 3.11.7, zuraffa_ci 1.5.12, mutation_gate 0.20.1, mutation_test 2.0.9).

## 8.0.0-dev.66 - 2026-12-25

8.0.0-dev.66 train line (core/codegen/zuraffa/flutter dev.66), zorphy 3.11.4, mutation_gate 0.19.0, mutation_test 2.0.7, zuraffa_ci 1.5.8.

## 8.0.0-dev.63 - 2026-12-23

dev.63 release: zorphy 3.11.2, zuraffa_ci 1.5.7, mutation_test 2.0.5, mutation_gate 0.18.7

## 8.0.0-dev.61 - 2026-12-23

dev.61 release: zorphy 3.11.1, zuraffa_ci 1.5.5, mutation_test 2.0.4, mutation_gate 0.18.6

## 8.0.0-dev.60 - 2026-12-22

dev.60 release: zorphy 3.11.0, zuraffa_ci 1.5.4, mutation_test 2.0.3, mutation_gate 0.18.5

## 8.0.0-dev.59 - 2026-12-22

dev.59 release: zorphy 3.11.0, zuraffa_ci 1.5.4, mutation_test 2.0.3, mutation_gate 0.18.5

## 8.0.0-dev.58 - 2026-12-21

### Changed
- First publish under the renamed platform-contract package (was `zuraffa_ffi_platform`); mono-version aligned to 8.0.0-dev.58.

## 8.0.0-dev.51 - 2026-12-20

- **Breaking:** the package is renamed `zuraffa_ffi_platform` → `zuraffa_ffi_platform_interface`; every import moves to `package:zuraffa_ffi_platform_interface/zuraffa_ffi_platform_interface.dart`. No public type changed.

## 8.0.0-dev.47 - 2026-12-17

8.0.0-dev.47: zorphy 3.9.6 line alignment

## 8.0.0-dev.46 - 2026-12-17

8.0.0-dev.46: carry the closed-upstream fix #2156 so locked consumers can proceed

## 8.0.0-dev.45 - 2026-12-17

Zuraffa 8.0.0-dev.45: zorphy ^3.9.5, zuraffa_core ^8.0.0-dev.45

## 8.0.0-dev.41 - 2026-12-16

- `zuraffa_core ^8.0.0-dev.41`; mono-aligned to `8.0.0-dev.41`.
- `FfiPort` implements the kernel `ZfaPlatformPort` and `FfiComputePool` implements `ZfaComputePool`.
- Add `ffiPlatformPorts`, the typed `ZfaPlatformPortRegistry<FfiPort>` slot (lazy `NativeFfiPort`, resettable in tests).

## 8.0.0-dev.33 - 2026-12-12

- `zuraffa_core ^8.0.0-dev.33` replaces `zuraffa`; SDK floor `^3.13.0`.
- `FfiPort` methods take a trailing `ZfaContext` and return `Result<T, AppFailure>`; `PlatformFfiEnvelope` yields typed `AppFailure`s.
- Add `FfiPluginModule` (module lifecycle) and `FfiRegistry` (explicit service registry); remove the adapter exception classes.

## 8.0.0-dev.23 - 2026-12-11

- Fleet alignment to the zuraffa 8 pre-release line (8.0.0-dev.23); `zuraffa` and in-family constraints now `^8.0.0-dev.23`.

## 7.6.1 - 2026-11-20

- Fleet alignment to 7.6.1 and pub.dev 160/160 pana compliance.

## 7.3.2 - 2026-10-31

Mono-version fleet alignment to 7.3.2: outbound send port lands in zuraffa_intents (shareText/shareFiles behind ShareIntentService); the whole family ships at one version.

## 0.2.1

- One dependency is enough: `zuraffa_ffi` now depends on the shared platform
  package and on the three platform adapters, and re-exports them. A consumer
  that adds `zuraffa_ffi` alone gets the port contract *and* every platform
  adapter — `registerAndroidFfiDependencies`, `registerIosFfiDependencies`,
  and `registerMacosFfiDependencies` — instead of having to add four
  dependencies by hand.
- The port contract (`FfiPort`, `FfiModule`, `FfiValue`, `FfiException`) moved
  down into `zuraffa_ffi_platform`, the layer the adapters already depend on.
  The adapters used to import it back from the app-facing package, which
  would have made the new dependency circular. The public names are
  unchanged: every one of them stays importable from
  `package:zuraffa_ffi/zuraffa_ffi.dart`.
- The publish order changed to platform → adapters → app-facing, because the
  app-facing package now depends on the rest of the family.

## 0.2.0

- Widened every member to `zuraffa: ^7.2.0` (from `^6.2.2`) — the latest
  published zuraffa release. No API changes: the full suite passes unchanged
  against 7.2.0.
- The five packages now resolve through one pub workspace with one shared
  lockfile, instead of five independent resolutions.

# Changelog

## 0.1.0

- Initial scaffold as part of the `zuraffa_ffi` federated monorepo (EPIC #214).
