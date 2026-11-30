`FfiValue` is the wire-level scalar vocabulary of the zuraffa_ffi family: the sealed type that every argument and every return value crosses the platform boundary as. This page explains the four numeric scalars the scaffold ships, the asymmetric encode/decode codec that carries them over a platform channel, and the failure boundary that separates a malformed *value* from a malformed *response*. It is the "Values, Failures, and Wiring" counterpart to the port contract and the platform envelope described elsewhere in the catalog.

## The Scalar Family: A Sealed Hierarchy

The model is deliberately small and closed. `FfiValue` is a `sealed class` with exactly four numeric subclasses, each wrapping a single Dart primitive field. Sealing is the architectural decision that makes the codec exhaustive: because the compiler knows every subtype, the `encode` switch must handle all of them, and a future variant cannot be added without the switch failing to compile. The four scalars mirror the WebAssembly numeric types the scaffold targets — two integers and two floats — with `FfiI64` uniquely backed by `BigInt` rather than `int`, because a 64-bit integer cannot be represented losslessly by Dart's 53-bit-safe `int` on all platforms.

```mermaid
classDiagram
    class FfiValue {
        <<sealed>>
        +Object encode()
        +FfiValue decode(Object? raw)$
    }
    class FfiI32 {
        +int value
    }
    class FfiI64 {
        +BigInt value
    }
    class FfiF32 {
        +double value
    }
    class FfiF64 {
        +double value
    }
    FfiValue <|-- FfiI32
    FfiValue <|-- FfiI64
    FfiValue <|-- FfiF32
    FfiValue <|-- FfiF64
```

| Scalar | Field type | Role | Encodes to |
| --- | --- | --- | --- |
| `FfiI32` | `int` | 32-bit integer | `int` |
| `FfiI64` | `BigInt` | 64-bit integer | decimal `String` |
| `FfiF32` | `double` | 32-bit float | `double` |
| `FfiF64` | `double` | 64-bit float | `double` |

