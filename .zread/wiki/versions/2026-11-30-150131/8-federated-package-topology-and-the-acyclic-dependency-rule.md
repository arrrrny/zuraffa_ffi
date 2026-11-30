Five packages leave this repository, and four of them are nearly indistinguishable in their manifests — same description, same version, same topic tags. What separates them is not metadata but **direction**: which package is allowed to depend on which. This page explains the shape of that dependency graph, states the single rule that keeps it valid, and shows the executable check that fails the moment the rule is broken. It is the *why* behind the folder map in [Repository and Pub Workspace Map](5-repository-and-pub-workspace-map); the release mechanics that depend on this ordering live in [Publish Pipeline and Mono-Version Policy](22-publish-pipeline-and-mono-version-policy).

## The Family as a Layered DAG

Read the family as three horizontal layers rather than five sibling folders. At the bottom sits the **shared core**, `zuraffa_ffi_platform`, which declares no in-family dependency at all. In the middle sit the three **platform adapters**, each of which depends on the core and nothing else in the family. At the top sits the **umbrella**, `zuraffa_ffi`, which depends on the core *and* on all three adapters. Every arrow in the diagram below is a literal entry in a member's `dependencies:` block, not a conceptual relationship.

```mermaid
flowchart TD
    UMB["zuraffa_ffi<br/>app-facing umbrella"]
    CORE["zuraffa_ffi_platform<br/>shared core"]
    AND["zuraffa_ffi_android"]
    IOS["zuraffa_ffi_ios"]
    MAC["zuraffa_ffi_macos"]

    UMB --> CORE
    UMB --> AND
    UMB --> IOS
    UMB --> MAC
    AND --> CORE
    IOS --> CORE
    MAC --> CORE

    classDef sink fill:#eef,stroke:#446;
    classDef source fill:#fee,stroke:#844;
    class CORE sink;
    class UMB source;
```

The umbrella is the graph's unique **source** — nothing in the family points at it — and the core is its unique **sink**. That asymmetry is the whole design: the arrows encode "is built on top of", and a layer may only reference layers beneath it.

| Member | In-family dependencies | Layer | Role in the graph |
| --- | --- | --- | --- |
| `zuraffa_ffi` | `zuraffa_ffi_platform`, `_android`, `_ios`, `_macos` | Top | Unique source; re-exports everything below |
| `zuraffa_ffi_android` | `zuraffa_ffi_platform` | Middle | Adapter; depends downward only |
| `zuraffa_ffi_ios` | `zuraffa_ffi_platform` | Middle | Adapter; depends downward only |
| `zuraffa_ffi_macos` | `zuraffa_ffi_platform` | Middle | Adapter; depends downward only |
| `zuraffa_ffi_platform` | none | Bottom | Unique sink; the contract every layer shares |

