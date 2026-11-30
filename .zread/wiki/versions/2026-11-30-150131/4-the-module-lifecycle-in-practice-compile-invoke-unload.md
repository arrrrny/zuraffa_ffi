This page turns the three-call API into a concrete operational model. You will see what `compile` registers, what `invoke` requires, what `unload` releases, and which failures leave the module registry unchanged. The examples use one `FfiService` and one module id; that sequence is the public lifecycle contract.

Sources: [README.md](packages/zuraffa_ffi/README.md#L18-L33), [ffi_service.dart](packages/zuraffa_ffi/lib/src/ffi_service.dart#L6-L16)

## The lifecycle is a guarded registry

`FfiService` owns a `Map<String, FfiModule>`. The map is the service’s source of truth for whether an id is currently compiled, and `compiledModules` exposes its keys as an unmodifiable set. `call` and `unload` both check that map before touching the platform port.

Sources: [ffi_service.dart](packages/zuraffa_ffi/lib/src/ffi_service.dart#L9-L16), [ffi_service.dart](packages/zuraffa_ffi/lib/src/ffi_service.dart#L36-L59)

```mermaid
stateDiagram-v2
    [*] --> NotCompiled
    NotCompiled --> Compiled: compile succeeds
    NotCompiled --> NotCompiled: compile fails
    Compiled --> Compiled: call succeeds
    Compiled --> Compiled: duplicate compile rejected
    Compiled --> NotCompiled: unload succeeds
    Compiled --> Compiled: unload fails
    NotCompiled --> NotCompiled: call or unload rejected
```

Read the diagram as **service bookkeeping**, not as a guarantee about the host’s native state. The service records a module only after `port.compile` returns successfully, and removes it only after `port.unload` returns successfully. A platform failure therefore leaves the registry unchanged rather than partially updated.

Sources: [ffi_service.dart](packages/zuraffa_ffi/lib/src/ffi_service.dart#L20-L49)

| Operation | Service precondition | Port operation | Registry effect | Result |
| --- | --- | --- | --- | --- |
| `compile(id, bytes)` | `id` must not already be present | `port.compile` | Adds `id` after success | `FfiModule` |
| `call(id, export, args)` | `id` must be present | `port.invoke` | None | `List<FfiValue>` |
| `unload(id)` | `id` must be present | `port.unload` | Removes `id` after success | `void` |
| `supported()` | None | `port.isSupported` | None | `bool` |

Sources: [ffi_service.dart](packages/zuraffa_ffi/lib/src/ffi_service.dart#L18-L59), [ffi_port.dart](packages/zuraffa_ffi_platform/lib/src/ffi_port.dart#L9-L30)

## The inputs you actually supply

The lifecycle has a small parameter surface. The module id is the logical key used by both the service registry and the platform payload; the bytes are the WebAssembly module contents handed to the host.

| Input | Type | Role in the lifecycle |
| --- | --- | --- |
| `id` | `String` | Registry key and platform module identifier |
| `bytes` | `Uint8List` | Module contents passed to `compile` |
| `export` | `String` | Named export invoked by `call` |
| `args` | `List<FfiValue>` | Encoded scalar arguments; defaults to an empty list |
| `timeout` | `Duration` | Envelope limit for a platform call; the shared default is 30 seconds |

Sources: [ffi_service.dart](packages/zuraffa_ffi/lib/src/ffi_service.dart#L20-L43), [platform_ffi_envelope.dart](packages/zuraffa_ffi_platform/lib/src/platform_ffi_envelope.dart#L46-L52)

The family ships no native code. The adapter wraps a transport that the host supplies, so the host channel is the piece that actually performs compilation, invocation, and unloading behind the pure-Dart port contract.

Sources: [README.md](packages/zuraffa_ffi/README.md#L31-L33), [ffi_port.dart](packages/zuraffa_ffi_platform/lib/src/ffi_port.dart#L6-L10)

## Step 1: Compile and register the module

`compile` first rejects a duplicate id, then awaits the port, and only then writes the returned module into the registry. The returned `FfiModule` carries the id and byte length; it is metadata, not a native handle.

Sources: [ffi_service.dart](packages/zuraffa_ffi/lib/src/ffi_service.dart#L20-L34), [ffi_module.dart](packages/zuraffa_ffi_platform/lib/src/ffi_module.dart#L1-L8)

```dart
final module = await service.compile(
  id: 'demo',
  bytes: wasmBytes,
);
```

A second `compile` with the same id throws the typed `already_compiled` failure before the port is called. If the port itself throws, the assignment into `_modules` never runs, so the id remains unregistered and a later compile can be attempted.

Sources: [ffi_service.dart](packages/zuraffa_ffi/lib/src/ffi_service.dart#L24-L33), [ffi_service_test.dart](packages/zuraffa_ffi/test/ffi_service_test.dart#L85-L95)

On macOS, the adapter sends a `compile` payload containing `id` and `bytes`, then builds `FfiModule` from the returned `byteLength`, falling back to the input byte count when the host omits it.

Sources: [macos_ffi_port.dart](packages/zuraffa_ffi_macos/lib/src/macos_ffi_port.dart#L21-L35)

## Step 2: Invoke an export

`call` requires a registered id, delegates to `port.invoke`, and returns the port’s value list without changing the registry. Invocation is therefore a read-only step in the service’s state machine.

Sources: [ffi_service.dart](packages/zuraffa_ffi/lib/src/ffi_service.dart#L36-L43)

```dart
final results = await service.call(
  id: module.id,
  export: 'run',
  args: const [FfiI32(1)],
);
```

The macOS adapter encodes each argument, sends `id`, `export`, and `args`, and expects a `values` list in the result. Each list element is decoded into an `FfiValue`; a missing or non-list `values` field becomes a typed `malformed_response` failure.

Sources: [macos_ffi_port.dart](packages/zuraffa_ffi_macos/lib/src/macos_ffi_port.dart#L37-L57), [ffi_value.dart](packages/zuraffa_ffi_platform/lib/src/ffi_value.dart#L10-L31)

If the id was never compiled, or was already unloaded, `call` throws `not_compiled` locally and never reaches the adapter. This is the guard that makes “call before compile” a predictable typed failure rather than a platform error.

Sources: [ffi_service.dart](packages/zuraffa_ffi/lib/src/ffi_service.dart#L51-L59), [ffi_service_test.dart](packages/zuraffa_ffi/test/ffi_service_test.dart#L73-L83)

## Step 3: Unload and release the module

`unload` also requires a registered id. It awaits `port.unload` first and removes the registry entry second, so a failed unload leaves the module visible to `compiledModules`.

Sources: [ffi_service.dart](packages/zuraffa_ffi/lib/src/ffi_service.dart#L45-L49)

```dart
await service.unload(id: module.id);
```

After a successful unload, the id is no longer compiled: a subsequent `call` or `unload` throws `not_compiled`, and the same id may be compiled again. A second unload without an intervening compile is therefore a lifecycle error, not a harmless no-op.

Sources: [ffi_service.dart](packages/zuraffa_ffi/lib/src/ffi_service.dart#L45-L59), [ffi_service_test.dart](packages/zuraffa_ffi/test/ffi_service_test.dart#L97-L107)

The macOS adapter implements unload as a single channel call carrying the id. The service does not provide an automatic unload path; releasing a module is an explicit lifecycle step.

Sources: [macos_ffi_port.dart](packages/zuraffa_ffi_macos/lib/src/macos_ffi_port.dart#L59-L62)

## A complete compile, invoke, unload sequence

The following function shows the full path with a host-supplied macOS channel. `channel` and `wasmBytes` come from the consuming application; the package itself does not embed a WebAssembly runtime.

Sources: [README.md](packages/zuraffa_ffi/README.md#L31-L43), [zuraffa_ffi.dart](packages/zuraffa_ffi/lib/zuraffa_ffi.dart#L14-L27)

```dart
import 'dart:typed_data';

import 'package:zuraffa_ffi/zuraffa_ffi.dart';

Future<List<FfiValue>> runLifecycleOnce({
  required MacosFfiChannel channel,
  required Uint8List wasmBytes,
}) async {
  final service = FfiService(
    port: MacosFfiPort(channel: channel),
  );

  final module = await service.compile(
    id: 'demo',
    bytes: wasmBytes,
  );

  final results = await service.call(
    id: module.id,
    export: 'run',
    args: const [FfiI32(1)],
  );

  await service.unload(id: module.id);

  return results;
}
```

The function deliberately keeps the module id in one variable: the same id is used for registration, invocation, and release. That avoids the common beginner mistake of compiling under one key and then calling or unloading under another.

Sources: [ffi_service.dart](packages/zuraffa_ffi/lib/src/ffi_service.dart#L20-L49)

## How a call travels through the layers

The service is the lifecycle guard, the port is the platform-neutral contract, and the adapter plus host channel perform the work. The sequence below makes the ordering explicit: the registry changes only after the awaited port operation completes.

Sources: [ffi_service.dart](packages/zuraffa_ffi/lib/src/ffi_service.dart#L20-L49), [ffi_port.dart](packages/zuraffa_ffi_platform/lib/src/ffi_port.dart#L9-L30)

```mermaid
sequenceDiagram
    participant App
    participant Service as FfiService
    participant Port as FfiPort
    participant Host as Host channel

    App->>Service: compile(id, bytes)
    Service->>Service: reject duplicate id
    Service->>Port: compile(id, bytes)
    Port->>Host: compile payload
    Host-->>Port: byteLength
    Port-->>Service: FfiModule
    Service->>Service: register id
    Service-->>App: FfiModule

    App->>Service: call(id, export, args)
    Service->>Service: require compiled
    Service->>Port: invoke(id, export, args)
    Port->>Host: invoke payload
    Host-->>Port: values
    Port-->>Service: List<FfiValue>
    Service-->>App: results

    App->>Service: unload(id)
    Service->>Service: require compiled
    Service->>Port: unload(id)
    Port->>Host: unload payload
    Host-->>Port: success
    Port-->>Service: void
    Service->>Service: remove id
    Service-->>App: done
```

The diagram also explains the failure boundary. A rejected duplicate or a missing registry entry is caught inside `FfiService`; a timeout, transport error, or malformed platform payload is raised by the envelope or adapter and propagates out of the same awaited call.

Sources: [ffi_service.dart](packages/zuraffa_ffi/lib/src/ffi_service.dart#L24-L59), [platform_ffi_envelope.dart](packages/zuraffa_ffi_platform/lib/src/platform_ffi_envelope.dart#L54-L91)

## Failure map for the three operations

| Code | Typical trigger | Recoverable | Registry result |
| --- | --- | --- | --- |
| `already_compiled` | `compile` with an id already in `_modules` | `false` | Existing entry remains |
| `not_compiled` | `call` or `unload` with an unknown id | `false` | Unchanged |
| `port_not_wired` | Service resolved without a port through `registerFfiDependencies` | `false` | Unchanged |
| `timeout` | Platform call exceeds the envelope window | `true` | No insertion on compile; existing entry unchanged; unload remains registered |
| `channel_error` | Transport throws a non-typed error | `false` | Same as timeout |
| `malformed_response` | Non-map payload, or invoke result without a value list | `false` | Same as timeout |

Sources: [ffi_service.dart](packages/zuraffa_ffi/lib/src/ffi_service.dart#L24-L94), [platform_ffi_envelope.dart](packages/zuraffa_ffi_platform/lib/src/platform_ffi_envelope.dart#L54-L91), [macos_ffi_port.dart](packages/zuraffa_ffi_macos/lib/src/macos_ffi_port.dart#L49-L55)

Local lifecycle failures are `FfiException` instances with a `code`, `message`, and `recoverable` flag. Adapter failures use the adapter’s own typed exception, such as `MacosFfiException`; the important diagnostic sequence is to read the code first and the recoverability flag second.

Sources: [ffi_exception.dart](packages/zuraffa_ffi_platform/lib/src/ffi_exception.dart#L1-L16), [macos_ffi_exception.dart](packages/zuraffa_ffi_macos/lib/src/macos_ffi_exception.dart#L1-L16)

## Practical invariants to remember

- The registry key is the `id` passed to `compile`; `call` and `unload` must use that same key.
- `compile` is the only operation that adds an entry, and it adds only after the port succeeds.
- `call` never changes the registry; it only requires that the id is present.
- `unload` removes the entry only after the port succeeds, so a failed unload is observable in `compiledModules`.
- The service has no implicit cleanup: successful unloading is explicit, and a second unload is a `not_compiled` error.

Sources: [ffi_service.dart](packages/zuraffa_ffi/lib/src/ffi_service.dart#L20-L59), [ffi_service_test.dart](packages/zuraffa_ffi/test/ffi_service_test.dart#L52-L107)

## Where to go next

- [Quick Start: Install, Wire, Compile, Call](2-quick-start-install-wire-compile-call) for the installation and wiring path.
- [FfiService: Module Registry and Lifecycle Guard](10-ffiservice-module-registry-and-lifecycle-guard) for the registry implementation in depth.
- [The Platform Envelope: Timeouts, Payload Decoding, Error Funneling](11-the-platform-envelope-timeouts-payload-decoding-error-funneling) for the shared failure boundary.
- [FfiValue Scalar Model and Channel Encoding](13-ffivalue-scalar-model-and-channel-encoding) for argument and result representation.
- [Typed Failure Taxonomy, Mapping Hooks, and Recoverability](14-typed-failure-taxonomy-mapping-hooks-and-recoverability) for the full failure model.