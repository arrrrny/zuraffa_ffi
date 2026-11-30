Every operation in the zuraffa_ffi stack — the service lifecycle guard, the shared platform envelope, and each native adapter — funnels into a single typed failure shape carrying a stable `code`, a human-readable `message`, and one **recoverability bit**. This page documents that taxonomy: the catalog of failure codes and where each is raised, the three mapping hooks adapters use to translate native errors into typed failures, and the precise rules that decide which failures are recoverable and which are terminal for the current attempt.

Sources: [ffi_exception.dart](packages/zuraffa_ffi_platform/lib/src/ffi_exception.dart#L1-L16), [platform_ffi_envelope.dart](packages/zuraffa_ffi_platform/lib/src/platform_ffi_envelope.dart#L34-L52)

## The Shape of a Typed Failure

The canonical failure type is `FfiException`, a small immutable class implementing `Exception` with exactly three fields: `code` (a stable, machine-readable string), `message` (the human-facing explanation), and `recoverable` (a required boolean). The constructor is `const`, and `toString()` deliberately includes both the code and the recoverability flag so log lines are diagnosable without a debugger. There is no inheritance hierarchy and no wrapper chain — a failure is fully described by its three fields.

Sources: [ffi_exception.dart](packages/zuraffa_ffi_platform/lib/src/ffi_exception.dart#L1-L16)

The platform adapters intentionally do **not** reuse `FfiException`. Each ships a structurally identical twin — `AndroidFfiException`, `IosFfiException`, `MacosFfiException` — with the same `code`/`message`/`recoverable` shape. This is a direct consequence of the envelope's design rule: the shared core "never invents an exception type of its own"; it builds the *calling adapter's* type through an injected factory. A failure raised inside an adapter is therefore catchable as that adapter's native type, while still carrying the same three-field contract.

Sources: [android_ffi_exception.dart](packages/zuraffa_ffi_android/lib/src/android_ffi_exception.dart#L1-L16), [platform_ffi_envelope.dart](packages/zuraffa_ffi_platform/lib/src/platform_ffi_envelope.dart#L10-L16)

## The Failure Taxonomy

The taxonomy is small and closed. Every code below is a string literal that appears in exactly one raising site, which makes the catalog greppable and the codes stable enough to branch on.

| Code | Raised in | Recoverable | Trigger |
|---|---|---|---|
| `already_compiled` | `FfiService.compile` | `false` | `compile()` called with an `id` already in the module registry |
| `not_compiled` | `FfiService.call` / `unload` | `false` | operating on an `id` that was never compiled (or was already unloaded) |
| `port_not_wired` | `_UnwiredFfiPort` | `false` | `FfiService` resolved with no `FfiPort` registered |
| `channel_not_wired` | adapter register helper | `false` | adapter registered with no channel injected |
| `timeout` | `PlatformFfiEnvelope` | `true` | the platform call exceeded the timeout window |
| `channel_error` | `PlatformFfiEnvelope` | `false` | the transport threw a non-typed error |
| `malformed_response` | `PlatformFfiEnvelope`; `AndroidFfiPort.invoke` | `false` | non-map payload returned, or invoke result carried no value list |
| `malformed_value` | `FfiValue.decode` | `false` | payload is neither `int`, `double`, nor decimal `String` |
| `user_cancelled`, `api_unavailable`, `not_supported` | adapter channel mapper | `true` | native error payload carries one of these codes |
| any other native code | adapter channel mapper (fallthrough) | `false` | unmapped native code, preserved verbatim |

The raising sites cluster into four families. The **service guards** in `FfiService` convert lifecycle mistakes (double compile, call-before-compile) into typed failures *before* they ever reach the platform. The **unwired placeholders** — `_UnwiredFfiPort` in the core and the `channel_not_wired` invoke stub in each adapter's register helper — replace null-dereference hazards with typed failures at resolve time. The **envelope** owns transport-level failures: timeout, channel error, and malformed responses. The **value decoder** owns `malformed_value`. Native error payloads are the only family whose recoverability is decided by data (the code string) rather than by the raising site.

Sources: [ffi_service.dart](packages/zuraffa_ffi/lib/src/ffi_service.dart#L20-L59), [ffi_service.dart](packages/zuraffa_ffi/lib/src/ffi_service.dart#L62-L95), [platform_ffi_envelope.dart](packages/zuraffa_ffi_platform/lib/src/platform_ffi_envelope.dart#L54-L102), [android_ffi_port.dart](packages/zuraffa_ffi_android/lib/src/android_ffi_port.dart#L48-L56), [ffi_value.dart](packages/zuraffa_ffi_platform/lib/src/ffi_value.dart#L20-L31), [register.dart](packages/zuraffa_ffi_android/lib/src/register.dart#L12-L35)

## Mapping Hooks on the Envelope

`PlatformFfiEnvelope` is constructed per call by each adapter's channel, and its behavior is customized through three injected hooks — two optional, one required. The hooks are what keep the envelope platform-neutral: it knows *how* to funnel failures, but the adapter decides *what type* they become and *which native codes* are recoverable.

| Hook | Type | Required | Role |
|---|---|---|---|
| `onTyped` | `PlatformExceptionFactory` | yes | builds the calling adapter's typed exception from `(code, message, recoverable)` |
| `mapNativeError` | `PlatformErrorMapper` | no | maps a native `(code, message)` pair to a typed exception; returning `null` falls through to the default |
| `isTypedError` | `TypedErrorPredicate` | no | recognizes the adapter's own typed exceptions so they pass through without double wrapping |

Sources: [platform_ffi_envelope.dart](packages/zuraffa_ffi_platform/lib/src/platform_ffi_envelope.dart#L3-L25)

The wiring is uniform across all three adapters. `AndroidFfiChannel.call` constructs a `PlatformFfiEnvelope` with `onTyped: AndroidFfiException.new` (the constructor tear-off is the factory), `mapNativeError: _mapNativeError`, and `isTypedError: (error) => error is AndroidFfiException`. The iOS and macOS channels are line-for-line the same modulo their own exception type. The recoverable classification itself lives in a pure data set: `recoverableCodes` is a `static const Set<String>` of `user_cancelled`, `api_unavailable`, `not_supported`, and `timeout`, and the mapper is a one-liner — `recoverable: recoverableCodes.contains(code)`.

Sources: [android_ffi_channel.dart](packages/zuraffa_ffi_android/lib/src/android_ffi_channel.dart#L26-L43), [ios_ffi_channel.dart](packages/zuraffa_ffi_ios/lib/src/ios_ffi_channel.dart#L26-L43), [macos_ffi_channel.dart](packages/zuraffa_ffi_macos/lib/src/macos_ffi_channel.dart#L26-L43)

Inside `call`, the hooks are consulted in a fixed precedence. A thrown error that `isTypedError` recognizes is **rethrown unchanged** — the envelope never double-wraps a typed failure. The private `_EnvelopeTimeout` sentinel (thrown by the `onTimeout` callback and never observable outside `call`) becomes `onTyped('timeout', …, recoverable: true)`. Any other thrown error becomes `onTyped('channel_error', …, recoverable: false)`. A returned non-map payload becomes `malformed_response`, and an `error` map inside a successful payload goes through `_typedError`, which tries `mapNativeError` first and falls back to `onTyped(code, message, recoverable: false)` with the native code preserved verbatim.

Sources: [platform_ffi_envelope.dart](packages/zuraffa_ffi_platform/lib/src/platform_ffi_envelope.dart#L27-L32), [platform_ffi_envelope.dart](packages/zuraffa_ffi_platform/lib/src/platform_ffi_envelope.dart#L54-L102)

## How Failures Funnel to Typed Exceptions

The diagram below maps every failure origin in the stack to its typed exit. Read it top-down: the left column is *where* failures originate, the middle is the *hook* that classifies them, and the right is the uniform typed shape every path converges on. The only path that bypasses the envelope's factories is the rethrow of an already-typed error.

```mermaid
flowchart TD
    subgraph Origins["Failure origins"]
        S1["FfiService guards<br/>already_compiled · not_compiled"]
        S2["Unwired placeholders<br/>port_not_wired · channel_not_wired"]
        S3["FfiValue.decode<br/>malformed_value"]
        S4["Native error payload<br/>error: {code, message}"]
        S5["Transport throws"]
        S6["Call exceeds timeout"]
    end

    S1 --> T["Typed failure<br/>code + message + recoverable"]
    S2 --> T
    S3 --> T

    S4 --> H1{"mapNativeError<br/>maps the code?"}
    H1 -->|yes| A1["Adapter exception<br/>recoverable per code set"]
    H1 -->|no| A2["onTyped(code, message)<br/>recoverable: false"]
    A1 --> T
    A2 --> T

    S5 --> H2{"isTypedError<br/>recognizes it?"}
    H2 -->|yes| R["Rethrow unchanged"]
    H2 -->|no| A3["onTyped('channel_error')<br/>recoverable: false"]
    A3 --> T

    S6 --> A4["onTyped('timeout')<br/>recoverable: true"]
    A4 --> T
```

Sources: [platform_ffi_envelope.dart](packages/zuraffa_ffi_platform/lib/src/platform_ffi_envelope.dart#L54-L102), [ffi_service.dart](packages/zuraffa_ffi/lib/src/ffi_service.dart#L24-L59)

## Recoverability: One Bit, Three Sources

The `recoverable` flag is set in exactly three places, and the rules are deliberately conservative. The **envelope** sets it `true` in only one branch — the timeout — because a timeout is the sole transient condition the stack can observe. The **adapter mapper** sets it by set membership: a native code in `recoverableCodes` is recoverable, everything else (including unknown codes) is not. **Every other raising site** — service guards, unwired placeholders, malformed payloads, channel errors — hardcodes `recoverable: false`.

| Recoverable (`true`) | Non-recoverable (`false`) |
|---|---|
| `timeout` (envelope-generated) | `already_compiled`, `not_compiled` (lifecycle) |
| `user_cancelled`, `api_unavailable`, `not_supported`, `timeout` (native payloads) | `port_not_wired`, `channel_not_wired` (wiring) |
| — | `channel_error`, `malformed_response`, `malformed_value`, unmapped native codes |

The rationale is visible in the raising sites: lifecycle and wiring failures cannot be fixed by retrying the same call — they require a state change (unload then recompile, or register the missing port/channel) — so marking them recoverable would mislead callers into retry loops. A timeout, by contrast, is the archetypal transient fault: the same call may succeed later. Note also that recoverability is **advisory data, not control flow**: nowhere in the stack is there an automatic retry; the flag exists so the *caller* can decide.

Sources: [platform_ffi_envelope.dart](packages/zuraffa_ffi_platform/lib/src/platform_ffi_envelope.dart#L64-L69), [android_ffi_channel.dart](packages/zuraffa_ffi_android/lib/src/android_ffi_channel.dart#L9-L16), [ffi_service.dart](packages/zuraffa_ffi/lib/src/ffi_service.dart#L24-L30), [ffi_service.dart](packages/zuraffa_ffi/lib/src/ffi_service.dart#L51-L59)

## Consuming Failures Correctly

Because each layer throws its own structurally identical type, the practical consumption rule is: **catch the type of the layer you are calling**. `FfiService` rethrows port failures unchanged, so a call through the service may surface an `AndroidFfiException` (or iOS/macOS twin) rather than an `FfiException` — the two classes share the `(code, message, recoverable)` shape but no common supertype beyond `Exception`. Branch on the flag, not on the type:

```dart
try {
  final values = await service.call(id: 'demo', export: 'run');
} on FfiException catch (failure) {
  if (failure.recoverable) {
    // transient — retrying the same call is legitimate
  } else {
    // terminal for this attempt — fix state or wiring first
  }
}
```

Sources: [ffi_exception.dart](packages/zuraffa_ffi_platform/lib/src/ffi_exception.dart#L1-L16), [android_ffi_exception.dart](packages/zuraffa_ffi_android/lib/src/android_ffi_exception.dart#L1-L16), [ffi_service.dart](packages/zuraffa_ffi/lib/src/ffi_service.dart#L36-L43)

## Where to Go Next

- [The Platform Envelope: Timeouts, Payload Decoding, Error Funneling](11-the-platform-envelope-timeouts-payload-decoding-error-funneling) — the full mechanics of `PlatformFfiEnvelope.call`, of which the hooks on this page are one facet.
- [Adapter Anatomy: Channel, Port, and Registration Helper](12-adapter-anatomy-channel-port-and-registration-helper) — how a concrete adapter wires the hooks shown here into its channel and register helper.
- [FfiValue Scalar Model and Channel Encoding](13-ffivalue-scalar-model-and-channel-encoding) — the value model whose decoder raises `malformed_value`.
- [Dependency Injection and Unwired Placeholder Failures](15-dependency-injection-and-unwired-placeholder-failures) — the `port_not_wired` / `channel_not_wired` placeholders in their DI context.
- [FfiService: Module Registry and Lifecycle Guard](10-ffiservice-module-registry-and-lifecycle-guard) — the service guards that raise `already_compiled` and `not_compiled`.