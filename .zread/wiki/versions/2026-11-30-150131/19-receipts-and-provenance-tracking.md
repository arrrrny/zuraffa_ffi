A receipt is the smallest unit of proof this repository produces: a committed, hash-anchored record that a specific command ran, against a specific target, at a specific instant, and touched a specific set of files. The system is not one artifact but **two cooperating families** — flat `proof.v1` command receipts under `.zfa/receipts/`, and per-lane verdict receipts under `specs/<feature>/tdd/` — bound together by a chain of ledgers that runs from requirement text to executable evidence. This page documents the anatomy of both families, the filename encoding that makes the directory self-indexing, the sanction envelope that distinguishes a bare invocation from an authorized one, and the hash chain that makes the cycle log tamper-evident. It is the evidence layer that the [Engine/Skin Contract, Ledgers, and Traceability](18-engine-skin-contract-ledgers-and-traceability) page describes from the producer's side; here the emphasis is on reading, verifying, and auditing what was produced.

## Two Receipt Families, Two Schemas

The repository deliberately splits proof into two artifacts with **incompatible schemas**, because they answer different questions and are consumed by different gates. Command receipts answer *"did this invocation happen, and what did it write?"* Lane receipts answer *"is this lane finished, and what is its verdict?"* The command family is flat and append-only — 51 files in a single directory with no feature partitioning — while the lane family is nested per feature and overwritten in place on each drive.

```mermaid
graph TB
    subgraph PROOF["Proof receipts — .zfa/receipts/ — schema proof.v1"]
        G["tdd gen"]
        VR["tdd verify-red"]
        M["tdd make"]
        RE["tdd run-engine / run-skin"]
    end
    subgraph LANE["Lane receipts — specs per feature / tdd — schema 1"]
        ER["04-engine-receipt.json"]
        SR["04-skin-receipt.json"]
        SP["split-receipt.json"]
    end
    subgraph LEDGER["Ledgers and journals"]
        AR["artifacts.json"]
        PL["provenance-ledger.json"]
        J["journal.json"]
        CL["cycle-log.md"]
    end
    G --> AR
    G --> PL
    VR --> CL
    M --> CL
    RE --> ER
    RE --> SR
    RE --> J
    SP --> ER
    AR --> VR
    PL --> VR
    ER --> V["verification.md"]
    CL --> V
```

The two families are not redundant. A `proof.v1` receipt records the *side effects* of one command — the files it created or updated, with hashes. A lane receipt records the *terminal state* of a whole drive, and it is the lane receipt that `journal.json` points at through its `refs` block. Neither can substitute for the other: the command receipt has no verdict, and the lane receipt has no file hashes.

| Dimension | Command receipt | Lane receipt |
|---|---|---|
| Location | `.zfa/receipts/<timestamp>-<slug>.json` | `specs/<feature>/tdd/04-{engine,skin}-receipt.json` |
| Schema marker | `"schema": "proof.v1"` | `"schema": 1` |
| Cardinality | Append-only, 51 files, never overwritten | One per lane, overwritten each drive |
| Core fields | `command`, `target`, `repro`, `input`, `files[]` | `lane`, `verdict`, `result`, `behaviors`, `counts` |
| Integrity anchor | Per-file `sha256` + `bytes` + `snapshot` | None — the verdict is the payload |
| Primary consumer | Human/agent audit of a single step | `journal.json` `refs`, and the coverage gate |

