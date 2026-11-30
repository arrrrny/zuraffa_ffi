Every federated plugin in the Zuraffa ecosystem needs a boundary where platform-specific reality (native WebAssembly engines, method channels, OS quirks) meets platform-neutral application logic. In `zuraffa_ffi`, that boundary is a single abstract class: **`FfiPort`**. It declares four operations — capability probing, compilation, invocation, and unloading — in pure Dart, with no transport, no Flutter dependency, and no native FFI. This page dissects that contract: its shape, its payload types, why its purity is load-bearing, and how three platform adapters conform to it without the contract ever learning their names.

Sources: [ffi_port.dart](packages/zuraffa_ffi_platform/lib/src/ffi_port.dart#L1-L30), [zuraffa_ffi_platform.dart](packages/zuraffa_ffi_platform/lib/zuraffa_ffi_platform.dart#L1-L10)

## The Seam in One Diagram

Before examining the contract's surface, it helps to see the dependency direction it enforces. `FfiPort` lives in the shared core package `zuraffa_ffi_platform`; the app-facing `FfiService` depends on the port, never on a channel; and each platform adapter depends on the core and *implements* the port. The arrows encode a strict rule: **dependencies point inward toward the contract, implementations point outward from it**.

```mermaid
flowchart LR
    subgraph App["Consumer application"]
        Svc["FfiService<br/>registry + lifecycle guard"]
    end
    subgraph Core["zuraffa_ffi_platform — pure Dart"]
        Port["FfiPort<br/>abstract contract"]
        Mod["FfiModule"]
        Val["FfiValue"]
        Exc["FfiException"]
    end
    subgraph Adapters["Platform adapter packages"]
        A["AndroidFfiPort"]
        I["IosFfiPort"]
        M["MacosFfiPort"]
    end
    Svc -->|holds a| Port
    A -.implements.-> Port
    I -.implements.-> Port
    M -.implements.-> Port
    Port --> Mod
    Port --> Val
    Port --> Exc
```

This is the classic **ports-and-adapters (hexagonal)** arrangement: the port is the hexagon's boundary, the service is the driving side, and the adapters are driven-side implementations. The core package's own manifest confirms the inward direction — its only dependency is `zuraffa`, with no Flutter SDK and no `dart:ffi` anywhere in the dependency graph.

Sources: [ffi_port.dart](packages/zuraffa_ffi_platform/lib/src/ffi_port.dart#L6-L9), [ffi_service.dart](packages/zuraffa_ffi/lib/src/ffi_service.dart#L9-L13), [pubspec.yaml](packages/zuraffa_ffi_platform/pubspec.yaml#L12-L13)

## Anatomy of the Contract

The contract is deliberately small — four methods on one abstract class with a `const` constructor. The `const` constructor is not decoration: it is what allows the DI layer to register a `const` placeholder implementation (covered under failure modes below) without any allocation or platform contact.

| Method | Parameters | Returns | Contract role |
|---|---|---|---|
| `isSupported()` | — | `Future<bool>` | Capability probe: can the host run WebAssembly at all |
| `compile()` | `id: String`, `bytes: Uint8List` | `Future<FfiModule>` | Compile Wasm bytes and bind the result to a caller-chosen id |
| `invoke()` | `id: String`, `export: String`, `args: List<FfiValue>` (default `const []`) | `Future<List<FfiValue>>` | Call an exported function on a compiled module |
| `unload()` | `id: String` | `Future<void>` | Release the compiled module |

Three design decisions are visible in that surface. First, **every parameter is named and `required`** — call sites read as documentation, and no adapter can accidentally transpose `id` and `export`. Second, **modules are addressed by caller-supplied string ids**, not by handles or opaque references; the id is the single identity that flows through compile, invoke, and unload. Third, **all values crossing the boundary are `FfiValue`s** — the contract never traffics in raw `Object?` maps; encode/decode concerns live inside the value model, not in the port signature.

Sources: [ffi_port.dart](packages/zuraffa_ffi_platform/lib/src/ffi_port.dart#L9-L30)

## The Payload Types the Contract Speaks

A contract is only as strong as the types in its signatures, and `FfiPort` speaks exactly three. **`FfiModule`** is an immutable value object — an `id` plus the compiled `byteLength` — that represents a module bound inside the owning engine until unloaded. **`FfiValue`** is a `sealed` family of four numeric scalars (`FfiI32`, `FfiI64`, `FfiF32`, `FfiF64`) with a symmetric `encode()`/`decode()` pair; notably, `i64` travels as a decimal string because channel payloads cannot carry a `BigInt` losslessly, and undecodable payloads raise a non-recoverable `malformed_value` failure. **`FfiException`** is the typed failure shape — `code`, `message`, `recoverable` — shared by the port and the service.

| Type | Kind | Role in the contract |
|---|---|---|
| `FfiModule` | Immutable class (`id`, `byteLength`) | The compile result; the handle identity is its `id` |
| `FfiValue` | `sealed` class hierarchy | The only argument/return value type; channel-safe encoding built in |
| `FfiException` | `implements Exception` | The typed failure for every contract-level mistake |

The `sealed` modifier on `FfiValue` is a deliberate contract-evolution lever: because the family is closed, the exhaustive `switch` in `encode()` will fail to compile the moment a new variant is introduced, forcing every extension to be explicit rather than silent. How to add reference types or vectors without breaking the contract is the subject of [Extending the Value Model Without Breaking the Contract](26-extending-the-value-model-without-breaking-the-contract); the scalar encoding itself is detailed in [FfiValue Scalar Model and Channel Encoding](13-ffivalue-scalar-model-and-channel-encoding).

Sources: [ffi_module.dart](packages/zuraffa_ffi_platform/lib/src/ffi_module.dart#L1-L8), [ffi_value.dart](packages/zuraffa_ffi_platform/lib/src/ffi_value.dart#L7-L32), [ffi_exception.dart](packages/zuraffa_ffi_platform/lib/src/ffi_exception.dart#L1-L16)

## Why "Pure Dart" Is Load-Bearing

The class declaration carries the design intent in its own doc comment: *"Pure Dart — the transport is injected behind the platform envelope, so tests run offline with fake channels."* Concretely, `ffi_port.dart` imports only `dart:typed_data` and its two sibling contract files — no `package:flutter/`, no `dart:ffi`, no platform channel types. The transport is not absent; it is **injected behind** the port, typed as a plain function (`ChannelInvoke`) that the consuming app or native shell supplies.

The payoff is testable in the repo today. The app package's test suite defines `_RecordingPort` — a hand-written fake implementing all four methods with a call log — and exercises the entire service lifecycle with zero platform channels and zero native engines. That fake compiles against the contract alone, which is only possible because the contract mentions nothing concrete about transport.

| Design | Pure-Dart port (this repo) | Channel-coupled port |
|---|---|---|
| Test strategy | Hand-written fakes, offline | Requires channel mocking or device |
| Dependency surface | `dart:typed_data` only | Flutter services / `dart:ffi` |
| Adapter freedom | Any transport behind the seam | Transport baked into the contract |
| Cost | One indirection layer | None |

Sources: [ffi_port.dart](packages/zuraffa_ffi_platform/lib/src/ffi_port.dart#L1-L8), [platform_ffi_envelope.dart](packages/zuraffa_ffi_platform/lib/src/platform_ffi_envelope.dart#L5-L8), [ffi_service_test.dart](packages/zuraffa_ffi/test/ffi_service_test.dart#L8-L40)

## Conformance: Three Adapters, One Shape

The proof of a good seam is that its implementations are interchangeable. All three adapters implement `FfiPort` with **structurally identical** classes: a `const` constructor taking the adapter's typed channel, and four `@override` methods that translate contract calls into channel calls (`isSupported`, `compile`, `invoke`, `unload`) and decode the results back into contract types. The only differences are the channel type and the adapter-specific exception used for `malformed_response`.

| Platform | Port class | Channel | Registration helper (binds `FfiPort` in DI) |
|---|---|---|---|
| Android | `AndroidFfiPort` | `AndroidFfiChannel` | `registerAndroidFfiDependencies` |
| iOS | `IosFfiPort` | `IosFfiChannel` | `registerIosFfiDependencies` |
| macOS | `MacosFfiPort` | `MacosFfiChannel` | `registerMacosFfiDependencies` |

The registration helpers matter to the contract because they bind the **interface type** `FfiPort` in the service locator — not the concrete adapter class — so `FfiService` resolves its dependency without ever naming a platform. The full registration mechanics, including the `channel_not_wired` fallback, belong to [Adapter Anatomy: Channel, Port, and Registration Helper](12-adapter-anatomy-channel-port-and-registration-helper) and [Dependency Injection and Unwired Placeholder Failures](15-dependency-injection-and-unwired-placeholder-failures).

Sources: [android_ffi_port.dart](packages/zuraffa_ffi_android/lib/src/android_ffi_port.dart#L10-L63), [ios_ffi_port.dart](packages/zuraffa_ffi_ios/lib/src/ios_ffi_port.dart#L10-L63), [macos_ffi_port.dart](packages/zuraffa_ffi_macos/lib/src/macos_ffi_port.dart#L10-L63), [register.dart](packages/zuraffa_ffi_android/lib/src/register.dart#L32-L34)

## Failure Modes: The Contract Degrades, Never Crashes

A pure-Dart contract has no platform to blame, so every way it can be misused must surface as a **typed** failure. The contract's own surface defines three such paths. When no adapter was wired, the DI layer substitutes `_UnwiredFfiPort` — a `const` implementation of all four methods whose every call throws the non-recoverable `port_not_wired` failure instead of a null dereference at resolve time. When an adapter's `invoke` receives a result without a value list, it raises `malformed_response`. When `FfiValue.decode` meets a payload it cannot interpret, it raises `malformed_value`.

| Failure | Raised by | Code | Recoverable |
|---|---|---|---|
| Unwired port | `_UnwiredFfiPort` (any method) | `port_not_wired` | `false` |
| Malformed invoke result | Adapter ports | `malformed_response` | `false` |
| Undecodable payload | `FfiValue.decode` | `malformed_value` | `false` |

Transport-level failures (`channel_error`, `timeout`) are intentionally *not* in this table — they are produced by the shared envelope behind the adapters and are covered in [The Platform Envelope: Timeouts, Payload Decoding, Error Funneling](11-the-platform-envelope-timeouts-payload-decoding-error-funneling). The typed taxonomy as a whole is mapped in [Typed Failure Taxonomy, Mapping Hooks, and Recoverability](14-typed-failure-taxonomy-mapping-hooks-and-recoverability).

Sources: [ffi_service.dart](packages/zuraffa_ffi/lib/src/ffi_service.dart#L62-L95), [android_ffi_port.dart](packages/zuraffa_ffi_android/lib/src/android_ffi_port.dart#L48-L56), [ffi_value.dart](packages/zuraffa_ffi_platform/lib/src/ffi_value.dart#L22-L31)

## How a Call Travels the Seam

The following sequence makes the indirection concrete: the application speaks only to `FfiService`, the service speaks only to `FfiPort`, and dynamic dispatch delivers the call to whichever adapter was registered — the service code is byte-for-byte identical on every platform.

```mermaid
sequenceDiagram
    participant App as Consumer app
    participant Svc as FfiService
    participant Port as FfiPort (DI-bound)
    participant Ad as Platform adapter port
    participant Ch as Injected channel
    App->>Svc: compile(id: 'demo', bytes: …)
    Svc->>Port: compile(id:, bytes:)
    Port->>Ad: dynamic dispatch
    Ad->>Ch: call('compile', {id, bytes})
    Ch-->>Ad: payload or typed error
    Ad-->>Svc: FfiModule
    Svc-->>App: FfiModule
```

Note what is *absent* from the diagram: any conditional platform check in application code. Platform selection happened once, at registration time, when a helper bound a concrete `FfiPort` implementation. The lifecycle semantics layered on top of this seam — double-compile rejection, call-before-compile rejection — are the subject of [FfiService: Module Registry and Lifecycle Guard](10-ffiservice-module-registry-and-lifecycle-guard), and the end-to-end usage walkthrough is in [The Module Lifecycle in Practice: Compile, Invoke, Unload](4-the-module-lifecycle-in-practice-compile-invoke-unload).

Sources: [ffi_service.dart](packages/zuraffa_ffi/lib/src/ffi_service.dart#L20-L43), [android_ffi_port.dart](packages/zuraffa_ffi_android/lib/src/android_ffi_port.dart#L21-L35)

## Evolving the Contract Without Breaking It

Two evolution paths behave very differently against this contract, and knowing which is which prevents painful migrations. **Adding a `FfiValue` variant** is a *contained* change: the `sealed` hierarchy forces the exhaustive `encode()` switch to be updated at compile time, and existing variants remain source-compatible. **Adding a method to `FfiPort` itself** is a *breaking* change for every implementer — the three in-repo adapters, the `_UnwiredFfiPort` placeholder, and any consumer-written fake like `_RecordingPort` — because Dart abstract classes have no default-method mechanism here.

| Change | Blast radius | Compile-time enforcement |
|---|---|---|
| New `FfiValue` variant | The value model only | Exhaustive `switch` in `encode()` |
| New `FfiPort` method | All adapters + fakes + placeholder | Missing `@override` errors in every implementer |

The umbrella package is the final piece of the contract's reach: its entry point re-exports `FfiPort` (alongside `FfiModule`, `FfiValue`, `FfiException`, and the scalar variants) so a consumer depending on `zuraffa_ffi` alone sees the contract and all three adapters from a single import — the acceptance criterion recorded in the spec. The complete export surface is catalogued in [Public API Surface Reference](24-public-api-surface-reference), the extension mechanics in [Extending the Value Model Without Breaking the Contract](26-extending-the-value-model-without-breaking-the-contract), and the walkthrough for implementing the port on a new OS is in [Adding a New Platform Adapter](25-adding-a-new-platform-adapter).

Sources: [zuraffa_ffi.dart](packages/zuraffa_ffi/lib/zuraffa_ffi.dart#L14-L27), [pubspec.yaml](packages/zuraffa_ffi/pubspec.yaml#L12-L20), [spec.md](specs/001-zuraffa-7-family-alignment/spec.md#L11)

## Where to Go Next

With the seam understood, the natural reading order continues *outward* from the contract: how the service guards the lifecycle above it ([FfiService: Module Registry and Lifecycle Guard](10-ffiservice-module-registry-and-lifecycle-guard)), how the envelope shapes transport below it ([The Platform Envelope: Timeouts, Payload Decoding, Error Funneling](11-the-platform-envelope-timeouts-payload-decoding-error-funneling)), and how a single adapter is assembled from channel, port, and registration helper ([Adapter Anatomy: Channel, Port, and Registration Helper](12-adapter-anatomy-channel-port-and-registration-helper)). For the architectural rule that keeps this dependency direction acyclic across the whole monorepo, see [Federated Package Topology and the Acyclic Dependency Rule](8-federated-package-topology-and-the-acyclic-dependency-rule).