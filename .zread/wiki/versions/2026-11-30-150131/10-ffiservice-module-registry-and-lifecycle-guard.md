`FfiService` is the app-facing middle layer of the `zuraffa_ffi` stack: a small pure-Dart class that owns a **registry of compiled modules** and converts lifecycle mistakes — compiling the same id twice, calling an export before compiling, unloading something that was never compiled — into **typed `FfiException` failures raised in Dart**, before a single byte crosses the platform channel. It holds no transport, no native handle, and no Flutter dependency; everything platform-specific sits behind the injected `FfiPort`. This page dissects the registry data structure, the four-method lifecycle surface, the exact failure codes the guard produces, and the registration path that decides whether the service is wired to a real adapter or to a placeholder that fails typed.

Sources: [ffi_service.dart](packages/zuraffa_ffi/lib/src/ffi_service.dart#L6-L13), [zuraffa_ffi.dart](packages/zuraffa_ffi/lib/zuraffa_ffi.dart#L1-L10)

## Where the Guard Sits in the Call Path

The service is a **facade over a port**, and the port is a pure-Dart abstract class. That two-layer split is what makes the guard meaningful: the service can reject an invalid lifecycle transition locally, while the port remains free to be a fake in tests or a MethodChannel-backed adapter in production. The diagram below shows the dependency direction — the service depends on the port contract, never on a concrete adapter — and where the registry lives relative to the transport.

```mermaid
graph TD
    Consumer["App code<br/>compile / call / unload"] --> Service["FfiService<br/>registry + lifecycle guard"]
    Service -->|"typed FfiException<br/>already_compiled / not_compiled"| Consumer
    Service -->|"valid transitions only"| Port["FfiPort<br/>pure-Dart contract"]
    Port --> Android["AndroidFfiPort"]
    Port --> Ios["IosFfiPort"]
    Port --> Macos["MacosFfiPort"]
    Android --> Env["PlatformFfiEnvelope<br/>timeout + decode + error funnel"]
    Ios --> Env
    Macos --> Env
    Service -.->|"no port supplied"| Unwired["_UnwiredFfiPort<br/>port_not_wired"]
```

The registry itself is deliberately minimal: a `Map<String, FfiModule>` keyed by the caller-supplied module id, exposed read-only as an unmodifiable `Set<String>` of keys. There is no reference counting, no LRU eviction, and no implicit unloading — the caller owns the full lifecycle and the service only enforces ordering.

Sources: [ffi_service.dart](packages/zuraffa_ffi/lib/src/ffi_service.dart#L9-L16), [ffi_port.dart](packages/zuraffa_ffi_platform/lib/src/ffi_port.dart#L6-L30), [register.dart](packages/zuraffa_ffi_android/lib/src/register.dart#L1-L32)

## The Registry: One Map, One Unmodifiable View

Two members constitute the entire registry. `_modules` is the mutable internal map, and `compiledModules` is a **defensive copy** — `Set.unmodifiable(_modules.keys)` — so a consumer can enumerate what is loaded but cannot mutate the service's bookkeeping by holding onto the returned set. The id is the *only* key: the service never inspects `FfiModule.byteLength` or the module's identity beyond presence, which means the guard is a pure **set-membership check** rather than a comparison of module handles.

| Member | Type | Mutability | Role |
| --- | --- | --- | --- |
| `_modules` | `Map<String, FfiModule>` | private, mutable | authoritative registry of compiled ids |
| `compiledModules` | `Set<String>` | unmodifiable view | read-only enumeration for diagnostics/UI |
| `port` | `FfiPort` | final | the injected transport seam |
| `supported()` | `Future<bool>` | — | delegated straight to `port.isSupported()` |

`FfiModule` itself is a two-field value object — `id` and `byteLength` — so the registry stores metadata, not native resources. Releasing the module is therefore a map removal plus a port call, with no disposal protocol of the service's own.

Sources: [ffi_service.dart](packages/zuraffa_ffi/lib/src/ffi_service.dart#L10-L18), [ffi_module.dart](packages/zuraffa_ffi_platform/lib/src/ffi_module.dart#L1-L8)

## The Lifecycle Guard: Four Transitions, Two Local Failures

Every state-changing method routes through one of two guards. `compile` checks for an **existing id** and raises `already_compiled`; `call` and `unload` both route through `_requireCompiled`, which raises `not_compiled` when the id is absent. Both failures are constructed with `recoverable: false`, which is the honest classification: neither condition can be fixed by retrying the same call — the caller must change its own sequencing (unload first, or compile first).

```mermaid
stateDiagram-v2
    [*] --> Absent
    Absent --> Compiling: compile(id, bytes)
    Compiling --> Compiled: port.compile succeeds<br/>registry[id] = module
    Compiling --> Absent: port.compile throws<br/>(nothing registered)
    Compiled --> Compiled: call(id, export, args)
    Compiled --> Absent: unload(id)<br/>port.unload then registry.remove
    Absent --> Absent: call / unload<br/>FfiException not_compiled
    Compiled --> Compiled: compile(id, bytes)<br/>FfiException already_compiled
```

Two ordering properties follow directly from the code and are worth internalizing, because they determine retry semantics. First, `compile` mutates the registry **only after** `port.compile` returns successfully, so a failed compile leaves the id free — a corrected retry with the same id is legal. Second, `unload` removes the entry **only after** `port.unload` completes, so a transport failure during unload leaves the module registered and the operation retryable. In both cases the registry never claims a state the platform did not confirm.

Sources: [ffi_service.dart](packages/zuraffa_ffi/lib/src/ffi_service.dart#L20-L59)

## Method-by-Method Contract

The four public operations divide cleanly into one delegated query and three guarded transitions. Note that `call` performs **no argument validation** — arity and value types are the port's and the value model's responsibility, not the registry's.

| Method | Guard applied | Delegates to | Registry effect | Failure surface |
| --- | --- | --- | --- | --- |
| `supported()` | none | `port.isSupported()` | none | whatever the port raises |
| `compile({id, bytes})` | `already_compiled` if id present | `port.compile` | inserts on success | `already_compiled` (local), port errors |
| `call({id, export, args})` | `not_compiled` via `_requireCompiled` | `port.invoke` | none | `not_compiled` (local), port errors |
| `unload({id})` | `not_compiled` via `_requireCompiled` | `port.unload` | removes on success | `not_compiled` (local), port errors |

The asymmetry is intentional and is the whole point of the class: `supported()` is a capability probe with no lifecycle state to protect, so it bypasses the registry entirely, while the three lifecycle methods are the only places where the service adds value over a bare port. The `args` list defaults to `const []`, so a zero-argument export is a call with no second thought.

Sources: [ffi_service.dart](packages/zuraffa_ffi/lib/src/ffi_service.dart#L18-L49)

## Registration and the Unwired Placeholder

Wiring happens through `registerFfiDependencies(getIt, {port})`, which registers `FfiService` as a **lazy singleton**. When a port is supplied — normally by first calling the platform adapter's own registration helper, which registers the `FfiPort` — the service binds to it. When no port is supplied, the service is constructed over a private `_UnwiredFfiPort` whose every method throws a `const FfiException('port_not_wired', …, recoverable: false)`. This is the dependency-injection seam doing real work: a consumer that forgets to wire an adapter gets a **typed, non-recoverable failure naming the fix**, not a null dereference at resolve time.

Because the registration is a lazy singleton, the registry is **per resolved service instance**, not process-global. Two independently constructed `FfiService` objects — or two `GetIt` instances — hold two separate registries, and the same module id can be compiled in both without tripping `already_compiled`. The guard protects a lifecycle, not a namespace.

Sources: [ffi_service.dart](packages/zuraffa_ffi/lib/src/ffi_service.dart#L62-L109), [register.dart](packages/zuraffa_ffi_android/lib/src/register.dart#L9-L32), [a1_subject.dart](lib/tdd/002-one-dependency-umbrella/a1_subject.dart#L117-L129)

## What the Guard Deliberately Does Not Do

Precision about the boundaries matters more than a feature list, so three limitations are stated plainly. There is **no mutex or in-flight deduplication**: the guard is a synchronous map check followed by an `await`, so two concurrent `compile` calls for the same id can both pass the presence check before either registers — the class assumes the single-threaded Dart event loop and sequential caller discipline, not concurrent fan-out. There is **no reference counting**, so a second consumer of a shared module cannot pin it against another consumer's `unload`. And there is **no validation of `export` names or argument shapes**; an unknown export surfaces as a port-level or native-level failure, not as a registry failure.

| Concern | Handled by the service | Handled elsewhere |
| --- | --- | --- |
| Double compile | yes — `already_compiled` | — |
| Call/unload before compile | yes — `not_compiled` | — |
| Unwired port | yes — `port_not_wired` | — |
| Concurrent compile of one id | no | caller discipline |
| Shared-module lifetime | no | caller discipline |
| Export name / arg arity | no | port + native side |
| Transport timeout, payload decode | no | `PlatformFfiEnvelope` |

Sources: [ffi_service.dart](packages/zuraffa_ffi/lib/src/ffi_service.dart#L20-L59), [platform_ffi_envelope.dart](packages/zuraffa_ffi_platform/lib/src/platform_ffi_envelope.dart#L1-L10)

## Evidence: The Behaviour Is Pinned by Tests

The guard's contract is not aspirational — each transition is asserted against a recording fake port, and the registration paths are asserted against a real `GetIt`. The generated acceptance scenario A3 additionally proves the type is reachable from the package's public entry point and that a *fresh* service starts with an empty registry, which is the invariant that makes `not_compiled` meaningful.

| Assertion | What it pins |
| --- | --- |
| `compile` then `call` records `invoke:demo:run` | successful transition delegates with the right id/export |
| `call` on unknown id → `not_compiled`, `recoverable: false` | the call-before-compile guard |
| second `compile` → `already_compiled` | the double-compile guard |
| `unload` then `call` → `FfiException` | the post-unload guard and registry removal |
| `registerFfiDependencies(getIt)` → `port_not_wired` | the unwired placeholder path |
| `registerFfiDependencies(getIt, port: …)` → `supported()` is true | the wired path |
| A3: fresh `FfiService` has empty `compiledModules` | the empty-registry invariant |

Sources: [ffi_service_test.dart](packages/zuraffa_ffi/test/ffi_service_test.dart#L52-L131), [a3_test.dart](test/tdd/001-zuraffa-7-family-alignment/a3_test.dart#L40-L64), [a1_subject.dart](lib/tdd/002-one-dependency-umbrella/a1_subject.dart#L117-L122)

## Where to Go Next

The service is only half the story: it decides *whether* a call is legal, while the layer beneath decides *what comes back*. Continue with [The Platform Envelope: Timeouts, Payload Decoding, Error Funneling](11-the-platform-envelope-timeouts-payload-decoding-error-funneling) to see how a legal call is executed and normalized, then [Adapter Anatomy: Channel, Port, and Registration Helper](12-adapter-anatomy-channel-port-and-registration-helper) for the concrete `AndroidFfiPort` / `IosFfiPort` / `MacosFfiPort` implementations that satisfy the contract this page guards. For the contract itself, read [The FfiPort Contract: A Pure-Dart Platform Seam](9-the-ffiport-contract-a-pure-dart-platform-seam); for why the service can fail with `port_not_wired` at all, read [Dependency Injection and Unwired Placeholder Failures](15-dependency-injection-and-unwired-placeholder-failures); and for the full list of codes the service can emit alongside the ones it cannot, read [Typed Failure Taxonomy, Mapping Hooks, and Recoverability](14-typed-failure-taxonomy-mapping-hooks-and-recoverability).