Sources: [ffi_value.dart](packages/zuraffa_ffi_platform/lib/src/ffi_value.dart#L3-L60)

## Encoding: Object Primitives Over the Channel

Encoding is a single pure function expressed as a Dart `switch` expression on `this`. Each arm projects the wrapped field into the primitive representation the platform channel can actually transport: integers stay `int`, floats stay `double`, and — the one non-obvious arm — `FfiI64` becomes a **decimal string**. The comment on the method states the reason directly: channel payloads cannot carry a `BigInt` losslessly, so the 64-bit integer is serialized as base-10 text and reconstructed on the far side. This is the only place in the scalar model where the wire representation differs in *kind* from the in-memory representation.

| In-memory value | `encode()` result | Wire kind |
| --- | --- | --- |
| `FfiI32(42)` | `42` | `int` |
| `FfiI64(BigInt.parse('9007199254740993'))` | `'9007199254740993'` | `String` |
| `FfiF64(0.5)` | `0.5` | `double` |
| `FfiF32(0.5)` | `0.5` | `double` |

Sources: [ffi_value.dart](packages/zuraffa_ffi_platform/lib/src/ffi_value.dart#L10-L18)

## Decoding: The Asymmetric Inverse

`FfiValue.decode` is a static factory that reverses the encoding by *structural inspection* of the raw payload rather than by a tag. The rules are ordered and type-driven: an `int` decodes as `FfiI32`, a `double` as `FfiF64`, and a `String` as `FfiI64` via `BigInt.parse`. Anything else — a `List`, a `Map`, `null`, a `bool` — throws a typed `FfiException` with code `malformed_value` and `recoverable: false`. The ordering matters: because `decode` inspects the runtime type, the string arm is what recovers an `FfiI64`, and the absence of any `FfiF32` arm is the model's most important asymmetry.

That asymmetry deserves emphasis. `FfiF32` encodes to a `double`, and `decode` maps every `double` to `FfiF64` — so **an `FfiF32` does not round-trip as an `FfiF32`**. It survives the channel as an `FfiF64` carrying the same numeric value. The three other scalars (`FfiI32`, `FfiI64`, `FfiF64`) do round-trip to their own type. This is not a bug in the scaffold; it is the consequence of a type-tag-free codec that has only three wire kinds (`int`, `double`, `String`) for four scalar types. Any consumer that needs `FfiF32` identity on the return path must preserve it out-of-band, and any extension of the model must confront this gap directly.

| Encoded input | Decoded type | Round-trips to same type? |
| --- | --- | --- |
| `int` | `FfiI32` | Yes |
| `String` (decimal) | `FfiI64` | Yes |
| `double` | `FfiF64` | Yes |
| `FfiF32` (encodes to `double`) | `FfiF64` | **No — widens to f64** |

Sources: [ffi_value.dart](packages/zuraffa_ffi_platform/lib/src/ffi_value.dart#L20-L31)

## The Channel Path: Encode Out, Decode Back

The scalar model is not exercised in isolation; it is threaded through `FfiPort.invoke`, which accepts `List<FfiValue> args` and returns `Future<List<FfiValue>>`. Every adapter implements the same two-step mapping: on the way out it builds the channel argument map with `[for (final arg in args) arg.encode()]`; on the way back it reads the `values` list and rebuilds scalars with `[for (final raw in values) FfiValue.decode(raw)]`. The Android, iOS, and macOS ports are byte-for-byte identical in this respect, which is the point of the shared core — the value codec lives once, in `zuraffa_ffi_platform`, and the adapters merely call it.

```mermaid
sequenceDiagram
    participant App
    participant Service as FfiService
    participant Port as FfiPort (adapter)
    participant Env as PlatformFfiEnvelope
    participant Native as Native shell

    App->>Service: call(id, export, args: [FfiI32(1)])
    Service->>Port: invoke(args)
    Port->>Port: args.map(encode) → [1]
    Port->>Env: call('invoke', {'args': [1]})
    Env->>Native: invoke(method, args)
    Native-->>Env: {'values': ['9007199254740993']}
    Env-->>Port: decoded map
    Port->>Port: values.map(FfiValue.decode) → [FfiI64(...)]
    Port-->>Service: List<FfiValue>
    Service-->>App: typed scalars
```

| Stage | Transform | Location |
| --- | --- | --- |
| Outbound args | `arg.encode()` per element | adapter `invoke` |
| Inbound values | `FfiValue.decode(raw)` per element | adapter `invoke` |
| Envelope payload | map decode / `malformed_response` | shared envelope |

Sources: [ffi_port.dart](packages/zuraffa_ffi_platform/lib/src/ffi_port.dart#L21-L26), [macos_ffi_port.dart](packages/zuraffa_ffi_macos/lib/src/macos_ffi_port.dart#L37-L57), [android_ffi_port.dart](packages/zuraffa_ffi_android/lib/src/android_ffi_port.dart#L37-L57)

## Two Failure Boundaries: `malformed_value` vs `malformed_response`

A subtle but load-bearing distinction separates the value codec from the transport envelope. `FfiValue.decode` raises `malformed_value` when a single scalar payload has an unrecognized type — this is a *value-level* failure, thrown from inside the adapter's mapping loop. The `PlatformFfiEnvelope`, by contrast, raises `malformed_response` when the whole channel payload is not a `Map`, before any value decoding occurs. Keeping these codes distinct lets a caller tell "the native side returned a value I cannot type" apart from "the native side returned a shape I cannot even read." Both are non-recoverable, and both funnel through the adapter's own typed exception factory rather than a core-invented type.

| Code | Raised by | Trigger | Recoverable |
| --- | --- | --- | --- |
| `malformed_value` | `FfiValue.decode` | scalar payload is not `int`/`double`/`String` | `false` |
| `malformed_response` | `PlatformFfiEnvelope.call` | channel payload is not a `Map` | `false` |

Sources: [ffi_value.dart](packages/zuraffa_ffi_platform/lib/src/ffi_value.dart#L26-L31), [platform_ffi_envelope.dart](packages/zuraffa_ffi_platform/lib/src/platform_ffi_envelope.dart#L78-L91)

## Contract Coverage and the Public Surface

The codec contract is pinned by generated tests at two levels. The value-level test asserts the three canonical encodings (`i32`→int, `i64`→decimal string and back, `f64`→double), and the service-level `FfiValue` group asserts a full round-trip through `encode`/`decode` for `i32`, `i64`, and `f64`, plus the `malformed_value` rejection for a `List` payload. Notably, no test asserts an `FfiF32` round-trip — consistent with the asymmetry documented above. On the public surface, the umbrella package re-exports the scalars and the sealed base with an explicit `show` clause, so `FfiValue`, `FfiI32`, `FfiI64`, `FfiF32`, and `FfiF64` are all importable from `package:zuraffa_ffi/zuraffa_ffi.dart` even though the definitions live in the shared platform package.

Sources: [ffi_value_test.dart](packages/zuraffa_ffi/test/ffi_value_test.dart#L5-L23), [ffi_service_test.dart](packages/zuraffa_ffi/test/ffi_service_test.dart#L134-L155), [zuraffa_ffi.dart](packages/zuraffa_ffi/lib/zuraffa_ffi.dart#L18-L27)

## Where to Go Next

The scalar model is the foundation the failure taxonomy and the dependency-injection story build on. To understand how the `malformed_value` and `malformed_response` codes join the wider typed taxonomy and its mapping hooks, continue to [Typed Failure Taxonomy, Mapping Hooks, and Recoverability](14-typed-failure-taxonomy-mapping-hooks-and-recoverability). To see how the sealed hierarchy constrains — and how to safely grow — the value family without breaking the exhaustive `encode` switch, read [Extending the Value Model Without Breaking the Contract](26-extending-the-value-model-without-breaking-the-contract). For the full list of exported scalar names and their signatures, the [Public API Surface Reference](24-public-api-surface-reference) is the canonical index.