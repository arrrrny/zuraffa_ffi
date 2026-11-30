This page explains the smallest complete unit of the spec-driven workflow: a **spec record** is the feature-level source of truth, and an **acceptance scenario** is the testable sentence inside it that the TDD system turns into a behavior. By the end, you should be able to open a feature spec, recognize the `Given / When / Then` shape, understand the mandatory `Type` marker, and predict how that scenario becomes an `A*` behavior with a paired test and subject.

## The mental model: from sentence to behavior
A spec record is intentionally plain: one folder per feature, with `spec.md` as the authored source and a `tdd/` folder for generated planning and evidence. Each acceptance scenario is a single numbered statement in `Given / When / Then` form, and each one carries a `Type` marker on the next line so the planner can route it deterministically instead of guessing from prose. In this repository, every scenario is marked `acceptance`, which is why every derived behavior is an `A*` row in the engine plan.

```mermaid
flowchart LR
  S["spec.md\nAcceptance Scenario"] --> T["Type marker\nacceptance"]
  T --> P["zfa tdd plan\nbehavior row A*"]
  P --> E["tdd/04-ENGINE.md\nbehavior + traces"]
  E --> R["traceability.md\nAC-* -> A*"]
  R --> G["generated test + subject\nA*_test.dart / A*_subject.dart"]
```

The key boundary is simple: **the spec says what must be true; the TDD records prove how that truth is exercised**. That separation keeps the scenario readable for beginners while still giving the tooling enough structure to generate and verify work.

