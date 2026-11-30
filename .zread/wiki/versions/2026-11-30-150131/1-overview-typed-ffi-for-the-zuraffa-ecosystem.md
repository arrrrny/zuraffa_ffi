This page is the entry point to the `zuraffa_ffi` family: what problem it solves, how its five packages fit together, and which reading path turns a first-time reader into a productive caller. It deliberately stops short of installation steps, API enumeration, and test procedures — each of those has its own page in the catalog, linked at the end.

## What This Family Actually Does

`zuraffa_ffi` gives a Dart application a **typed, testable seam in front of native code**. Instead of your app talking to a platform channel directly, it talks to a pure-Dart contract — `FfiPort` — and to a facade — `FfiService` — that owns the module registry and rejects lifecycle mistakes before they ever reach the host. The actual transport is *injected*: the app (or native shell) supplies a channel function, and the adapters wrap it. The family ships **no native code at all**, which is why adding the library requires no Podfile, no Gradle change, and no framework registration. Sources: [README.md](README.md#L14-L43)

The vocabulary is small and worth fixing in mind before reading any code: a **module** is a compiled WebAssembly blob bound to a string `id`; an **export** is a named entry point inside that module; a **value** is one of four numeric scalars crossing the boundary; a **failure** is a typed exception carrying a `code`, a `message`, and a `recoverable` flag. Sources: [ffi_module.dart](packages/zuraffa_ffi_platform/lib/src/ffi_module.dart#L3-L8), [ffi_exception.dart](packages/zuraffa_ffi_platform/lib/src/ffi_exception.dart#L2-L16)

## The Shape of the System

Read the diagram top-down: each arrow means "depends on", and the left column is the only thing a consumer ever imports.

```mermaid
flowchart TB
    App["Your application"] -->|one dependency, one import| Umbrella["zuraffa_ffi<br/>app-facing package"]
    Umbrella --> Service["FfiService<br/>module registry + lifecycle guard"]
    Service --> Port["FfiPort<br/>pure-Dart contract"]
    Umbrella --> Adapters["Re-exported adapters"]
    Adapters --> Android["AndroidFfiPort"]
    Adapters --> Ios["IosFfiPort"]
    Adapters --> Macos["MacosFfiPort"]
    Android --> AEnv["AndroidFfiChannel"]
    Ios --> IEnv["IosFfiChannel"]
    Macos --> MEnv["MacosFfiChannel"]
    AEnv --> Envelope["PlatformFfiEnvelope<br/>timeout · payload decode · error funnel"]
    IEnv --> Envelope
    MEnv --> Envelope
    Envelope -->|ChannelInvoke| Host["Host-supplied transport<br/>(injected by the app)"]
```

Three properties of this graph matter for a beginner. First, the **contract lives at the bottom**, in `zuraffa_ffi_platform`, not in the app-facing package — that is what keeps the graph acyclic when the umbrella package depends on the adapters. Second, the adapters are **siblings**, each implementing the same `FfiPort` over its own channel class, so swapping platforms never changes call sites. Third, every adapter funnels through **one shared envelope**, so timeout handling, payload decoding, and error translation exist in exactly one place. Sources: [zuraffa_ffi.dart](packages/zuraffa_ffi/lib/zuraffa_ffi.dart#L14-L27), [platform_ffi_envelope.dart](packages/zuraffa_ffi_platform/lib/src/platform_ffi_envelope.dart#L34-L52)

## The Five Packages

| Package | Role | Depends on |
| --- | --- | --- |
| `zuraffa_ffi` | App-facing umbrella: `FfiService`, typed failures, DI registration, re-exported adapters | platform core + all three adapters |
| `zuraffa_ffi_platform` | Shared core: `FfiPort`, `FfiModule`, `FfiValue`, `FfiException`, `PlatformFfiEnvelope` | `zuraffa` only |
| `zuraffa_ffi_android` | Android adapter: `AndroidFfiPort`, `AndroidFfiChannel`, `AndroidFfiException`, `registerAndroidFfiDependencies` | platform core |
| `zuraffa_ffi_ios` | iOS adapter: same four-part shape, iOS taxonomy | platform core |
| `zuraffa_ffi_macos` | macOS adapter: same four-part shape, macOS taxonomy | platform core |

All five resolve through **one pub workspace** with a single shared lockfile, and the whole family ships at one version — currently `7.6.1`. Sources: [pubspec.yaml](pubspec.yaml#L11-L16), [zuraffa_ffi/pubspec.yaml](packages/zuraffa_ffi/pubspec.yaml#L12-L20), [zuraffa_ffi/CHANGELOG.md](packages/zuraffa_ffi/CHANGELOG.md#L1-L7)

## The Public Surface at a Glance

| Symbol | Kind | What it is for |
| --- | --- | --- |
| `FfiPort` | abstract class | Four operations: `isSupported`, `compile`, `invoke`, `unload` |
| `FfiService` | class | Facade: `supported`, `compile`, `call`, `unload`, `compiledModules` |
| `FfiModule` | class | A compiled module handle: `id` + `byteLength` |
| `FfiValue` | sealed class | `FfiI32`, `FfiI64`, `FfiF32`, `FfiF64` with `encode()` / `decode()` |
| `FfiException` | class | `code`, `message`, `recoverable` |
| `registerFfiDependencies` | function | Binds `FfiService` onto `GetIt`, optionally with a port |
| `registerAndroidFfiDependencies` / `registerIosFfiDependencies` / `registerMacosFfiDependencies` | functions | Bind the platform `FfiPort` over an injected channel |

One naming asymmetry trips up newcomers: the port says `invoke`, the service says `call`. They are the same operation, and `FfiService.call` simply forwards to `port.invoke` after checking the registry. Sources: [ffi_port.dart](packages/zuraffa_ffi_platform/lib/src/ffi_port.dart#L9-L30), [ffi_service.dart](packages/zuraffa_ffi/lib/src/ffi_service.dart#L20-L59)

## The Module Lifecycle in One Breath

`compile(id, bytes)` → `call(id, export, args)` → `unload(id)`. The service keeps a private map of compiled ids and turns two mistakes into typed failures: compiling an id that already exists raises `already_compiled`, and calling or unloading an unknown id raises `not_compiled` — both non-recoverable, both raised before the port is touched. `compiledModules` exposes the live set as an unmodifiable view, which is the cheapest way to assert state in a test. Sources: [ffi_service.dart](packages/zuraffa_ffi/lib/src/ffi_service.dart#L9-L59)

## Failures Are Data, Not Nulls

The design goal is that **no wiring mistake ever becomes a null dereference**. If no adapter was registered, `registerFfiDependencies` binds a placeholder port whose every method throws a typed `port_not_wired`. If an adapter was registered without a channel, the channel throws `channel_not_wired`. If a call exceeds the envelope's default 30-second window, the caller gets a *recoverable* `timeout`. Sources: [ffi_service.dart](packages/zuraffa_ffi/lib/src/ffi_service.dart#L62-L109), [android_ffi_channel.dart](packages/zuraffa_ffi_android/lib/src/android_ffi_channel.dart#L8-L24), [platform_ffi_envelope.dart](packages/zuraffa_ffi_platform/lib/src/platform_ffi_envelope.dart#L54-L77)

| Failure code | Raised by | Recoverable |
| --- | --- | --- |
| `port_not_wired` | `FfiService` placeholder port | no |
| `channel_not_wired` | adapter registration helper | no |
| `not_compiled` / `already_compiled` | `FfiService` lifecycle guard | no |
| `timeout` | `PlatformFfiEnvelope` | **yes** |
| `channel_error` / `malformed_response` | `PlatformFfiEnvelope` | no |
| `malformed_value` | `FfiValue.decode` | no |
| `user_cancelled`, `api_unavailable`, `not_supported` | adapter taxonomy mapping | yes |

The value model has one asymmetry to remember: `FfiI64` travels as a decimal string (channel payloads cannot carry a `BigInt` losslessly), and decoding maps `int` → `FfiI32`, `double` → `FfiF64`, `String` → `FfiI64`. An `FfiF32` therefore does not survive a round trip as an `FfiF32`. Sources: [ffi_value.dart](packages/zuraffa_ffi_platform/lib/src/ffi_value.dart#L7-L60)

## Repository Map

```
zuraffa_ffi/                     # pub workspace root (publish_to: none)
├── packages/
│   ├── zuraffa_ffi/             # app-facing: service, DI, re-exports
│   ├── zuraffa_ffi_platform/    # shared core: port, module, value, envelope
│   ├── zuraffa_ffi_android/     # adapter: channel, port, exception, register
│   ├── zuraffa_ffi_ios/         # adapter: same four-file shape
│   └── zuraffa_ffi_macos/       # adapter: same four-file shape
├── specs/                       # spec records, one folder per feature
├── test/                        # workspace-level tests
├── scripts/                     # publish + restore + test_all helpers
└── pubspec.yaml                 # workspace manifest + shared dev deps
```

Each adapter is built from the same four files — `src/<platform>_ffi_channel.dart`, `src/<platform>_ffi_port.dart`, `src/<platform>_ffi_exception.dart`, `src/register.dart` — so learning one teaches all three. Sources: [pubspec.yaml](pubspec.yaml#L1-L25), [specs/README.md](specs/README.md#L1-L5)

## How This Code Is Built

Every behavioural change in this repository is preceded by a **spec record** under `specs/NNNN-slug/spec.md` listing numbered acceptance scenarios, and the tests are generated from those scenarios rather than written ad hoc. Two records are visible today: family version alignment, and the "one dependency is enough" umbrella rule that justifies the re-export design described above. If you are about to change behaviour, read the relevant spec first — it is the contract the tests encode. Sources: [001 spec](specs/001-zuraffa-7-family-alignment/spec.md#L5-L15), [002 spec](specs/002-one-dependency-umbrella/spec.md#L5-L11)

## Where to Go Next

Follow the catalog in order; each page assumes only what precedes it.

1. [Quick Start: Install, Wire, Compile, Call](2-quick-start-install-wire-compile-call) — the smallest end-to-end program.
2. [Choosing a Package: Umbrella, Shared Core, or Platform Adapter](3-choosing-a-package-umbrella-shared-core-or-platform-adapter) — which of the five to depend on.
3. [The Module Lifecycle in Practice: Compile, Invoke, Unload](4-the-module-lifecycle-in-practice-compile-invoke-unload) — the registry guard in detail.
4. [Repository and Pub Workspace Map](5-repository-and-pub-workspace-map) — how the workspace resolves.
5. [Running the Test Suite Locally](6-running-the-test-suite-locally) — commands and concurrency limits.
6. [Examples and Known Documentation Gaps](7-examples-and-known-documentation-gaps) — including the stale `example/README.md`, which documents a `ZuraffaFfi.open` API that does not exist in `lib/`.

Then continue into **Deep Dive** → *Federated Architecture* with [Federated Package Topology and the Acyclic Dependency Rule](8-federated-package-topology-and-the-acyclic-dependency-rule).

> **Version caution while reading**: the root `README.md` pins `^7.3.2` and the package README shows `^0.2.1`, while the manifests are at `7.6.1`. Trust `pubspec.yaml`, not the prose.