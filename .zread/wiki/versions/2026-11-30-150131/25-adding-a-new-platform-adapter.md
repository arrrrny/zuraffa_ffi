An adapter in this repository is not a Flutter plugin. It is a **pure-Dart binding layer**: a typed exception class, a channel that delegates all transport mechanics to the shared envelope, a port that translates the platform-neutral `FfiPort` contract into channel calls, and a registration helper that wires the port into `GetIt`. Native code, Podfiles, and Gradle files do not live here — the host application supplies the transport through an injected `ChannelInvoke` seam. This page is the complete, verifiable procedure for adding a fourth (or fifth) adapter — call it `zuraffa_ffi_windows` — without breaking the acyclic family graph or the mono-version publish pipeline.

Sources: [zuraffa_ffi_macos.dart](packages/zuraffa_ffi_macos/lib/zuraffa_ffi_macos.dart#L1-L9), [README.md](packages/zuraffa_ffi_macos/README.md#L1-L27)

## The Contract You Are Implementing

Everything an adapter does is bounded by two seams that already exist in `zuraffa_ffi_platform`. The first is `FfiPort`, an abstract class with exactly four operations — `isSupported`, `compile`, `invoke`, `unload` — declared as pure Dart with no transport vocabulary in its signatures. The second is `PlatformFfiEnvelope`, the shared machinery that every adapter call funnels through: it applies the timeout, decodes success payloads into a map, converts native error payloads and thrown transport failures into the *calling adapter's own* exception type, and guarantees a typed `timeout` failure. The envelope deliberately knows nothing about any platform; it receives four callbacks — `invoke`, `onTyped`, `mapNativeError`, `isTypedError` — and the adapter's entire taxonomy is expressed as data behind those callbacks.

Sources: [ffi_port.dart](packages/zuraffa_ffi_platform/lib/src/ffi_port.dart#L6-L30), [platform_ffi_envelope.dart](packages/zuraffa_ffi_platform/lib/src/platform_ffi_envelope.dart#L34-L52)

```mermaid
flowchart LR
  A[FfiService<br/>registry + lifecycle guard] --> B[FfiPort<br/>platform-neutral contract]
  B --> C[WindowsFfiPort<br/>your new adapter]
  C --> D[WindowsFfiChannel<br/>taxonomy as data]
  D --> E[PlatformFfiEnvelope<br/>timeout · decode · error funnel]
  E --> F[ChannelInvoke<br/>injected by the host app]
  F --> G[(Native WASM engine)]
```

The diagram's prerequisite is the dependency direction: `FfiService` depends on the port, the port depends on the channel, the channel depends on the envelope, and the envelope depends only on an injected function. Nothing in that chain depends back on the app-facing package, which is precisely the invariant the family's generated tests enforce.

Sources: [ffi_service.dart](packages/zuraffa_ffi/lib/src/ffi_service.dart#L6-L13), [platform_ffi_envelope.dart](packages/zuraffa_ffi_platform/lib/src/platform_ffi_envelope.dart#L3-L8)

## Step 1 — Scaffold the Package Skeleton

Create `packages/zuraffa_ffi_windows` with the same six-part layout every adapter uses. The manifest declares exactly two runtime dependencies — `zuraffa` (for `GetIt`) and `zuraffa_ffi_platform` (for the contract and the envelope) — and **never** `zuraffa_ffi`, because the app-facing package depends on the adapters and the reverse edge would make the graph cyclic. The `resolution: workspace` line is mandatory inside the repository; the publish pipeline strips it, and `scripts/restore_dev_setup.sh` puts it back.

| File | Responsibility | Reference implementation |
| --- | --- | --- |
| `lib/src/windows_ffi_exception.dart` | Typed failure carrying `code`, `message`, `recoverable` | `MacosFfiException` |
| `lib/src/windows_ffi_channel.dart` | Envelope wrapper + `recoverableCodes` data set | `MacosFfiChannel` |
| `lib/src/windows_ffi_port.dart` | `FfiPort` implementation over the channel | `MacosFfiPort` |
| `lib/src/register.dart` | `registerWindowsFfiDependencies(GetIt, {channel, timeout})` | `registerMacosFfiDependencies` |
| `lib/zuraffa_ffi_windows.dart` | Barrel exporting all four | `zuraffa_ffi_macos.dart` |
| `test/windows_ffi_adapter_test.dart` | Five-case harness over a fake channel | `macos_ffi_adapter_test.dart` |

Sources: [pubspec.yaml](packages/zuraffa_ffi_macos/pubspec.yaml#L12-L19), [pubspec.yaml](packages/zuraffa_ffi_macos/pubspec.yaml#L31-L31), [restore_dev_setup.sh](scripts/restore_dev_setup.sh#L15-L20)

## Step 2 — Write the Typed Exception

The exception is a plain immutable value object with a `const` constructor and a `toString` that names the type, the code, and the recoverability flag. There is no inheritance from `FfiException` and no shared base class: the envelope's `onTyped` factory is a *typedef* returning `Exception`, precisely so the core never invents an exception type of its own. This is why each adapter can evolve its taxonomy independently while the envelope stays untouched.

```dart
/// The typed native failure on Windows.
class WindowsFfiException implements Exception {
  final String code;
  final String message;
  final bool recoverable;

  const WindowsFfiException(
    this.code,
    this.message, {
    required this.recoverable,
  });

  @override
  String toString() =>
      'WindowsFfiException($code, recoverable: $recoverable): $message';
}
```

Sources: [macos_ffi_exception.dart](packages/zuraffa_ffi_macos/lib/src/macos_ffi_exception.dart#L1-L17), [platform_ffi_envelope.dart](packages/zuraffa_ffi_platform/lib/src/platform_ffi_envelope.dart#L10-L16)

## Step 3 — Write the Channel as Pure Data

The channel is the smallest file in the adapter and the one most often over-engineered. It holds a `recoverableCodes` set, the injected `invoke`, and a `timeout` defaulting to 30 seconds; its `call` method constructs a `PlatformFfiEnvelope` and forwards. Three hooks must be supplied, and each has a distinct failure mode if omitted:

| Hook | Contract | Consequence of omission |
| --- | --- | --- |
| `onTyped` | Builds the adapter's exception from `(code, message, recoverable)` | Envelope cannot compile — required parameter |
| `mapNativeError` | Returns a typed exception for a native code, or `null` to fall through | Unmapped codes fall back to `onTyped(code, message, recoverable: false)` |
| `isTypedError` | Recognizes the adapter's own exception so it is not double-wrapped | A typed failure thrown inside `invoke` becomes `channel_error` |

Sources: [macos_ffi_channel.dart](packages/zuraffa_ffi_macos/lib/src/macos_ffi_channel.dart#L8-L44), [platform_ffi_envelope.dart](packages/zuraffa_ffi_platform/lib/src/platform_ffi_envelope.dart#L70-L77), [platform_ffi_envelope.dart](packages/zuraffa_ffi_platform/lib/src/platform_ffi_envelope.dart#L94-L102)

The `recoverableCodes` set is the adapter's entire policy surface. The scaffold ships the same four codes on every platform — `user_cancelled`, `api_unavailable`, `not_supported`, `timeout` — and treats every other code, including unknown ones, as non-recoverable while preserving it verbatim. Divergence between adapters is expected and legitimate; that is the reason the set is per-package data rather than a shared constant.

Sources: [macos_ffi_channel.dart](packages/zuraffa_ffi_macos/lib/src/macos_ffi_channel.dart#L9-L16), [android_ffi_channel.dart](packages/zuraffa_ffi_android/lib/src/android_ffi_channel.dart#L9-L16), [ios_ffi_channel.dart](packages/zuraffa_ffi_ios/lib/src/ios_ffi_channel.dart#L9-L16)

## Step 4 — Implement the Port Over the Wire Protocol

The port is a mechanical translation layer, and its exactness is the contract. Each `FfiPort` method maps to one named channel method with a fixed argument map and a fixed result key. The adapter must encode arguments through `FfiValue.encode()` and decode results through `FfiValue.decode()`; it must never invent its own scalar representation, because `i64` travels as a decimal string and the codec is the single source of truth for that rule.

| Port method | Channel method | Arguments sent | Result key read | Fallback / failure |
| --- | --- | --- | --- | --- |
| `isSupported()` | `isSupported` | `{}` | `supported` | `false` when absent or not `true` |
| `compile(id, bytes)` | `compile` | `id`, `bytes` | `byteLength` | `bytes.lengthInBytes` when absent |
| `invoke(id, export, args)` | `invoke` | `id`, `export`, `args` (encoded) | `values` | typed `malformed_response` when not a `List` |
| `unload(id)` | `unload` | `id` | — | result ignored |

Sources: [macos_ffi_port.dart](packages/zuraffa_ffi_macos/lib/src/macos_ffi_port.dart#L15-L62), [ffi_value.dart](packages/zuraffa_ffi_platform/lib/src/ffi_value.dart#L10-L31)

Two details separate a correct port from a subtly wrong one. First, `compile` must tolerate a native engine that omits `byteLength`, falling back to the byte count it already holds rather than throwing. Second, `invoke` must reject a missing value list with the adapter's *own* typed `malformed_response` — not the core's `FfiException` — so that a caller catching `WindowsFfiException` sees one consistent failure family from the whole adapter.

Sources: [macos_ffi_port.dart](packages/zuraffa_ffi_macos/lib/src/macos_ffi_port.dart#L30-L34), [macos_ffi_port.dart](packages/zuraffa_ffi_macos/lib/src/macos_ffi_port.dart#L48-L56)

## Step 5 — Write the Registration Helper

The registration helper has a three-branch wiring rule that must be reproduced exactly, because it is what makes an unwired adapter safe rather than merely late-failing. With no channel, it registers a channel whose `invoke` throws the typed `channel_not_wired` failure; with a channel and no timeout, it uses the channel as-is; with both, it rebuilds the channel over the same `invoke` with the new timeout. In all three cases it registers a lazy singleton of `FfiPort` — the port type, never the concrete class — so the app-facing service resolves against the contract.

| Input state | Registered channel | Observable behavior |
| --- | --- | --- |
| `channel == null` | Placeholder throwing `channel_not_wired` | Every call fails typed, non-recoverable |
| `channel != null`, `timeout == null` | The injected channel, untouched | Caller's own timeout applies |
| `channel != null`, `timeout != null` | Rebuilt over `channel.invoke` | Injected timeout overrides |

Sources: [register.dart](packages/zuraffa_ffi_macos/lib/src/register.dart#L12-L35), [register.dart](packages/zuraffa_ffi_android/lib/src/register.dart#L17-L34)

The unwired placeholder is not defensive decoration. It is the adapter-level counterpart of the core's `_UnwiredFfiPort`, and together they guarantee that a missing registration surfaces as a typed, non-recoverable failure at the point of use instead of a null dereference at resolve time.

Sources: [ffi_service.dart](packages/zuraffa_ffi/lib/src/ffi_service.dart#L62-L95), [macos_ffi_adapter_test.dart](packages/zuraffa_ffi_macos/test/macos_ffi_adapter_test.dart#L70-L84)

## Step 6 — Register the Adapter in the Family Graph

This is the step that code archaeology reveals and that a naive reading of the adapter folder misses: **a new adapter is not complete when its four files compile.** The family's generated tests read the shipped pubspecs and the barrel exports as the real manifest, so a new member must be declared in seven places beyond its own directory. Omit any one and the suite goes red on a graph assertion, not on adapter behavior.

```mermaid
flowchart TD
  S[Create packages/zuraffa_ffi_windows] --> W[Add to root pubspec workspace list]
  W --> U[Add dependency + export in zuraffa_ffi]
  U --> M[Add to familyPackages in family_manifest]
  M --> P[Add to umbrellaMembers in family_graph]
  P --> A1[Add to umbrellaParts + runners in a1_subject]
  A1 --> A2[Add to _healthyGraph in a2_test]
  A2 --> SC[Add to prepare_for_publish + restore_dev_setup + publish.sh]
  SC --> V[dart test --concurrency=2 across all packages]
```

| Touchpoint | What to add | Why the suite demands it |
| --- | --- | --- |
| Root `pubspec.yaml` | `packages/zuraffa_ffi_windows` under `workspace:` | Workspace resolution is how the member resolves at all |
| `packages/zuraffa_ffi/pubspec.yaml` | `zuraffa_ffi_windows: ^<version>` | A2 asserts the app package depends on every umbrella member |
| `packages/zuraffa_ffi/lib/zuraffa_ffi.dart` | `export 'package:zuraffa_ffi_windows/...';` | A1 asserts the registration helper is reachable from the one entry point |
| `lib/tdd/001.../family_manifest.dart` | Member name in `familyPackages` | The graph is read from the real manifest list |
| `lib/tdd/002.../family_graph.dart` | Member name in `umbrellaMembers` | A2 iterates this list to find missing dependencies |
| `lib/tdd/002.../a1_subject.dart` | Name in `umbrellaParts` + a runner in `defaultUmbrellaRunners` | A1 probes every declared part through the entry point |
| `test/tdd/002.../a2_test.dart` | Member and its platform edge in `_healthyGraph` | The negative cases build on this fixture |
| `scripts/prepare_for_publish.sh`, `restore_dev_setup.sh`, `publish.sh`, `PUBLISH.md` | Member name in the package lists | Mono-version bump and ordered publish must cover it |

Sources: [pubspec.yaml](pubspec.yaml#L11-L16), [zuraffa_ffi.dart](packages/zuraffa_ffi/lib/zuraffa_ffi.dart#L14-L27), [family_manifest.dart](lib/tdd/001-zuraffa-7-family-alignment/family_manifest.dart#L8-L15), [family_graph.dart](lib/tdd/002-one-dependency-umbrella/family_graph.dart#L12-L18), [a1_subject.dart](lib/tdd/002-one-dependency-umbrella/a1_subject.dart#L51-L61), [a2_test.dart](test/tdd/002-one-dependency-umbrella/a2_test.dart#L21-L32), [prepare_for_publish.sh](scripts/prepare_for_publish.sh#L27-L42), [publish.sh](scripts/publish.sh#L9-L9)

The publish order is a hard constraint, not a convention: the shared core must exist on pub.dev before the adapters can resolve it, and the adapters before the app-facing umbrella. `scripts/publish.sh` encodes that order and retries each dry-run for up to twenty minutes while pub.dev's solver catches up with a freshly published version.

Sources: [PUBLISH.md](PUBLISH.md#L8-L14), [publish.sh](scripts/publish.sh#L22-L32)

## Step 7 — Write the Adapter Test Harness

Every adapter test is the same five cases over a fake injected channel, and the fake is the entire test strategy: no native engine, no Flutter binding, no network. The suite runs offline and deterministically, which is what allows the concurrency guard to stay at two.

| Case | Fake channel behavior | Assertion |
| --- | --- | --- |
| Payload decode | Returns `{'supported': true}` | `isSupported()` is `true` |
| Value round-trip | Returns `{'values': [42]}` | Single result is `FfiI32` |
| Native taxonomy | Returns `{'error': {'code': 'not_supported', ...}}` | Typed exception, code preserved, `recoverable` true |
| Timeout | Never completes; 20 ms timeout | Typed `timeout` failure |
| Unwired | `register…(getIt)` with no channel | Typed `channel_not_wired` from the resolved port |

Sources: [macos_ffi_adapter_test.dart](packages/zuraffa_ffi_macos/test/macos_ffi_adapter_test.dart#L10-L86), [ios_ffi_adapter_test.dart](packages/zuraffa_ffi_ios/test/ios_ffi_adapter_test.dart#L10-L86)

Run the family suite with `scripts/test_all.sh`, which executes `dart test --concurrency=2` at the root and then once per member package — `dart test` only ever covers the package it runs in, so the root suite alone is not the family's suite. The repository's `dart_test.yaml` declares `concurrency: 4`, but the fleet guard requires the flag to be passed explicitly and never raised on a shared host.

Sources: [test_all.sh](scripts/test_all.sh#L1-L25), [dart_test.yaml](dart_test.yaml#L4-L8), [AGENTS.md](AGENTS.md#L153-L173)

## Before and After: What Changes in the Family

| Dimension | Before (three adapters) | After (four adapters) |
| --- | --- | --- |
| Workspace members | 5 | 6 |
| `familyPackages` entries | 5 | 6 |
| `umbrellaMembers` entries | 4 | 5 |
| `umbrellaParts` entries | 9 | 10 |
| Publish steps | 5 | 6 |
| Adapter files per platform | 4 + barrel + test | unchanged |

Sources: [family_manifest.dart](lib/tdd/001-zuraffa-7-family-alignment/family_manifest.dart#L9-L15), [family_graph.dart](lib/tdd/002-one-dependency-umbrella/family_graph.dart#L13-L18), [a1_subject.dart](lib/tdd/002-one-dependency-umbrella/a1_subject.dart#L51-L61), [publish.sh](scripts/publish.sh#L9-L9)

## Troubleshooting

| Symptom | Root cause | Fix |
| --- | --- | --- |
| A2 fails: "does not depend on zuraffa_ffi_windows" | App-facing pubspec or barrel export not updated | Add the dependency and the export |
| A1 fails: "…is not reachable from the app-facing entry point" | `umbrellaParts` / runner missing, or barrel not exporting `register…` | Add both the part name and a runner |
| A2 reports a cycle | Adapter declares `zuraffa_ffi` as a dependency | Depend on `zuraffa_ffi_platform` only |
| Every call throws `channel_error` wrapping a typed failure | `isTypedError` hook omitted from the channel | Pass `isTypedError: (e) => e is WindowsFfiException` |
| Native error codes all arrive non-recoverable | `mapNativeError` omitted or `recoverableCodes` incomplete | Supply the mapper and extend the set |
| `malformed_response` on a valid call | Port read the wrong result key | Match the wire table exactly (`values`, `byteLength`, `supported`) |
| Publish dry-run cannot resolve the new member | Core not yet propagated to pub.dev | Publish in order; the script already retries |
| `resolution: workspace` breaks a consumer | Publish branch stripped it and restore was skipped | Run `scripts/restore_dev_setup.sh` |

Sources: [a2_subject.dart](lib/tdd/002-one-dependency-umbrella/a2_subject.dart#L26-L57), [platform_ffi_envelope.dart](packages/zuraffa_ffi_platform/lib/src/platform_ffi_envelope.dart#L79-L85), [macos_ffi_port.dart](packages/zuraffa_ffi_macos/lib/src/macos_ffi_port.dart#L48-L56), [restore_dev_setup.sh](scripts/restore_dev_setup.sh#L1-L23)

## Where to Go Next

The adapter is the last layer that touches a platform; the layers above it are contract work. To understand what the adapter plugs into, read [The FfiPort Contract: A Pure-Dart Platform Seam](9-the-ffiport-contract-a-pure-dart-platform-seam) and [FfiService: Module Registry and Lifecycle Guard](10-ffiservice-module-registry-and-lifecycle-guard). For the envelope's timeout, decoding, and error-funneling semantics in full, see [The Platform Envelope: Timeouts, Payload Decoding, Error Funneling](11-the-platform-envelope-timeouts-payload-decoding-error-funneling), and for the anatomy of the four files in isolation, [Adapter Anatomy: Channel, Port, and Registration Helper](12-adapter-anatomy-channel-port-and-registration-helper). Because a new adapter changes the family graph, the change must be spec'd first: follow [Spec Records and Acceptance Scenarios](16-spec-records-and-acceptance-scenarios) and [Engine/Skin Contract, Ledgers, and Traceability](18-engine-skin-contract-ledgers-and-traceability) before writing the four files. Finally, the mono-version and ordered-publish constraints that govern the new member are covered in [Publish Pipeline and Mono-Version Policy](22-publish-pipeline-and-mono-version-policy), and the scalar encoding the port must preserve is detailed in [Extending the Value Model Without Breaking the Contract](26-extending-the-value-model-without-breaking-the-contract).