Sources: [README.md](specs/README.md#L1-L4), [spec-template.md](.specify/templates/spec-template.md#L13-L52), [spec.md](specs/001-zuraffa-7-family-alignment/spec.md#L1-L14)

## Anatomy of a spec record
A feature spec record has two layers. The authored layer is `specs/<feature>/spec.md`, and the derived layer is `specs/<feature>/tdd/`, which contains the plan, traceability, run state, and verification evidence. The template shows the full grammar the system expects: prioritized user stories, acceptance scenarios with `Type`, functional requirements with optional `traces:` lines, and optional lane declarations for engine/skin splits. In this repo, the actual specs are compact and contain only the acceptance section, which is enough to drive the whole TDD chain.

| Layer | File | What it contains | Beginner cue |
| --- | --- | --- | --- |
| Authored source | `specs/<feature>/spec.md` | Numbered acceptance scenarios | This is the promise |
| Plan | `tdd/04-ENGINE.md` | Behavior rows `A*` with `traces` | This is the checklist |
| Coverage proof | `tdd/traceability.md` | `AC-*` to `A*` mapping | This is the receipt of coverage |
| Runtime state | `tdd/run-state.json` | Per-behavior state | This is progress |
| Evidence | `tdd/verification.md` | Gate and mutation summary | This is proof |

The template also makes the routing contract explicit: every scenario must carry a `Type` marker, and `--strict-routing` refuses a scenario without one. That is why the repository’s specs feel terse but still machine-actionable: the marker is the routing key, not the prose.

Sources: [README.md](specs/README.md#L1-L4), [spec-template.md](.specify/templates/spec-template.md#L13-L52), [spec-template.md](.specify/templates/spec-template.md#L198-L224), [spec.md](specs/002-one-dependency-umbrella/spec.md#L1-L10)

## Acceptance scenario grammar
An acceptance scenario is a single testable claim. The template requires the `Given / When / Then` header and a `Type` marker on the following line; the marker is what `zfa tdd plan` uses to route the behavior. The repository uses `acceptance` for all scenarios, which means the behavior is a plain business outcome and lands in the CORE lane by default.

| Piece | Purpose | Example from this repo |
| --- | --- | --- |
| `Given` | Initial state | “a fresh clone of the repository” |
| `When` | Action | “the developer resolves dependencies once at the repository root” |
| `Then` | Expected outcome | “all five family packages resolve through one pub workspace” |
| `Type` | Routing key | `acceptance` |

The two specs in this repo show the pattern clearly: each numbered item is one scenario, and each scenario becomes one behavior row. The first feature has four scenarios (`AC-1` through `AC-4`), and the second has two (`AC-1` and `AC-2`). The planner turns each into an `A*` row with a `traces` column pointing back to the originating `AC-*`.

Sources: [spec-template.md](.specify/templates/spec-template.md#L36-L52), [spec.md](specs/001-zuraffa-7-family-alignment/spec.md#L5-L14), [spec.md](specs/002-one-dependency-umbrella/spec.md#L5-L10)

## From scenario to behavior: the traceability chain
The traceability file is the coverage proof: it lists every requirement statement, its line in `spec.md`, the mapped behavior, and the status. In `001-zuraffa-7-family-alignment`, all four scenarios are automated and mapped to `A1`–`A4`; in `002-one-dependency-umbrella`, both scenarios map to `A1` and `A2`. The traceability header also records a `spec-hash`, so an edit after planning is treated as drift and requires re-planning.

| Feature | Scenario | Behavior | Status |
| --- | --- | --- | --- |
| 001 | AC-1 | A1 | automated |
| 001 | AC-2 | A2 | automated |
| 001 | AC-3 | A3 | automated |
| 001 | AC-4 | A4 | automated |
| 002 | AC-1 | A1 | automated |
| 002 | AC-2 | A2 | automated |

The engine plan then restates the same mapping in a behavior table with a `state` column, and the run-state file records the current state per behavior. This is the simplest way to see the chain: **scenario → behavior → state**.

Sources: [traceability.md](specs/001-zuraffa-7-family-alignment/tdd/traceability.md#L1-L20), [traceability.md](specs/002-one-dependency-umbrella/tdd/traceability.md#L1-L18), [04-ENGINE.md](specs/001-zuraffa-7-family-alignment/tdd/04-ENGINE.md#L5-L24), [run-state.json](specs/001-zuraffa-7-family-alignment/tdd/run-state.json#L1-L10)

## What the generated behavior looks like
Once a scenario is planned, the system creates a paired **test** and **subject**. The test file header encodes the behavior id, source criterion, kind, and description, and the subject file is the hand-implemented surface the test drives. In `001`, `A1` checks that every family member declares the same `zuraffa` constraint; in `002`, `A1` checks that the umbrella entry point exposes the shared contract and all three adapters.

| Artifact | Path pattern | Role |
| --- | --- | --- |
| Test | `test/tdd/<feature>/a*_test.dart` | Asserts the scenario outcome |
| Subject | `lib/tdd/<feature>/a*_subject.dart` | Implements the scenario runner |
| Artifact record | `tdd/artifacts.json` | Binds `AC-*` to paths and fingerprints |

The artifact record is the machine-readable binding: it stores `behavior_id`, `source_criterion`, `test_path`, `subject_path`, and a `gen_fingerprint`. That record is what lets the workflow prove that a test and subject were generated for a specific scenario, not hand-wired by accident.

Sources: [a1_test.dart](test/tdd/001-zuraffa-7-family-alignment/a1_test.dart#L1-L35), [a1_subject.dart](lib/tdd/001-zuraffa-7-family-alignment/a1_subject.dart#L1-L27), [a1_test.dart](test/tdd/002-one-dependency-umbrella/a1_test.dart#L1-L36), [a1_subject.dart](lib/tdd/002-one-dependency-umbrella/a1_subject.dart#L1-L14), [artifacts.json](specs/001-zuraffa-7-family-alignment/tdd/artifacts.json#L1-L1)

## Lifecycle states and evidence
A behavior moves through a small, explicit lifecycle. The plan starts rows in `PENDING`, the cycle log records `red` and `green` evidence, and the run-state file records `done` when the behavior is complete. The verification file then summarizes the gate, mutation buckets, and behavior scope, which is the final proof that the scenario was exercised and not merely declared.

```mermaid
stateDiagram-v2
  [*] --> PENDING
  PENDING --> RED: test fails
  RED --> GREEN: subject implemented
  GREEN --> DONE: run-state updated
  DONE --> [*]
```

The cycle log is append-only and newest-last, and each entry binds the behavior, criterion, test path, command, exit code, and subject hash. That is the evidence trail a beginner can inspect to see that a scenario was real: a red run exists before the green run, and the green run is tied to the same `AC-*`.

Sources: [04-ENGINE.md](specs/001-zuraffa-7-family-alignment/tdd/04-ENGINE.md#L9-L14), [cycle-log.md](specs/001-zuraffa-7-family-alignment/tdd/cycle-log.md#L1-L15), [run-state.json](specs/002-one-dependency-umbrella/tdd/run-state.json#L1-L8), [verification.md](specs/002-one-dependency-umbrella/tdd/verification.md#L1-L18)

## Where to go next
If you want the next step in the workflow, read [Generated Tests, Paired Subjects, and Honest Red](17-generated-tests-paired-subjects-and-honest-red) to see how the generated test and subject pair is structured. Then continue to [Engine/Skin Contract, Ledgers, and Traceability](18-engine-skin-contract-ledgers-and-traceability) for the lane split and ledger details, and finish with [Receipts and Provenance Tracking](19-receipts-and-provenance-tracking) for the evidence trail.