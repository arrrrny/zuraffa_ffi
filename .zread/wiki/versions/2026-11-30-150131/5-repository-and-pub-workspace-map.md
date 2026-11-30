This page is the map you read once before touching anything else: it explains what the five folders under `packages/` are, why they form a single **pub workspace** instead of five independent packages, and which directory owns which kind of file. Everything here is verifiable from the manifests themselves, so by the end you should be able to open any path in the repository and predict what you will find there. The scope is deliberately narrow — topology, ownership, and the workspace rules that the publish scripts depend on — while the *why* behind the split lives in [Federated Package Topology and the Acyclic Dependency Rule](8-federated-package-topology-and-the-acyclic-dependency-rule) and the release mechanics live in [Publish Pipeline and Mono-Version Policy](22-publish-pipeline-and-mono-version-policy).

## One Root, Five Members

The repository root is not a package in the usual sense: its `pubspec.yaml` names itself `zuraffa_ffi_workspace`, sets `publish_to: none`, and declares a `workspace:` list of exactly five member paths. That single declaration is what makes `dart pub get` at the root resolve all five packages against **one shared lockfile** and one version graph, rather than five separate resolutions that could drift apart. The root also carries a small set of dev dependencies (`lints`, `test`, `build_runner`, `json_serializable`, `coverage`, `mutation_test`) plus a direct dependency on `zuraffa`, `zuraffa_ffi`, and `zuraffa_ffi_platform`, so the root's own tests can exercise the family's public contract at runtime rather than reading source text.

