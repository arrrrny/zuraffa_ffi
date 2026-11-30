In a federated FFI architecture where native execution occurs across heterogeneous host runtimes (Android, iOS, macOS), raw platform channel invocations introduce three fundamental sources of runtime entropy: **unbounded transport latency**, **untyped map-or-null payloads**, and **unstructured channel exceptions**. `PlatformFfiEnvelope` in the shared core package (`zuraffa_ffi_platform`) resolves these entropy sources by establishing a deterministic boundary contract that wraps every platform channel call, enforcing wall-clock timeouts, decoding success and error envelopes into structured Dart maps, and funneling all transport or native failures through the calling adapter's typed exception factory.

## The Architectural Role of the Envelope Seam
Within the federated package topology, the shared core (`zuraffa_ffi_platform`) cannot depend on any platform-specific exception class—such as `AndroidFfiException`, `IosFfiException`, or `MacosFfiException`—because dependencies must remain strictly acyclic from platform adapters toward the core. Instead of hardcoding an exception hierarchy inside the core, `PlatformFfiEnvelope` operates as a **parametric policy engine** governed by four injected hooks and a configurable timeout window. The transport function itself (`ChannelInvoke`) is injected by the consuming application or platform adapter, allowing the entire envelope pipeline to execute deterministically in pure Dart without requiring native bindings or external I/O.

```mermaid
graph TD
    Caller["Adapter Port / Channel Caller"] -->|method, args| Envelope["PlatformFfiEnvelope.call()"]
    Envelope -->|1. Apply Timeout| Sync["Future.sync(invoke).timeout()"]
    Sync -->|Success Map / Null| Decode["2. Payload Shape Check"]
    Sync -->|_EnvelopeTimeout| TimeoutHook["onTyped('timeout', recoverable: true)"]
    Sync -->|Thrown Error| TypedCheck{"3. isTypedError?(e)"}
    TypedCheck -->|True| Rethrow["Rethrow Original Typed Exception"]
    TypedCheck -->|False / Null Hook| ChannelHook["onTyped('channel_error', recoverable: false)"]
    Decode -->|Non-Map| MalformedHook["onTyped('malformed_response', recoverable: false)"]
    Decode -->|Map without 'error'| Success["Return Map<String, Object?>?"]
    Decode -->|Map with 'error' Map| Mapper{"4. mapNativeError?(code, msg)"}
    Mapper -->|Non-Null| MappedFailure["Return Mapped Typed Exception"]
    Mapper -->|Null / Unmapped| FallbackHook["onTyped(code, msg, recoverable: false)"]
```

The diagram above traces the sequential control flow inside `PlatformFfiEnvelope.call`. Every outbound invocation passes through timeout enforcement first, branches into payload shape validation upon returning a raw value, checks whether thrown transport errors are already adapter-typed before wrapping them as `channel_error`, and evaluates native error maps through `mapNativeError` before falling back to `onTyped`. This separation of concerns ensures that platform adapters only supply pure data tables (such as recoverable error code sets) and constructor tear-offs rather than duplicating control flow logic.

