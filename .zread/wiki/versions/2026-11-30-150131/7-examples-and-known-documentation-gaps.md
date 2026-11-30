This page is the honest, beginner-facing tour of what you can actually copy-paste today, where the real working examples live, and — just as importantly — which example files in the repository are stale or empty so you do not waste an afternoon chasing an API that does not exist. The scope is deliberately narrow: runnable snippets, the lifecycle in code, adapter wiring, and a candid ledger of documentation gaps with the exact files to fix.

Sources: [example/README.md](example/README.md#L1-L22), [packages/zuraffa_ffi/test/ffi_service_test.dart](packages/zuraffa_ffi/test/ffi_service_test.dart#L1-L159)

## The One Example That Actually Runs

The most reliable example in the whole repository is not in an `example/` folder at all — it is the test harness at `packages/zuraffa_ffi/test/ffi_service_test.dart`. It defines a tiny fake port called `_RecordingPort` that implements every method of the `FfiPort` contract and records the calls, then drives a real `FfiService` through its full lifecycle. Because it is a passing test, it is guaranteed to compile against the real API, which is exactly what a beginner needs.

```dart
class _RecordingPort implements FfiPort {
  final List<String> calls = [];

  @override
  Future<bool> isSupported() async {
    calls.add('isSupported');
    return true;
  }

  @override
  Future<FfiModule> compile({
    required String id,
    required Uint8List bytes,
  }) async {
    calls.add('compile:$id');
    return FfiModule(id: id, byteLength: bytes.lengthInBytes);
  }

  @override
  Future<List<FfiValue>> invoke({
    required String id,
    required String export,
    List<FfiValue> args = const [],
  }) async {
    calls.add('invoke:$id:$export');
    return [const FfiI32(42)];
  }

  @override
  Future<void> unload({required String id}) async {
    calls.add('unload:$id');
  }
}
```

The pattern to internalize is that **you never talk to the platform directly** — you implement (or reuse) an `FfiPort`, hand it to `FfiService`, and the service owns the module registry and the lifecycle rules. The four methods `isSupported`, `compile`, `invoke`, and `unload` are the entire contract, and the port is pure Dart, so this example runs offline with no native library present.

Sources: [ffi_service_test.dart](packages/zuraffa_ffi/test/ffi_service_test.dart#L8-L40), [ffi_port.dart](packages/zuraffa_ffi_platform/lib/src/ffi_port.dart#L9-L30)

## The Lifecycle in Code: Compile, Call, Unload

The same test file shows the three-step lifecycle that the rest of the documentation refers to. You `compile` bytes under an `id`, `call` an exported function with typed `FfiValue` arguments, and `unload` to release the module. The service returns typed failures — not nulls, not hangs — when you break the sequence.

```dart
final module = await service.compile(
  id: 'demo',
  bytes: Uint8List.fromList([1, 2, 3]),
);

expect(module.byteLength, 3);
expect(service.compiledModules, contains('demo'));

final results = await service.call(
  id: 'demo',
  export: 'run',
  args: const [FfiI32(1)],
);

expect(results.single, isA<FfiI32>());
expect((results.single as FfiI32).value, 42);
```

The diagram below shows the same flow as a state machine, including the two guard rails the service enforces for you: calling before compiling raises `not_compiled`, and compiling the same `id` twice raises `already_compiled`. Both are non-recoverable typed failures, so a mistake surfaces immediately instead of corrupting the registry.

```mermaid
flowchart TD
    A["service.compile(id, bytes)"] --> B{"id already in registry?"}
    B -- yes --> C["FfiException: already_compiled"]
    B -- no --> D["port.compile -> FfiModule<br/>stored in registry"]
    D --> E["service.call(id, export, args)"]
    E --> F{"id compiled?"}
    F -- no --> G["FfiException: not_compiled"]
    F -- yes --> H["port.invoke -> List<FfiValue>"]
    H --> I["service.unload(id)"]
    I --> J["port.unload + registry.remove"]
```

The full set of behaviors — including the `port_not_wired` failure when no adapter was registered — is asserted in the same file, so it doubles as executable documentation for the failure taxonomy.

Sources: [ffi_service_test.dart](packages/zuraffa_ffi/test/ffi_service_test.dart#L52-L131), [ffi_service.dart](packages/zuraffa_ffi/lib/src/ffi_service.dart#L20-L59)

## Wiring a Real Platform Adapter

For a real app you do not write a fake port — you register the adapter for the running platform and let it supply the `FfiPort`. The adapter READMEs carry the accurate, copy-pasteable wiring snippet. The Android version below is representative; iOS and macOS are identical apart from the helper and channel names.

```dart
import 'package:zuraffa/zuraffa.dart';
import 'package:zuraffa_ffi_android/zuraffa_ffi_android.dart';

void register() {
  registerAndroidFfiDependencies(
    GetIt.instance,
    channel: AndroidFfiChannel(
      invoke: (method, args) => nativeBridge.call(method, args),
    ),
  );
}
```

The key idea for a beginner is that **the transport is injected, not bundled**. You supply a `ChannelInvoke` function — a closure that forwards `(method, args)` to your native bridge — and the adapter wraps it in the shared envelope that handles timeouts, payload decoding, and error funneling. If you forget to inject a channel, every call surfaces a typed `channel_not_wired` failure rather than hanging, which is the same defensive posture the service takes with `port_not_wired`.

Sources: [zuraffa_ffi_android/README.md](packages/zuraffa_ffi_android/README.md#L12-L27), [register.dart](packages/zuraffa_ffi_android/lib/src/register.dart#L12-L35), [zuraffa_ffi_ios/README.md](packages/zuraffa_ffi_ios/README.md#L12-L27), [zuraffa_ffi_macos/README.md](packages/zuraffa_ffi_macos/README.md#L12-L27)

## The Value Model in Practice

Arguments and return values cross the boundary as `FfiValue` scalars. The model ships four numeric types, and the codec is symmetric: `encode()` turns a value into a channel primitive, and `FfiValue.decode()` turns a primitive back into a value. The one asymmetry worth memorizing is that **64-bit integers travel as decimal strings**, because a channel payload cannot carry a `BigInt` losslessly.

| Type | Dart field | Encodes to | Decodes from |
| --- | --- | --- | --- |
| `FfiI32` | `int value` | `int` | `int` |
| `FfiI64` | `BigInt value` | decimal `String` | `String` |
| `FfiF32` | `double value` | `double` | `double` |
| `FfiF64` | `double value` | `double` | `double` |

The test file proves the round-trip and the rejection path: a value that is not an `int`, `double`, or decimal `String` decodes to a typed `malformed_value` failure instead of throwing something opaque.

Sources: [ffi_value.dart](packages/zuraffa_ffi_platform/lib/src/ffi_value.dart#L7-L60), [ffi_service_test.dart](packages/zuraffa_ffi/test/ffi_service_test.dart#L134-L157)

## Known Documentation Gaps

This is the part a beginner most needs, because the repository currently ships example surfaces that contradict the real API. The table below is the full ledger, verified against source, with the exact file to fix in each case.

| Gap | What the docs say | What the code actually does | File to fix |
| --- | --- | --- | --- |
| **Non-existent `ZuraffaFfi` API** | `ZuraffaFfi.open('libzuraffa_native.dylib')` then `lib.version()` | No such class exists; the entry point is `FfiService(port: ...)` | [example/README.md](example/README.md#L9-L18) |
| **Version drift (root)** | `zuraffa_ffi: ^7.3.2` | All five members ship at `7.6.1` | [README.md](README.md#L28) |
| **Version drift (package)** | `zuraffa_ffi: ^0.2.1` | Package version is `7.6.1` | [packages/zuraffa_ffi/README.md](packages/zuraffa_ffi/README.md#L15) |
| **Empty example stubs** | `// zuraffa_ffi entrypoint` with no body | Real usage lives in the test harness | [packages/zuraffa_ffi/example/README.md](packages/zuraffa_ffi/example/README.md#L1-L14) |
| **Empty platform example stub** | `// zuraffa_ffi_platform entrypoint` | No runnable snippet | [packages/zuraffa_ffi_platform/example/README.md](packages/zuraffa_ffi_platform/example/README.md#L1-L14) |
| **Empty adapter example stubs** | `// zuraffa_ffi_<platform> entrypoint` | The accurate snippet is in each package's top-level README | [packages/zuraffa_ffi_android/example/README.md](packages/zuraffa_ffi_android/example/README.md#L1-L14) |

The most damaging of these is the first row. The root `example/README.md` shows a `ZuraffaFfi.open(...)` call and a `version()` method that appear nowhere in `lib/` — the real public surface is the `FfiService` facade plus the re-exported port, value, exception, and registration helpers. A beginner who copies that snippet will hit a compile error on line one. Until it is corrected, treat the test harness as the canonical example and the package READMEs as the canonical wiring reference.

Sources: [example/README.md](example/README.md#L7-L22), [zuraffa_ffi.dart](packages/zuraffa_ffi/lib/zuraffa_ffi.dart#L14-L27), [pubspec.yaml](packages/zuraffa_ffi/pubspec.yaml#L5), [README.md](README.md#L26-L29), [packages/zuraffa_ffi/README.md](packages/zuraffa_ffi/README.md#L13-L16)

## What the One-Dependency Umbrella Really Means

One more piece of "documentation" that is easy to misread is the umbrella promise: adding `zuraffa_ffi` alone is supposed to give you the contract and all three adapters. That is not marketing — it is enforced by a generated acceptance test and its paired subject, which import the single entry point and exercise every exported symbol. The subject file even contains a clean `EchoFfiPort` you can read as a second, minimal example of the port contract.

```dart
const List<String> umbrellaParts = <String>[
  'FfiPort',
  'FfiModule',
  'FfiValue',
  'FfiException',
  'FfiService',
  'registerFfiDependencies',
  'registerAndroidFfiDependencies',
  'registerIosFfiDependencies',
  'registerMacosFfiDependencies',
];
```

If any one of those nine names stops being reachable from `package:zuraffa_ffi/zuraffa_ffi.dart`, the test goes red. So the umbrella claim is verifiable, and the list above is effectively the checklist of what your single import buys you.

Sources: [a1_subject.dart](lib/tdd/002-one-dependency-umbrella/a1_subject.dart#L51-L61), [a1_subject.dart](lib/tdd/002-one-dependency-umbrella/a1_subject.dart#L26-L47), [zuraffa_ffi.dart](packages/zuraffa_ffi/lib/zuraffa_ffi.dart#L8-L27)

## Where to Go Next

You now have a runnable example (the test harness), the lifecycle in code, the adapter-wiring snippet, the value model, and an honest map of which example files to distrust. To turn the lifecycle sketch into a full mental model, read [The Module Lifecycle in Practice: Compile, Invoke, Unload](4-the-module-lifecycle-in-practice-compile-invoke-unload). To see the exact list of exported symbols you are relying on, continue to [Public API Surface Reference](24-public-api-surface-reference). And if you want to understand why the stubs and drift exist — the spec-driven workflow that generates tests and subjects — the next stop is [Spec Records and Acceptance Scenarios](16-spec-records-and-acceptance-scenarios).