Sources: [pubspec.yaml](pubspec.yaml#L1-L33)

A second workspace-specific detail matters for beginners: every member pubspec ends with `resolution: workspace`. That line is only meaningful *inside* the repository — a published package must not carry it, which is why the publish preparation script deletes it and a restore script puts it back. If you ever see a member without that line, the checkout is mid-publish or was restored incorrectly.

Sources: [pubspec.yaml](packages/zuraffa_ffi/pubspec.yaml#L35-L35), [prepare_for_publish.sh](scripts/prepare_for_publish.sh#L35-L40)

```mermaid
flowchart TD
    ROOT["zuraffa_ffi_workspace<br/>root pubspec.yaml · publish_to: none"]
    UMB["zuraffa_ffi<br/>app-facing umbrella"]
    CORE["zuraffa_ffi_platform<br/>shared core"]
    AND["zuraffa_ffi_android"]
    IOS["zuraffa_ffi_ios"]
    MAC["zuraffa_ffi_macos"]

    ROOT --> UMB
    ROOT --> CORE
    ROOT --> AND
    ROOT --> IOS
    ROOT --> MAC

    UMB --> CORE
    UMB --> AND
    UMB --> IOS
    UMB --> MAC
    AND --> CORE
    IOS --> CORE
    MAC --> CORE
```

Read the diagram in two passes, because it encodes two different relationships. The arrows **out of the root node** are workspace membership — they say "this folder is part of my resolution". The arrows **between member packages** are real pub dependency edges taken from each member's `dependencies:` block: the umbrella depends on the core and on all three adapters, and each adapter depends on the core. No arrow ever points back at `zuraffa_ffi`, which is the **acyclic** property the whole topology is built to protect.

Sources: [pubspec.yaml](packages/zuraffa_ffi/pubspec.yaml#L12-L20), [pubspec.yaml](packages/zuraffa_ffi_android/pubspec.yaml#L12-L14), [spec.md](specs/002-one-dependency-umbrella/spec.md#L7-L10)

## The Five Members at a Glance

The table below is the practical cheat sheet: which folder to open, what it is for, what it is allowed to depend on, and where its tests live. Note that the three adapters are structurally identical — same file names, same shape, different platform prefix — which is exactly what makes [Adding a New Platform Adapter](25-adding-a-new-platform-adapter) a copy-and-rename exercise rather than a design task.

| Package | Role | In-family dependencies | Public entry point | Tests |
| --- | --- | --- | --- | --- |
| `packages/zuraffa_ffi` | App-facing umbrella: contract, `FfiService`, typed failures, DI registration, re-exported adapters | `zuraffa_ffi_platform`, `_android`, `_ios`, `_macos` | `lib/zuraffa_ffi.dart` | `test/ffi_service_test.dart`, `test/ffi_value_test.dart` |
| `packages/zuraffa_ffi_platform` | Shared core: port contract, value model, envelope machinery | none | `lib/zuraffa_ffi_platform.dart` | `test/platform_ffi_envelope_test.dart` |
| `packages/zuraffa_ffi_android` | Android adapter | `zuraffa_ffi_platform` | `lib/zuraffa_ffi_android.dart` | `test/android_ffi_adapter_test.dart` |
| `packages/zuraffa_ffi_ios` | iOS adapter | `zuraffa_ffi_platform` | `lib/zuraffa_ffi_ios.dart` | `test/ios_ffi_adapter_test.dart` |
| `packages/zuraffa_ffi_macos` | macOS adapter | `zuraffa_ffi_platform` | `lib/zuraffa_ffi_macos.dart` | `test/macos_ffi_adapter_test.dart` |

Sources: [pubspec.yaml](packages/zuraffa_ffi/pubspec.yaml#L12-L20), [zuraffa_ffi.dart](packages/zuraffa_ffi/lib/zuraffa_ffi.dart#L14-L27), [zuraffa_ffi_platform.dart](packages/zuraffa_ffi_platform/lib/zuraffa_ffi_platform.dart#L6-L10)

Every member follows the same internal file contract, which is worth memorising because it tells you where to look without searching: a `lib/<package>.dart` barrel that only re-exports, a `lib/src/` folder with the implementation, a `test/` folder with one adapter or envelope test, an `example/README.md` for the pub.dev score, and the standard `CHANGELOG.md`, `LICENSE`, `README.md`, `analysis_options.yaml`, `pubspec.yaml` set. There are **no** `android/`, `ios/`, or `macos/` platform folders and no native sources anywhere in the family — the adapters wrap a transport the host supplies, so nothing in this repository needs a Podfile or a Gradle change.

Sources: [zuraffa_ffi_android.dart](packages/zuraffa_ffi_android/lib/zuraffa_ffi_android.dart#L1-L9), [README.md](README.md#L41-L43)

## What Lives at the Root

The root is where the cross-cutting material lives, and each item has a single owner. Learn this table and you will never wonder whether a file belongs to the workspace or to a member.

| Path | Owner | What it is |
| --- | --- | --- |
| `pubspec.yaml` | Workspace | Member list, shared dev dependencies, `xml` override, `publish_to: none` |
| `packages/` | Members | The five publishable packages |
| `lib/tdd/` | Root package | Generated TDD subjects and helpers (`family_manifest.dart`, `family_graph.dart`) |
| `test/` | Root package | Workspace-level baseline: `bootstrap_smoke_test.dart` plus generated `tdd/<spec>/a*_test.dart` |
| `specs/` | Process | One folder per feature: `spec.md` plus a `tdd/` evidence folder |
| `.zfa/receipts/` | Tooling | Append-only TDD receipts (generation, red verification, make, engine/skin runs) |
| `scripts/` | Delivery | `test_all.sh`, `prepare_for_publish.sh`, `publish.sh`, `push_to_master.sh`, `restore_dev_setup.sh` |
| `dart_test.yaml` | Root test run | Runner config: tags `slow`/`integration`, `exclude_tags: slow` |
| `PUBLISH.md`, `CHANGELOG.md`, `AGENTS.md`, `.zfa.json` | Governance | Publish contract, fleet changelog, agent rules, `zfa` tool config |

Sources: [pubspec.yaml](pubspec.yaml#L11-L16), [dart_test.yaml](dart_test.yaml#L1-L25), [README.md](specs/README.md#L1-L5)

Two entries deserve a beginner's caution. First, `lib/tdd/` and `test/tdd/` are **generated** — the smoke test even says "Do not edit; re-run `zfa tdd init` to refresh" — so treat them as build output that happens to be committed, not as a place to hand-write logic. Second, `dart_test.yaml` exists only at the root; the member packages have no runner config of their own, so their test runs use defaults plus the `--concurrency=2` flag that `scripts/test_all.sh` passes explicitly.

Sources: [bootstrap_smoke_test.dart](test/bootstrap_smoke_test.dart#L1-L13), [test_all.sh](scripts/test_all.sh#L13-L23)

## Where to Run What

Because this is a workspace, the directory you stand in changes the meaning of a command. `dart test` only ever covers the package it runs in, which is why the family suite is defined as the root run plus one run per member.

| Goal | Directory | Command |
| --- | --- | --- |
| Resolve the whole family | repository root | `dart pub get` |
| Run the entire family suite | repository root | `bash scripts/test_all.sh` |
| Run only the root baseline | repository root | `dart test` |
| Run one member's tests | `packages/<name>` | `dart test` |
| Prepare a release | repository root | `./scripts/prepare_for_publish.sh <version>` |
| Publish in dependency order | repository root | `bash scripts/publish.sh` |

Sources: [test_all.sh](scripts/test_all.sh#L1-L25), [PUBLISH.md](PUBLISH.md#L17-L30)

If you only remember one habit from this page, make it this: **run `dart pub get` from the root, never from a member**, because a member-level resolution can succeed against a different graph than the one the family actually ships. The workspace exists precisely so that there is only one answer to "what versions do these five packages see".

Sources: [pubspec.yaml](pubspec.yaml#L11-L16), [CHANGELOG.md](CHANGELOG.md#L61-L67)

## Versioning and the Publish-Time Transformation

All five members sit at the same version (`7.6.1` at the time of writing) and constrain the core framework identically (`zuraffa: ^7.6.1`). This is the **mono-version policy**: the whole zuraffa fleet ships one number, and the root `CHANGELOG.md` records the fleet-level entry that the preparation script then propagates into every member changelog. The root also pins `dependency_overrides: xml: 7.1.0` as a fleet-wide policy so graphs that still transitively pull the abandoned `minio` resolve cleanly.

Sources: [pubspec.yaml](packages/zuraffa_ffi/pubspec.yaml#L5-L17), [PUBLISH.md](PUBLISH.md#L39-L39), [pubspec.yaml](pubspec.yaml#L35-L38)

Publishing temporarily rewrites the workspace, and understanding that transformation prevents a confusing afternoon. The preparation script bumps every member version and every in-family constraint, **deletes** `resolution: workspace` from each member, copies the root changelog entry into each package changelog, and commits on a `publish-<version>` branch. Publishing then proceeds strictly core → adapters → umbrella, because each dependent's dry-run cannot resolve its in-family dependency until the previous version is visible to the pub.dev solver. Afterwards `push_to_master.sh -f` merges, tags, and pushes, and `restore_dev_setup.sh` puts `resolution: workspace` back.

Sources: [prepare_for_publish.sh](scripts/prepare_for_publish.sh#L26-L59), [publish.sh](scripts/publish.sh#L9-L52), [restore_dev_setup.sh](scripts/restore_dev_setup.sh#L15-L23)

## Reading Next

The map is only useful if you know which page to open for the question you actually have. Follow the catalog in order for the first pass: [Choosing a Package: Umbrella, Shared Core, or Platform Adapter](3-choosing-a-package-umbrella-shared-core-or-platform-adapter) turns this topology into a decision, then [Federated Package Topology and the Acyclic Dependency Rule](8-federated-package-topology-and-the-acyclic-dependency-rule) explains why the arrows must never reverse. For the release mechanics behind the `publish-<version>` branch, go to [Publish Pipeline and Mono-Version Policy](22-publish-pipeline-and-mono-version-policy); for how the generated `lib/tdd/` and `test/tdd/` trees are produced and gated, see [Test Layout and the Concurrency Guard](20-test-layout-and-the-concurrency-guard) and [Spec Records and Acceptance Scenarios](16-spec-records-and-acceptance-scenarios). When you are ready to run things, [Running the Test Suite Locally](6-running-the-test-suite-locally) expands the single `scripts/test_all.sh` row above into a full walkthrough.