Sources: [2026-10-20T18-56-39.899545Z-tdd_gen-A1.json](.zfa/receipts/2026-10-20T18-56-39.899545Z-tdd_gen-A1.json#L1-L30), [04-engine-receipt.json](specs/001-zuraffa-7-family-alignment/tdd/04-engine-receipt.json#L1-L22), [04-skin-receipt.json](specs/001-zuraffa-7-family-alignment/tdd/04-skin-receipt.json#L1-L17), [journal.json](specs/001-zuraffa-7-family-alignment/tdd/journal.json#L25-L56)

## Anatomy of a Proof Receipt

Every one of the 51 command receipts carries **exactly the same eleven top-level keys**, which makes the family uniformly machine-parseable regardless of which command produced it. The invariant envelope is `schema`, `command`, `target`, `repro`, `at`, `generator_version`, `input`, `files`, `receipt_version`, `min_core_version`, and `generated_against_core`. What varies is only the *content* of `input` and `files` — never the shape.

The `files[]` array is where the receipt earns its name. Each entry binds a path to an `action` (`create` or `update`), a `sha256` digest, a byte count, and a `snapshot`. The snapshot is a **bounded prefix**, not the full file: the A1 generation receipt's test snapshot terminates mid-word at `admits the latest published \`zuraffa\` re`, which means the field exists for human and agent inspection while the `sha256` remains the sole authoritative integrity anchor. The pairing of a truncated preview with a full digest is what lets a receipt stay small enough to commit 51 times without becoming a second copy of the repository.

| Field | Type | Role |
|---|---|---|
| `schema` | string | Always `proof.v1`; the family's version tag |
| `command` | string | The invoked subcommand, e.g. `tdd verify-red --re-certify` |
| `target` | string | Behavior id (`A1`) or feature slug for lane drives |
| `repro` | string | Copy-pasteable reproduction command |
| `at` | ISO-8601 | UTC timestamp with microsecond precision |
| `generator_version` | string | Version of the emitting tool (`7.2.0`) |
| `input` | object | The sanction envelope — see below |
| `files` | array | Realized files with `path`, `action`, `sha256`, `bytes`, `snapshot` |
| `receipt_version` | int | Schema revision of the receipt itself (`1`) |
| `min_core_version` | string | Oldest core that can read this receipt (`6.0.0`) |
| `generated_against_core` | string | Core version that produced it (`7.2.0`) |

Sources: [2026-10-20T18-56-39.899545Z-tdd_gen-A1.json](.zfa/receipts/2026-10-20T18-56-39.899545Z-tdd_gen-A1.json#L1-L30), [2026-10-20T19-08-22.473694Z-tdd_make-A1.json](.zfa/receipts/2026-10-20T19-08-22.473694Z-tdd_make-A1.json#L11-L23)

## The Filename as an Index

The directory is flat, so the filename carries all the routing information. The encoding rule is mechanical and reversible: an ISO-8601 timestamp with `:` and `.` replaced by `-`, then a hyphen, then the command with spaces collapsed to `_`, then a hyphen, then the target. The result is that `ls .zfa/receipts` is a sortable, self-describing ledger where the target is always the final `-`-delimited segment.

This rule produces one genuinely confusing artifact worth naming explicitly. The invocation `zfa tdd make A1` slugifies to `tdd_make_A1` and then appends `-A1`, yielding `2026-10-20T19-28-49.630682Z-tdd_make_A1-A1.json` — the behavior id appears twice, once inside the slug and once as the target suffix. It is not a duplicate or a typo; it is the encoding applied faithfully to a command that already named its target. The same doubling appears in `tdd_verify-red_A1_--re-certify-A1.json`, where the `--re-certify` flag is preserved verbatim inside the slug.

| Filename | `command` | `target` |
|---|---|---|
| `…-tdd_gen-A1.json` | `tdd gen` | `A1` |
| `…-tdd_make-A1.json` | `tdd make` | `A1` |
| `…-tdd_make_A1-A1.json` | `tdd make A1` | `A1` |
| `…-tdd_verify-red_--re-certify-A1.json` | `tdd verify-red --re-certify` | `A1` |
| `…-tdd_run-engine-001-zuraffa-7-family-alignment.json` | `tdd run-engine` | `001-zuraffa-7-family-alignment` |

Note also that `target` is **overloaded**: it holds a behavior id for per-behavior commands and a feature slug for lane drives. Any consumer that assumes `target` is always an `A<n>` identifier will mis-parse the four `run-engine`/`run-skin` receipts.

Sources: [2026-10-20T19-28-49.630682Z-tdd_make_A1-A1.json](.zfa/receipts/2026-10-20T19-28-49.630682Z-tdd_make_A1-A1.json#L1-L14), [2026-10-20T20-54-47.924788Z-tdd_verify-red_A1_--re-certify-A1.json](.zfa/receipts/2026-10-20T20-54-47.924788Z-tdd_verify-red_A1_--re-certify-A1.json#L1-L14), [2026-10-20T22-28-57.368800Z-tdd_run-engine-001-zuraffa-7-family-alignment.json](.zfa/receipts/2026-10-20T22-28-57.368800Z-tdd_run-engine-001-zuraffa-7-family-alignment.json#L1-L12)

## The Input Envelope as a Sanction Record

The `input` object is the receipt's **authorization record**, and its shape is the clearest signal of whether a command was a routine step or a sanctioned intervention. Bare invocations carry only `feature`. The moment a command names its target explicitly *and* performs a hand-delta transition, three additional keys appear: `sanctioned: true`, `hand_delta: true`, and a `transition` label.

The `transition` value is the discriminator between the two hand-delta paths. `tdd make A1` records `transition: "skip"`, while `tdd verify-red A1 --re-certify` records `transition: "re-certify"`. Both are sanctioned and both carry `hand_delta`, but they mean different things: `skip` marks a make that proceeded past a step, whereas `re-certify` marks a deliberate re-binding of green evidence to a changed subject shape. Lane drives use a third envelope shape entirely — `sanctioned` plus `terminal`, with no `hand_delta` and no `transition`, because a lane drive is terminal by definition rather than a delta against a prior certification.

| Command | `input` keys | Semantics |
|---|---|---|
| `tdd gen` | `feature` | Routine generation |
| `tdd verify-red` | `feature` | Routine red certification |
| `tdd verify-red --re-certify` | `feature` | Re-certification, target inferred |
| `tdd verify-red A1 --re-certify` | `sanctioned`, `hand_delta`, `transition: re-certify`, `behavior`, `feature` | Explicit sanctioned re-certification |
| `tdd make` | `feature` | Routine green certification |
| `tdd make A1` | `sanctioned`, `hand_delta`, `transition: skip`, `behavior`, `feature` | Explicit sanctioned make |
| `tdd run-engine` / `run-skin` | `sanctioned`, `terminal`, `feature` | Terminal lane drive |

The practical consequence is that **re-certification is over-represented in the record**: 18 of the 51 receipts are re-certifications, split evenly between the bare `--re-certify` form (9) and the explicit-target form (9). This is not noise — it is the audit trail of a subject whose shape changed after its first red certification, which is precisely the scenario the `--re-certify` flag exists to make honest.

Sources: [2026-10-20T19-28-49.630682Z-tdd_make_A1-A1.json](.zfa/receipts/2026-10-20T19-28-49.630682Z-tdd_make_A1-A1.json#L8-L14), [2026-10-20T20-54-47.924788Z-tdd_verify-red_A1_--re-certify-A1.json](.zfa/receipts/2026-10-20T20-54-47.924788Z-tdd_verify-red_A1_--re-certify-A1.json#L8-L14), [2026-10-20T22-29-10.020957Z-tdd_run-skin-001-zuraffa-7-family-alignment.json](.zfa/receipts/2026-10-20T22-29-10.020957Z-tdd_run-skin-001-zuraffa-7-family-alignment.json#L8-L12)

## The Provenance Chain

Provenance in this repository is a **chain of custody with six bindings**, where each stage adds a different kind of assertion and none of the stages is sufficient alone. The chain begins with requirement text, passes through routing and file realization, and terminates in a verification report that re-anchors everything to hashes. The critical property is that the links are *typed*: a spec hash, a gen fingerprint, a diff hash, and a subject hash are four different things that happen to all be SHA-256 digests, and treating them as interchangeable is the most common misreading of the record set.

```mermaid
graph LR
    S["spec.md<br/>AC-1 to AC-4"] --> T["traceability.md<br/>AC to A mapping"]
    T --> P["04-ENGINE.md<br/>lane routing"]
    P --> A["artifacts.json<br/>gen_fingerprint"]
    A --> L["provenance-ledger.json<br/>diffHash per file"]
    L --> J["journal.json + cycle-log.md<br/>red and green evidence"]
    J --> R[".zfa/receipts<br/>proof.v1 side effects"]
    R --> V["verification.md<br/>spec_hash + subject_hash"]
```

| Stage | Record | Binding it contributes | 001 cardinality |
|---|---|---|---|
| 1 | `spec.md` | Names the acceptance criterion | 4 criteria |
| 2 | `traceability.md` | Maps `AC-*` to behavior rows | 4 rows |
| 3 | `04-ENGINE.md` / `split-receipt.json` | Routes each behavior to a lane | 4 CORE, 0 SKIN |
| 4 | `artifacts.json` | Binds behavior to runnable identity + `gen_fingerprint` | 4 records |
| 5 | `provenance-ledger.json` | Records each realized file with `diffHash` and `adapter` | 10 entries |
| 6 | `journal.json` + `cycle-log.md` | Records red/green cycles with a hash chain | 3 entries |
| 7 | `verification.md` | Re-anchors `spec_hash` and per-subject `subject_hash` | 4 subject hashes |

`artifacts.json` operates at the level of **runnable identity** rather than file identity: its `runnable_test_name` concatenates the test path, the behavior id, and the behavior text, so a test cannot be silently re-pointed at a different scenario without the fingerprint changing. `provenance-ledger.json` operates one level lower, recording each realized file with a `diffHash`, the `adapter` that wrote it (`gen`), and a timestamp. In feature 001 the A1 test and subject each appear **twice** with different diff hashes, which is the ledger doing its job as a history of file realization rather than a single snapshot.

Sources: [spec.md](specs/001-zuraffa-7-family-alignment/spec.md#L5-L14), [traceability.md](specs/001-zuraffa-7-family-alignment/tdd/traceability.md#L5-L19), [artifacts.json](specs/001-zuraffa-7-family-alignment/tdd/artifacts.json#L1-L1), [provenance-ledger.json](specs/001-zuraffa-7-family-alignment/tdd/provenance-ledger.json#L1-L36), [verification.md](specs/001-zuraffa-7-family-alignment/tdd/verification.md#L62-L68)

## The Cycle Log Hash Chain

The `cycle-log.md` is described in its own header as append-only with newest last, and it is the only record in the system that is **cryptographically chained**. Each entry terminates with a `prev-hash` and a `hash`; the first entry of each behavior chain uses the literal sentinel `genesis`. Because the sentinel recurs, the log is not one global chain but **one chain per behavior** — A1, A2, A3, and A4 each begin their own lineage at `genesis` and link forward independently.

This per-behavior topology is a deliberate design choice with a real consequence: a red entry for A2 is not chained to a red entry for A1, so the four behaviors can be driven concurrently without their evidence interleaving into a single fragile chain. The A1 lineage is the longest, running from `663dabb9…` through six subsequent entries, because A1 is the behavior that was regenerated, re-certified, and re-driven most often.

| Behavior | Chain start | Red entries | Green entries | Terminal hash |
|---|---|---|---|---|
| A1 | `genesis` → `663dabb9…` | 2 | 4 | `e3be601d…` |
| A2 | `genesis` → `49964b9f…` | 1 | 3 | `1e0ab6fe…` |
| A3 | `genesis` → `88f24721…` | 1 | 3 | `f51c9826…` |
| A4 | `genesis` → `36cdd62e…` | 1 | 3 | `3d19de19…` |

The **red** entry is the load-bearing one. Its block records `classification: assertionFailure`, the `subject-hash` of the stub that failed, the exact `dart test --concurrency=2 … --plain-name …` command, `exit: 1`, and the captured runner output showing `UnimplementedError: subject_a1 not implemented`. That output is the evidence that the test existed and failed *before* the implementation — the property that makes the whole TDD claim honest rather than retrofitted.

Sources: [cycle-log.md](specs/001-zuraffa-7-family-alignment/tdd/cycle-log.md#L1-L43), [cycle-log.md](specs/001-zuraffa-7-family-alignment/tdd/cycle-log.md#L45-L83), [cycle-log.md](specs/001-zuraffa-7-family-alignment/tdd/cycle-log.md#L118-L143)

## Write Ordering and the Terminal Verdict

The lane receipt, the journal entry, and the command receipt are written in a **fixed order** within a single drive, and the timestamps prove it. For the 001 engine drive, `04-engine-receipt.json` lands at `22:28:57.350127Z`, the `journal.json` engine entry closes at `22:28:57.355149Z`, and the `proof.v1` receipt is written at `22:28:57.368800Z` — an 18-millisecond window in which the verdict is committed, the journal is sealed, and only then is the side-effect receipt emitted.

```mermaid
sequenceDiagram
    participant Z as zfa tdd
    participant L as lane receipt
    participant J as journal.json
    participant R as .zfa/receipts
    Z->>L: write 04-engine-receipt.json
    Note over L: at 22:28:57.350127Z
    Z->>J: append engine entry, close cycle
    Note over J: finished_at 22:28:57.355149Z
    Z->>R: write proof.v1 receipt
    Note over R: at 22:28:57.368800Z
```

The ordering matters for auditing because it means a crash between steps leaves a **verdict without a receipt** rather than a receipt without a verdict — the safer failure mode, since the lane state is the more valuable record. The skin drive for the same feature repeats the pattern exactly: skin receipt at `22:29:10.002928Z`, journal close at `22:29:10.006635Z`, proof receipt at `22:29:10.020957Z`.

Reading a lane receipt requires one piece of discipline that the [Engine/Skin Contract, Ledgers, and Traceability](18-engine-skin-contract-ledgers-and-traceability) page establishes: the `green` counter is **not** the verdict. The 001 engine receipt reports `green: 0` alongside `verdict: "green"`, `result: "complete"`, and `done: 4`. The terminal state lives in `done`; `verdict` and `result` carry the lane outcome; `green` is a counter that happens to be zero because no behavior is mid-green at drive time.

Sources: [04-engine-receipt.json](specs/001-zuraffa-7-family-alignment/tdd/04-engine-receipt.json#L13-L22), [journal.json](specs/001-zuraffa-7-family-alignment/tdd/journal.json#L25-L56), [2026-10-20T22-28-57.368800Z-tdd_run-engine-001-zuraffa-7-family-alignment.json](.zfa/receipts/2026-10-20T22-28-57.368800Z-tdd_run-engine-001-zuraffa-7-family-alignment.json#L4-L6), [04-skin-receipt.json](specs/001-zuraffa-7-family-alignment/tdd/04-skin-receipt.json#L8-L17)

## The Compatibility Envelope

Every command receipt closes with three fields that form a **forward-compatibility contract** rather than descriptive metadata. `receipt_version: 1` is the schema revision of the receipt itself. `min_core_version: "6.0.0"` declares the oldest core that can still parse the record. `generated_against_core: "7.2.0"` records which core actually emitted it. The gap between the last two is the whole point: a receipt produced by core 7.2.0 remains readable by any core back to 6.0.0, so a repository can upgrade its toolchain without invalidating its evidence history.

`generator_version` is a fourth, distinct field — the version of the emitting tool, which here coincides with `generated_against_core` at `7.2.0` but is conceptually separate. All 51 receipts in the repository share identical values for all four fields, which means the entire evidence set was produced by a single toolchain generation and is uniformly readable.

| Field | Value across all 51 receipts | Question it answers |
|---|---|---|
| `receipt_version` | `1` | Which receipt schema revision? |
| `min_core_version` | `6.0.0` | Oldest core that can read this? |
| `generated_against_core` | `7.2.0` | Which core wrote it? |
| `generator_version` | `7.2.0` | Which tool version wrote it? |

Sources: [2026-10-20T18-56-39.899545Z-tdd_gen-A1.json](.zfa/receipts/2026-10-20T18-56-39.899545Z-tdd_gen-A1.json#L27-L29), [2026-10-20T22-28-57.368800Z-tdd_run-engine-001-zuraffa-7-family-alignment.json](.zfa/receipts/2026-10-20T22-28-57.368800Z-tdd_run-engine-001-zuraffa-7-family-alignment.json#L22-L24)

## Reading Receipts Without Being Fooled

Four traps recur when auditing this record set, and each is a property of the design rather than a defect. First, the **snapshot is truncated** — never treat it as file content; verify against `sha256`. Second, the **`green` counter is not the verdict** — read `done` for terminal state and `verdict`/`result` for outcome. Third, **re-certification receipts come in two flavors** with near-identical names, and only the explicit-target form carries the `sanctioned`/`hand_delta`/`transition` envelope; the bare `--re-certify` form carries only `feature`. Fourth, **the same file appears multiple times** in `provenance-ledger.json` with different diff hashes, which is history, not duplication.

The receipts are also **committed build output, not scratch state**. `.gitignore` excludes `.dart_tool/`, `build/`, `coverage/`, `pubspec.lock`, and `.DS_Store` — and pointedly does *not* exclude `.zfa/`. All 51 receipts are tracked in git and arrived in the same commits as the features they document, which is what makes them auditable after the fact rather than merely present on one machine.

| Trap | Symptom | Correct reading |
|---|---|---|
| Truncated snapshot | Snapshot ends mid-word | Trust `sha256` + `bytes`; snapshot is a preview |
| `green: 0` with `verdict: green` | Counter contradicts verdict | `done` is terminal state; `green` is a mid-drive counter |
| Duplicate-looking re-certify names | Two files per behavior per round | One is bare `--re-certify`, one is explicit-target with sanction envelope |
| Repeated ledger entries | Same path, different `diffHash` | Realization history, one entry per write |

Sources: [.gitignore](.gitignore#L1-L5), [provenance-ledger.json](specs/001-zuraffa-7-family-alignment/tdd/provenance-ledger.json#L5-L36), [04-engine-receipt.json](specs/001-zuraffa-7-family-alignment/tdd/04-engine-receipt.json#L5-L19), [2026-10-20T20-54-47.842375Z-tdd_verify-red_--re-certify-A1.json](.zfa/receipts/2026-10-20T20-54-47.842375Z-tdd_verify-red_--re-certify-A1.json#L8-L10)

## Where the Chain Is Consumed

The terminal consumer of the entire provenance chain is `verification.md`, generated fresh by `zfa tdd verify --feature <slug>`. It re-anchors the chain in a single **evidence binding** block: one `spec_hash` for the requirement text, followed by one `subject_hash` per behavior. Those subject hashes are the same digests that appear in the `cycle-log.md` green entries and in the re-certify receipts, which closes the loop — the verification report is not a new claim but a re-statement of the chain's terminal state, re-hashed at verification time.

The report also carries the mutation-test outcome that gives the evidence its teeth: 78 mutants killed, 0 survived, 0 timed out, a mutation score of `1.0000`, and `restoration_verified: true` over a scope of exactly four subjects (never tests). That last detail is the enforcement of a boundary — mutation testing may perturb subjects but is forbidden from perturbing the tests that judge them.

| Verification field | Value | What it proves |
|---|---|---|
| `gate` | `pass` | The overall gate outcome |
| `killed` / `survived` / `timed_out` | 78 / 0 / 0 | Mutation coverage is complete |
| `mutation_score` | `1.0000` | Every mutant was killed |
| `restoration_verified` | `true` | Subjects restored after mutation |
| `restoration_scope_count` | `4` | Subjects only — tests never mutated |
| `spec_hash` | `c2a70ba1…` | Requirement text unchanged since planning |
| `subject_hash` × 4 | `bbeb83f9…` etc. | Each subject matches its certified state |

Sources: [verification.md](specs/001-zuraffa-7-family-alignment/tdd/verification.md#L1-L20), [verification.md](specs/001-zuraffa-7-family-alignment/tdd/verification.md#L35-L43), [verification.md](specs/001-zuraffa-7-family-alignment/tdd/verification.md#L57-L68)

## Next Steps

To see how the receipts are *produced* rather than audited, read [Generated Tests, Paired Subjects, and Honest Red](17-generated-tests-paired-subjects-and-honest-red) for the four-move loop that emits them, then [Engine/Skin Contract, Ledgers, and Traceability](18-engine-skin-contract-ledgers-and-traceability) for the lane split and the full ledger inventory. For the gate that consumes the terminal verification report, continue to [Static Analysis and Coverage Gates](21-static-analysis-and-coverage-gates). To understand why the evidence is per-behavior and concurrency-safe, see [Test Layout and the Concurrency Guard](20-test-layout-and-the-concurrency-guard), and to re-read how a behavior is declared before any receipt exists, return to [Spec Records and Acceptance Scenarios](16-spec-records-and-acceptance-scenarios).