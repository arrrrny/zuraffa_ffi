This page documents how the `zuraffa_ffi` federated family leaves the repository and arrives on pub.dev: the ordered publish pipeline, the workspace-resolution round-trip that makes a monorepo publishable, and the **mono-version policy** that keeps every package in the Zuraffa fleet locked to a single version number. The scope is deliberately operational — the *why* behind each script step, the failure modes the scripts absorb, and the release-time obligations (changelog propagation, lockfile alignment, README synchronization) that a clean publish depends on. It is written for the advanced developer who is cutting a release, not for the consumer installing the library.

## The Shape of the Problem: One Workspace, Five Hosted Packages

The repository is a **pub workspace**: a single root `pubspec.yaml` declares five members and one shared resolution, so locally the family resolves as one graph. Publishing inverts that model — pub.dev hosts each package independently, and the app-facing umbrella declares its siblings as *hosted* dependencies. That inversion is the entire reason a naive "publish everything" loop fails: a dependent's `--dry-run` cannot resolve an in-family dependency until that dependency is already live and visible to the solver. The pipeline is therefore defined by **dependency order**, not alphabetical or directory order.

```mermaid
graph LR
    P["zuraffa_ffi_platform<br/>(shared core)"] --> A["zuraffa_ffi_android"]
    P --> I["zuraffa_ffi_ios"]
    P --> M["zuraffa_ffi_macos"]
    A --> U["zuraffa_ffi<br/>(umbrella)"]
    I --> U
    M --> U
    P -.->|re-exported| U
```

The core is published first because every other member depends on it; the three adapters publish next because the umbrella depends on them; the umbrella publishes last because it sits at the top of the acyclic graph. This is the same acyclic rule that governs the package topology at build time, now expressed as a temporal ordering constraint at release time.

