This page is the **complete, verified inventory of exported symbols** across the five published packages of the zuraffa_ffi family — every class, function, typedef, field, and wire method a consumer can name after adding a dependency. It is deliberately reference-shaped: signatures and ownership rather than narrative, with the conceptual explanations deferred to the pages that own them. Every entry below was read from the barrel files and their `src` targets, so the surface described here is the surface the compiler actually sees.

## Export Topology: Five Barrels, One Entry Point

The family publishes five libraries, but a consumer normally imports exactly one. The umbrella barrel re-exports the three adapters *in full* and the shared core through a **`show` clause of eight names**, which is the single most consequential structural fact on this page: the adapter surface is wide open from `zuraffa_ffi`, while the envelope machinery is deliberately withheld and reachable only by depending on `zuraffa_ffi_platform` directly.

```mermaid
flowchart LR
    APP["application code"] --> UMB["package:zuraffa_ffi<br/>zuraffa_ffi.dart"]
    UMB --> SVC["src/ffi_service.dart<br/>FfiService · registerFfiDependencies"]
    UMB --> AD["zuraffa_ffi_android<br/>full re-export"]
    UMB --> IOS["zuraffa_ffi_ios<br/>full re-export"]
    UMB --> MAC["zuraffa_ffi_macos<br/>full re-export"]
    UMB -. "show: 8 names" .-> PLAT["zuraffa_ffi_platform"]
    AD --> PLAT
    IOS --> PLAT
    MAC --> PLAT
    PLAT --> CORE["ffi_port · ffi_module · ffi_value<br/>ffi_exception · platform_ffi_envelope"]
```

| Package | Version | Depends on (family) | Barrel exports |
| --- | --- | --- | --- |
| `zuraffa_ffi` | 7.6.1 | platform + all three adapters | service, 3 adapters (full), 8 core names |
| `zuraffa_ffi_platform` | 7.6.1 | none (only `zuraffa`) | 5 `src` files, unfiltered |
| `zuraffa_ffi_android` | 7.6.1 | platform | register, channel, exception, port |
| `zuraffa_ffi_ios` | 7.6.1 | platform | register, channel, exception, port |
| `zuraffa_ffi_macos` | 7.6.1 | platform | register, channel, exception, port |

