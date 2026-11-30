This page walks a first-time integrator through building the smallest working `zuraffa_ffi` application in four sequential stages: adding the umbrella dependency, wiring a platform channel and `FfiPort` via dependency injection, compiling a WebAssembly module through `FfiService`, and invoking exports before unloading the module. By the end of this walkthrough, you will have a complete, type-safe FFI loop that requires zero native build configuration (no Podfile or Gradle changes) and surfaces structured, typed errors at every boundary.

## Prerequisites and Zero Native Configuration
Before adding the package, ensure your Dart SDK environment satisfies **`^3.11.0`**, which is the lower bound declared across the federated package family. Because `zuraffa_ffi` is a **pure-Dart orchestration layer** rather than a compiled native plugin, it ships no `.so`, `.a`, `.dylib`, or `.framework` binaries and requires no modifications to your Android `build.gradle`, iOS/macOS `Podfile`, or Xcode project settings; instead, the adapters wrap a Dart transport callback (`ChannelInvoke`) that your application supplies at startup.
Sources: [pubspec.yaml](pubspec.yaml#L8-L16), [README.md](README.md#L41-L43)

The following diagram illustrates the four-step flow you will implement in this guide, from declaring the single umbrella dependency down to invoking and unloading a compiled module through your host-supplied transport:

```mermaid
flowchart LR
    Step1["1. Install<br/>zuraffa_ffi: ^7.6.1"] --> Step2["2. Wire<br/>Platform Channel + FfiPort<br/>(via GetIt DI)"]
    Step2 --> Step3["3. Compile<br/>FfiService.compile(id, bytes)"]
    Step3 --> Step4["4. Call & Unload<br/>FfiService.call(id, export, args)<br/>FfiService.unload(id)"]
    Step2 -.->|Unwired fallback| ErrPort["FfiException: port_not_wired"]
    Step2 -.->|Missing channel callback| ErrChan["PlatformFfiException: channel_not_wired"]
    Step3 -.->|Duplicate ID| ErrDup["FfiException: already_compiled"]
    Step4 -.->|Unknown ID| ErrMissing["FfiException: not_compiled"]
```

---

## Step 1: Install the Umbrella Dependency
Add a single dependency entry, **`zuraffa_ffi`**, to your application's `pubspec.yaml`. As of the current mono-version release **`7.6.1`**, `zuraffa_ffi` transitively depends on the shared platform core (`zuraffa_ffi_platform`) and all three platform adapters (`zuraffa_ffi_android`, `zuraffa_ffi_ios`, and `zuraffa_ffi_macos`), eliminating the need to list five separate packages in your manifest.

```yaml
# pubspec.yaml
dependencies:
  zuraffa_ffi: ^7.6.1
```

Once resolved with `dart pub get` (or `flutter pub get`), a single import statement brings the entire API surface into scope: `FfiService`, `registerFfiDependencies`, the `FfiPort` contract (`FfiPort`, `FfiModule`, `FfiValue` and its four scalar subtypes, `FfiException`), and the three platform registration functions (`registerAndroidFfiDependencies`, `registerIosFfiDependencies`, `registerMacosFfiDependencies`).

```dart
import 'package:zuraffa_ffi/zuraffa_ffi.dart';
```

| Package | Role When Installing `zuraffa_ffi` | Version |
| --- | --- | --- |
| `zuraffa_ffi` | **Umbrella entry point** re-exporting the service, DI helper, platform core, and adapters | `7.6.1` |
| `zuraffa_ffi_platform` | **Shared core** defining `FfiPort`, `FfiModule`, `FfiValue`, `FfiException`, and `PlatformFfiEnvelope` | `7.6.1` |
| `zuraffa_ffi_android` | **Android adapter** providing `AndroidFfiChannel`, `AndroidFfiPort`, and `registerAndroidFfiDependencies` | `7.6.1` |
| `zuraffa_ffi_ios` | **iOS adapter** providing `IosFfiChannel`, `IosFfiPort`, and `registerIosFfiDependencies` | `7.6.1` |
| `zuraffa_ffi_macos` | **macOS adapter** providing `MacosFfiChannel`, `MacosFfiPort`, and `registerMacosFfiDependencies` | `7.6.1` |

Sources: [pubspec.yaml](packages/zuraffa_ffi/pubspec.yaml#L5-L20), [zuraffa_ffi.dart](packages/zuraffa_ffi/lib/zuraffa_ffi.dart#L1-L28)

---

## Step 2: Wire the Platform Adapter and Service
Wiring `zuraffa_ffi` connects two dependency-injection registrations on your `GetIt` container in order: first, register the platform-specific **`FfiPort`** with a concrete **`ChannelInvoke`** transport callback; second, register **`FfiService`** so it resolves that `FfiPort`. At the transport layer, a `ChannelInvoke` is simply an async or synchronous function matching `FutureOr<Object?> Function(String method, Map<String, Object?> args)`, where `method` is one of `'isSupported'`, `'compile'`, `'invoke'`, or `'unload'`.

### Platform Selection and Channel Construction
Each platform adapter exposes a typed channel wrapper (`AndroidFfiChannel`, `IosFfiChannel`, or `MacosFfiChannel`) that wraps your `invoke` callback inside `PlatformFfiEnvelope`. The envelope enforces a configurable **`timeout`** (defaulting to **`30 seconds`**) and funnels native error maps or thrown exceptions into platform-specific typed exceptions.

| Platform | Registration Helper | Channel Class | Port Implementation |
| --- | --- | --- | --- |
| **Android** | `registerAndroidFfiDependencies(getIt, channel: ..., timeout: ...)` | `AndroidFfiChannel` | `AndroidFfiPort` |
| **iOS** | `registerIosFfiDependencies(getIt, channel: ..., timeout: ...)` | `IosFfiChannel` | `IosFfiPort` |
| **macOS** | `registerMacosFfiDependencies(getIt, channel: ..., timeout: ...)` | `MacosFfiChannel` | `MacosFfiPort` |

For example, on Android you instantiate `AndroidFfiChannel` with your native transport function and pass it to `registerAndroidFfiDependencies`, which binds an `AndroidFfiPort` as a lazy singleton `FfiPort` on `GetIt`. You then call `registerFfiDependencies(getIt)` to bind `FfiService` backed by that registered `FfiPort`. Alternatively, in pure-Dart tests or custom host environments, you can bypass the platform adapters entirely by implementing `FfiPort` directly (or passing a custom `port` into `registerFfiDependencies(getIt, port: myPort)`) or constructing `FfiService(port: myPort)` directly.

```dart
import 'dart:typed_data';
import 'package:zuraffa/zuraffa.dart';
import 'package:zuraffa_ffi/zuraffa_ffi.dart';

Future<void> bootstrapApp() async {
  final getIt = GetIt.instance;

  // 1. Wire the Android adapter with a host-supplied ChannelInvoke
  registerAndroidFfiDependencies(
    getIt,
    channel: AndroidFfiChannel(
      invoke: (String method, Map<String, Object?> args) async {
        // Delegate to your native WebAssembly runtime via MethodChannel / JNI / FFI
        return {'supported': true};
      },
      timeout: const Duration(seconds: 30),
    ),
  );

  // 2. Register FfiService on GetIt (resolves the registered FfiPort)
  registerFfiDependencies(getIt);

  final service = getIt<FfiService>();
  final isSupported = await service.supported(); // -> true
}
```

If you skip Step 2 entirely—either by calling `registerFfiDependencies(getIt)` without registering a platform adapter first, or by calling `registerAndroidFfiDependencies(getIt)` without supplying a `channel`—the library does not crash with a null pointer error. Instead, it installs safe placeholder implementations that throw typed exceptions with codes **`port_not_wired`** (`FfiException`) or **`channel_not_wired`** (`AndroidFfiException` / `IosFfiException` / `MacosFfiException`) when invoked.

Sources: [register.dart](packages/zuraffa_ffi_android/lib/src/register.dart#L12-L35), [android_ffi_channel.dart](packages/zuraffa_ffi_android/lib/src/android_ffi_channel.dart#L8-L44), [ffi_service.dart](packages/zuraffa_ffi/lib/src/ffi_service.dart#L62-L110), [android_ffi_adapter_test.dart](packages/zuraffa_ffi_android/test/android_ffi_adapter_test.dart#L12-L36)

---

## Step 3: Compile a Module
With `FfiService` wired and resolved, compiling a WebAssembly module binds a raw byte buffer (`Uint8List`) to a unique string **`id`**. Calling `service.compile(id: ..., bytes: ...)` delegates to `FfiPort.compile`, stores the returned **`FfiModule`** (which holds `id` and `byteLength`) in an internal registry, and returns the handle.

```dart
import 'dart:typed_data';

Future<FfiModule> loadModule(FfiService service) async {
  final wasmBytes = Uint8List.fromList([1, 2, 3]); // Your compiled .wasm bytes
  return service.compile(id: 'demo', bytes: wasmBytes);
}
```

`FfiService` enforces two **non-recoverable** lifecycle rules before forwarding to the platform port. If you attempt to compile a module with an `id` that is already present in `service.compiledModules`, `FfiService` immediately throws an **`FfiException`** with code **`already_compiled`**. Once compiled, the module remains active until explicitly unloaded via `service.unload(id: 'demo')`.

Sources: [ffi_service.dart](packages/zuraffa_ffi/lib/src/ffi_service.dart#L15-L34), [ffi_module.dart](packages/zuraffa_ffi_platform/lib/src/ffi_module.dart#L1-L9)

---

## Step 4: Call an Export and Unload
To execute a compiled module, pass its **`id`**, the target **`export`** name, and an optional list of **`FfiValue`** arguments to **`service.call(...)`**. Under the hood, `FfiService.call` first verifies that `id` exists in its registry (throwing a non-recoverable **`FfiException`** with code **`not_compiled`** if missing), encodes each argument via `FfiValue.encode()`, routes the request through `port.invoke`, and decodes the returned list of raw channel values back into `FfiValue` objects.

The initial value model supports four WebAssembly numeric scalars: **`FfiI32`** (`int`), **`FfiI64`** (`BigInt`, encoded as a decimal `String` across the channel), **`FfiF32`** (`double`), and **`FfiF64`** (`double`). When your application finishes using a module, calling **`service.unload(id: 'demo'`)** removes it from both the native runtime and the `FfiService` registry.

```dart
import 'dart:typed_data';
import 'package:zuraffa_ffi/zuraffa_ffi.dart';

Future<void> runModuleLifecycle(FfiService service) async {
  // 3. Compile
  final module = await service.compile(
    id: 'demo',
    bytes: Uint8List.fromList([1, 2, 3]),
  );
  print('Compiled module ${module.id} (${module.byteLength} bytes)');

  // 4. Call an exported function with typed scalar arguments
  final results = await service.call(
    id: 'demo',
    export: 'run',
    args: const [FfiI32(1)],
  );

  if (results.first is FfiI32) {
    print('Result: ${(results.first as FfiI32).value}');
  }

  // Release the module when done
  await service.unload(id: 'demo');
}
```

| Method on `FfiService` | Required Parameters | Return Type | Guard / Failure Behavior |
| --- | --- | --- | --- |
| `supported()` | None | `Future<bool>` | Throws `port_not_wired` if unwired; `channel_not_wired` if channel missing |
| `compile(...)` | `id: String`, `bytes: Uint8List` | `Future<FfiModule>` | Throws `already_compiled` if `id` is already registered |
| `call(...)` | `id: String`, `export: String`, `args: List<FfiValue>` | `Future<List<FfiValue>>` | Throws `not_compiled` if `id` is not registered; `timeout` if transport exceeds window |
| `unload(...)` | `id: String` | `Future<void>` | Throws `not_compiled` if `id` is not registered |

Sources: [ffi_service.dart](packages/zuraffa_ffi/lib/src/ffi_service.dart#L36-L59), [ffi_value.dart](packages/zuraffa_ffi_platform/lib/src/ffi_value.dart#L7-L60), [ffi_service_test.dart](packages/zuraffa_ffi/test/ffi_service_test.dart#L52-L107)

---

## Project Structure and Next Steps
When integrating `zuraffa_ffi` into your host application or exploring the monorepo workspace, only the umbrella package is imported by application code; the internal workspace packages remain implementation details re-exported through `package:zuraffa_ffi/zuraffa_ffi.dart`:

```text
zuraffa_ffi/                          # Pub workspace root
├── packages/
│   ├── zuraffa_ffi/                  # App-facing package (import this)
│   │   └── lib/
│   │       ├── zuraffa_ffi.dart      # Single re-export entrypoint
│   │       └── src/
│   │           └── ffi_service.dart  # FfiService + registerFfiDependencies
│   ├── zuraffa_ffi_platform/         # Shared core (FfiPort, FfiValue, Envelope)
│   ├── zuraffa_ffi_android/          # Android adapter (AndroidFfiChannel/Port)
│   ├── zuraffa_ffi_ios/              # iOS adapter (IosFfiChannel/Port)
│   └── zuraffa_ffi_macos/            # macOS adapter (MacosFfiChannel/Port)
└── pubspec.yaml                      # Workspace manifest
```

To deepen your understanding after completing this quick start, follow the catalog progression in order:

1. **Next Step**: [Choosing a Package: Umbrella, Shared Core, or Platform Adapter](3-choosing-a-package-umbrella-shared-core-or-platform-adapter) — understand when to depend on the umbrella package versus a specific layer.
2. **Lifecycle Deep Dive**: [The Module Lifecycle in Practice: Compile, Invoke, Unload](4-the-module-lifecycle-in-practice-compile-invoke-unload) — explore registry state transitions and lifecycle guards in detail.
3. **Workspace & Testing**: [Repository and Pub Workspace Map](5-repository-and-pub-workspace-map) and [Running the Test Suite Locally](6-running-the-test-suite-locally) — navigate the monorepo structure and run tests with concurrency limits.
4. **Architecture Deep Dive**: [Overview: Typed FFI for the Zuraffa Ecosystem](1-overview-typed-ffi-for-the-zuraffa-ecosystem) followed by [Federated Package Topology and the Acyclic Dependency Rule](8-federated-package-topology-and-the-acyclic-dependency-rule).