---
schema_version: 1
repo: arrrrny/zuraffa_ffi
layout: federated-plugin
primary_package: zuraffa_ffi@8.0.0-dev.66
generated_from_commit: 8e2606b
existing_example_status: stub
packages:
  - name: zuraffa_ffi
    path: packages/zuraffa_ffi
    kind: dart
    example_dir: packages/zuraffa_ffi/example
    entrypoint: packages/zuraffa_ffi/example/bin/zuraffa_ffi_example.dart
  - name: zuraffa_ffi_platform_interface
    path: packages/zuraffa_ffi_platform_interface
    kind: dart
    example_dir: packages/zuraffa_ffi_platform_interface/example
    entrypoint: packages/zuraffa_ffi_platform_interface/example/bin/zuraffa_ffi_platform_interface_example.dart
  - name: zuraffa_ffi_android
    path: packages/zuraffa_ffi_android
    kind: dart
    example_dir: packages/zuraffa_ffi_android/example
    entrypoint: packages/zuraffa_ffi_android/example/bin/zuraffa_ffi_android_example.dart
  - name: zuraffa_ffi_ios
    path: packages/zuraffa_ffi_ios
    kind: dart
    example_dir: packages/zuraffa_ffi_ios/example
    entrypoint: packages/zuraffa_ffi_ios/example/bin/zuraffa_ffi_ios_example.dart
  - name: zuraffa_ffi_macos
    path: packages/zuraffa_ffi_macos
    kind: dart
    example_dir: packages/zuraffa_ffi_macos/example
    entrypoint: packages/zuraffa_ffi_macos/example/bin/zuraffa_ffi_macos_example.dart
total_requirements: 9
---

# Example Plan — zuraffa_ffi

## 1. Package Mission, Ecosystem Role & Repo Rules

- **Mission**: Typed FFI support for the Zuraffa ecosystem providing a pure-Dart `FfiPort` contract, `FfiService` facade, `FfiPluginModule` lifecycle unit, real `dart:ffi` bindings (`FfiLibrary`, `FfiNativeBuffer`, `NativeFfiPort`), off-main-isolate `FfiComputePool`, and federated Android/iOS/macOS adapters over an injected platform channel.
- **Ecosystem role**: Federated pure-Dart plugin family built on `zuraffa_core` (v8 kernel). Ships no native code of its own (no Podfile/Gradle/framework edits required). All 5 packages ship mono-versioned at `8.0.0-dev.66`.
- **Package & barrel inventory**:
  - `zuraffa_ffi` (`packages/zuraffa_ffi`) — barrel `zuraffa_ffi.dart` (3 primary symbols: `FfiService`, `registerFfiDependencies`, `ZuraffaFfiModule`; re-exports 20 symbols from `zuraffa_core`, all 3 platform adapters, and 11 of 19 symbols from `zuraffa_ffi_platform_interface`).
  - `zuraffa_ffi_platform_interface` (`packages/zuraffa_ffi_platform_interface`) — barrel `zuraffa_ffi_platform_interface.dart` (19 primary symbols).
  - `zuraffa_ffi_android` (`packages/zuraffa_ffi_android`) — barrel `zuraffa_ffi_android.dart` (3 primary symbols).
  - `zuraffa_ffi_ios` (`packages/zuraffa_ffi_ios`) — barrel `zuraffa_ffi_ios.dart` (3 primary symbols).
  - `zuraffa_ffi_macos` (`packages/zuraffa_ffi_macos`) — barrel `zuraffa_ffi_macos.dart` (3 primary symbols).
  - No CLI executables (`bin/` is empty across all packages). No Zorphy-generated `*.zorphy.dart` files exist in this repository.
