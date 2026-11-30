Dependency injection in `zuraffa_ffi` is deliberately **shallow and explicit**: a single `GetIt` container, two registration helpers, and a pair of **placeholder objects** that stand in for missing dependencies so that an incomplete wiring produces a *typed failure at call time* rather than a null dereference at startup. This page dissects that mechanism — how the service and the platform adapters each guard their own seam, why the two guards raise *different* exception types with *different* codes, and the one wiring subtlety that trips up integrators who assume the container auto-connects the layers.

Sources: [ffi_service.dart](packages/zuraffa_ffi/lib/src/ffi_service.dart#L62-L109), [zuraffa_ffi.dart](packages/zuraffa_ffi/lib/zuraffa_ffi.dart#L1-L12)

## The Two Seams and Why Each Needs a Placeholder

The stack has exactly two places where a dependency can be absent, and they sit at different layers with different failure vocabularies. The **service seam** is where `FfiService` needs an `FfiPort`; the **adapter seam** is where a platform `FfiPort` needs a `ChannelInvoke` transport. Because the `FfiService` constructor takes a **required, non-nullable** `port`, "no port" cannot be represented as `null` — it must be represented by an object. The adapters solve the same problem one layer down: a channel is always constructed, but its transport may be a stub that throws.

```mermaid
flowchart TD
    App["App startup<br/>register helpers"] --> RegSvc["registerFfiDependencies(getIt, port?)"]
    App --> RegAdapter["registerAndroidFfiDependencies(getIt, channel?, timeout?)"]

    RegSvc -->|"port == null"| Unwired["_UnwiredFfiPort<br/>every method throws"]
    RegSvc -->|"port supplied"| RealPort["Real FfiPort<br/>(e.g. AndroidFfiPort)"]
    Unwired -->|"call time"| FPort["FfiException<br/>port_not_wired"]
    RealPort --> Svc["FfiService<br/>lazy singleton"]

    RegAdapter -->|"channel == null"| ChanStub["Channel whose invoke throws"]
    RegAdapter -->|"channel supplied"| RealChan["Injected channel<br/>(+ optional timeout)"]
    ChanStub --> PortReg["FfiPort registered<br/>(lazy singleton)"]
    RealChan --> PortReg
    PortReg -->|"call time"| FChan["Platform exception<br/>channel_not_wired"]
```

The diagram's two dashed failure paths are the whole subject of this page: `port_not_wired` originates in the **shared core** and is an `FfiException`; `channel_not_wired` originates in the **adapter** and is the adapter's own exception type. The separation is not cosmetic — it preserves the taxonomy boundary that the rest of the family depends on.

Sources: [ffi_service.dart](packages/zuraffa_ffi/lib/src/ffi_service.dart#L9-L13), [register.dart](packages/zuraffa_ffi_android/lib/src/register.dart#L12-L35)

## The Registration Model: Lazy Singletons, Explicit Arguments

Both registration helpers write into the same `GetIt` container as **`registerLazySingleton`**, so nothing is constructed until first resolution. `registerFfiDependencies` binds `FfiService`; each adapter helper binds the abstract `FfiPort` (never the concrete `AndroidFfiPort`), which is precisely what lets the service depend only on the contract. `GetIt` itself arrives transitively through `package:zuraffa/zuraffa.dart`, so an integrator never adds a separate DI dependency.

| Helper | Registers | Keyed type | Constructed | Placeholder when arg missing |
| --- | --- | --- | --- | --- |
| `registerFfiDependencies` | `FfiService` | `FfiService` | lazily, on first `getIt<FfiService>()` | `_UnwiredFfiPort` → `port_not_wired` |
| `registerAndroidFfiDependencies` | `AndroidFfiPort` | `FfiPort` | lazily, on first `getIt<FfiPort>()` | channel stub → `channel_not_wired` |
| `registerIosFfiDependencies` | `IosFfiPort` | `FfiPort` | lazily, on first `getIt<FfiPort>()` | channel stub → `channel_not_wired` |
| `registerMacosFfiDependencies` | `MacosFfiPort` | `FfiPort` | lazily, on first `getIt<FfiPort>()` | channel stub → `channel_not_wired` |

The laziness is what makes the placeholders safe: registration **always succeeds** regardless of platform or completeness, and the failure is deferred to the first real operation. An app can therefore call every registration helper unconditionally at startup and let the typed failure surface only if a code path actually tries to use an unwired dependency.

Sources: [ffi_service.dart](packages/zuraffa_ffi/lib/src/ffi_service.dart#L102-L109), [register.dart](packages/zuraffa_ffi_android/lib/src/register.dart#L32-L34), [zuraffa_ffi.dart](packages/zuraffa_ffi/lib/zuraffa_ffi.dart#L14-L27)

## The Service-Level Placeholder: `_UnwiredFfiPort`

The service's placeholder is a private, `const` implementation of `FfiPort` whose every method funnels through a single `Never`-typed helper. Because `_unwired()` is typed `Never` (it always throws), it can stand in for any return type — `Future<bool>`, `Future<FfiModule>`, `Future<List<FfiValue>>`, or `Future<void>` — which is why all four overrides can share one body. The failure it raises is the shared-core `FfiException` with code `port_not_wired` and `recoverable: false`.

```dart
class _UnwiredFfiPort implements FfiPort {
  const _UnwiredFfiPort();

  Never _unwired() => throw const FfiException(
        'port_not_wired',
        'No FfiPort was registered — wire the platform adapter '
        'for the running platform before resolving FfiService.',
        recoverable: false,
      );

  @override
  Future<bool> isSupported() async => _unwired();
  @override
  Future<FfiModule> compile({required String id, required Uint8List bytes}) => _unwired();
  @override
  Future<List<FfiValue>> invoke({required String id, required String export, List<FfiValue> args = const []}) => _unwired();
  @override
  Future<void> unload({required String id}) => _unwired();
}
```

The choice of a placeholder object over a nullable port is the crux of the design. A nullable port would push a null check into every `FfiService` method and invite a raw `NoSuchMethodError` at the first dereference; the placeholder instead guarantees that **every** entry point — `supported()`, `compile`, `call`, `unload` — raises the *same* typed, non-recoverable failure with a message that names the remedy. The placeholder is a `const` singleton, so it costs nothing to construct and is shared across every service instance that lacks a port.

Sources: [ffi_service.dart](packages/zuraffa_ffi/lib/src/ffi_service.dart#L62-L95), [ffi_exception.dart](packages/zuraffa_ffi_platform/lib/src/ffi_exception.dart#L1-L16)

## The Adapter-Level Placeholder: `channel_not_wired`

One layer down, each adapter's registration helper contains a single **three-branch** expression that decides which channel to wrap. When no channel is injected, the helper does not throw and does not leave a null — it constructs a *real* channel whose `invoke` is a function that throws the adapter's own typed `channel_not_wired` exception. The port is still a genuine `AndroidFfiPort` (or `IosFfiPort`/`MacosFfiPort`); the failure simply surfaces when the envelope calls the stub transport.

| Condition | Channel that gets wired | Result at call time |
| --- | --- | --- |
| `channel == null` | A channel whose `invoke` throws `channel_not_wired` | typed failure, `recoverable: false` |
| `channel != null && timeout == null` | The injected channel, unchanged | caller's channel used as-is |
| `channel != null && timeout != null` | A rebuilt channel reusing `channel.invoke` with the new `timeout` | override applied without mutating the original |

The `channel == null` branch is the subtle one, and it is identical across all three adapters modulo the platform prefix — `AndroidFfiException`, `IosFfiException`, `MacosFfiException` — each carrying the same `channel_not_wired` code and `recoverable: false`. This symmetry is a contract: a behavior verified on one adapter holds on the other two because the code is the same shape.

Sources: [register.dart](packages/zuraffa_ffi_android/lib/src/register.dart#L17-L34), [register.dart](packages/zuraffa_ffi_ios/lib/src/register.dart#L17-L34), [android_ffi_channel.dart](packages/zuraffa_ffi_android/lib/src/android_ffi_channel.dart#L21-L24)

## Two Placeholders, Two Failure Types

The most important thing to internalize is that the two placeholders are **not** interchangeable and do **not** share a failure type. The service-level placeholder raises the shared `FfiException` because it lives in the platform-neutral core; the adapter-level placeholder raises the adapter's own exception because it lives inside the adapter and must respect the taxonomy boundary. The table below is the complete reference for telling them apart.

| Dimension | Service-level placeholder | Adapter-level placeholder |
| --- | --- | --- |
| Class | `_UnwiredFfiPort` (private, `const`) | A real channel with a throwing `invoke` |
| Layer | `zuraffa_ffi` (shared core consumer) | `zuraffa_ffi_android` / `_ios` / `_macos` |
| Failure code | `port_not_wired` | `channel_not_wired` |
| Failure type | `FfiException` | `AndroidFfiException` / `IosFfiException` / `MacosFfiException` |
| `recoverable` | `false` | `false` |
| When it fires | Any `FfiService` operation | Any port call that reaches the channel |
| Registered by | `registerFfiDependencies(getIt)` with no `port` | `register…FfiDependencies(getIt)` with no `channel` |

Both are **non-recoverable** by design: an unwired placeholder is a configuration or programming error, not a transient runtime condition, so the `recoverable` flag is `false` in every case. And both are **lazy** — the exception is raised only when a method is actually invoked, never at registration time.

Sources: [ffi_service.dart](packages/zuraffa_ffi/lib/src/ffi_service.dart#L68-L73), [register.dart](packages/zuraffa_ffi_android/lib/src/register.dart#L19-L24), [android_ffi_exception.dart](packages/zuraffa_ffi_android/lib/src/android_ffi_exception.dart#L1-L16)

## Wiring Correctly: The Closure-Capture Subtlety

Here is the precise mechanism that integrators most often get wrong. `registerFfiDependencies` does **not** resolve `FfiPort` from the container — it captures the `port` argument in a closure and falls back to the placeholder:

```dart
void registerFfiDependencies(GetIt getIt, {FfiPort? port}) {
  getIt.registerLazySingleton<FfiService>(
    () => FfiService(port: port ?? const _UnwiredFfiPort()),
  );
}
```

Because the factory closes over the `port` parameter rather than calling `getIt<FfiPort>()`, registering a platform adapter (which binds `FfiPort` in `GetIt`) does **not**, by itself, connect that port to the service. If you call `registerAndroidFfiDependencies(getIt, channel: …)` and then `registerFfiDependencies(getIt)` with no `port`, the service is still built over `_UnwiredFfiPort` and every operation raises `port_not_wired`. To bridge the two registrations you must pass the resolved port explicitly:

```dart
// Correct: bridge the adapter's registered port into the service.
registerAndroidFfiDependencies(getIt, channel: myChannel);
registerFfiDependencies(getIt, port: getIt<FfiPort>());
```

The test suite pins both branches of this behavior directly: `registerFfiDependencies(getIt)` produces `port_not_wired`, while `registerFfiDependencies(getIt, port: _RecordingPort())` yields a service whose `supported()` returns `true`. This explicit-passing model is a deliberate consequence of keeping the service a pure closure over an injected port; it is also a known documentation nuance worth reconciling with the illustrative snippets in [Quick Start: Install, Wire, Compile, Call](2-quick-start-install-wire-compile-call) and the gap tracked in [Examples and Known Documentation Gaps](7-examples-and-known-documentation-gaps).

Sources: [ffi_service.dart](packages/zuraffa_ffi/lib/src/ffi_service.dart#L102-L109), [ffi_service_test.dart](packages/zuraffa_ffi/test/ffi_service_test.dart#L109-L131)

## Evidence: The Behaviour Is Pinned by Tests

Neither placeholder is aspirational — each is asserted against a real `GetIt` container. The service test resets the container, registers with no port, and asserts a `port_not_wired` `FfiException`; the adapter test does the same at the channel seam and asserts `channel_not_wired` on the platform-specific type. The umbrella acceptance scenario additionally proves that every registration helper is reachable from the single public entry point, so the wiring surface cannot silently shrink.

| Assertion | What it pins | Location |
| --- | --- | --- |
| `registerFfiDependencies(getIt)` → `port_not_wired` | service-level placeholder path | `ffi_service_test.dart` |
| `registerFfiDependencies(getIt, port: …)` → `supported()` true | wired path binds the supplied port | `ffi_service_test.dart` |
| `registerAndroidFfiDependencies(getIt)` → `channel_not_wired` | adapter-level placeholder path | `android_ffi_adapter_test.dart` |
| all registration helpers reachable from entry point | the DI surface is exported | `a1_subject.dart` |

Sources: [ffi_service_test.dart](packages/zuraffa_ffi/test/ffi_service_test.dart#L109-L131), [android_ffi_adapter_test.dart](packages/zuraffa_ffi_android/test/android_ffi_adapter_test.dart#L70-L84), [a1_subject.dart](lib/tdd/002-one-dependency-umbrella/a1_subject.dart#L49-L61)

## Where to Go Next

The placeholders are the failure-mode counterpart to the happy-path wiring. To see how a *wired* call flows through the envelope — timeout, payload decoding, and error funneling — continue with [The Platform Envelope: Timeouts, Payload Decoding, Error Funneling](11-the-platform-envelope-timeouts-payload-decoding-error-funneling). For the full anatomy of the channel/port/exception/registration template that produces the `channel_not_wired` branch, read [Adapter Anatomy: Channel, Port, and Registration Helper](12-adapter-anatomy-channel-port-and-registration-helper). To understand how the `FfiException` raised by `port_not_wired` fits the broader taxonomy and its mapping hooks, see [Typed Failure Taxonomy, Mapping Hooks, and Recoverability](14-typed-failure-taxonomy-mapping-hooks-and-recoverability). Finally, the service that hosts the `port_not_wired` placeholder is dissected in [FfiService: Module Registry and Lifecycle Guard](10-ffiservice-module-registry-and-lifecycle-guard).