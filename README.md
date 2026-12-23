<!-- ZURAFFA-LAUNCH-PROMO (valid until Dec 1, 2026) -->
## 🦒 [Zuraffa Browser](https://zuraffa.com) — now live

<div align="center">
  <a href="https://zuraffa.com"><img src="https://zuraffa.com/img/zuraffa-browser-home.jpg" alt="Zuraffa Browser — 10 Browsers. One window." width="800"></a>
</div>

**[Zuraffa Browser](https://zuraffa.com)** — the multi-tasking browser for AI agents & humans — is live on the [Mac App Store](https://apps.apple.com/app/id6811352058).

🎁 **Launch offer: 6 months free with code `ZURAFFA`** — no credit card, no subscription, no payment. Redeem in-app until **Dec 1, 2026**.

---

# zuraffa_ffi — monorepo

Typed FFI support for the Zuraffa ecosystem: a pure-Dart port, module lifecycle, and typed failures behind an injected platform channel with federated adapters.

Built on the [Zuraffa](https://pub.dev/packages/zuraffa) framework as part
of the zuraffa-native package family (EPIC #214) and targeting the v8 kernel
(`zuraffa_core`).

## Installation

One dependency is enough. `zuraffa_ffi` depends on the shared platform
package and on the three platform adapters, and re-exports them:

```yaml
dependencies:
  zuraffa_ffi: ^8.0.0-dev.41
```

```dart
import 'package:zuraffa_ffi/zuraffa_ffi.dart';
```

That one import gives you the port contract (`FfiPort`, `FfiModule`,
`FfiValue`, `FfiException`), the real `dart:ffi` bindings (`FfiLibrary`,
`FfiNativeBuffer`, `NativeFfiPort`), the off-main-isolate `FfiComputePool`,
the `FfiPluginModule` lifecycle unit (a `ZfaModule`), the `FfiService`
facade, the kernel's `AppFailure`/`Result`/`ZfaContext` vocabulary, an
explicit `FfiRegistry` with `registerFfiDependencies`, and the three platform
registration helpers (`registerAndroidFfiDependencies`,
`registerIosFfiDependencies`, `registerMacosFfiDependencies`).

Every port method takes a trailing `ZfaContext` and returns a typed
`Result<T, AppFailure>`, so a platform error crosses the boundary as a kernel
failure instead of a raw exception:

```dart
final registry = FfiRegistry();
registerFfiDependencies(registry, port: myPort);
final service = registry.resolve<FfiService>();

final result = await service.supported(ZfaContext.root());
result.fold(
  (supported) => print('native ffi supported: $supported'),
  (failure) => print('failed: ${failure.code} — ${failure.message}'),
);
```

The family ships no native code of its own: `NativeFfiPort` binds libraries
the host already has through `dart:ffi` (`DynamicLibrary.open` / `process`),
and the adapters wrap a transport the host supplies, so no project-file change
— no Podfile, no Gradle, no framework — is needed to add the library.
`FfiNativeBuffer` owns native memory behind a `NativeFinalizer`, and
`FfiPluginModule.stop()` unloads every library the port holds.
`FfiComputePool` moves heavy work off the main isolate and honours the
`ZfaContext` cancellation/deadline it is handed.

## Packages

| Package | Description |
| --- | --- |
| [`packages/zuraffa_ffi`](packages/zuraffa_ffi/) | App-facing package: the port contract, `FfiService`, typed failures, DI registration, and the three platform adapters |
| [`packages/zuraffa_ffi_platform_interface`](packages/zuraffa_ffi_platform_interface/) | Shared core: the port contract, real `dart:ffi` bindings, the isolate compute pool, and the channel-envelope machinery over an injected platform channel |
| [`packages/zuraffa_ffi_android`](packages/zuraffa_ffi_android/) | Android adapter (typed taxonomy over the injected channel) |
| [`packages/zuraffa_ffi_ios`](packages/zuraffa_ffi_ios/) | iOS adapter (typed taxonomy over the injected channel) |
| [`packages/zuraffa_ffi_macos`](packages/zuraffa_ffi_macos/) | macOS adapter (typed taxonomy over the injected channel) |

Publish from each package directory (`packages/<name>`); the federated
siblings depend on each other via hosted dependencies — see
[`PUBLISH.md`](PUBLISH.md) and `scripts/` for the publish pipeline.

See [`specs/`](specs/) for the spec-driven development records.

## CI

`.github/workflows/ci.yml` is the launch gate: format, strict analyze
(`--fatal-infos`), the ecosystem manifest check, the root and family test
suites at concurrency 2, the `api.txt` goldens, and the diff-gated
`zuraffa_mutation_gate` sweep (auto-scoped across the workspace;
`mutation-scope.xml` stays the committed kernel scope for local and full
sweeps). Run it locally with
`./scripts/local_ci.sh`.

Repository: https://github.com/arrrrny/zuraffa_ffi
