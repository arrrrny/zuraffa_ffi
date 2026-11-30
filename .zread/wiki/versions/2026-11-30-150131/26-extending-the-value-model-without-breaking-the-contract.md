The value model is the smallest surface in the family and the one with the least room to maneuver: four scalar classes, one `encode()`, one `decode()`, and a channel that can only carry Dart primitives. This page is about the mechanics of growing that model — reference types, vectors, aggregate payloads — while keeping the `FfiPort` signature, the adapter implementations, and the app-facing export list intact. It is written for the developer who has already read [FfiValue Scalar Model and Channel Encoding](13-ffivalue-scalar-model-and-channel-encoding) and now wants to add a fifth variant without triggering a coordinated release across five packages.

## What "the Contract" Actually Covers

Before extending anything, it is worth being precise about which surface is frozen. The contract is not the set of classes; it is the pair of total functions plus the port signature that consumes them. `FfiValue` is a `sealed class` whose only members are a const constructor, an instance `encode()` returning `Object`, and a static `decode(Object?)` returning `FfiValue`. Nothing else is promised. Subtypes carry a single `final` field each and no behavior of their own, which is why the codec can be extended without touching any subtype body.

Sources: [ffi_value.dart](packages/zuraffa_ffi_platform/lib/src/ffi_value.dart#L1-L60)

The consuming side is equally narrow. `FfiPort.invoke` takes `List<FfiValue>` and returns `Future<List<FfiValue>>`, and `FfiService.call` forwards that signature verbatim without inspecting elements. Neither layer pattern-matches on variants, so neither layer needs to change when a variant is added — the only code that must change lives inside `ffi_value.dart` and the export list of the app-facing entry point.

Sources: [ffi_port.dart](packages/zuraffa_ffi_platform/lib/src/ffi_port.dart#L21-L30), [ffi_service.dart](packages/zuraffa_ffi/lib/src/ffi_service.dart#L36-L43)

```mermaid
graph TD
    A["FfiService.call<br/>List&lt;FfiValue&gt; in / out"] --> B["FfiPort.invoke<br/>signature frozen"]
    B --> C["Adapter port<br/>args.map(encode)"]
    C --> D["PlatformFfiEnvelope.call<br/>Map&lt;String,Object?&gt; payload"]
    D --> E["Native module"]
    E --> D
    D --> C
    C --> F["values.map(FfiValue.decode)"]
    F --> B
    B --> A
    G["ffi_value.dart<br/>encode / decode"] -.-> C
    G -.-> F
    H["zuraffa_ffi.dart<br/>export show list"] -.-> A
```

The diagram shows the asymmetry that governs every extension decision: the value codec is referenced only at the two adapter edges (encode on the way out, decode on the way back), while the service and port layers are value-agnostic. A new variant is therefore an *adapter-visible* change and an *app-visible* change, but never a *service* change.

Sources: [android_ffi_port.dart](packages/zuraffa_ffi_android/lib/src/android_ffi_port.dart#L37-L57), [ios_ffi_port.dart](packages/zuraffa_ffi_ios/lib/src/ios_ffi_port.dart#L46-L56), [macos_ffi_port.dart](packages/zuraffa_ffi_macos/lib/src/macos_ffi_port.dart#L46-L56)

## The Two Halves Have Different Extension Costs

`encode()` and `decode()` look symmetric but are not, and this asymmetry is the single most important thing to understand before adding a variant.

| Property | `encode()` | `decode()` |
|---|---|---|
| Dispatch mechanism | Exhaustive `switch` over the sealed hierarchy | Runtime type sniffing: `int`, `double`, `String` |
| Compiler assistance | Adding a subtype is a compile error until the switch is extended | None — an unhandled carrier silently falls to the throw |
| Direction of information | Type → primitive (lossless by construction) | Primitive → type (lossy; `int` always becomes `FfiI32`) |
| Failure mode when incomplete | Build fails | Runtime `FfiException('malformed_value')` |
| Ambiguity risk | None | High — carriers are shared across variants |

Sources: [ffi_value.dart](packages/zuraffa_ffi_platform/lib/src/ffi_value.dart#L10-L31)

The `switch` in `encode()` is the contract's enforcement mechanism. Because `FfiValue` is `sealed`, the Dart compiler verifies that the switch covers every subtype in the same library; introducing `class FfiV128 extends FfiValue` breaks the build at that expression, not at runtime. That is the strongest guarantee in the family and it should be preserved rather than circumvented — resist replacing the exhaustive switch with a per-subtype override, because the override form moves the compile error to a place where a new subtype can be added without any diagnostic at all.

Sources: [ffi_value.dart](packages/zuraffa_ffi_platform/lib/src/ffi_value.dart#L7-L18)

`decode()` has no such help. It is a chain of `is` checks over three primitive carriers, and the ordering matters: `int` before `double` before `String`, with a terminal throw. Any new variant whose encoding collides with one of those three carriers will decode as the *existing* variant, silently, with no error and no test failure unless a round-trip test is written for it.

Sources: [ffi_value.dart](packages/zuraffa_ffi_platform/lib/src/ffi_value.dart#L22-L31)

## Why i64 Sets the Precedent

The i64 variant is the template for every future extension because it demonstrates the one non-obvious constraint of the channel: payloads cannot carry a `BigInt` losslessly, so 64-bit integers travel as decimal strings and are parsed back with `BigInt.parse`. The comment on `encode()` states this explicitly, and the test suite pins the behavior at the exact boundary where a double would lose precision — `9007199254740993`, one above `2^53`.

Sources: [ffi_value.dart](packages/zuraffa_ffi_platform/lib/src/ffi_value.dart#L10-L18), [ffi_value_test.dart](packages/zuraffa_ffi/test/ffi_value_test.dart#L10-L18)

Two consequences follow. First, the `String` carrier is already claimed: any new variant that encodes to a bare `String` is indistinguishable from i64 on the return path. Second, the precedent for *widening* the carrier set is set — the envelope already accepts arbitrary `Object?` payloads inside a `Map<String, Object?>`, so structured carriers such as `List` and `Map` are representable in the transport without any envelope change. The only thing that rejects them today is `decode()` itself, which throws `malformed_value` for a list payload; that rejection is asserted in the test suite as intended behavior, not as an oversight.

Sources: [platform_ffi_envelope.dart](packages/zuraffa_ffi_platform/lib/src/platform_ffi_envelope.dart#L78-L91), [ffi_service_test.dart](packages/zuraffa_ffi/test/ffi_service_test.dart#L148-L156)

## The Extension Recipe

The sequence below is ordered so that the compiler catches the incomplete step. Steps 1 and 2 are the only mandatory edits; steps 3 through 5 are what keep the extension honest.

```mermaid
flowchart TD
    S1["1. Declare subtype<br/>class FfiX extends FfiValue"] --> S2["2. Extend encode() switch<br/>compiler forces this"]
    S2 --> S3{"3. Carrier already claimed?"}
    S3 -- "yes (int/double/String)" --> S3a["Choose a tagged carrier<br/>Map with 'type' key"]
    S3 -- "no (List/Map)" --> S4
    S3a --> S4["4. Extend decode()<br/>before the terminal throw"]
    S4 --> S5["5. Export from zuraffa_ffi.dart<br/>show clause"]
    S5 --> S6["6. Round-trip test +<br/>malformed_value regression"]
    S6 --> S7["7. Adapter ports need no edit<br/>they map encode/decode generically"]
```

Step 3 is the decision point. If the new variant's natural primitive representation is already occupied, the honest options are a tagged carrier — a `Map<String, Object?>` with a discriminator key, decoded before the primitive checks — or a compound encoding such as a two-element `List`. Both are compatible with the envelope, which only requires that the top-level payload be a `Map` and that an `error` key be absent. What is *not* available is widening an existing carrier's meaning: making `String` decode as something other than i64 would break every i64 already in flight and would contradict the round-trip test that pins it.

Sources: [platform_ffi_envelope.dart](packages/zuraffa_ffi_platform/lib/src/platform_ffi_envelope.dart#L54-L92), [ffi_value.dart](packages/zuraffa_ffi_platform/lib/src/ffi_value.dart#L20-L31)

Step 5 is easy to forget and impossible to catch locally, because the umbrella scenario treats a missing export as a failure of the *entry point*, not of the value model. The app-facing library re-exports the platform package through an explicit `show` clause listing each variant by name, so a new subtype is invisible to consumers until it is added there. The scenario that guards this is the same one that guards `FfiValue` itself: a probe that decodes `1` and asserts the result `is FfiI32`.

Sources: [zuraffa_ffi.dart](packages/zuraffa_ffi/lib/zuraffa_ffi.dart#L13-L25), [a1_subject.dart](lib/tdd/002-one-dependency-umbrella/a1_subject.dart#L49-L61), [a1_subject.dart](lib/tdd/002-one-dependency-umbrella/a1_subject.dart#L109-L112)

## Worked Extension: A Vector Variant

The following is an illustrative sketch, not code present in the repository; it exists to show the shape of a conforming extension and where each edit lands. A hypothetical `FfiVec` carrying a `List<double>` cannot encode to a bare `List` without colliding with the terminal throw, so it encodes to a tagged map and decodes ahead of the primitive checks.

```dart
// ffi_value.dart — illustrative
class FfiVec extends FfiValue {
  final List<double> values;
  const FfiVec(this.values);
}

// encode() switch arm
FfiVec(:final values) => <String, Object?>{'vec': values},

// decode() — placed before the int/double/String checks
if (raw is Map && raw['vec'] is List) {
  return FfiVec(List<double>.from(raw['vec'] as List));
}
```

Three properties make this conforming. The `encode()` arm is inside the exhaustive switch, so the compiler verified it. The `decode()` arm is *prepended*, so it cannot shadow or be shadowed by the primitive sniffing. And the carrier is a `Map`, which the envelope already tolerates inside `values`, so no adapter and no envelope edit is required. The cost is a slight asymmetry — `FfiVec` is the only variant whose encoded form is not a primitive — and that cost is the price of not breaking i64.

Sources: [ffi_value.dart](packages/zuraffa_ffi_platform/lib/src/ffi_value.dart#L13-L31)

## Compatibility Rules

| Change | Contract impact | Who must change | Verdict |
|---|---|---|---|
| Add subtype + switch arm + decode arm + export | Additive | `ffi_value.dart`, umbrella export, tests | Safe |
| Add subtype without export | Additive but unreachable | Umbrella export | Incomplete — umbrella scenario fails |
| Reuse the `String` carrier for a new variant | Breaking | Every i64 consumer | Reject |
| Reorder `decode()` checks | Breaking | Any payload relying on current precedence | Reject |
| Replace exhaustive switch with overrides | Weakening | Nothing — and that is the problem | Reject |
| Widen the envelope payload contract | Breaking | All three adapters | Reject |

Sources: [ffi_value.dart](packages/zuraffa_ffi_platform/lib/src/ffi_value.dart#L7-L31), [platform_ffi_envelope.dart](packages/zuraffa_ffi_platform/lib/src/platform_ffi_envelope.dart#L78-L91)

The through-line is that the sealed hierarchy plus the exhaustive switch is what converts a class of runtime regressions into build failures, and the explicit `show` list is what converts a silent unreachability into a scenario failure. Both mechanisms are cheap to preserve and expensive to reconstruct, so an extension that requires removing either one is a signal that the extension is the wrong shape rather than that the contract is too tight.

Sources: [ffi_value.dart](packages/zuraffa_ffi_platform/lib/src/ffi_value.dart#L1-L18), [zuraffa_ffi.dart](packages/zuraffa_ffi/lib/zuraffa_ffi.dart#L18-L25)

## Verifying the Extension

The existing suite already covers the three behaviors an extension must not disturb: per-variant encoding, i64 round-trip through the decimal string, and rejection of undecodable payloads with the typed `malformed_value` failure. A conforming extension adds a fourth case — a round-trip for the new variant — and leaves the other three untouched. If the malformed-payload test starts failing after an extension, the new `decode()` arm is too greedy; if the i64 test starts failing, a carrier has been double-claimed.

Sources: [ffi_value_test.dart](packages/zuraffa_ffi/test/ffi_value_test.dart#L5-L23), [ffi_service_test.dart](packages/zuraffa_ffi/test/ffi_service_test.dart#L134-L157)

Because the value codec is exercised only through the adapters, the round-trip test is the cheapest place to prove an extension end to end: it covers `encode()`, the carrier's survival through the envelope's `Map<String, Object?>` handling, and `decode()`, without requiring a native module or a platform channel. Adapter-level verification is then a formality, since all three adapters apply the same two generic maps and contain no per-variant logic.

Sources: [android_ffi_port.dart](packages/zuraffa_ffi_android/lib/src/android_ffi_port.dart#L43-L57), [ios_ffi_port.dart](packages/zuraffa_ffi_ios/lib/src/ios_ffi_port.dart#L46-L56), [macos_ffi_port.dart](packages/zuraffa_ffi_macos/lib/src/macos_ffi_port.dart#L46-L56)

## Where to Go Next

If the extension is a new *transport* rather than a new value, the seam to read is [The Platform Envelope: Timeouts, Payload Decoding, Error Funneling](11-the-platform-envelope-timeouts-payload-decoding-error-funneling), which defines what a payload may contain. If the extension must be reachable from the app-facing package, [Public API Surface Reference](24-public-api-surface-reference) enumerates the export surface that must be updated in lockstep. For the full scalar baseline and the channel encoding rationale, return to [FfiValue Scalar Model and Channel Encoding](13-ffivalue-scalar-model-and-channel-encoding); for adding a platform that must decode the new variant, see [Adding a New Platform Adapter](25-adding-a-new-platform-adapter).