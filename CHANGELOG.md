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
- Mono-version alignment to 8.0.0-dev.58: fleet deps and mutation toolchain floors move together.

## 8.0.0-dev.47 - 2026-12-17

8.0.0-dev.47: zorphy 3.9.6 line alignment

## 8.0.0-dev.46 - 2026-12-17

8.0.0-dev.46: carry the closed-upstream fix #2156 so locked consumers can proceed

## 8.0.0-dev.45 - 2026-12-17

Zuraffa 8.0.0-dev.45: zorphy ^3.9.5, zuraffa_core ^8.0.0-dev.45

## 8.0.0-dev.41 - 2026-12-16

- Adopt the zuraffa_core platform contracts: `FfiComputePool implements ZfaComputePool` (off-main-isolate execution) and `FfiPort implements ZfaPlatformPort`, exposed through the typed, resettable `ffiPlatformPorts` (`ZfaPlatformPortRegistry<FfiPort>`).
- Mono-align the family to `8.0.0-dev.41`: the `zuraffa_core` constraint is `^8.0.0-dev.41` in the workspace root and all five packages.

## 8.0.0-dev.33 - 2026-12-12

- Migrate the family to the Zuraffa v8 kernel: `zuraffa` is replaced by `zuraffa_core ^8.0.0-dev.33` across the workspace root and all five packages; the SDK floor moves to `^3.13.0`.
- Drop `get_it` entirely. The adapter `register*FfiDependencies` helpers take an explicit `FfiRegistry`, and `FfiPluginModule` carries the module lifecycle over a constructor-injected port.
- Ports take a trailing `ZfaContext` and return `Result<T, AppFailure>`; the shared envelope maps native codes onto the kernel's typed failure vocabulary (`TimeoutFailure`, `PolicyDeniedFailure`, `UnauthenticatedFailure`, `NetworkFailure`, `UnexpectedFailure`).

## 8.0.0-dev.23 - 2026-12-11

- Migrate the family to the zuraffa 8 pre-release line: every package and the workspace mono-align to 8.0.0-dev.23.
- The `zuraffa` constraint moves to `^8.0.0-dev.23`; in-family constraints move to `^8.0.0-dev.23`.

## 7.6.1 - 2026-11-20

7.6.1: pub.dev score improvements across the fleet — added a pana-recognized example/README.md to 12 packages (zuraffa_observability, session, storage, graphql, minio, tui, ffi, vendure, flutter, inappwebview, ocr, purchase); cleared all analyzer infos in zuraffa and zuraffa_flutter (deprecated flutter/material.dart -> material_ui, withOpacity -> withValues) for 50/50 static analysis.

## 7.6.0 - 2026-11-19

Fleet release 7.6.0: zuraffa_observability moves its OTel base to dartastic_opentelemetry with a sealed test-capture seam + facade re-exports (issue #4); zuraffa_vendure + zuraffa_graphql adopt graphql_plus ^5.3.0; fleet-wide zorphy/zorphy_annotation raised to ^2.5.1 with all entities regenerated from scratch.

## 7.5.0 - 2026-11-15

Release 7.5.0: Signal-backed view-state migration template with SignalScope ownership (#2076); signal listener/subscription cleanup on eager-delivery throw (#2081, #2083); UseCase/StreamUseCase catch-all SEVERE logs now carry the cause (#2077, #2079); dependencies upgraded and pinned to latest resolvable.

## 7.4.2 - 2026-11-13

- Mono-version fleet alignment to 7.4.2; internal dependencies refreshed; xml override 7.1.0.

## 7.4.1 - 2026-11-11

Fleet release 7.4.1: core adds zfa tunnel (Cloudflare-hosted MCP servers), MCP streamable-HTTP transport with usecase tools, blocking lifecycle hooks (#2032), typed tool param coercion (#2061); whole fleet mono-aligned to 7.4.1.

## 7.3.6 - 2026-11-02

- Mono-version fleet alignment to 7.3.6; internal dependencies refreshed; xml override 7.1.0.

## 7.3.2 - 2026-10-31

Mono-version fleet alignment to 7.3.2: outbound send port lands in zuraffa_intents (shareText/shareFiles behind ShareIntentService); the whole family ships at one version.

## 7.3.0 - 2026-10-28

- Mono-version fleet alignment: the whole zuraffa family ships at 7.3.0 together with the core.
- `zuraffa` dependency constraints unified to ^7.3.0; cross-family constraints move with the release.
- Fleet-wide `dependency_overrides: xml: 7.1.0`; README install guides refreshed to 7.3.0.

## 7.2.0 - 2026-10-28

- Mono-version fleet alignment: the whole zuraffa family now ships at the same version as the core.
- `zuraffa` dependency constraint unified to ^7.2.0 across the fleet.
- zuraffa_storage now wraps the maintained `zuraffa_minio` fork instead of the abandoned `minio` package (xml 7 compatible).
- Fleet-wide `dependency_overrides: xml: 7.1.0` policy; README install guides refreshed to the release version.

# Changelog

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

## 0.1.0

- Initial federated scaffold for `zuraffa_ffi` (EPIC #214 migration): the
  app-facing package, the shared `zuraffa_ffi_platform` envelope core, and the
  Android, iOS, macOS adapters.
- Built on zuraffa 6.2.2: typed `FfiPort` + `FfiService` facade, pure-Dart
  value codec (`FfiI32`/`FfiI64`/`FfiF32`/`FfiF64`), and an injected
  `ChannelInvoke` transport — no native code in the packages.