- **Mandatory repo rules** (from `AGENTS.md` and `~/.agents/AGENTS.md`):
  - Re-export discrepancy note: `README.md` states `package:zuraffa_ffi/zuraffa_ffi.dart` re-exports `FfiLibrary`, `FfiNativeBuffer`, `NativeFfiPort`, and `FfiComputePool`, **but** the actual barrel only re-exports 11 of the 19 `zuraffa_ffi_platform_interface` symbols (`FfiException`, `FfiF32`, `FfiF64`, `FfiI32`, `FfiI64`, `FfiModule`, `FfiPluginModule`, `FfiPort`, `FfiRegistry`, `FfiValue`, `ffiPlatformPorts`). Consumers needing the other 8 symbols must import `package:zuraffa_ffi_platform_interface/zuraffa_ffi_platform_interface.dart` directly until the barrel is updated.
  - Misfire rule: stop immediately on any failure, file an issue (`arrrrny/zuraffa` for framework misfires, `arrrrny/zuraffa_ffi` for repo misfires), apply a minimal documented workaround linking the issue, and continue.
  - Typed `Result<T, AppFailure>` boundaries only; never throw raw platform exceptions.
  - Test concurrency cap: `dart test -j 2`.
  - Local CI: `./scripts/local_ci.sh` (format, `dart analyze --fatal-infos`, tests at concurrency 2, `api.txt` goldens, mutation gate).
  - Spelling rule: GitHub owner is `arrrrny` (exactly four `r`s).

## 2. Current Example Audit & Pub.dev Compliance Gap

**Zero runnable example files exist anywhere in this repository.** The workspace root and all 5 federated packages contain `example/README.md` stubs only, with 0 Dart files and 0 `pubspec.yaml` files.

| Check | Current State | Required Target | Gap? |
| ----- | ------------- | --------------- | ---- |
| Example directory location | Root `example/` and all 5 `packages/*/example/` directories contain only `README.md` | Pub.dev-discoverable runnable `example/` inside each publishable package | Yes |
| `example/pubspec.yaml` | Missing in all 5 federated packages and root | `publish_to: none` + local `path: ../` dependency in every package example | Yes |
| `example/README.md` | Stub `README.md` present in all dirs (no runnable instructions or assertions) | Full feature x surface x assertion table + run commands | Yes |
| Entrypoint (`bin/<pkg>_example.dart`) | Missing (0 Dart files across all 5 federated packages) | Self-verifying runnable demo exiting non-zero on failure for every package | Yes |
| Headless verification test | Not applicable (pure-Dart packages; `dart run` + `dart test -j 2`) | Runnable offline `dart run` exiting 0 with `ALL CHECKS PASSED` | Yes |
| Primary API coverage | 0 / 31 primary symbols covered across all 5 packages | 100% of all 31 primary symbols | Yes |

### Federated Sibling Coverage Status

| Publishable Package | Path | `example_dir` | Current Files | Covered / Primary | Verification Mode |
| ------------------- | ---- | ------------- | ------------- | ----------------- | ----------------- |
| `zuraffa_ffi` | `packages/zuraffa_ffi` | `packages/zuraffa_ffi/example` | `README.md` only (0 Dart files) | 0 / 3 | Pure-Dart `dart run` |
| `zuraffa_ffi_platform_interface` | `packages/zuraffa_ffi_platform_interface` | `packages/zuraffa_ffi_platform_interface/example` | `README.md` only (0 Dart files) | 0 / 19 | Pure-Dart `dart run` with fake `ChannelInvoke` |
| `zuraffa_ffi_android` | `packages/zuraffa_ffi_android` | `packages/zuraffa_ffi_android/example` | `README.md` only (0 Dart files) | 0 / 3 | Pure-Dart `dart run` with fake `ChannelInvoke` |
| `zuraffa_ffi_ios` | `packages/zuraffa_ffi_ios` | `packages/zuraffa_ffi_ios/example` | `README.md` only (0 Dart files) | 0 / 3 | Pure-Dart `dart run` with fake `ChannelInvoke` |
| `zuraffa_ffi_macos` | `packages/zuraffa_ffi_macos` | `packages/zuraffa_ffi_macos/example` | `README.md` only (0 Dart files) | 0 / 3 | Pure-Dart `dart run` with fake `ChannelInvoke` |

### Additional Documentation Drift Observed