Sources: [zuraffa_ffi.dart](packages/zuraffa_ffi/lib/zuraffa_ffi.dart#L14-L27), [zuraffa_ffi_platform.dart](packages/zuraffa_ffi_platform/lib/zuraffa_ffi_platform.dart#L6-L10), [pubspec.yaml](packages/zuraffa_ffi/pubspec.yaml#L13-L20)

## The Umbrella Surface (`zuraffa_ffi`)

Importing `package:zuraffa_ffi/zuraffa_ffi.dart` yields **twenty-two public names**: two from the service file, four from each of the three adapters, and the eight show-clause names from the core. The adapters are exported without `show` because their symbol names are globally distinct — `AndroidFfiChannel` versus `IosFfiChannel` versus `MacosFfiChannel`, and likewise for the port, exception, and registration helper — so no collision resolution is required and no name is silently hidden.

| Symbol | Kind | Origin | Role at a glance |
| --- | --- | --- | --- |
| `FfiService` | class | `src/ffi_service.dart` | Module registry + lifecycle guard |
| `registerFfiDependencies` | top-level fn | `src/ffi_service.dart` | Binds `FfiService` onto `GetIt` |
| `FfiPort` | abstract class | platform core | The four-operation port contract |
| `FfiModule` | class | platform core | Compiled-module handle (`id`, `byteLength`) |
| `FfiValue` | sealed class | platform core | Scalar base with `encode` / `decode` |
| `FfiI32` `FfiI64` `FfiF32` `FfiF64` | classes | platform core | The four numeric scalars |
| `FfiException` | class | platform core | Core typed failure |
| `AndroidFfiPort` / `IosFfiPort` / `MacosFfiPort` | classes | adapters | `FfiPort` over a typed channel |
| `AndroidFfiChannel` / `IosFfiChannel` / `MacosFfiChannel` | classes | adapters | Envelope wrapper + recoverable-code set |
| `AndroidFfiException` / `IosFfiException` / `MacosFfiException` | classes | adapters | Adapter-typed failure |
| `registerAndroidFfiDependencies` / `registerIosFfiDependencies` / `registerMacosFfiDependencies` | top-level fns | adapters | Binds `FfiPort` onto `GetIt` |

Sources: [zuraffa_ffi.dart](packages/zuraffa_ffi/lib/zuraffa_ffi.dart#L14-L27), [zuraffa_ffi_android.dart](packages/zuraffa_ffi_android/lib/zuraffa_ffi_android.dart#L5-L8), [zuraffa_ffi_ios.dart](packages/zuraffa_ffi_ios/lib/zuraffa_ffi_ios.dart#L5-L8), [zuraffa_ffi_macos.dart](packages/zuraffa_ffi_macos/lib/zuraffa_ffi_macos.dart#L5-L8)

**What the umbrella does not give you** is the envelope layer: `PlatformFfiEnvelope`, `ChannelInvoke`, `PlatformExceptionFactory`, `PlatformErrorMapper`, and `TypedErrorPredicate` are all absent from the show clause. That omission is intentional and load-bearing — those five names are the *extension seam* for authoring a new adapter, not part of the app-facing vocabulary. An application that only wires an existing adapter never needs them; an author adding a fourth platform must add `zuraffa_ffi_platform` as an explicit dependency to reach them, which is precisely the boundary the architecture wants to make visible.

Sources: [zuraffa_ffi.dart](packages/zuraffa_ffi/lib/zuraffa_ffi.dart#L18-L27), [platform_ffi_envelope.dart](packages/zuraffa_ffi_platform/lib/src/platform_ffi_envelope.dart#L5-L25)

## The Shared Core Surface (`zuraffa_ffi_platform`)

The core barrel is unfiltered, so its surface is exactly the union of five files. It is the smallest package in the family and the only one with no family dependencies, which is what makes it safe for every adapter to depend on without creating a cycle.

| Symbol | Kind | Signature / members |
| --- | --- | --- |
| `FfiPort` | abstract class | `const FfiPort()`; `Future<bool> isSupported()`; `Future<FfiModule> compile({required String id, required Uint8List bytes})`; `Future<List<FfiValue>> invoke({required String id, required String export, List<FfiValue> args = const []})`; `Future<void> unload({required String id})` |
| `FfiModule` | class | `const FfiModule({required String id, required int byteLength})` |
| `FfiValue` | sealed class | `const FfiValue()`; `Object encode()`; `static FfiValue decode(Object? raw)` |
| `FfiI32` | class | `const FfiI32(int value)` |
| `FfiI64` | class | `const FfiI64(BigInt value)` |
| `FfiF32` | class | `const FfiF32(double value)` |
| `FfiF64` | class | `const FfiF64(double value)` |
| `FfiException` | class | `const FfiException(String code, String message, {required bool recoverable})`; `code`, `message`, `recoverable`, `toString()` |
| `PlatformFfiEnvelope` | class | `const PlatformFfiEnvelope({required ChannelInvoke invoke, required PlatformExceptionFactory onTyped, PlatformErrorMapper? mapNativeError, TypedErrorPredicate? isTypedError, Duration timeout = const Duration(seconds: 30)})`; `Future<Map<String, Object?>?> call(String method, Map<String, Object?> args)` |
| `ChannelInvoke` | typedef | `FutureOr<Object?> Function(String method, Map<String, Object?> args)` |
| `PlatformExceptionFactory` | typedef | `Exception Function(String code, String message, {required bool recoverable})` |
| `PlatformErrorMapper` | typedef | `Exception? Function(String code, String message)` |
| `TypedErrorPredicate` | typedef | `bool Function(Object error)` |

Sources: [zuraffa_ffi_platform.dart](packages/zuraffa_ffi_platform/lib/zuraffa_ffi_platform.dart#L6-L10), [ffi_port.dart](packages/zuraffa_ffi_platform/lib/src/ffi_port.dart#L9-L30), [ffi_value.dart](packages/zuraffa_ffi_platform/lib/src/ffi_value.dart#L7-L60), [ffi_exception.dart](packages/zuraffa_ffi_platform/lib/src/ffi_exception.dart#L2-L16), [platform_ffi_envelope.dart](packages/zuraffa_ffi_platform/lib/src/platform_ffi_envelope.dart#L39-L52)

Two signature details repay attention at the reference level. First, `FfiPort` is an `abstract class` with a `const` constructor, so an implementer may either `implements` or `extends` it and still write a `const` implementation — all three adapters choose `implements` with a `const` constructor. Second, `PlatformFfiEnvelope.call` returns a **nullable** map: a `null` transport result is a legitimate success carrying no payload, distinct from a malformed non-map payload which raises `malformed_response`.

Sources: [ffi_port.dart](packages/zuraffa_ffi_platform/lib/src/ffi_port.dart#L9-L13), [android_ffi_port.dart](packages/zuraffa_ffi_android/lib/src/android_ffi_port.dart#L10-L13), [platform_ffi_envelope.dart](packages/zuraffa_ffi_platform/lib/src/platform_ffi_envelope.dart#L78-L85)

## Service Surface: `FfiService` and `registerFfiDependencies`

`FfiService` exposes a compact surface: one public field, one getter, and four methods. The constructor takes the port by required named argument, and the port is stored **publicly** as `final FfiPort port`, which makes the facade inspectable in tests without any accessor ceremony.

| Member | Signature | Notes |
| --- | --- | --- |
| `port` | `final FfiPort port` | Public, injected at construction |
| `compiledModules` | `Set<String> get compiledModules` | Backed by `Set.unmodifiable(_modules.keys)` |
| `supported` | `Future<bool> supported()` | Delegates to `port.isSupported()` |
| `compile` | `Future<FfiModule> compile({required String id, required Uint8List bytes})` | Throws `already_compiled` on duplicate id |
| `call` | `Future<List<FfiValue>> call({required String id, required String export, List<FfiValue> args = const []})` | Throws `not_compiled` if id unknown |
| `unload` | `Future<void> unload({required String id})` | Throws `not_compiled` if id unknown |
| `registerFfiDependencies` | `void registerFfiDependencies(GetIt getIt, {FfiPort? port})` | Registers a lazy `FfiService` singleton |

Note the naming asymmetry that trips up first-time callers: the port method is `invoke`, the service method is **`call`**. The service never exposes `invoke`, and the port never exposes `call`. The registration helper's `port` parameter is optional; when omitted, the service resolves over a private placeholder port whose every operation throws the typed `port_not_wired` failure rather than a null dereference.

Sources: [ffi_service.dart](packages/zuraffa_ffi/lib/src/ffi_service.dart#L9-L59), [ffi_service.dart](packages/zuraffa_ffi/lib/src/ffi_service.dart#L102-L109)

## Adapter Surface: The Threefold Symmetry

The three adapters are structurally identical, differing only in the platform noun embedded in each identifier and in the exception type their envelope constructs. This symmetry is the API's most useful property for consumers: learning one adapter teaches all three, and generic code can be written against `FfiPort` without ever naming a platform.

```mermaid
classDiagram
    class FfiPort {
        <<abstract>>
        +Future~bool~ isSupported()
        +Future~FfiModule~ compile()
        +Future~List~ invoke()
        +Future~void~ unload()
    }
    class AndroidFfiPort
    class IosFfiPort
    class MacosFfiPort
    class UnwiredFfiPort {
        <<private placeholder>>
    }
    FfiPort <|.. AndroidFfiPort
    FfiPort <|.. IosFfiPort
    FfiPort <|.. MacosFfiPort
    FfiPort <|.. UnwiredFfiPort
```

| Dimension | Android | iOS | macOS |
| --- | --- | --- | --- |
| Port class | `AndroidFfiPort` | `IosFfiPort` | `MacosFfiPort` |
| Channel class | `AndroidFfiChannel` | `IosFfiChannel` | `MacosFfiChannel` |
| Exception class | `AndroidFfiException` | `IosFfiException` | `MacosFfiException` |
| Registration fn | `registerAndroidFfiDependencies` | `registerIosFfiDependencies` | `registerMacosFfiDependencies` |
| Port ctor | `const AndroidFfiPort({required channel})` | `const IosFfiPort({required channel})` | `const MacosFfiPort({required channel})` |
| Channel ctor | `const …Channel({required invoke, timeout = 30s})` | identical | identical |
| Registration params | `{AndroidFfiChannel? channel, Duration? timeout}` | `{IosFfiChannel? channel, Duration? timeout}` | `{MacosFfiChannel? channel, Duration? timeout}` |
| Recoverable codes | `user_cancelled`, `api_unavailable`, `not_supported`, `timeout` | identical set | identical set |
| Unwired failure | `channel_not_wired` | `channel_not_wired` | `channel_not_wired` |

Sources: [android_ffi_port.dart](packages/zuraffa_ffi_android/lib/src/android_ffi_port.dart#L10-L13), [ios_ffi_port.dart](packages/zuraffa_ffi_ios/lib/src/ios_ffi_port.dart#L10-L13), [macos_ffi_port.dart](packages/zuraffa_ffi_macos/lib/src/macos_ffi_port.dart#L10-L13), [android_ffi_channel.dart](packages/zuraffa_ffi_android/lib/src/android_ffi_channel.dart#L8-L24), [register.dart](packages/zuraffa_ffi_android/lib/src/register.dart#L12-L16)

Each channel also exposes its taxonomy as **public static data**: `AndroidFfiChannel.recoverableCodes` (and the iOS/macOS equivalents) is a `static const Set<String>`, so a consumer can interrogate or mirror the recoverability policy without instantiating anything. The `timeout` field is public and defaults to thirty seconds at the channel level; the registration helpers accept an optional `Duration?` that, when supplied, rebuilds the channel with that timeout rather than mutating the injected one.

Sources: [android_ffi_channel.dart](packages/zuraffa_ffi_android/lib/src/android_ffi_channel.dart#L11-L24), [register.dart](packages/zuraffa_ffi_android/lib/src/register.dart#L17-L34)

## The Wire Contract Behind the Port

Because every adapter is a thin projection over a platform channel, the **method names and payload keys are part of the public surface** — they are the contract a native shell must satisfy. All three adapters use the same four method names and the same key vocabulary, so the table below is the complete wire contract for the family.

| Port method | Wire method | Request keys | Response keys consumed |
| --- | --- | --- | --- |
| `isSupported()` | `isSupported` | *(empty map)* | `supported` (compared `== true`) |
| `compile(...)` | `compile` | `id`, `bytes` | `byteLength` (falls back to `bytes.lengthInBytes`) |
| `invoke(...)` | `invoke` | `id`, `export`, `args` (each arg encoded) | `values` (must be a `List`, else `malformed_response`) |
| `unload(...)` | `unload` | `id` | *(none)* |

Sources: [android_ffi_port.dart](packages/zuraffa_ffi_android/lib/src/android_ffi_port.dart#L15-L62), [ios_ffi_port.dart](packages/zuraffa_ffi_ios/lib/src/ios_ffi_port.dart#L15-L62), [macos_ffi_port.dart](packages/zuraffa_ffi_macos/lib/src/macos_ffi_port.dart#L15-L62)

The `byteLength` fallback is a small but real robustness clause in the public behaviour: if the native side omits the key, the port synthesizes the length from the submitted byte array, so `FfiModule.byteLength` is always populated. Conversely, `invoke` is the only method that performs a hard structural check on the response, and it raises the adapter's own exception type rather than the core `FfiException`.

Sources: [android_ffi_port.dart](packages/zuraffa_ffi_android/lib/src/android_ffi_port.dart#L30-L34), [android_ffi_port.dart](packages/zuraffa_ffi_android/lib/src/android_ffi_port.dart#L48-L56)

## Failure Code Inventory

The family's typed failures are stringly-typed by design, so the **set of codes is the de facto error contract**. The table consolidates every code reachable through the public surface, its origin, and its recoverability.

| Code | Raised by | Recoverable | Trigger |
| --- | --- | --- | --- |
| `already_compiled` | `FfiService.compile` | `false` | Compiling an id already in the registry |
| `not_compiled` | `FfiService.call` / `unload` | `false` | Operating on an unregistered id |
| `port_not_wired` | `_UnwiredFfiPort` (via `registerFfiDependencies` with no port) | `false` | Any operation before an adapter is wired |
| `channel_not_wired` | Adapter registration with no channel | `false` | Any channel call before a channel is injected |
| `malformed_value` | `FfiValue.decode` | `false` | Payload is neither `int`, `double`, nor `String` |
| `malformed_response` | `PlatformFfiEnvelope.call`; adapter `invoke` | `false` | Non-map payload; or missing `values` list |
| `channel_error` | `PlatformFfiEnvelope.call` | `false` | Transport threw a non-typed error |
| `timeout` | `PlatformFfiEnvelope.call` | **`true`** | Call exceeded the envelope timeout |
| `user_cancelled` `api_unavailable` `not_supported` `timeout` | Native error payload, via `mapNativeError` | `true` | Native code present in `recoverableCodes` |
| *(any other native code)* | Native error payload, via `onTyped` fallback | `false` | Unmapped code, preserved verbatim |

Sources: [ffi_service.dart](packages/zuraffa_ffi/lib/src/ffi_service.dart#L24-L58), [ffi_service.dart](packages/zuraffa_ffi/lib/src/ffi_service.dart#L68-L73), [ffi_value.dart](packages/zuraffa_ffi_platform/lib/src/ffi_value.dart#L26-L30), [platform_ffi_envelope.dart](packages/zuraffa_ffi_platform/lib/src/platform_ffi_envelope.dart#L64-L101)

The single recoverable code in the entire inventory is `timeout`, and it is recoverable **only** when the envelope itself trips its deadline. A native payload that happens to carry the code `timeout` is recoverable too, but by a different route — membership in the adapter's `recoverableCodes` set. The taxonomy rationale and the mapping hooks are examined in depth in [Typed Failure Taxonomy, Mapping Hooks, and Recoverability](14-typed-failure-taxonomy-mapping-hooks-and-recoverability).

Sources: [platform_ffi_envelope.dart](packages/zuraffa_ffi_platform/lib/src/platform_ffi_envelope.dart#L64-L69), [android_ffi_channel.dart](packages/zuraffa_ffi_android/lib/src/android_ffi_channel.dart#L38-L43)

## Import Recipes and the `GetIt` Caveat

Three import shapes cover every consumer role, and the choice is mechanical rather than a matter of taste.

| Goal | Import | Also required |
| --- | --- | --- |
| Wire an existing adapter, use the facade | `package:zuraffa_ffi/zuraffa_ffi.dart` | `package:zuraffa/zuraffa.dart` for `GetIt` |
| Author a new adapter (needs the envelope) | `package:zuraffa_ffi_platform/zuraffa_ffi_platform.dart` | — |
| Test against the port with a fake | `package:zuraffa_ffi/zuraffa_ffi.dart` | `package:zuraffa/zuraffa.dart` if touching `GetIt` |

The caveat is real and easy to miss: **the umbrella does not re-export `GetIt`**. Both `registerFfiDependencies` and the three adapter registration helpers take a `GetIt` parameter, so any caller must import `package:zuraffa/zuraffa.dart` itself to name the type — exactly as the package's own tests do. The umbrella re-exports the *family*, not the wider zuraffa platform.

Sources: [zuraffa_ffi.dart](packages/zuraffa_ffi/lib/zuraffa_ffi.dart#L14-L27), [ffi_service.dart](packages/zuraffa_ffi/lib/src/ffi_service.dart#L102-L105), [ffi_service_test.dart](packages/zuraffa_ffi/test/ffi_service_test.dart#L5-L6)

## Stability Notes for Consumers

Four properties of the surface constrain how it may evolve, and each is worth knowing before writing code against it. `FfiValue` is **`sealed`**, so exhaustive `switch` over scalars is guaranteed to be compiler-checked and a new scalar is a breaking change for exhaustive consumers. All value, module, exception, port, and channel constructors are **`const`**, so every one of these types is usable in const contexts. The core `FfiException` and the three adapter exceptions are **structurally identical but nominally distinct** — a `catch (FfiException)` will not catch an `AndroidFfiException`, which is why the envelope carries an `isTypedError` predicate to avoid double-wrapping. Finally, the whole family ships under **one version (7.6.1)** with a lockstep release policy, so a consumer pins five packages to the same constraint rather than negotiating five independent ranges.

Sources: [ffi_value.dart](packages/zuraffa_ffi_platform/lib/src/ffi_value.dart#L7-L8), [ffi_exception.dart](packages/zuraffa_ffi_platform/lib/src/ffi_exception.dart#L2-L11), [android_ffi_exception.dart](packages/zuraffa_ffi_android/lib/src/android_ffi_exception.dart#L2-L11), [CHANGELOG.md](packages/zuraffa_ffi/CHANGELOG.md#L1-L3)

## Where to Go Next

Having the inventory in hand, the natural next reads are the pages that explain *why* the surface is shaped this way: [The FfiPort Contract: A Pure-Dart Platform Seam](9-the-ffiport-contract-a-pure-dart-platform-seam) for the four-operation contract, [FfiService: Module Registry and Lifecycle Guard](10-ffiservice-module-registry-and-lifecycle-guard) for the registry semantics behind `already_compiled` and `not_compiled`, and [The Platform Envelope: Timeouts, Payload Decoding, Error Funneling](11-the-platform-envelope-timeouts-payload-decoding-error-funneling) for the five withheld names. To act on the surface rather than read about it, continue to [Adding a New Platform Adapter](25-adding-a-new-platform-adapter) — the page that consumes the envelope seam this reference deliberately keeps out of the umbrella — or [Extending the Value Model Without Breaking the Contract](26-extending-the-value-model-without-breaking-the-contract) to see how the `sealed` constraint is respected in practice. For the dependency rules that make the export topology possible, see [Federated Package Topology and the Acyclic Dependency Rule](8-federated-package-topology-and-the-acyclic-dependency-rule); for the wiring mechanics behind the registration helpers, see [Dependency Injection and Unwired Placeholder Failures](15-dependency-injection-and-unwired-placeholder-failures).