Sources: [pubspec.yaml](pubspec.yaml#L11-L16), [PUBLISH.md](PUBLISH.md#L8-L15), [publish.sh](scripts/publish.sh#L9-L9)

## The Three-Phase Pipeline

The pipeline is decomposed into three scripts plus a restore step, each owning exactly one concern. The separation matters because the phases run at different moments — preparation on a branch, publication against the live registry, and merge-back on master — and because failure recovery is per-phase.

```mermaid
graph TD
    A["1. Write ## &lt;version&gt; at TOP<br/>of root CHANGELOG.md"] --> B["2. prepare_for_publish.sh &lt;version&gt;<br/>branch + bump + strip + changelog + commit"]
    B --> C["3. git push origin publish-&lt;version&gt;"]
    C --> D["4. publish.sh<br/>dry-run retry + publish + propagate"]
    D --> E["5. push_to_master.sh -f<br/>merge --no-ff + tag + push + delete"]
    D -.->|optional local reset| F["restore_dev_setup.sh<br/>re-add resolution: workspace"]
```

| Phase | Script | Primary responsibility | Failure surface |
| --- | --- | --- | --- |
| Prepare | `prepare_for_publish.sh` | Create `publish-<version>` branch, bump all versions, align in-family constraints to `^<version>`, strip `resolution: workspace`, propagate changelog, commit | Dirty tree, existing branch, non-semver arg |
| Publish | `publish.sh` | Per-package dry-run with solver-propagation retry, tolerant publish, propagation wait | Unsolvable dry-run after 40 tries, non-"already exists" publish error |
| Merge | `push_to_master.sh` | Merge branch to master (`--no-ff`), tag `<version>`, push, delete branch | No publish branch, no commits ahead of master |
| Restore | `restore_dev_setup.sh` | Re-add `resolution: workspace` to every member, re-resolve | (Local hygiene only) |

Sources: [PUBLISH.md](PUBLISH.md#L17-L30), [prepare_for_publish.sh](scripts/prepare_for_publish.sh#L1-L24), [publish.sh](scripts/publish.sh#L1-L12), [push_to_master.sh](scripts/push_to_master.sh#L1-L9)

## Phase 1 — Prepare: The Workspace-to-Hosted Transform

`prepare_for_publish.sh` performs the single most consequential transformation in the pipeline: it converts a workspace member into a publishable package. Three edits happen per package in one loop. First, the `version:` line is rewritten to the target version. Second, every in-family caret constraint (`zuraffa_ffi: ^`, `zuraffa_ffi_platform: ^`, and the three adapters) is rewritten to `^<version>`, so the published graph is internally consistent at one version. Third — and this is the subtle one — the `resolution: workspace` line is **deleted**, because that field is only meaningful inside the repository; a published package carrying it fails to resolve for any consumer outside a workspace.

The version argument is validated as strict `X.Y.Z` semver, and the script refuses to run on a dirty working tree or when the target branch already exists — both guards prevent a half-transformed tree from being committed. After the version edits, the script extracts the `## <version>` entry from the root `CHANGELOG.md` via an `awk` state machine and prepends it to each package's `CHANGELOG.md`, falling back to a minimal entry derived from the last commit subject if the root entry is absent. It then stages and commits everything with a single `Prepare for publishing version <version>` message.

Sources: [prepare_for_publish.sh](scripts/prepare_for_publish.sh#L8-L42), [prepare_for_publish.sh](scripts/prepare_for_publish.sh#L44-L64)

## Phase 2 — Publish: Absorbing pub.dev's Eventual Consistency

`publish.sh` is engineered around a single external reality: **pub.dev is eventually consistent**. A version can appear in the REST API listing before the solver can resolve it, and the upload endpoint can reject a re-upload with "already exists" even while the listing lags. The script treats both as non-failures rather than errors.

For each package in dependency order, it first short-circuits if the version is already listed (`curl` against the packages API). It then runs `dart pub publish --dry-run` in a **retry loop of up to 40 attempts with 30-second sleeps**, because a dependent's dry-run cannot resolve an in-family dependency until the solver catches up. Only after the dry-run goes green does it attempt the real `dart pub publish --force`, wrapped so that an "already exists" response is swallowed as success while any other error aborts. Finally it polls the API for up to 30 rounds of 10-second sleeps to confirm propagation before the next dependent publishes. This is why the workflow documentation budgets **10–30 minutes** for a full run.

Sources: [publish.sh](scripts/publish.sh#L12-L32), [publish.sh](scripts/publish.sh#L34-L52), [PUBLISH.md](PUBLISH.md#L29-L29)

## Phase 3 — Merge and the Restore Round-Trip

`push_to_master.sh` closes the loop. It discovers the single `publish-*` branch, derives the version from its name, optionally confirms, verifies the branch actually has commits beyond master, then performs a `git merge --no-ff`, tags the version, pushes master with tags, and — under `-f` — deletes the branch locally and on the remote. The `--no-ff` merge preserves the publish branch as a discrete node in history, which is what makes the tag meaningful.

Because the publish branch stripped `resolution: workspace`, a developer returning to the working branch needs it restored. `restore_dev_setup.sh` re-appends `resolution: workspace` to any member missing it and runs `dart pub get` to re-resolve the family. Note the asymmetry the tooling documents: `dependency_overrides` never need restoring because pub strips them itself at publish time, whereas `resolution: workspace` must be manually re-added because the prepare script removed it.

Sources: [push_to_master.sh](scripts/push_to_master.sh#L7-L24), [restore_dev_setup.sh](scripts/restore_dev_setup.sh#L1-L23), [PUBLISH.md](PUBLISH.md#L21-L22)

## Mono-Version Policy: One Number for the Whole Fleet

The governing rule is stated at the foot of `PUBLISH.md`: **every package in the Zuraffa fleet shares one version number**. A release is not a per-package event; it is a fleet-wide alignment performed with `../zuraffa/scripts/update_fleet.sh <version>`. The repository's own history reflects this — the most recent commits are `chore(fleet): mono-version alignment to 7.6.1`, and the root and all five members currently declare `version: 7.6.1` with in-family constraints at `^7.6.1`. The changelog is a ledger of these alignments, with entries explicitly titled "Mono-version fleet alignment to 7.x.y."

The policy carries a hard corollary: **whenever a version is updated, the install guide in this repository's `README.md` MUST be updated to that release version in the same change.** The install snippet is the user-facing contract, and a version bump that leaves the snippet stale ships documentation that contradicts the published artifact.

Sources: [PUBLISH.md](PUBLISH.md#L39-L39), [pubspec.yaml](pubspec.yaml#L6-L6), [packages/zuraffa_ffi/pubspec.yaml](packages/zuraffa_ffi/pubspec.yaml#L5-L20), [CHANGELOG.md](CHANGELOG.md#L13-L40), [README.md](README.md#L26-L29)

## Release-Time Obligations: The Dependency-Bump Rule

Mono-version alignment is necessary but not sufficient. The fleet's dependency-bump rule adds a pre-release obligation: resolve the lockfile and align declared constraints to what actually resolved, because *the lockfile is what ships*. A `pubspec.yaml` declaring `^7.3.8` beside a resolved `7.4.2` guarantees the next machine resolves differently — so the release you cut is not the release anyone else gets. The prescribed dance is `rm -f pubspec.lock && dart pub get`, then set every caret constraint to the resolved version.

The rule then addresses what was *not* upgraded. `dart pub outdated` lists every package whose constraint refuses an available upgrade. The policy is explicit: **a publish continues as normal** — do not block the release — but you **MUST file a GitHub chore issue** enumerating the held-back packages, current and available versions, and whether a constraint or a transitive pin is responsible. A publish that silently leaves upgrades on the table is "a publish nobody knows is stale." Note that `pubspec.lock` is gitignored in this repository, so the lockfile dance is a local resolution step whose *output* is the aligned `pubspec.yaml` constraints, not a committed lock.

Sources: [AGENTS.md](AGENTS.md#L175-L215), [.gitignore](.gitignore#L1-L5)

## Failure Modes and How the Pipeline Absorbs Them

| Symptom | Root cause | Handling |
| --- | --- | --- |
| Dependent dry-run fails to resolve in-family dep | Solver lag after dependency publish | Retry loop, 40 × 30s (`publish.sh`) |
| `dart pub publish` reports "already exists" | API listing lags the upload endpoint | Swallowed as success (`publish.sh`) |
| Sibling `--dry-run` red until deps are hosted | Hosted in-family deps not yet on pub.dev | Publish strictly in order (`PUBLISH.md` note) |
| Consumer cannot resolve published package | `resolution: workspace` left in pubspec | Stripped by prepare; restored by restore script |
| Branch already exists / dirty tree | Leftover publish branch or uncommitted work | Prepare aborts with message |
| Release ships stale README version | Version bumped without doc sync | Policy: README MUST change in same commit |

Sources: [publish.sh](scripts/publish.sh#L22-L45), [PUBLISH.md](PUBLISH.md#L34-L35), [prepare_for_publish.sh](scripts/prepare_for_publish.sh#L22-L40)

## Where to Go Next

The publish pipeline is the terminal stage of the quality-and-delivery arc. For the gates that must pass *before* a release is cut, read [Static Analysis and Coverage Gates](21-static-analysis-and-coverage-gates) and [Test Layout and the Concurrency Guard](20-test-layout-and-the-concurrency-guard). For the rules that govern who may merge and how the fleet enforces package-level fixes, continue to [Agent Governance and Fleet-Wide Rules](23-agent-governance-and-fleet-wide-rules). To understand the dependency direction that dictates publish order, revisit [Federated Package Topology and the Acyclic Dependency Rule](8-federated-package-topology-and-the-acyclic-dependency-rule).