- Root `README.md` installation snippet still pins `zuraffa_ffi: ^8.0.0-dev.41` (stale vs `8.0.0-dev.66`).
- Root `README.md` claims `package:zuraffa_ffi/zuraffa_ffi.dart` re-exports `FfiLibrary`, `FfiNativeBuffer`, `NativeFfiPort`, and `FfiComputePool`, which are absent from the barrel's `show(...)` clause.

## 3. Execution & Verification Harness

```bash
# 1. Resolve dependencies & run each pure-Dart example offline
for pkg in zuraffa_ffi zuraffa_ffi_platform_interface zuraffa_ffi_android zuraffa_ffi_ios zuraffa_ffi_macos; do
  (
    cd "packages/$pkg/example" &&
    dart pub get &&
    dart format --output=none --set-exit-if-changed . &&
    dart analyze --fatal-infos &&
    dart run
  )
done
```

- **Code generation**: Not required (`0` `.zorphy.dart` files in this repository).
- **Exit-code & output contract**: Prints `[PASS] REQ-XX: <title>` for each requirement, `[WORKAROUND arrrrny/zuraffa_ffi#N]` or `[BLOCKED arrrrny/zuraffa_ffi#N]` if an issue was filed, and ends with `ALL CHECKS PASSED` (exit 0). Any unexpected assertion failure exits non-zero.
- **Offline determinism strategy**: Use an in-memory fake `FfiPort` for `zuraffa_ffi` facade/module tests; exercise `FfiLibrary` and `NativeFfiPort` against safe host-process / missing-path error probes (no external shared libraries required); inject deterministic fake `ChannelInvoke` handlers for `PlatformFfiEnvelope`, `zuraffa_ffi_android`, `zuraffa_ffi_ios`, and `zuraffa_ffi_macos`; run `FfiComputePool` with pure-Dart callbacks and pre-cancelled/deadline `ZfaContext`.

## 4. Exhaustive Requirements Matrix

