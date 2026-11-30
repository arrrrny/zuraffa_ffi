The `zuraffa_ffi` repository publishes **five packages** that look nearly identical at a glance — same description, same version, same topic tags — yet they exist for three genuinely different consumers. This page is a decision guide: it explains what each of the three roles is *for*, what you gain and give up by depending on it, and how to pick correctly the first time so you never have to unwind a dependency later. It stops short of internals; the mechanics of the port contract, the envelope, and adapter anatomy live on their own pages.

Sources: [pubspec.yaml](pubspec.yaml#L11-L16), [README.md](README.md#L45-L53)

## The Three Roles at a Glance

Every package in the family fills exactly one of three roles, and the role determines who should depend on it. The **umbrella** (`zuraffa_ffi`) is the app-facing surface. The **shared core** (`zuraffa_ffi_platform`) is the layer adapters build on. The **platform adapters** (`zuraffa_ffi_android`, `zuraffa_ffi_ios`, `zuraffa_ffi_macos`) are the per-platform implementations. Nothing else exists — there is no hidden sixth package and no optional extra.

| Role | Package | What it contains | Who should depend on it |
| --- | --- | --- | --- |
| **Umbrella** | `zuraffa_ffi` | `FfiService`, `registerFfiDependencies`, plus re-exports of the core contract and all three adapters | Application code, examples, integration tests |
| **Shared core** | `zuraffa_ffi_platform` | `FfiPort`, `FfiModule`, `FfiValue`, `FfiException`, `PlatformFfiEnvelope` | Adapter authors, envelope-level tests, custom `FfiPort` implementations |
| **Platform adapter** | `zuraffa_ffi_android` / `_ios` / `_macos` | One channel, one port, one typed exception, one registration helper | Single-platform hosts, native shells, adapter-specific tests |

Sources: [zuraffa_ffi.dart](packages/zuraffa_ffi/lib/zuraffa_ffi.dart#L1-L27), [zuraffa_ffi_platform.dart](packages/zuraffa_ffi_platform/lib/zuraffa_ffi_platform.dart#L1-L10), [zuraffa_ffi_android.dart](packages/zuraffa_ffi_android/lib/zuraffa_ffi_android.dart#L1-L8)

## How the Decision Actually Works

The choice is not about preference — it is about **which layer you are writing code in**. Application code sits at the top and should always take the umbrella. Code that *implements* a platform sits at the bottom and takes the core plus one adapter. The diagram below traces the three questions that resolve almost every real case.

```mermaid
flowchart TD
    Start["I need to add a zuraffa_ffi dependency"] --> Q1{"Am I writing<br/>application / example code?"}
    Q1 -->|Yes| Umbrella["Depend on zuraffa_ffi<br/>only"]
    Q1 -->|No| Q2{"Am I implementing a<br/>new platform adapter?"}
    Q2 -->|Yes| Core["Depend on zuraffa_ffi_platform<br/>(+ zuraffa for GetIt)"]
    Q2 -->|No| Q3{"Am I testing or hosting<br/>exactly one platform?"}
    Q3 -->|Yes| Adapter["Depend on that one adapter<br/>+ zuraffa_ffi_platform"]
    Q3 -->|No| Umbrella
    Umbrella --> Note["One import gives the contract,<br/>the service, and every adapter"]
    Core --> Note2["You supply the typed exception<br/>and the taxonomy"]
    Adapter --> Note3["You get channel + port +<br/>registration helper for one OS"]
```

Sources: [pubspec.yaml](packages/zuraffa_ffi/pubspec.yaml#L12-L20), [pubspec.yaml](packages/zuraffa_ffi_platform/pubspec.yaml#L12-L13), [pubspec.yaml](packages/zuraffa_ffi_android/pubspec.yaml#L12-L14)

## Choosing the Umbrella: `zuraffa_ffi`

Depend on **`zuraffa_ffi`** whenever your code is a *consumer* of the FFI stack rather than a part of it. This is the correct default, and it is correct for a structural reason rather than a convenience one: the umbrella declares the core and all three adapters as its own dependencies, so a single entry in your `pubspec.yaml` resolves the entire family. The package's own manifest states the intent plainly — "a consumer adds `zuraffa_ffi` and gets every platform implementation, with no second dependency to add."

Sources: [pubspec.yaml](packages/zuraffa_ffi/pubspec.yaml#L12-L20)

What that one dependency buys you is a single import surface. The umbrella's entry point re-exports the service, then re-exports each adapter in full, then re-exports a **named subset** of the core — `FfiException`, the four `FfiValue` scalars, `FfiModule`, `FfiPort`, and `FfiValue`. The `show` clause is deliberate: the envelope machinery stays internal to the umbrella's public surface, so you get the contract without being handed the transport plumbing.

Sources: [zuraffa_ffi.dart](packages/zuraffa_ffi/lib/zuraffa_ffi.dart#L14-L27)

| You get from `zuraffa_ffi` | You do NOT get |
| --- | --- |
| `FfiService` facade + `registerFfiDependencies` | `PlatformFfiEnvelope` (not re-exported) |
| `FfiPort`, `FfiModule`, `FfiValue` + scalar subtypes | `ChannelInvoke` / mapper typedefs |
| `FfiException` typed failure | Any adapter's internal channel class |
| `registerAndroidFfiDependencies` | — |
| `registerIosFfiDependencies` | — |
| `registerMacosFfiDependencies` | — |

Sources: [zuraffa_ffi.dart](packages/zuraffa_ffi/lib/zuraffa_ffi.dart#L14-L27), [ffi_service.dart](packages/zuraffa_ffi/lib/src/ffi_service.dart#L97-L109)

There is also a failure-mode argument for the umbrella. Because `registerFfiDependencies` accepts an optional `port`, an application that adds only `zuraffa_ffi` and forgets to wire an adapter does not crash — it resolves `FfiService` over a placeholder port whose every operation throws a typed `port_not_wired` failure. That safety net lives in the umbrella package, not in the core, so choosing the umbrella is also choosing the more forgiving wiring path.

Sources: [ffi_service.dart](packages/zuraffa_ffi/lib/src/ffi_service.dart#L62-L109)

## Choosing the Shared Core: `zuraffa_ffi_platform`

Depend on **`zuraffa_ffi_platform`** when you are writing code that *implements or tests the platform seam* rather than consuming it. The core is the only family member whose dependency list is just `zuraffa` — it depends on no sibling at all, which is precisely what makes it safe for adapters to build on and what keeps the family graph acyclic.

Sources: [pubspec.yaml](packages/zuraffa_ffi_platform/pubspec.yaml#L12-L13)

Three concrete situations call for the core directly. You are **authoring a new adapter** and need `FfiPort` to implement plus the envelope to wrap your channel. You are **writing a fake or stub port** in a test and need the `FfiPort` type and the `FfiValue` scalars to encode and decode. Or you are **testing envelope behaviour** — timeouts, malformed payloads, native error mapping — at the layer where that behaviour actually lives, without pulling in any single platform's taxonomy.

Sources: [zuraffa_ffi_platform.dart](packages/zuraffa_ffi_platform/lib/zuraffa_ffi_platform.dart#L1-L10), [ffi_port.dart](packages/zuraffa_ffi_platform/lib/src/ffi_port.dart#L6-L30)

| Signal that you want the core | Why |
| --- | --- |
| You `implements FfiPort` | The contract is declared here, nowhere else |
| You construct `PlatformFfiEnvelope` | The envelope is exported only from the core |
| You need `FfiValue.decode` in a test | Value encoding/decoding is core-owned |
| You need no `FfiService` and no registration helper | Those belong to the umbrella |

Sources: [ffi_port.dart](packages/zuraffa_ffi_platform/lib/src/ffi_port.dart#L9-L30), [ffi_value.dart](packages/zuraffa_ffi_platform/lib/src/ffi_value.dart#L20-L31)

One caution for beginners: the core is a **building block, not a runnable stack**. Depending on it alone gives you types and an envelope but no `FfiService`, no registry, and no registration helper — you would have to write all of that yourself. If your goal is "make FFI work in my app," the core is the wrong answer even though it is the deepest layer.

Sources: [zuraffa_ffi_platform.dart](packages/zuraffa_ffi_platform/lib/zuraffa_ffi_platform.dart#L1-L10), [ffi_service.dart](packages/zuraffa_ffi/lib/src/ffi_service.dart#L9-L13)

## Choosing a Platform Adapter: `zuraffa_ffi_android`, `_ios`, `_macos`

Depend on **one platform adapter** when your target is a single operating system and you want that platform's typed failure taxonomy without the rest of the family. Each adapter declares exactly two dependencies — `zuraffa` for `GetIt`, and `zuraffa_ffi_platform` for the shared machinery — and nothing else. That narrowness is the point: an Android-only host never resolves iOS or macOS code.

Sources: [pubspec.yaml](packages/zuraffa_ffi_android/pubspec.yaml#L12-L14), [pubspec.yaml](packages/zuraffa_ffi_ios/pubspec.yaml#L12-L14), [pubspec.yaml](packages/zuraffa_ffi_macos/pubspec.yaml#L12-L14)

Each adapter package is internally symmetric — a channel, a port, a typed exception, and a registration helper, exported from one entry point. Choosing an adapter therefore means choosing a *complete vertical slice* for one OS, not a fragment you must assemble.

Sources: [zuraffa_ffi_android.dart](packages/zuraffa_ffi_android/lib/zuraffa_ffi_android.dart#L1-L8), [zuraffa_ffi_ios.dart](packages/zuraffa_ffi_ios/lib/zuraffa_ffi_ios.dart#L1-L8), [zuraffa_ffi_macos.dart](packages/zuraffa_ffi_macos/lib/zuraffa_ffi_macos.dart#L1-L8)

| Adapter | Registration helper | Channel | Port | Typed exception |
| --- | --- | --- | --- | --- |
| `zuraffa_ffi_android` | `registerAndroidFfiDependencies` | `AndroidFfiChannel` | `AndroidFfiPort` | `AndroidFfiException` |
| `zuraffa_ffi_ios` | `registerIosFfiDependencies` | `IosFfiChannel` | `IosFfiPort` | `IosFfiException` |
| `zuraffa_ffi_macos` | `registerMacosFfiDependencies` | `MacosFfiChannel` | `MacosFfiPort` | `MacosFfiException` |

Sources: [zuraffa_ffi_android.dart](packages/zuraffa_ffi_android/lib/zuraffa_ffi_android.dart#L5-L8), [register.dart](packages/zuraffa_ffi_android/lib/src/register.dart#L12-L35), [register.dart](packages/zuraffa_ffi_ios/lib/src/register.dart#L12-L35), [register.dart](packages/zuraffa_ffi_macos/lib/src/register.dart#L12-L35)

The trade-off is real and worth stating: an adapter-only dependency gives you no `FfiService`, so you must construct the port and drive it yourself, and you forgo the `port_not_wired` safety net. Take an adapter when you genuinely need the isolation — a native shell, an adapter test harness, or a deliberately minimal production graph — and take the umbrella otherwise.

Sources: [zuraffa_ffi_android.dart](packages/zuraffa_ffi_android/lib/zuraffa_ffi_android.dart#L1-L8), [ffi_service.dart](packages/zuraffa_ffi/lib/src/ffi_service.dart#L62-L109)

## The Rule That Constrains Every Choice: One-Way Dependencies

Whichever package you pick, the family's dependency arrows point in exactly one direction, and no member ever depends back on the umbrella. The acceptance record for this is explicit: a consumer declaring only `zuraffa_ffi` must get the core and all three adapters, and "no family member depends back on the app-facing package, so the graph stays acyclic." The healthy shape is fixed and small — the umbrella points at everything, the core points at nothing, and each adapter points only at the core.

Sources: [spec.md](specs/002-one-dependency-umbrella/spec.md#L7-L10), [a2_test.dart](test/tdd/002-one-dependency-umbrella/a2_test.dart#L21-L32)

```mermaid
flowchart BT
    Core["zuraffa_ffi_platform<br/>(depends on: zuraffa only)"]
    Android["zuraffa_ffi_android"]
    Ios["zuraffa_ffi_ios"]
    Macos["zuraffa_ffi_macos"]
    Umbrella["zuraffa_ffi<br/>(app-facing)"]
    Android --> Core
    Ios --> Core
    Macos --> Core
    Umbrella --> Core
    Umbrella --> Android
    Umbrella --> Ios
    Umbrella --> Macos
```

This ordering is not merely tidy — it is enforced by the publish pipeline, which ships the core first, then the adapters, then the umbrella, precisely because the umbrella now depends on the rest of the family. The arrangement also explains a migration you may see referenced in older material: the contract types were moved *down* into the core because adapters importing them from the umbrella would have created a cycle. Public names did not change.

Sources: [PUBLISH.md](PUBLISH.md#L8-L15), [CHANGELOG.md](packages/zuraffa_ffi/CHANGELOG.md#L9-L24)

## Choosing by Scenario

Most readers arrive with a concrete situation rather than a layer in mind. This table maps the common ones to the single correct dependency, including the cases where the "obvious" answer is wrong.

| Your situation | Depend on | Do not depend on |
| --- | --- | --- |
| Building an app that calls into WebAssembly modules | `zuraffa_ffi` | Any adapter directly |
| Writing the repo's examples or integration tests | `zuraffa_ffi` | The core alone |
| Targeting Android only, minimal graph | `zuraffa_ffi_android` (+ `zuraffa_ffi_platform`) | The umbrella |
| Writing a new platform adapter | `zuraffa_ffi_platform` (+ `zuraffa`) | The umbrella |
| Faking an `FfiPort` in a unit test | `zuraffa_ffi_platform` | An adapter |
| Testing timeout / malformed-payload handling | `zuraffa_ffi_platform` | An adapter |
| Shipping a native shell that supplies the transport | The one adapter for that OS | All three adapters |

Sources: [pubspec.yaml](packages/zuraffa_ffi/pubspec.yaml#L12-L20), [pubspec.yaml](packages/zuraffa_ffi_platform/pubspec.yaml#L12-L13), [README.md](packages/zuraffa_ffi_android/README.md#L12-L27)

## Common Misjudgements

Four mistakes account for nearly every wrong choice, and each is avoidable by reading the dependency list rather than the package description — the descriptions in this family are identical by design, so they carry no signal at all.

| Misjudgement | Reality |
| --- | --- |
| "The descriptions differ, so the packages must differ in purpose." | All five share one description string; the role is in the dependency list and the exports |
| "I'll add the core plus one adapter to be explicit." | That is the adapter-author path; an app should add the umbrella and stop |
| "The adapters are separate dependencies I must add by hand." | The umbrella already declares all three; adding them again is redundant |
| "Depending on the umbrella pulls in native code." | The family ships no native code — adapters wrap a host-supplied transport, so no Podfile or Gradle change is needed |

Sources: [pubspec.yaml](packages/zuraffa_ffi/pubspec.yaml#L3-L20), [pubspec.yaml](packages/zuraffa_ffi_platform/pubspec.yaml#L3-L13), [README.md](README.md#L41-L43)

A final orientation note for newcomers: all five packages are versioned together under one mono-version policy, currently **`7.6.1`**, so you never have to reason about cross-package version skew when choosing between them. The choice is purely about layer, never about version.

Sources: [pubspec.yaml](pubspec.yaml#L6-L16), [PUBLISH.md](PUBLISH.md#L39-L39)

## Where to Go Next

Having chosen your package, the natural progression is to see the chosen layer in depth, then to place it in the wider repository:

1. **See the layers dissected**: [Federated Package Topology and the Acyclic Dependency Rule](8-federated-package-topology-and-the-acyclic-dependency-rule) explains why the arrows must point one way, and [Adapter Anatomy: Channel, Port, and Registration Helper](12-adapter-anatomy-channel-port-and-registration-helper) opens up the vertical slice you get from an adapter.
2. **Understand what you imported**: [The FfiPort Contract: A Pure-Dart Platform Seam](9-the-ffiport-contract-a-pure-dart-platform-seam) for the interface every adapter implements, and [FfiService: Module Registry and Lifecycle Guard](10-ffiservice-module-registry-and-lifecycle-guard) for the facade the umbrella gives you.
3. **Place it in the repo**: [Repository and Pub Workspace Map](5-repository-and-pub-workspace-map) shows how the five packages sit in one pub workspace, and [Public API Surface Reference](24-public-api-surface-reference) lists exactly what each import exposes.
4. **Extend the family**: [Adding a New Platform Adapter](25-adding-a-new-platform-adapter) is the guide that applies the shared-core choice from this page.