Agent governance in this repository is not a prose preamble — it is a **layered artifact system** in which authority, precedence, and enforcement are each encoded in a file that tooling can parse. The rules that bind an agent working in `zuraffa_ffi` arrive from four distinct layers: an external fleet file that is the single source of truth, a repository `AGENTS.md` whose rules are wrapped in machine-addressable delimiter blocks, machine-readable configuration that the `zfa` toolchain consumes directly, and an enforcement layer (the forklift pool, the test orchestration script) that makes certain rules structural rather than advisory. Understanding the layering matters because the layers disagree in one observable place, and knowing which layer wins is the difference between following the rules and following the wrong copy of them.

Sources: [AGENTS.md](AGENTS.md#L1-L16), [.zfa.json](.zfa.json#L1-L41), [tdd-profile.md](.specify/memory/tdd-profile.md#L1-L34)

## The Four-Layer Governance Stack

The governance model is best understood as a stack in which each layer owns a different *kind* of rule, and in which precedence is declared explicitly rather than implied by file order. The fleet layer owns rules that must be identical on every machine; the repository layer owns rules that are local refinements; the configuration layer owns rules that a program rather than a human must interpret; and the enforcement layer owns rules that must be impossible to violate by accident.

```mermaid
flowchart TD
    L0["Layer 0 — ~/.agents/AGENTS.md<br/>fleet HARD RULES<br/>(external, synced 3x/day)"]
    L1["Layer 1 — repo AGENTS.md<br/>pointer block + local rules"]
    L2["Layer 2 — machine-readable config<br/>.zfa.json · tdd-profile.md · dart_test.yaml"]
    L3["Layer 3 — enforcement<br/>forklift pool · test_all.sh · CI"]

    L0 -->|"wins on conflict<br/>unless L1 is MORE restrictive"| L1
    L1 -->|"declares the contract"| L2
    L2 -->|"is executed by"| L3
```

The precedence clause is the load-bearing sentence of the whole file: where the repository file and the fleet file disagree, **the fleet file wins unless the repository file is MORE restrictive for this repo**. That asymmetry is deliberate — it permits a repository to tighten a fleet rule (a lower concurrency ceiling, a stricter analyzer gate) while forbidding it from loosening one. The same file states the maintenance consequence: future fleet-wide rule changes are made *once* in the fleet file, never by editing every repository.

Sources: [AGENTS.md](AGENTS.md#L1-L16)

| Layer | Artifact | Owns | Editable in this repo? |
| --- | --- | --- | --- |
| 0 | `~/.agents/AGENTS.md` | Fleet-wide HARD RULES, synced from `arrrrny/skills` | No — synced by `sync-skills` |
| 1 | `AGENTS.md` | Pointer block + repo-local hard rules | Yes, outside the pointer block |
| 2 | `.zfa.json`, `.specify/memory/tdd-profile.md`, `dart_test.yaml` | Toolchain behavior, gates, defaults | Yes, but consumed by programs |
| 3 | forklift pool, `scripts/test_all.sh`, CI | Structural enforcement | No — external systems |

Sources: [AGENTS.md](AGENTS.md#L1-L16), [.zfa.json](.zfa.json#L13-L41), [tdd-profile.md](.specify/memory/tdd-profile.md#L24-L33), [test_all.sh](scripts/test_all.sh#L13-L17)

## The Pointer Block: How Fleet Rules Reach This Repository

The first sixteen lines of `AGENTS.md` are not authored locally. They sit between `<!-- fleet-agents-pointer:begin -->` and `<!-- fleet-agents-pointer:end -->` and exist to instruct the agent to load `~/.agents/AGENTS.md` *before* applying anything else in the file. This is the mechanism by which a rule change propagates to every repository at once: the pointer is stable, the fleet file behind it is not. The block names four fleet-wide HARD RULES it carries — the **skills-sync rule**, the **English-only response rule**, the **GitHub account spelling** (`arrrrny` = a + exactly 4 r's + ny), and the **machine bootstrap contract** (`arrrrny/scripts` + `arrrrny/skills`).

The skills-sync rule is the one with the widest blast radius for a documentation or code change: every merge-PR task must check the repository's exposed skills, create or update them when exported behavior changes, and auto-PR them to `arrrrny/skills`. In this repository, "exported behavior" has a concrete referent — the public API surface re-exported from the umbrella package — which is why an exported-symbol change is never a purely local edit.

Sources: [AGENTS.md](AGENTS.md#L1-L16)

| Fleet HARD RULE | Obligation it imposes here |
| --- | --- |
| Skills-sync | On any exported-behavior change, update the repo's skills and auto-PR to `arrrrny/skills` |
| English-only | All responses, and by extension all authored documentation, in English |
| Account spelling | `arrrrny` — a + exactly four r's + ny, in every remote and issue reference |
| Machine bootstrap | New machines are provisioned from `arrrrny/scripts` + `arrrrny/skills` |

Sources: [AGENTS.md](AGENTS.md#L4-L15)

## The Misfire Rule: The Non-Negotiable Top Rule

The misfire rule is marked `HARD, NON-NEGOTIABLE — HARDCODED TOP RULE` and closes with an explicit precedence claim: it takes precedence over all other rules, and a misfire may never be skipped or rationalized away. Its structure is a two-branch decision keyed on *what* failed, and the branches differ only in the reporting target — the four-step shape (stop, report, work around, document) is identical.

```mermaid
flowchart TD
    M["Misfire detected<br/>test failure · compile error · crash · unexpected output"] --> Q{"Related to zuraffa?"}
    Q -->|"Yes"| Z1["1. STOP on first misfire"]
    Q -->|"No (repo itself)"| R1["1. STOP on first misfire"]
    Z1 --> Z2["2. Report to arrrrny/zuraffa<br/>command · expected vs actual · root cause"]
    R1 --> R2["2. Report to the repo's GitHub<br/>with full details"]
    Z2 --> Z3["3. Continue with a workaround"]
    R2 --> R3["3. Continue with a workaround"]
    Z3 --> Z4["4. Comment in code<br/>workaround + link to the issue"]
    R3 --> R4["4. Comment in code<br/>explaining the workaround"]
```

The rule's most consequential property for an agent is step 3: the instruction is to *continue with a workaround* so the task passes, not to halt the task. The failure is converted into a tracked external artifact plus an in-code breadcrumb, and the work proceeds. That is a deliberate trade of immediate purity for traceability — the issue is the durable record, the comment is the local one.

Sources: [AGENTS.md](AGENTS.md#L19-L37)

| Dimension | Zuraffa-related misfire | Repo-related misfire |
| --- | --- | --- |
| Report target | `arrrrny/zuraffa` GitHub | The repository's own GitHub |
| Report payload | Failing command, expected vs actual, root cause | Full details |
| Continuation | Workaround that makes the task pass | Workaround that makes the task pass |
| In-code obligation | Comment naming the workaround + issue link | Comment explaining the workaround |

Sources: [AGENTS.md](AGENTS.md#L22-L34)

## The Forklift Pool Owns the PR

No pull request in these repositories is merged by hand. Every PR is reviewed by the **forklift pool** (`arrrrny/forklift`, the local PR-review pipeline), which mints exactly three tasks in a fixed order, and that chain is the only sanctioned path from "PR opened" to "PR merged": `PR review <repo>#<n>`, then `Apply review fixes <repo>#<n>`, then `Merge PR <repo>#<n>`. The merge task refuses to run while reviewer findings are still unaddressed, which makes the ordering self-enforcing rather than merely conventional.

The rationale for the prohibition is a concrete failure mode, not an aesthetic preference. A hand merge lands the code while findings are still open; the pool's fixes task is then killed by its **closed-PR guard** — the dispatcher log records `…#<n> is closed — cancelled, no agent started` — and every finding the review posted is dropped with nobody to own it. The rule's phrasing is precise about the category error: that is not a review, it is a race the pipeline cannot win.

Sources: [AGENTS.md](AGENTS.md#L39-L59)

```mermaid
sequenceDiagram
    participant Agent
    participant Pool as forklift pool
    participant Board as 127.0.0.1:8888/tasks
    Agent->>Pool: PR opened
    Pool->>Board: PR review <repo>#<n> (queued)
    Board-->>Agent: findings posted on PR
    Pool->>Board: Apply review fixes <repo>#<n>
    Pool->>Board: Merge PR <repo>#<n> (refuses while findings open)
    Agent->>Board: poll until Merge PR row = done
```

The operational corollary is that **the board is the source of truth, not the PR page**. The prescribed read is a loopback, IPv4-only request — never `localhost` — filtered to the three stage titles:

```bash
curl -s http://127.0.0.1:8888/tasks \
  | jq -r '.[] | select(.title | test("PR review|Apply review fixes|Merge PR")) \
          | [.title, .status, .id] | @tsv'
```

An agent's correct posture is to wait: poll the board until the `Merge PR <repo>#<n>` row is terminal. A fixes row reading `failed` or `cancelled` means the PR was *not* reviewed-and-fixed; the remedy is to read that row's `errorMessage`, fix the cause, and let the pipeline requeue it — relabelling a failed task requeues it in the same call via `POST /tasks/<id>/label`.

Sources: [AGENTS.md](AGENTS.md#L61-L80)

| `status` | Meaning for an agent |
| --- | --- |
| `queued` | Claimable; the only state a claim CAS can win |
| `running` | An agent holds it |
| `done` | Stage complete; `Merge PR … = done` is the terminal condition |
| `failed` | Read `errorMessage`, fix the cause, relabel to requeue |
| `needsInput` | Blocked on a human decision |
| `cancelled` | Not reviewed-and-fixed; the closed-PR guard fired |
| `paused` | Held by the operator |

Sources: [AGENTS.md](AGENTS.md#L71-L76)

## Waiting Is a Status: `locked`, and the Dependency Declaration

The pool models inter-task waiting as a **status rather than a retry loop**. A task whose declared dependencies have not departed their last stops sits in `locked` — born locked when the hold already exists at mint, and locked otherwise by the pool's 30-second dependency sweep, which stores the hold reason (`dependency lock: …`) on the row. The lock is structural: the claim CAS wins `queued` rows only, so no agent decision, force-start marker, or settings row can put a locked row on a lane. Exactly two things release it — the sweep's `locked -> queued` transition one cycle after the dependency departs, or the operator's `POST /tasks/<id>/dependencies` with an empty list, which clears the set and releases at once.

The practical instruction is therefore to **declare the dependency at issue time** rather than to poll. An issue body line `Depends on: owner/repo#123` — or `./ingest.sh --depends-on "owner/repo#123, owner/other#9"`, or `dependencies` on `POST /tasks` — makes the minted task born locked, closing the window in which an agent could claim work whose prerequisite has not landed.

Sources: [AGENTS.md](AGENTS.md#L83-L115)

| Impulse | What actually happens |
| --- | --- |
| "Just start it" | Impossible — the claim CAS only wins `queued` rows |
| Cancel it, it looks stuck | Wrong — waiting is the pool's decision and the row is behaving correctly |
| Busy-wait / retry loop | Unnecessary — the sweep releases it one cycle after the dependency departs |
| Declare `Depends on:` at issue time | Correct — the task is born locked, no race window |

Sources: [AGENTS.md](AGENTS.md#L91-L115)

The dependency rule is also the orchestration arm of a deeper architectural commitment: **fix it once, at the package level**. A defect in a shared package is fixed in the package, not patched around in each consumer; a fix that lands in only one app is an incomplete fix and must be ported down to the layer that owns the behaviour. This is the same acyclic discipline that governs the family's package topology, now expressed as a cross-repository sequencing constraint — the consumer's task stays `locked` until the owning package's PR merges.

Sources: [AGENTS.md](AGENTS.md#L117-L132), [8-federated-package-topology-and-the-acyclic-dependency-rule](8-federated-package-topology-and-the-acyclic-dependency-rule)

## Worktree Hygiene: `/tmp` Clones Only

Every piece of work on a PR or an issue happens in its own clone under `/tmp`, and that clone dies with the task: `git clone https://github.com/<owner>/<repo>.git /tmp/<repo>-<pr-or-issue>`. Two prohibitions give the rule its shape. Never clone into `~/Developer` — a clone left there is indistinguishable from the primary checkout. Never clone into the forklift checkout — a bare repo slug as the clone target is how a stray checkout ends up inside the repository root. The pool's own lanes already follow this convention (`/tmp/fix-pr-<n>`, `/tmp/review-pr-<n>`, `/tmp/issue-<n>`, …) and remove their clones when the task settles, so an agent that deviates is both non-compliant and operating outside the pattern the tooling expects.

Sources: [AGENTS.md](AGENTS.md#L135-L151)

## Fleet Guards That Reach Into This Repository's Toolchain

Two fleet rules are not about process at all but about the toolchain, and both land on this repository in a verifiable way. The **test concurrency guard** caps concurrency at 2 — an un-capped `flutter test` fan once starved the shared host's services (load 260; `arrrrny/forklift#176`) — and the rule is explicit that there is no config-file knob for `flutter test`, so the flag is the only lever and must be passed every time. The **dependency-bump rule** holds that publishing without a dependency bump is a no-op: resolve the lockfile, align declared constraints to what resolved, and file a GitHub chore issue for whatever `dart pub outdated` still reports, while letting the publish continue rather than blocking on it.

| Guard | Declared in | Enforced by | This repo's state |
| --- | --- | --- | --- |
| Concurrency ≤ 2 | `AGENTS.md` | The `--concurrency=2` flag on every invocation | `scripts/test_all.sh` passes it; `dart_test.yaml` declares `concurrency: 4` |
| Dependency chore issue | `AGENTS.md` | Convention at release time | Obligation carried by the publish flow |
| Mono version | `PUBLISH.md` | Fleet-wide version bump script | Root `pubspec.yaml` at `7.6.1` |
| Analyze gate | `tdd-profile.md` | `dart analyze` | `analyze-gate: errors-only` |

Sources: [AGENTS.md](AGENTS.md#L153-L173), [AGENTS.md](AGENTS.md#L175-L201), [test_all.sh](scripts/test_all.sh#L13-L17), [dart_test.yaml](dart_test.yaml#L1-L8), [tdd-profile.md](.specify/memory/tdd-profile.md#L26-L33), [PUBLISH.md](PUBLISH.md#L39-L39), [pubspec.yaml](pubspec.yaml#L1-L6)

The concurrency row is the one place where the layers visibly disagree, and it is instructive rather than alarming. `dart_test.yaml` declares `concurrency: 4`, which is the default `dart test` would pick up, while the orchestration script passes `--concurrency=2` explicitly on every run — the flag overrides the file, so the suite as executed is compliant. The residual risk is the *manual* invocation: a developer who runs `dart test` at the root without the flag inherits 4, not 2. The fleet rule anticipates exactly this by insisting the flag be passed anyway, and the repository's own TDD profile encodes the same command shape in machine-readable form (`single`, `file`, `suite` all carry `--concurrency=2`). The governance lesson generalizes: a rule that lives only in a config file is a default, while a rule that lives in the invocation is a guarantee.

Sources: [dart_test.yaml](dart_test.yaml#L4-L8), [test_all.sh](scripts/test_all.sh#L16-L16), [AGENTS.md](AGENTS.md#L159-L172), [tdd-profile.md](.specify/memory/tdd-profile.md#L26-L33), [20-test-layout-and-the-concurrency-guard](20-test-layout-and-the-concurrency-guard)

## Governance Encoded as Configuration

Beneath the prose rules sits a second governance surface that is consumed by programs rather than read by agents, and it is worth distinguishing because it changes *what kind* of compliance is possible. `.zfa.json` is the `zfa` toolchain's repository profile: it declares the mocking library and marker, the plugin defaults, planning presets, UI targets, and entity conventions. Two entries are governance-relevant in themselves. The plugin defaults set `"agent": false` — agent scaffolding is switched off in this repository, so governance here is a *process* contract rather than a codegen one — while `"test": true`, `"di": true`, and `"repository": true` keep the layers the TDD workflow depends on. The `entity` block (`entityFirst`, `jsonByDefault`, `compareByDefault`) fixes the shape generated types must take, which is the configuration-level expression of "fix it once, at the package level."

Sources: [.zfa.json](.zfa.json#L1-L64)

The specification template is the third configuration surface, and it is where governance becomes *machine-checkable routing* rather than reviewer discretion. Every acceptance scenario must carry a `**Type**` marker on the line after its Given/When/Then header, because `zfa tdd plan` routes behaviour by that marker and never by prose sniffing, and `--strict-routing` refuses a scenario without one. Functional requirements that exercise a declared contract row must name it on a `traces:` continuation line, and a trace to a name no row declares is refused as a dangling reference. The `## Lanes` block then constrains *where* a behaviour may be implemented: `flutter_allowed: false` on the CORE lane is enforced by a noFlutter guard that rejects any Flutter reference, so the engine/skin split is a compile-time property rather than a style guideline.

Sources: [spec-template.md](.specify/templates/spec-template.md#L38-L46), [spec-template.md](.specify/templates/spec-template.md#L106-L113), [spec-template.md](.specify/templates/spec-template.md#L198-L224)

| Governance concern | Prose location | Machine-checkable location |
| --- | --- | --- |
| Behaviour routing | Template guidance | `**Type**:` marker + `--strict-routing` |
| Contract traceability | Template guidance | `traces:` line, dangling reference refused |
| Engine/skin separation | `## Lanes` prose | `flutter_allowed` + noFlutter guard |
| Test concurrency | Fleet HARD RULE | `--concurrency=2` in `tdd-profile.md` keys |
| Analyze strictness | Fleet convention | `analyze-gate: errors-only` |

Sources: [spec-template.md](.specify/templates/spec-template.md#L38-L46), [spec-template.md](.specify/templates/spec-template.md#L106-L137), [spec-template.md](.specify/templates/spec-template.md#L211-L224), [tdd-profile.md](.specify/memory/tdd-profile.md#L26-L33)

## Enforcement Versus Convention

The final distinction an intermediate developer needs is which rules are *structurally* enforced and which depend on an agent's compliance. Structural enforcement is the design goal: the concurrency ceiling is enforced by the script, the PR ordering by the pool's refusal to merge with open findings, the dependency wait by the claim CAS, and the engine/skin boundary by a guard. Convention-only rules — the misfire reporting, the `/tmp` clone discipline, the dependency chore issue — are the ones where an agent's judgment is the actual control, and they are correspondingly the ones written with the most explicit "never" phrasing.

| Rule | Enforcement class | Failure mode if violated |
| --- | --- | --- |
| Never merge a PR by hand | Structural (pool closed-PR guard) | Findings dropped, fixes task cancelled |
| Never start a `locked` task | Structural (claim CAS on `queued` only) | Claim simply fails |
| Concurrency ≤ 2 | Structural in `test_all.sh`; conventional when run manually | Host starvation (load 260 precedent) |
| Misfire stop-report-workaround | Convention | Silent defect, no tracking issue |
| `/tmp` clone only | Convention | Stray checkout, ambiguous worktree |
| File the upgrade chore | Convention | A publish nobody knows is stale |
| Skills-sync on exported change | Convention (fleet) | Fleet skills drift from code |

Sources: [AGENTS.md](AGENTS.md#L39-L59), [AGENTS.md](AGENTS.md#L91-L103), [AGENTS.md](AGENTS.md#L153-L172), [AGENTS.md](AGENTS.md#L19-L37), [AGENTS.md](AGENTS.md#L135-L151), [AGENTS.md](AGENTS.md#L195-L201), [AGENTS.md](AGENTS.md#L6-L12)

One last observation completes the picture: this checkout contains **no `.github/` directory**, so the CI enforcement the fleet rule references lives outside the repository. Governance for `zuraffa_ffi` is therefore genuinely external at the top (fleet file, pool, CI) and genuinely local at the bottom (the `AGENTS.md` blocks, the `zfa` profile, the TDD template) — with the repository's own file acting as the adapter that translates fleet policy into commands the local toolchain will actually execute.

Sources: [AGENTS.md](AGENTS.md#L169-L172), [AGENTS.md](AGENTS.md#L1-L16), [.zfa.json](.zfa.json#L13-L41), [specs/README.md](specs/README.md#L1-L5)

## Where to Go Next

Having established how governance is layered and enforced, the natural continuations are the pages that document the artifacts these rules govern. [Test Layout and the Concurrency Guard](20-test-layout-and-the-concurrency-guard) explains the workspace topology that makes `--concurrency=2` a per-package concern rather than a single flag. [Publish Pipeline and Mono-Version Policy](22-publish-pipeline-and-mono-version-policy) covers the release-time obligations the dependency-bump rule attaches to. [Receipts and Provenance Tracking](19-receipts-and-provenance-tracking) documents the evidence artifacts that make an agent's compliance auditable, and [Spec Records and Acceptance Scenarios](16-spec-records-and-acceptance-scenarios) shows how the template's routing markers become generated tests.