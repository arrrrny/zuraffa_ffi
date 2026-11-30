Every platform adapter in this monorepo — Android, iOS, and macOS — is built from the **same four-file template**: a *channel*, a *port*, a *typed exception*, and a *registration helper*. This page dissects that template role by role, explains why the "channel" is a pure injected function rather than a Flutter `MethodChannel`, and shows how the four pieces compose into a testable, transport-agnostic platform seam. The goal is architectural clarity: once you understand the template, adding a fourth platform becomes a mechanical exercise rather than a design problem.

Sources: [zuraffa_ffi_android.dart](packages/zuraffa_ffi_android/lib/zuraffa_ffi_android.dart#L1-L9), [pubspec.yaml](packages/zuraffa_ffi_android/pubspec.yaml#L1-L14)

## The Four-File Template

The adapter anatomy is not an accident of history — it is a deliberate separation of four concerns that map cleanly onto the dependency rule of the federated topology. Each adapter package contains exactly four source files under `lib/src/`, re-exported through a single barrel library. The table below names each role, its file, and the single question it answers.

| Role | File (Android shown) | Question it answers |
|------|----------------------|---------------------|
| **Channel** | `android_ffi_channel.dart` | How does a typed call reach the host, and how are native failures classified? |
| **Port** | `android_ffi_port.dart` | How does a platform-neutral `FfiPort` method become a channel method + payload? |
| **Exception** | `android_ffi_exception.dart` | What is the concrete failure type this adapter throws? |
| **Registration helper** | `register.dart` | How is the port wired into `GetIt`, and what happens when nothing is wired? |

Sources: [android_ffi_channel.dart](packages/zuraffa_ffi_android/lib/src/android_ffi_channel.dart#L1-L45), [android_ffi_port.dart](packages/zuraffa_ffi_android/lib/src/android_ffi_port.dart#L1-L64), [android_ffi_exception.dart](packages/zuraffa_ffi_android/lib/src/android_ffi_exception.dart#L1-L17), [register.dart](packages/zuraffa_ffi_android/lib/src/register.dart#L1-L36)

The dependency direction is strictly one-way and is the same in all three adapters: the **port** depends on the **channel**, the **channel** depends on the **exception** and on the shared `zuraffa_ffi_platform` envelope, and the **registration helper** depends on all three plus `GetIt`. Nothing depends back upward, which is what keeps the graph acyclic.

```mermaid
classDiagram
    class FfiPort {
        <<abstract>>
        +isSupported() Future~bool~
        +compile(id, bytes) Future~FfiModule~
        +invoke(id, export, args) Future~List~FfiValue~~
        +unload(id) Future~void~
    }
    class AndroidFfiPort {
        +channel AndroidFfiChannel
    }
    class AndroidFfiChannel {
        +invoke ChannelInvoke
        +timeout Duration
        +call(method, args) Future~Map~
    }
    class PlatformFfiEnvelope {
        +invoke ChannelInvoke
        +timeout Duration
        +onTyped PlatformExceptionFactory
        +call(method, args) Future~Map~
    }
    class AndroidFfiException {
        +code String
        +message String
        +recoverable bool
    }
    class registerAndroidFfiDependencies {
        <<function>>
    }
    FfiPort <|.. AndroidFfiPort
    AndroidFfiPort --> AndroidFfiChannel
    AndroidFfiChannel --> PlatformFfiEnvelope
    AndroidFfiChannel ..> AndroidFfiException : onTyped / mapNativeError
    registerAndroidFfiDependencies ..> AndroidFfiPort : registers
    registerAndroidFfiDependencies ..> AndroidFfiChannel : wires
```

The crucial observation is that the port is the only role that knows the *shape* of the platform-neutral contract, while the channel is the only role that knows the *shape* of the native wire protocol. Everything else is shared. This is why the same `FfiPort` interface can sit in front of three different native bridges without any of them leaking into one another.

Sources: [ffi_port.dart](packages/zuraffa_ffi_platform/lib/src/ffi_port.dart#L9-L30), [android_ffi_port.dart](packages/zuraffa_ffi_android/lib/src/android_ffi_port.dart#L10-L13)

## The Channel: A Typed Envelope Wrapper, Not a MethodChannel

The single most important architectural fact about this adapter family is that **the channel is not a Flutter `MethodChannel`**. A repository-wide search finds no `MethodChannel`, no `EventChannel`, no `dart:ui`, and no `dart:ffi` anywhere in the adapter or platform source. The "channel" is a plain Dart object that holds an injected `ChannelInvoke` function and a `Duration`, and delegates all real work to the shared `PlatformFfiEnvelope`.

Sources: [android_ffi_channel.dart](packages/zuraffa_ffi_android/lib/src/android_ffi_channel.dart#L18-L24), [platform_ffi_envelope.dart](packages/zuraffa_ffi_platform/lib/src/platform_ffi_envelope.dart#L5-L8)

`ChannelInvoke` is a `typedef` — a function type `FutureOr<Object?> Function(String method, Map<String, Object?> args)`. The consuming app, or a native shell, supplies the actual transport. This is what makes the adapters **pure Dart**: they compile and run on the Dart VM with a fake function, which is precisely how the adapter tests exercise success, taxonomy, timeout, and unwired paths without a device.

Sources: [platform_ffi_envelope.dart](packages/zuraffa_ffi_platform/lib/src/platform_ffi_envelope.dart#L5-L8), [android_ffi_adapter_test.dart](packages/zuraffa_ffi_android/test/android_ffi_adapter_test.dart#L12-L19)

The channel contributes exactly three things to the envelope, and nothing more. First, a **`recoverableCodes` set** — the adapter's failure taxonomy as pure data. Second, an **`onTyped` factory** (the exception constructor tear-off, `AndroidFfiException.new`) so the envelope never invents an exception type of its own. Third, two taxonomy hooks: `mapNativeError` (a static function that maps a native code to a typed exception) and `isTypedError` (a type test that lets an already-typed failure pass through without double wrapping).

Sources: [android_ffi_channel.dart](packages/zuraffa_ffi_android/lib/src/android_ffi_channel.dart#L11-L16), [android_ffi_channel.dart](packages/zuraffa_ffi_android/lib/src/android_ffi_channel.dart#L26-L43)

| Channel member | Value (Android) | Role |
|----------------|-----------------|------|
| `recoverableCodes` | `{user_cancelled, api_unavailable, not_supported, timeout}` | Which native codes are recoverable |
| `invoke` | injected `ChannelInvoke` | The transport seam |
| `timeout` | `Duration(seconds: 30)` default | Envelope timeout window |
| `onTyped` | `AndroidFfiException.new` | Envelope's exception factory |
| `mapNativeError` | `_mapNativeError` | Native code → typed failure |
| `isTypedError` | `error is AndroidFfiException` | Pass-through predicate |

Sources: [android_ffi_channel.dart](packages/zuraffa_ffi_android/lib/src/android_ffi_channel.dart#L11-L43)

Note that `recoverableCodes` is **identical across all three adapters** — the same four strings (`user_cancelled`, `api_unavailable`, `not_supported`, `timeout`). The taxonomy is shared policy expressed as per-adapter data; only the exception *type* differs. The envelope itself is covered in depth in [The Platform Envelope: Timeouts, Payload Decoding, Error Funneling](11-the-platform-envelope-timeouts-payload-decoding-error-funneling), and the recoverability semantics in [Typed Failure Taxonomy, Mapping Hooks, and Recoverability](14-typed-failure-taxonomy-mapping-hooks-and-recoverability).

Sources: [android_ffi_channel.dart](packages/zuraffa_ffi_android/lib/src/android_ffi_channel.dart#L11-L16), [ios_ffi_channel.dart](packages/zuraffa_ffi_ios/lib/src/ios_ffi_channel.dart#L11-L16), [macos_ffi_channel.dart](packages/zuraffa_ffi_macos/lib/src/macos_ffi_channel.dart#L11-L16)

## The Port: A Pure Translation Layer

The port is the thinnest role in the anatomy. It implements the platform-neutral `FfiPort` interface and does nothing but **translate between two vocabularies**: the Dart method signature on one side, and the `(method name, args map)` channel call on the other. It contains no transport logic, no timeout logic, and no error classification — all of that lives in the channel and envelope.

Sources: [android_ffi_port.dart](packages/zuraffa_ffi_android/lib/src/android_ffi_port.dart#L10-L13), [ffi_port.dart](packages/zuraffa_ffi_platform/lib/src/ffi_port.dart#L9-L30)

Each of the four port methods follows the same three-step rhythm: build an args map, call `channel.call(method, args)`, decode the returned map. The `invoke` method is the only one that does non-trivial decoding, because it must encode outgoing `FfiValue` arguments and decode the returned value list — and it is the only method that can throw a *port-level* `malformed_response` when the native reply carries no value list at all.

Sources: [android_ffi_port.dart](packages/zuraffa_ffi_android/lib/src/android_ffi_port.dart#L15-L62)

| Port method | Channel method | Args map | Decoding |
|-------------|----------------|----------|----------|
| `isSupported()` | `isSupported` | `{}` | `result['supported'] == true` |
| `compile(id, bytes)` | `compile` | `{id, bytes}` | `FfiModule(id, byteLength ?? bytes.length)` |
| `invoke(id, export, args)` | `invoke` | `{id, export, args: [encode()]}` | `[FfiValue.decode(raw)]`, else `malformed_response` |
| `unload(id)` | `unload` | `{id}` | none (`void`) |

Sources: [android_ffi_port.dart](packages/zuraffa_ffi_android/lib/src/android_ffi_port.dart#L15-L62)

The `compile` method illustrates the port's defensive defaulting: if the native reply omits `byteLength`, the port falls back to the locally known `bytes.lengthInBytes` rather than failing. The `invoke` method illustrates the port's one genuine failure path — a missing `values` list is a contract violation that the port converts into a typed `malformed_response`, not a null-dereference. The scalar encoding rules that make this round-trip work (i64 as a decimal string, ints as i32, doubles as f64) are specified in [FfiValue Scalar Model and Channel Encoding](13-ffivalue-scalar-model-and-channel-encoding).

Sources: [android_ffi_port.dart](packages/zuraffa_ffi_android/lib/src/android_ffi_port.dart#L30-L34), [android_ffi_port.dart](packages/zuraffa_ffi_android/lib/src/android_ffi_port.dart#L48-L56), [ffi_value.dart](packages/zuraffa_ffi_platform/lib/src/ffi_value.dart#L13-L31)

## The Registration Helper: Three-Branch Wiring

The registration helper is where the adapter meets dependency injection. Its signature is uniform across platforms: `registerAndroidFfiDependencies(GetIt getIt, {AndroidFfiChannel? channel, Duration? timeout})`. It contains a single, deliberately nested three-branch expression that decides *which* channel to wire, then registers the port as a lazy singleton.

Sources: [register.dart](packages/zuraffa_ffi_android/lib/src/register.dart#L12-L34)

| Condition | Wired channel | Rationale |
|-----------|---------------|-----------|
| `channel == null` | A channel whose `invoke` throws `channel_not_wired` | Fail typed, not hang or null-deref |
| `channel != null && timeout == null` | The injected channel, unchanged | Respect the caller's channel as-is |
| `channel != null && timeout != null` | A rebuilt channel reusing `channel.invoke` with the new timeout | Apply the override without mutating the original |

Sources: [register.dart](packages/zuraffa_ffi_android/lib/src/register.dart#L17-L31)

The null-channel branch is the subtle one. Rather than throwing at registration time or leaving a null port, the helper constructs a real `AndroidFfiChannel` whose `invoke` is a function that throws a typed `channel_not_wired` exception. This means the app can register unconditionally at startup, and every call made before a real channel is injected surfaces a **typed, non-recoverable failure** instead of a `null` dereference or a hang. The timeout branch is equally deliberate: it rebuilds the channel rather than mutating it, because `AndroidFfiChannel` is `const` and immutable — the override is a new value, not a side effect.

Sources: [register.dart](packages/zuraffa_ffi_android/lib/src/register.dart#L17-L31), [android_ffi_channel.dart](packages/zuraffa_ffi_android/lib/src/android_ffi_channel.dart#L21-L24)

The helper registers `FfiPort` (not the concrete `AndroidFfiPort`) as a `registerLazySingleton`, which is what lets the app-facing `FfiService` depend only on the abstract port. The complementary `port_not_wired` placeholder on the service side is documented in [Dependency Injection and Unwired Placeholder Failures](15-dependency-injection-and-unwired-placeholder-failures), and the full DI picture in [FfiService: Module Registry and Lifecycle Guard](10-ffiservice-module-registry-and-lifecycle-guard).

Sources: [register.dart](packages/zuraffa_ffi_android/lib/src/register.dart#L32-L34), [ffi_service.dart](packages/zuraffa_ffi/lib/src/ffi_service.dart#L102-L109)

The canonical call site — reproduced in every adapter README — shows the intended usage: inject a channel whose `invoke` bridges to the host, and let the helper handle the rest. Without an injected channel, every call surfaces `channel_not_wired` instead of hanging.

Sources: [README.md](packages/zuraffa_ffi_android/README.md#L8-L27)

## The Typed Exception: A Per-Adapter Failure Type

The exception file is the smallest role — seventeen lines — but it exists for a precise reason. Each adapter declares its **own** exception class (`AndroidFfiException`, `IosFfiException`, `MacosFfiException`) with the same three fields: `code`, `message`, and `recoverable`. The reason for a distinct type per adapter, rather than reusing the shared `FfiException`, is the envelope's `isTypedError` predicate: a type test only works if the type is adapter-specific, so a typed failure thrown inside a channel's `invoke` is recognized and passed through without being re-wrapped as a generic `channel_error`.

Sources: [android_ffi_exception.dart](packages/zuraffa_ffi_android/lib/src/android_ffi_exception.dart#L1-L17), [platform_ffi_envelope.dart](packages/zuraffa_ffi_platform/lib/src/platform_ffi_envelope.dart#L22-L25)

The adapter exception is structurally identical to the shared `FfiException` — same fields, same `toString` shape — but nominally distinct. This is a classic case where **nominal typing carries semantic weight**: the type *is* the taxonomy boundary. The shared `FfiException` remains the failure type for the service layer, while each adapter's exception is the failure type for its own transport.

Sources: [ffi_exception.dart](packages/zuraffa_ffi_platform/lib/src/ffi_exception.dart#L1-L17), [android_ffi_exception.dart](packages/zuraffa_ffi_android/lib/src/android_ffi_exception.dart#L13-L15)

## Anatomy in Motion: A Call's Journey

The four roles compose into a single, predictable pipeline. The sequence below traces one `invoke` call from the app-facing service down to the injected transport and back up as decoded values — showing exactly which role owns which responsibility at each hop.

```mermaid
sequenceDiagram
    participant App
    participant Service as FfiService
    participant Port as AndroidFfiPort
    participant Channel as AndroidFfiChannel
    participant Envelope as PlatformFfiEnvelope
    participant Host as ChannelInvoke (host)
    App->>Service: call(id, export, args)
    Service->>Port: invoke(id, export, args)
    Port->>Port: arg.encode() for each
    Port->>Channel: call('invoke', {id, export, args})
    Channel->>Envelope: call(method, args)
    Envelope->>Host: invoke(method, args)
    Host-->>Envelope: {'values': [...]} or {'error': {...}}
    alt success payload
        Envelope-->>Channel: decoded map
    else native error payload
        Envelope->>Envelope: mapNativeError / onTyped
        Envelope-->>Channel: throws typed exception
    else past timeout
        Envelope-->>Channel: throws typed 'timeout'
    end
    Channel-->>Port: result map
    Port->>Port: FfiValue.decode(raw) per value
    Port-->>Service: List<FfiValue>
    Service-->>App: List<FfiValue>
```

The diagram makes the division of labor explicit: the **service** owns lifecycle and registry policy, the **port** owns vocabulary translation, the **channel** owns taxonomy data, the **envelope** owns timeout and error funneling, and the **host** owns the actual transport. No single role does two jobs, which is why the whole stack is testable in layers.

Sources: [ffi_service.dart](packages/zuraffa_ffi/lib/src/ffi_service.dart#L36-L43), [android_ffi_port.dart](packages/zuraffa_ffi_android/lib/src/android_ffi_port.dart#L37-L57), [platform_ffi_envelope.dart](packages/zuraffa_ffi_platform/lib/src/platform_ffi_envelope.dart#L54-L102)

## Symmetry as a Contract

The strongest evidence that this anatomy is a *template* rather than three independent implementations is that the three adapters are **byte-identical modulo naming**. A normalized diff (replacing the platform prefix with a placeholder) shows the only differences are the class-name prefix, the doc-comment platform name, and the `channel_not_wired` message string. The `recoverableCodes` set, the `call` body, the `_mapNativeError` body, the port's four methods, and the registration helper's three-branch expression are character-for-character the same.

Sources: [android_ffi_channel.dart](packages/zuraffa_ffi_android/lib/src/android_ffi_channel.dart#L8-L44), [ios_ffi_channel.dart](packages/zuraffa_ffi_ios/lib/src/ios_ffi_channel.dart#L8-L44), [macos_ffi_channel.dart](packages/zuraffa_ffi_macos/lib/src/macos_ffi_channel.dart#L8-L44)

This symmetry is not merely aesthetic — it is a **contract**. It guarantees that a behavior verified on one adapter (say, the timeout path) holds identically on the other two, because the code is the same. The adapter test harness reflects this: each adapter's test file exercises the same five scenarios — `isSupported` decode, `invoke` value decode, native error taxonomy, timeout, and unwired registration — over a fake injected channel.

Sources: [android_ffi_adapter_test.dart](packages/zuraffa_ffi_android/test/android_ffi_adapter_test.dart#L11-L85)

| Scenario | What it proves | Envelope/Port mechanism |
|----------|----------------|-------------------------|
| `isSupported` decodes payload | Success path returns the map | `Envelope.call` returns `{'supported': true}` |
| `invoke` decodes values | Value round-trip through `FfiValue` | `Port.invoke` → `FfiValue.decode` |
| Native error surfaces typed | Taxonomy maps `not_supported` → recoverable | `mapNativeError` + `recoverableCodes` |
| Timeout surfaces typed | Past-window call → recoverable `timeout` | `_EnvelopeTimeout` sentinel |
| Unwired registration stays safe | Null channel → `channel_not_wired` | Registration helper's null branch |

Sources: [android_ffi_adapter_test.dart](packages/zuraffa_ffi_android/test/android_ffi_adapter_test.dart#L12-L84)

## What This Means for Extension

Because the anatomy is a template, **adding a new platform is a copy-and-rename exercise**, not a design task. You create four files, substitute the platform prefix, keep the `recoverableCodes` set and the three-branch registration expression identical, and re-export them from a barrel. The shared envelope, the `FfiPort` contract, and the `FfiValue` model require no changes. The step-by-step procedure, including the barrel export and the umbrella re-export, is laid out in [Adding a New Platform Adapter](25-adding-a-new-platform-adapter).

Sources: [zuraffa_ffi_android.dart](packages/zuraffa_ffi_android/lib/zuraffa_ffi_android.dart#L1-L9), [zuraffa_ffi.dart](packages/zuraffa_ffi/lib/zuraffa_ffi.dart#L14-L27)

The one place a new adapter *must* make a real decision is the `recoverableCodes` set — the taxonomy data. If the new platform's native layer can emit additional recoverable codes, that set is the single point of change; everything else is mechanical. This is the same extension seam described for the value model in [Extending the Value Model Without Breaking the Contract](26-extending-the-value-model-without-breaking-the-contract), applied here to the failure taxonomy.

Sources: [android_ffi_channel.dart](packages/zuraffa_ffi_android/lib/src/android_ffi_channel.dart#L11-L16)

## Where to Go Next

Having dissected the adapter anatomy, the natural next steps depend on which layer you need to understand or modify. To see how the port's contract is defined and why it is pure Dart, read [The FfiPort Contract: A Pure-Dart Platform Seam](9-the-ffiport-contract-a-pure-dart-platform-seam). To understand the envelope that the channel wraps — timeouts, payload decoding, and error funneling — read [The Platform Envelope: Timeouts, Payload Decoding, Error Funneling](11-the-platform-envelope-timeouts-payload-decoding-error-funneling). To see how the registered port is consumed, read [FfiService: Module Registry and Lifecycle Guard](10-ffiservice-module-registry-and-lifecycle-guard). And when you are ready to build a fourth adapter, follow [Adding a New Platform Adapter](25-adding-a-new-platform-adapter). For the complete exported surface of these packages, consult [Public API Surface Reference](24-public-api-surface-reference).