| ID | Package / Barrel | Feature Area | Public Surface | Core Assertions | Status |
| -- | ---------------- | ------------ | -------------- | --------------- | ------ |
| REQ-01 | `zuraffa_ffi` / `zuraffa_ffi.dart` | App-Facing Facade & DI | `FfiService`, `registerFfiDependencies`, `ZuraffaFfiModule` | DI registration, module start/stop, `FfiService` delegates + re-export probe | WORKAROUND(#28) |
| REQ-02 | `zuraffa_ffi_platform_interface` / `zuraffa_ffi_platform_interface.dart` | Core Port, Registry & Lifecycle | `FfiPort`, `FfiModule`, `FfiPluginModule`, `FfiRegistry`, `ffiPlatformPorts`, `FfiException` | Port registry swap/reset, `FfiPluginModule` unloads on `stop()`, typed `FfiException` | PASS |
| REQ-03 | `zuraffa_ffi_platform_interface` / `zuraffa_ffi_platform_interface.dart` | Primitive `FfiValue` Union | `FfiValue`, `FfiI32`, `FfiI64`, `FfiF32`, `FfiF64` | Exhaustive pattern match, equality, boundary values | WORKAROUND(#29) |
| REQ-04 | `zuraffa_ffi_platform_interface` / `zuraffa_ffi_platform_interface.dart` | `dart:ffi` Bindings & Memory | `FfiLibrary`, `FfiNativeBuffer`, `NativeFfiPort` | Buffer allocate/read/write/dispose safety, missing-library typed failure | PASS |
| REQ-05 | `zuraffa_ffi_platform_interface` / `zuraffa_ffi_platform_interface.dart` | Off-Main-Isolate Compute Pool | `FfiComputePool` | Compute execution off isolate, cancellation & deadline return `Err(AppFailure)` | PASS |
| REQ-06 | `zuraffa_ffi_platform_interface` / `zuraffa_ffi_platform_interface.dart` | Channel Envelope & Error Taxonomy | `ChannelInvoke`, `PlatformErrorMapper`, `PlatformFfiEnvelope`, `PlatformFfiErrorTaxonomy` | Envelope encode/decode, error taxonomy mapping via fake `ChannelInvoke` | PASS |
| REQ-07 | `zuraffa_ffi_android` / `zuraffa_ffi_android.dart` | Android Adapter Offline | `registerAndroidFfiDependencies`, `AndroidFfiChannel`, `AndroidFfiPort` | Registration, channel method calls, error mapping via fake `ChannelInvoke` | PASS |
| REQ-08 | `zuraffa_ffi_ios` / `zuraffa_ffi_ios.dart` | iOS Adapter Offline | `registerIosFfiDependencies`, `IosFfiChannel`, `IosFfiPort` | Registration, channel method calls, error mapping via fake `ChannelInvoke` | PASS |
| REQ-09 | `zuraffa_ffi_macos` / `zuraffa_ffi_macos.dart` | macOS Adapter Offline | `registerMacosFfiDependencies`, `MacosFfiChannel`, `MacosFfiPort` | Registration, channel method calls, error mapping via fake `ChannelInvoke` | PASS |

### REQ-01: App-Facing `FfiService`, `registerFfiDependencies` & `ZuraffaFfiModule`

- **Package & Barrel(s)**: `zuraffa_ffi` — `package:zuraffa_ffi/zuraffa_ffi.dart`
- **Target Example File(s)**: `packages/zuraffa_ffi/example/bin/zuraffa_ffi_example.dart`, `packages/zuraffa_ffi/example/pubspec.yaml`, `packages/zuraffa_ffi/example/README.md`
- **Public Surface Covered**: `FfiService`, `registerFfiDependencies`, `ZuraffaFfiModule` (plus re-exported `zuraffa_core` failure types, 3 platform registration helpers, and 11 `zuraffa_ffi_platform_interface` symbols)
- **Scenario to Implement**: Create an `FfiRegistry`, wire dependencies via `registerFfiDependencies`, resolve `FfiService`, start and stop `ZuraffaFfiModule`, invoke `supported(context)` and error paths, and verify all re-exported failure and adapter symbols are reachable from one import.
- **Assertions Required**:
  - `registerFfiDependencies` registers and resolves `FfiService` cleanly.
  - `ZuraffaFfiModule` completes `start(context)` and `stop()` lifecycle cleanly.
  - Failures return `Err(AppFailure)` matching the re-exported `zuraffa_core` sealed union.
- **Battle-Test Probes (Likely Real Gaps)**:
  - **Known doc vs barrel drift**: verify whether `FfiLibrary`, `FfiNativeBuffer`, `NativeFfiPort`, and `FfiComputePool` are re-exported by `package:zuraffa_ffi/zuraffa_ffi.dart` as `README.md` claims (currently excluded by `show(...)`). File via `/oracle-create-issue` if confirmed during build.
  - Verify `registerFfiDependencies` rejects or handles duplicate registration cleanly.

### REQ-02: Core Port Contract, Registry, `FfiPluginModule` & `FfiException`

- **Package & Barrel(s)**: `zuraffa_ffi_platform_interface` — `package:zuraffa_ffi_platform_interface/zuraffa_ffi_platform_interface.dart`
- **Target Example File(s)**: `packages/zuraffa_ffi_platform_interface/example/bin/zuraffa_ffi_platform_interface_example.dart`
- **Public Surface Covered**: `FfiPort`, `FfiModule`, `FfiPluginModule`, `FfiRegistry`, `ffiPlatformPorts`, `FfiException`
- **Scenario to Implement**: Register and resolve bindings in `FfiRegistry`, swap and reset `ffiPlatformPorts`, load a fake `FfiModule` through `FfiPluginModule`, verify `stop()` triggers unload of every loaded library, and construct/inspect `FfiException`.
- **Assertions Required**:
  - `FfiRegistry` resolves registered instances and fails clearly on unregistered types.
  - `ffiPlatformPorts` override and reset restore default state cleanly.
  - `FfiPluginModule.stop()` unloads all tracked modules without throwing.
  - `FfiException` retains code and message metadata.
- **Battle-Test Probes (Likely Real Gaps)**:
  - Verify `FfiPluginModule.stop()` is idempotent when called twice or before `start()`.
  - Check whether `FfiRegistry` isolation holds across two separate `FfiRegistry()` instances.

### REQ-03: Primitive `FfiValue` Sealed Hierarchy

- **Package & Barrel(s)**: `zuraffa_ffi_platform_interface` — `package:zuraffa_ffi_platform_interface/zuraffa_ffi_platform_interface.dart`
- **Target Example File(s)**: `packages/zuraffa_ffi_platform_interface/example/bin/zuraffa_ffi_platform_interface_example.dart`
- **Public Surface Covered**: `FfiValue`, `FfiI32`, `FfiI64`, `FfiF32`, `FfiF64`
- **Scenario to Implement**: Construct each variant (`FfiI32`, `FfiI64`, `FfiF32`, `FfiF64`) with zero, negative, and boundary values; run an exhaustive `switch` over `FfiValue`; verify equality and round-trip representation.
- **Assertions Required**:
  - All 4 concrete variants match exhaustively as `FfiValue`.
  - Equality and `hashCode` match for identical values and differ across types/values.
- **Battle-Test Probes (Likely Real Gaps)**:
  - Probe `FfiF32` precision narrowing and `NaN`/infinity handling if applicable.
  - Probe `FfiI32`/`FfiI64` extreme integer bounds.

### REQ-04: Host `dart:ffi` Bindings & `FfiNativeBuffer` Safety

- **Package & Barrel(s)**: `zuraffa_ffi_platform_interface` — `package:zuraffa_ffi_platform_interface/zuraffa_ffi_platform_interface.dart`
- **Target Example File(s)**: `packages/zuraffa_ffi_platform_interface/example/bin/zuraffa_ffi_platform_interface_example.dart`
- **Public Surface Covered**: `FfiLibrary`, `FfiNativeBuffer`, `NativeFfiPort`
- **Scenario to Implement**: Allocate, populate, read, and release an `FfiNativeBuffer`; probe `NativeFfiPort.supported(context)`; attempt to open a nonexistent library path through `FfiLibrary`/`NativeFfiPort` to verify typed error mapping; verify safe cleanup/unload behavior.
- **Assertions Required**:
  - `FfiNativeBuffer` preserves written bytes accurately and handles disposal safely (no double-free crash).
  - Opening a nonexistent library path returns `Err(AppFailure)` instead of throwing an uncaught `ArgumentError`.
  - `NativeFfiPort.supported(context)` returns `Ok(true)` on a host with `dart:ffi`.
- **Battle-Test Probes (Likely Real Gaps)**:
  - Probe zero-byte `FfiNativeBuffer` allocation and double-dispose behavior.
  - Verify `NativeFfiPort` converts raw `ArgumentError` from `DynamicLibrary.open` into typed `AppFailure`.

### REQ-05: Off-Main-Isolate `FfiComputePool` & Cooperative Cancellation

- **Package & Barrel(s)**: `zuraffa_ffi_platform_interface` — `package:zuraffa_ffi_platform_interface/zuraffa_ffi_platform_interface.dart`
- **Target Example File(s)**: `packages/zuraffa_ffi_platform_interface/example/bin/zuraffa_ffi_platform_interface_example.dart`
- **Public Surface Covered**: `FfiComputePool`
- **Scenario to Implement**: Submit a deterministic pure-Dart computation to `FfiComputePool`, submit a task with an already-cancelled `ZfaContext`, submit a task with a short deadline that expires, and submit a throwing callback to confirm typed error propagation.
- **Assertions Required**:
  - Nominal computation returns `Ok(expected)` off the main isolate.
  - Pre-cancelled `ZfaContext` returns `Err(CancelledFailure)`.
  - Expired deadline returns `Err(TimeoutFailure)`.
  - Thrown callback error returns `Err(AppFailure)`, never an unhandled isolate exception.
- **Battle-Test Probes (Likely Real Gaps)**:
  - Verify pool shutdown/dispose leaves no dangling Dart isolate keeping the CLI process alive.

### REQ-06: Channel Envelope & Error Taxonomy Offline

- **Package & Barrel(s)**: `zuraffa_ffi_platform_interface` — `package:zuraffa_ffi_platform_interface/zuraffa_ffi_platform_interface.dart`
- **Target Example File(s)**: `packages/zuraffa_ffi_platform_interface/example/bin/zuraffa_ffi_platform_interface_example.dart`
- **Public Surface Covered**: `ChannelInvoke`, `PlatformErrorMapper`, `PlatformFfiEnvelope`, `PlatformFfiErrorTaxonomy`
- **Scenario to Implement**: Inject a fake `ChannelInvoke` into `PlatformFfiEnvelope`, execute valid calls, malformed payloads, and every error code in `PlatformFfiErrorTaxonomy`, and verify `PlatformErrorMapper` produces the expected `AppFailure` subtype.
- **Assertions Required**:
  - Every `PlatformFfiErrorTaxonomy` code maps deterministically via `PlatformErrorMapper` to the expected `AppFailure`.
  - Malformed non-map payloads convert to typed boundary failure without throwing.
  - `PlatformFfiEnvelope` honors `ZfaContext` cancellation before/after channel calls.
- **Battle-Test Probes (Likely Real Gaps)**:
  - Check whether unknown error codes map to a safe fallback `AppFailure` instead of crashing or losing the original message.

### REQ-07: `zuraffa_ffi_android` Adapter Offline Verification

- **Package & Barrel(s)**: `zuraffa_ffi_android` — `package:zuraffa_ffi_android/zuraffa_ffi_android.dart`
- **Target Example File(s)**: `packages/zuraffa_ffi_android/example/bin/zuraffa_ffi_android_example.dart`, `packages/zuraffa_ffi_android/example/pubspec.yaml`, `packages/zuraffa_ffi_android/example/README.md`
- **Public Surface Covered**: `registerAndroidFfiDependencies`, `AndroidFfiChannel`, `AndroidFfiPort`
- **Scenario to Implement**: Construct `AndroidFfiChannel` with a fake `ChannelInvoke`, wire `AndroidFfiPort` via `registerAndroidFfiDependencies` into an `FfiRegistry`, run `supported`/load/invoke/unload calls, and simulate Android channel error codes.
- **Assertions Required**:
  - `registerAndroidFfiDependencies` binds `AndroidFfiPort` cleanly in `FfiRegistry`.
  - Expected Android method names and arguments hit the fake `ChannelInvoke`.
  - Channel errors map to typed `AppFailure` through the shared envelope.
- **Battle-Test Probes (Likely Real Gaps)**:
  - Verify Android adapter error taxonomy matches `PlatformFfiErrorTaxonomy` with zero drift.

### REQ-08: `zuraffa_ffi_ios` Adapter Offline Verification

- **Package & Barrel(s)**: `zuraffa_ffi_ios` — `package:zuraffa_ffi_ios/zuraffa_ffi_ios.dart`
- **Target Example File(s)**: `packages/zuraffa_ffi_ios/example/bin/zuraffa_ffi_ios_example.dart`, `packages/zuraffa_ffi_ios/example/pubspec.yaml`, `packages/zuraffa_ffi_ios/example/README.md`
- **Public Surface Covered**: `registerIosFfiDependencies`, `IosFfiChannel`, `IosFfiPort`
- **Scenario to Implement**: Construct `IosFfiChannel` with a fake `ChannelInvoke`, wire `IosFfiPort` via `registerIosFfiDependencies` into an `FfiRegistry`, run `supported`/load/invoke/unload calls, and simulate iOS channel error codes.
- **Assertions Required**:
  - `registerIosFfiDependencies` binds `IosFfiPort` cleanly in `FfiRegistry`.
  - Expected iOS method names and arguments hit the fake `ChannelInvoke`.
  - Channel errors map to typed `AppFailure`.
- **Battle-Test Probes (Likely Real Gaps)**:
  - Verify iOS adapter error mapping matches `zuraffa_ffi_platform_interface` identically.

### REQ-09: `zuraffa_ffi_macos` Adapter Offline Verification

- **Package & Barrel(s)**: `zuraffa_ffi_macos` — `package:zuraffa_ffi_macos/zuraffa_ffi_macos.dart`
- **Target Example File(s)**: `packages/zuraffa_ffi_macos/example/bin/zuraffa_ffi_macos_example.dart`, `packages/zuraffa_ffi_macos/example/pubspec.yaml`, `packages/zuraffa_ffi_macos/example/README.md`
- **Public Surface Covered**: `registerMacosFfiDependencies`, `MacosFfiChannel`, `MacosFfiPort`
- **Scenario to Implement**: Construct `MacosFfiChannel` with a fake `ChannelInvoke`, wire `MacosFfiPort` via `registerMacosFfiDependencies` into an `FfiRegistry`, run `supported`/load/invoke/unload calls, and simulate macOS channel error codes.
- **Assertions Required**:
  - `registerMacosFfiDependencies` binds `MacosFfiPort` cleanly in `FfiRegistry`.
  - Expected macOS method names and arguments hit the fake `ChannelInvoke`.
  - Channel errors map to typed `AppFailure`.
- **Battle-Test Probes (Likely Real Gaps)**:
  - Verify macOS adapter handles missing-symbol and platform-error codes cleanly without leaking raw exceptions.

## 5. Public API Coverage Accounting

| Package | Barrel | Total Symbols | Primary Symbols | Zorphy Companions (Parents) | Covered by REQs | Unaccounted |
| ------- | ------ | ------------- | --------------- | --------------------------- | --------------- | ----------- |
| `zuraffa_ffi` | `zuraffa_ffi.dart` | 3 (+re-exports) | 3 | 0 (0) | `REQ-01` | `0` |
| `zuraffa_ffi_platform_interface` | `zuraffa_ffi_platform_interface.dart` | 19 | 19 | 0 (0) | `REQ-02..REQ-06` | `0` |
| `zuraffa_ffi_android` | `zuraffa_ffi_android.dart` | 3 | 3 | 0 (0) | `REQ-07` | `0` |
| `zuraffa_ffi_ios` | `zuraffa_ffi_ios.dart` | 3 | 3 | 0 (0) | `REQ-08` | `0` |
| `zuraffa_ffi_macos` | `zuraffa_ffi_macos.dart` | 3 | 3 | 0 (0) | `REQ-09` | `0` |

## 6. Gap & Workaround Log

Appended in real time by `package-example-build` whenever a real package or ecosystem misfire is discovered and filed via `/oracle-create-issue`.

| Req ID | Owning Repo | Misfire Summary | Issue (`/oracle-create-issue`) | Workaround / Status |
| ------ | ----------- | --------------- | ------------------------------ | ------------------- |
| REQ-01 | `arrrrny/zuraffa_ffi` | `packages/zuraffa_ffi/lib/zuraffa_ffi.dart` omits 8 of 19 `zuraffa_ffi_platform_interface` symbols (`FfiLibrary`, `FfiNativeBuffer`, `NativeFfiPort`, `FfiComputePool` promised by `README.md`, plus `ChannelInvoke`, `PlatformErrorMapper`, `PlatformFfiEnvelope`, `PlatformFfiErrorTaxonomy`); root `README.md` also pins stale `^8.0.0-dev.41` | https://github.com/arrrrny/zuraffa_ffi/issues/28 | `WORKAROUND` — direct `zuraffa_ffi_platform_interface` import in `packages/zuraffa_ffi/example/bin/zuraffa_ffi_example.dart` (`.workarounds/missing-ffi-barrel-reexports/workaround.md`) |
| REQ-03 | `arrrrny/zuraffa_ffi` | `FfiI32`, `FfiI64`, `FfiF32`, and `FfiF64` do not override `operator ==` or `hashCode`, so equal non-const instances compare `false` | https://github.com/arrrrny/zuraffa_ffi/issues/29 | `WORKAROUND` — local `_ffiValuesEqual` structural helper in `packages/zuraffa_ffi_platform_interface/example/bin/zuraffa_ffi_platform_interface_example.dart` (`.workarounds/ffi-value-equality/workaround.md`) |