Sources: [platform_ffi_envelope.dart](packages/zuraffa_ffi_platform/lib/src/platform_ffi_envelope.dart#L34-L103), [zuraffa_ffi_platform.dart](packages/zuraffa_ffi_platform/lib/zuraffa_ffi_platform.dart#L1-L10), [spec.md](specs/001-zuraffa-7-family-alignment/spec.md#L13-L14)

## Contract Surface and Configuration Parameters
`PlatformFfiEnvelope` is a `const`-constructible class that accepts five compile-time configuration parameters. **Timeout enforcement** defaults to 30 seconds (`const Duration(seconds: 30)`), preventing indefinite hangs when a native WebAssembly runtime stalls or deadlocks. The remaining four parameters—`invoke`, `onTyped`, `mapNativeError`, and `isTypedError`—define the transport seam, the mandatory exception constructor, the native error code translator, and the pass-through predicate for pre-typed exceptions.

| Parameter | Type / Signature | Default / Requirement | Architectural Responsibility |
| :--- | :--- | :--- | :--- |
| `invoke` | `ChannelInvoke` (`FutureOr<Object?> Function(String, Map<String, Object?>)`) | **Required** | Injected transport function executing the platform method call with string-keyed arguments. |
| `onTyped` | `PlatformExceptionFactory` (`Exception Function(String, String, {required bool recoverable})`) | **Required** | Tear-off of the calling adapter's exception constructor; guarantees the core never invents its own error class. |
| `mapNativeError` | `PlatformErrorMapper?` (`Exception? Function(String, String)`) | `null` | Maps a native `{'code': ..., 'message': ...}` payload into a specific adapter exception, or returns `null` to fall through. |
| `isTypedError` | `TypedErrorPredicate?` (`bool Function(Object)`) | `null` | Identifies exceptions already typed by the adapter so `call` rethrows them without double-wrapping in `channel_error`. |
| `timeout` | `Duration` | `const Duration(seconds: 30)` | Upper bound on wall-clock execution time before triggering a recoverable `timeout` failure. |

Sources: [platform_ffi_envelope.dart](packages/zuraffa_ffi_platform/lib/src/platform_ffi_envelope.dart#L3-L25), [platform_ffi_envelope.dart](packages/zuraffa_ffi_platform/lib/src/platform_ffi_envelope.dart#L39-L52)

## Temporal Bounding and the Private Timeout Sentinel
To prevent indefinite blocking on stalled native calls, `PlatformFfiEnvelope.call` wraps `invoke(method, args)` inside `Future.sync(() => invoke(method, args)).timeout(...)`. Using `Future.sync` ensures that even synchronous throws from `ChannelInvoke` are captured within the `Future` chain rather than escaping synchronously before `.timeout` is attached. When the duration elapses, the `onTimeout` callback throws a private, immutable sentinel class `_EnvelopeTimeout`. Because `_EnvelopeTimeout` is private to `platform_ffi_envelope.dart` and caught immediately in the adjacent `on _EnvelopeTimeout` clause, it is strictly unobservable outside `call` and is converted into a recoverable `'timeout'` failure via `onTyped('timeout', 'The platform call exceeded the timeout window.', recoverable: true)`.

Sources: [platform_ffi_envelope.dart](packages/zuraffa_ffi_platform/lib/src/platform_ffi_envelope.dart#L27-L32), [platform_ffi_envelope.dart](packages/zuraffa_ffi_platform/lib/src/platform_ffi_envelope.dart#L58-L69), [platform_ffi_envelope_test.dart](packages/zuraffa_ffi_platform/test/platform_ffi_envelope_test.dart#L76-L92)

## Transport Error Funneling and Typed Pass-Through
When `invoke` throws an exception that is not `_EnvelopeTimeout`, the generic `catch (e)` block evaluates the optional `isTypedError` predicate. If `isTypedError` is provided and returns `true` for `e`, the envelope executes `rethrow`, preserving the original stack trace and typed exception instance so an adapter's domain failure is not obscured by generic wrapping. Otherwise, the error is funneled through `onTyped` with code `'channel_error'`, an interpolated diagnostic message containing the method name and underlying error string, and `recoverable: false`. This ensures that transport-layer crashes (such as missing platform channels or `MissingPluginException`) are consistently normalized into the adapter's typed exception hierarchy.

Sources: [platform_ffi_envelope.dart](packages/zuraffa_ffi_platform/lib/src/platform_ffi_envelope.dart#L70-L77), [platform_ffi_envelope_test.dart](packages/zuraffa_ffi_platform/test/platform_ffi_envelope_test.dart#L109-L121)

## Payload Decoding and Native Error Translation
Once `invoke` completes within the timeout window, `PlatformFfiEnvelope.call` applies strict structural decoding to the returned `Object?`. A `null` return value short-circuits to `null`. Any non-null value that fails `raw is Map` is rejected with a non-recoverable `'malformed_response'` exception via `onTyped`. Valid maps are copied into a `Map<String, Object?>` and inspected for an `'error'` key. If `result['error']` is a `Map`, `_typedError` extracts `code` (defaulting to `'unknown'` if absent or non-string) and `message` (defaulting to `''`), invokes `mapNativeError?.call(code, message)`, and returns the mapped exception if non-null—or falls back to `onTyped(code, message, recoverable: false)` for unrecognized native codes. Otherwise, the decoded success map is returned directly to the caller.

| Outcome Condition | Detection Mechanism in `call` | Resulting Code / Return Value | Recoverability |
| :--- | :--- | :--- | :--- |
| **Successful Payload** | `raw is Map` without an `'error'` map entry | Returns `Map<String, Object?>.from(raw)` | N/A (Success) |
| **Empty Response** | `raw == null` | Returns `null` | N/A (Null) |
| **Timeout** | `Future.timeout` triggers `_EnvelopeTimeout` | `'timeout'` via `onTyped` | `true` (Always) |
| **Pre-Typed Adapter Exception** | `isTypedError!(e) == true` in `catch` | Original exception rethrown verbatim | Defined by adapter |
| **Unhandled Transport Crash** | `catch (e)` where `isTypedError` is false/null | `'channel_error'` via `onTyped` | `false` (Always) |
| **Non-Map Payload** | `raw is! Map` | `'malformed_response'` via `onTyped` | `false` (Always) |
| **Mapped Native Error** | `result['error'] is Map` and `mapNativeError` returns non-null | Mapped adapter exception | Defined by adapter table |
| **Unmapped Native Error** | `result['error'] is Map` and `mapNativeError` returns null | Native `code` & `message` via `onTyped` | `false` (Fallback) |

Sources: [platform_ffi_envelope.dart](packages/zuraffa_ffi_platform/lib/src/platform_ffi_envelope.dart#L78-L102), [platform_ffi_envelope_test.dart](packages/zuraffa_ffi_platform/test/platform_ffi_envelope_test.dart#L30-L107)

## Adapter Integration Pattern
In practice, platform adapters do not reimplement envelope logic; instead, each adapter's channel class (such as `AndroidFfiChannel`, `IosFfiChannel`, or `MacosFfiChannel`) instantiates `PlatformFfiEnvelope` with its platform-specific exception constructor (`AndroidFfiException.new`), a static `_mapNativeError` helper backed by a `static const Set<String> recoverableCodes`, and a type-check closure `(error) => error is AndroidFfiException`. Furthermore, when an adapter registration helper constructs a default unwired channel, it injects an `invoke` closure that throws the adapter's `'channel_not_wired'` exception, which `isTypedError` immediately recognizes and rethrows through the envelope without wrapping.

Sources: [android_ffi_channel.dart](packages/zuraffa_ffi_android/lib/src/android_ffi_channel.dart#L8-L44), [ios_ffi_channel.dart](packages/zuraffa_ffi_ios/lib/src/ios_ffi_channel.dart#L8-L44), [macos_ffi_channel.dart](packages/zuraffa_ffi_macos/lib/src/macos_ffi_channel.dart#L8-L44), [register.dart](packages/zuraffa_ffi_android/lib/src/register.dart#L12-L35)

## Next Steps
To see how the envelope sits within the broader federated package structure and dependency rules, proceed to [Federated Package Topology and the Acyclic Dependency Rule](8-federated-package-topology-and-the-acyclic-dependency-rule). For the underlying platform-neutral interface that sits directly above the envelope, review [The FfiPort Contract: A Pure-Dart Platform Seam](9-the-ffiport-contract-a-pure-dart-platform-seam). To examine how individual platform adapters wire `ChannelInvoke`, exception factories, and registration helpers around the envelope, continue to [Adapter Anatomy: Channel, Port, and Registration Helper](12-adapter-anatomy-channel-port-and-registration-helper). Finally, for how scalar arguments and return values are encoded before entering `invoke` and decoded after leaving the envelope, see [FfiValue Scalar Model and Channel Encoding](13-ffivalue-scalar-model-and-channel-encoding).