Sources: [pubspec.yaml](packages/zuraffa_ffi/pubspec.yaml#L12-L20), [pubspec.yaml](packages/zuraffa_ffi_android/pubspec.yaml#L12-L14), [pubspec.yaml](packages/zuraffa_ffi_platform/pubspec.yaml#L12-L13)

## Why Acyclicity Is a Hard Requirement, Not a Style Preference

Three independent forces make a back-edge impossible rather than merely undesirable. The first is the **solver**: pub resolves a dependency graph, and a cycle has no valid resolution order — there is no version assignment that satisfies "A needs B which needs A" when both are being built from the same source tree. The second is **publication**: a package can only be published after the packages it depends on exist on pub.dev, so the publish order must be a topological order of the same graph. The third is the **language**: the umbrella's entry point re-exports the adapters, so an adapter that depended back on the umbrella would create a circular import between two separately versioned libraries.

Sources: [publish.sh](scripts/publish.sh#L9-L9), [PUBLISH.md](PUBLISH.md#L8-L14), [zuraffa_ffi.dart](packages/zuraffa_ffi/lib/zuraffa_ffi.dart#L14-L18)

The rule therefore protects three things at once: that a consumer can install the family with one line, that the adapters remain implementable without the app-facing package, and that the release pipeline has a well-defined order to walk. The acceptance criterion that pins all of this is short enough to quote in full — "the shared platform package and the three adapters come along with it, and no family member depends back on the app-facing package, so the graph stays acyclic."

Sources: [spec.md](specs/002-one-dependency-umbrella/spec.md#L9-L10)

## The Rule, Stated Precisely

The **acyclic dependency rule** has two clauses, and both are checked. The first is a *completeness* clause: the umbrella must declare every other family member, so that a consumer who adds only `zuraffa_ffi` transitively receives the core and all three adapters. The second is an *orientation* clause: no member other than the umbrella may declare a dependency on `zuraffa_ffi`. A graph satisfying both is a DAG by construction, and the check additionally runs a general cycle detection pass so that a cycle which does not involve the umbrella — say, two adapters depending on each other — is still caught.

| Clause | Formal statement | Violation message |
| --- | --- | --- |
| Completeness | `umbrellaMembers ⊆ deps(zuraffa_ffi)` | "The app-facing package does not depend on … — a consumer of `zuraffa_ffi` alone would not get it." |
| Orientation | `zuraffa_ffi ∉ deps(M)` for every `M ≠ zuraffa_ffi` | "… depends back on the app-facing package — the graph would be cyclic." |
| General acyclicity | `findDependencyCycles(graph) == []` | "The family dependency graph is cyclic: A -> B -> A." |

Sources: [a2_subject.dart](lib/tdd/002-one-dependency-umbrella/a2_subject.dart#L26-L58), [family_graph.dart](lib/tdd/002-one-dependency-umbrella/family_graph.dart#L13-L18)

The `umbrellaMembers` list is the canonical set the completeness clause measures against — the core plus the three adapters, and nothing else. Because that list is a constant in the subject rather than a value derived from the manifests, adding a sixth family member requires touching it deliberately; the check cannot silently pass by reading whatever happens to be present.

Sources: [family_graph.dart](lib/tdd/002-one-dependency-umbrella/family_graph.dart#L12-L18)

## How the Rule Is Enforced

Enforcement is **structural, not documentary**. The scenario does not read a hand-maintained description of the topology; it parses the shipped `pubspec.yaml` files of all five members and builds the edge map from the `dependencies:` blocks, keeping only edges whose target name starts with `zuraffa_ffi`. A member that drifts — by adding a back-edge, or by dropping an adapter — changes the parsed graph, and the scenario reports it on the next test run.

```mermaid
flowchart TD
    A["Edit a member's pubspec.yaml"] --> B["memberPubspec reads the shipped file"]
    B --> C["familyDependencies extracts zuraffa_ffi* edges"]
    C --> D["readFamilyGraph builds member -> edges"]
    D --> E{"Umbrella declares all<br/>four members?"}
    E -->|No| V["Violation: incomplete umbrella"]
    E -->|Yes| F{"Any member depends back<br/>on zuraffa_ffi?"}
    F -->|Yes| W["Violation: cyclic back-edge"]
    F -->|No| G{"DFS finds any cycle?"}
    G -->|Yes| X["Violation: cycle path listed"]
    G -->|No| OK["subject_a2 returns empty<br/>test green"]
```

Sources: [family_graph.dart](lib/tdd/002-one-dependency-umbrella/family_graph.dart#L22-L51), [a2_subject.dart](lib/tdd/002-one-dependency-umbrella/a2_subject.dart#L26-L49)

Two implementation details make this trustworthy. The manifest reader walks up from the current directory until it finds `packages/zuraffa_ffi`, so the check works from the repository root and from a member directory alike, and it throws rather than guessing when no root is found. The cycle detector is a depth-first search carrying an explicit `onStack` set plus a `done` set, which means it reports the actual cycle path — `zuraffa_ffi -> zuraffa_ffi_platform -> zuraffa_ffi` — instead of merely asserting that a cycle exists somewhere.

Sources: [family_manifest.dart](lib/tdd/001-zuraffa-7-family-alignment/family_manifest.dart#L17-L42), [family_graph.dart](lib/tdd/002-one-dependency-umbrella/family_graph.dart#L53-L82)

The suite also proves the check can fail, which is what makes it a guard rather than a tautology. A synthetic healthy graph is mutated four ways: a member removed from the umbrella, a back-edge from the core, a two-adapter cycle, and a missing part. Each mutation must produce the exact expected violation list, so an implementation that returns "no violations" unconditionally cannot pass.

Sources: [a2_test.dart](test/tdd/002-one-dependency-umbrella/a2_test.dart#L21-L32), [a2_test.dart](test/tdd/002-one-dependency-umbrella/a2_test.dart#L51-L88)

## What the Topology Buys Each Consumer

The payoff is role-dependent, and the role is determined by which layer your code occupies. Application code sits at the top and takes the umbrella, which is why the umbrella's manifest states the intent explicitly: "a consumer adds `zuraffa_ffi` and gets every platform implementation, with no second dependency to add." Adapter authors sit at the bottom and take the core alone, which is only possible because the core never reaches upward.

| If you are… | You depend on | Why the topology allows it |
| --- | --- | --- |
| Writing application or example code | `zuraffa_ffi` only | The umbrella's four edges pull in the entire family transitively |
| Implementing a new platform adapter | `zuraffa_ffi_platform` (+ `zuraffa`) | The core is the unique sink; nothing above it is required |
| Testing or hosting one platform | that adapter + the core | Adapters depend downward only, so they resolve standalone |
| Modifying the umbrella | all five, in the workspace | The workspace resolves every member from one root |

Sources: [pubspec.yaml](packages/zuraffa_ffi/pubspec.yaml#L12-L20), [pubspec.yaml](pubspec.yaml#L11-L16), [register.dart](packages/zuraffa_ffi_android/lib/src/register.dart#L1-L6)

The single-dependency promise is kept at the **export** level, not just the dependency level. The umbrella's entry point re-exports its own service, then each adapter in full, then a named subset of the core via a `show` clause. That `show` clause is a topology decision as much as an API one: the contract travels upward to the consumer, while the envelope machinery stays below the public surface.

Sources: [zuraffa_ffi.dart](packages/zuraffa_ffi/lib/zuraffa_ffi.dart#L1-L27)

There is also a safety valve that only exists because of the layering. Since the umbrella — not the core — owns `registerFfiDependencies`, an application that installs `zuraffa_ffi` and forgets to wire an adapter still resolves an `FfiService`, backed by a placeholder port whose every operation raises a typed `port_not_wired` failure instead of a null dereference. The failure is reported at the layer that knows about application wiring, which is precisely the layer the adapters are forbidden to depend on.

Sources: [ffi_service.dart](packages/zuraffa_ffi/lib/src/ffi_service.dart#L65-L95), [ffi_service.dart](packages/zuraffa_ffi/lib/src/ffi_service.dart#L102-L108)

## Where the Rule Meets the Release Pipeline

Acyclicity is what makes the publish order computable. Because the graph is a DAG with the core as its unique sink, a topological order exists and is unique up to the three interchangeable adapters: the core first, then the adapters, then the umbrella. Both the publish script and the publish configuration encode exactly that sequence, and the script's dry-run retry loop exists because a dependent cannot resolve an in-family dependency until pub.dev's solver has caught up with the version just uploaded.

Sources: [publish.sh](scripts/publish.sh#L9-L9), [PUBLISH.md](PUBLISH.md#L8-L14), [publish.sh](scripts/publish.sh#L22-L32)

The rule also interacts with the **mono-version policy**. Every member declares the same `zuraffa` constraint and the same version, and the publish preparation script rewrites all in-family constraints to `^<version>` in one pass over the five pubspecs. This keeps the DAG consistent not only in shape but in version: no edge can point at a family member whose version the resolver would reject.

Sources: [prepare_for_publish.sh](scripts/prepare_for_publish.sh#L27-L42), [PUBLISH.md](PUBLISH.md#L39-L39)

One last wrinkle is workspace-specific. Each member carries `resolution: workspace`, which is meaningful only inside the repository; the publish preparation step deletes it, because a published package carrying that field fails to resolve outside a workspace. The dependency *shape* is identical in both states — only the resolution mode changes — which is why the topology check reads the manifests rather than the lockfile.

Sources: [prepare_for_publish.sh](scripts/prepare_for_publish.sh#L35-L42), [restore_dev_setup.sh](scripts/restore_dev_setup.sh#L15-L20)

## Verifying the Topology Yourself

Two commands are enough to confirm the graph on a fresh clone. The first runs the acyclicity scenario in isolation; the second prints the raw evidence the scenario reads, so you can compare the parsed edges against the manifests by eye.

```sh
# the acyclicity guard, in isolation
dart test --concurrency=2 test/tdd/002-one-dependency-umbrella/a2_test.dart

# the raw evidence: every member's in-family edges
grep -n "zuraffa_ffi" packages/*/pubspec.yaml
```

| File | What it contributes |
| --- | --- |
| `lib/tdd/002-one-dependency-umbrella/family_graph.dart` | Edge extraction, member set, DFS cycle detection |
| `lib/tdd/002-one-dependency-umbrella/a2_subject.dart` | The three clauses and their violation messages |
| `test/tdd/002-one-dependency-umbrella/a2_test.dart` | Happy path plus four mutation cases |
| `lib/tdd/001-.../family_manifest.dart` | Repository-root discovery and pubspec reading |
| `specs/002-one-dependency-umbrella/spec.md` | The acceptance criterion the scenario traces to |

Sources: [family_graph.dart](lib/tdd/002-one-dependency-umbrella/family_graph.dart#L1-L28), [spec.md](specs/002-one-dependency-umbrella/spec.md#L7-L10), [a2_test.dart](test/tdd/002-one-dependency-umbrella/a2_test.dart#L34-L49)

## Next Steps

With the topology settled, the natural next reads are the contract that sits at the bottom of the graph — [The FfiPort Contract: A Pure-Dart Platform Seam](9-the-ffiport-contract-a-pure-dart-platform-seam) — and the facade that sits at the top, [FfiService: Module Registry and Lifecycle Guard](10-ffiservice-module-registry-and-lifecycle-guard). To see how an adapter fills the middle layer without reaching upward, continue to [Adapter Anatomy: Channel, Port, and Registration Helper](12-adapter-anatomy-channel-port-and-registration-helper). For the release consequences of this ordering, read [Publish Pipeline and Mono-Version Policy](22-publish-pipeline-and-mono-version-policy); for the folder-level view, [Repository and Pub Workspace Map](5-repository-and-pub-workspace-map). If you intend to extend the family, [Adding a New Platform Adapter](25-adding-a-new-platform-adapter) walks the copy-and-rename path that preserves the rule.