This page explains the TDD record as an **evidence system** rather than as a collection of generated files. It focuses on three connected artifacts: the plan-time engine/skin contract, the ledgers that bind behavior to files and state, and the traceability chain that connects an acceptance criterion to a runnable test and a certified cycle. The scope is the checked records for `001-zuraffa-7-family-alignment` and `002-one-dependency-umbrella`; runtime FFI behavior is covered elsewhere.

## The Contract Is a Plan-Time Boundary

The engine/skin split is declared in the spec’s `## Lanes` section. When that section exists, `zfa tdd plan` emits a split plan: `04-ENGINE.md` for CORE and BOTH behaviors, `04-SKIN.md` for SKIN and BOTH behaviors plus adaptive slots, and `04-CONTRACT.md` for the seam between them. The engine plan is guarded so that any Flutter reference is rejected at plan time, which keeps the engine lane pure Dart by construction rather than by convention.

```mermaid
flowchart LR
    S[spec.md with Lanes] --> P[zfa tdd plan]
    P --> E[04-ENGINE.md<br/>CORE + BOTH]
    P --> K[04-SKIN.md<br/>SKIN + BOTH + slots]
    P --> C[04-CONTRACT.md<br/>seam]
    P --> T[test-list.md<br/>lane meta-index]
    E --> RE[run-engine]
    K --> RS[run-skin]
    C --> J[journal.json + receipts]
```

Sources: [spec-template.md](.specify/templates/spec-template.md#L198-L224), [04-ENGINE.md](specs/001-zuraffa-7-family-alignment/tdd/04-ENGINE.md#L1-L4), [test-list.md](specs/001-zuraffa-7-family-alignment/tdd/test-list.md#L1-L16)

The lane semantics are deliberately narrow. **CORE** is pure Dart with Flutter forbidden, **SKIN** permits Flutter, and **BOTH** is the conditional seam whose behavior is asserted on both sides. The contract file records the boundary, the adaptive view slots, and the shared BOTH behaviors; it is not a runtime interface definition.

| Lane | Flutter policy | Plan destination | Contract role |
| --- | --- | --- | --- |
| CORE | `flutter_allowed: false` | `04-ENGINE.md` | Engine-only behavior |
| SKIN | `flutter_allowed: true` | `04-SKIN.md` | Skin behavior and adaptive slots |
| BOTH | `flutter_allowed: conditionally` | Both lane plans | One behavior asserted on both sides |

Sources: [spec-template.md](.specify/templates/spec-template.md#L211-L224), [04-CONTRACT.md](specs/001-zuraffa-7-family-alignment/tdd/04-CONTRACT.md#L5-L9)

In the current repository both features are **all-CORE**. The split receipts classify every behavior as CORE with `classification_source: heuristic`, and the skin plans contain no behavior rows. The contract files therefore show `(none declared)` for adaptive slots and `(none)` for shared seam behaviors. This is a valid degenerate split, not a missing contract: the contract file exists, but there is no BOTH behavior to referee.

Sources: [split-receipt.json](specs/001-zuraffa-7-family-alignment/tdd/split-receipt.json#L1-L32), [split-receipt.json](specs/002-one-dependency-umbrella/tdd/split-receipt.json#L1-L25), [04-SKIN.md](specs/001-zuraffa-7-family-alignment/tdd/04-SKIN.md#L1-L6), [04-CONTRACT.md](specs/002-one-dependency-umbrella/tdd/04-CONTRACT.md#L11-L24)

## What the Contract Record Actually Contains

`04-CONTRACT.md` has three machine-oriented sections. The **Boundary** section states the lane rules, the **Adaptive view slots** table maps each slot to its declared lane, and the **Shared seam behaviors** table lists BOTH behaviors with their traces. The template also supports a separate `Skin Contract` declaration for platform overrides, states, and routes; that declaration rides the SKIN lane and must match its `adaptive_slots`, with unknown keys, duplicates, or slot drift refusing the plan.

| Contract section | Fields | Current 001/002 state |
| --- | --- | --- |
| Boundary | Lane labels and Flutter policy | CORE/SKIN/BOTH rules present |
| Adaptive view slots | `slot`, `declared lane` | `(none declared)` |
| Shared seam behaviors | `id`, `behavior`, `traces` | `(none)` |
| Skin Contract declaration | Slots, overrides, states, routes | Not used by either current spec |

Sources: [spec-template.md](.specify/templates/spec-template.md#L226-L251), [04-CONTRACT.md](specs/001-zuraffa-7-family-alignment/tdd/04-CONTRACT.md#L5-L24), [spec.md](specs/001-zuraffa-7-family-alignment/spec.md#L1-L15), [spec.md](specs/002-one-dependency-umbrella/spec.md#L1-L11)

The journal’s `contract_schema` reference is `null` in both features even though `04-CONTRACT.md` exists. The schema explicitly permits either a string or `null`, so this field must not be read as a boolean indicating whether a contract file exists. It is a nullable reference slot, and the current records leave it unpopulated.

Sources: [journal.schema.json](specs/001-zuraffa-7-family-alignment/tdd/journal.schema.json#L85-L112), [journal.json](specs/001-zuraffa-7-family-alignment/tdd/journal.json#L14-L18), [journal.json](specs/002-one-dependency-umbrella/tdd/journal.json#L16-L20)

## The Ledger Set Has Distinct Evidentiary Roles

The TDD directory contains several record types that answer different questions. `artifacts.json` is the behavior-to-executable registry, `provenance-ledger.json` is the file-realization ledger, `typed-ledger` and `ui-ledger` are surface-coverage ledgers, `run-state.json` is the current state machine, `journal.json` is the machine-readable cycle history, and `cycle-log.md` is its append-only prose mirror. `traceability.md` is the requirement-coverage proof.

| Record | Primary question | Key fields | Current state |
| --- | --- | --- | --- |
| `artifacts.json` | Which test/subject pair realizes a behavior? | `behavior_id`, `source_criterion`, `test_path`, `subject_path`, `runnable_test_name`, ownership, `gen_fingerprint` | 001: A1–A4; 002: A1–A2, all `created` |
| `provenance-ledger.json` | Which files did realization write, and with what diff hash? | `file`, `reason`, `diffHash`, `adapter`, `at`, `recordedBy` | 001: 10 entries; 002: 4 entries |
| `typed-ledger.json` / `.md` | Which typed surfaces are proven? | `surface`, `kind`, `proven by`, `state`, `semantics`, `advisory` | Empty arrays/tables |
| `ui-ledger.json` / `.md` | Which UI surfaces are proven? | `surface`, `kind`, `proven by`, `state` | Empty arrays/tables |
| `run-state.json` | What is the current behavior state? | `behavior_states`, `dropped` | All behaviors `done`; `dropped` empty |
| `journal.json` | What cycles ran, in what phase, with what gate? | `cycle`, `phase`, `gate_state`, `receipts`, `violations`, `refs`, `counts` | Engine then skin; 001 also has a meta reset |
| `cycle-log.md` | What was the red/green transcript? | `behavior`, `kind`, `subject-hash`, `criterion`, `command`, `exit`, `output`, `prev-hash`, `hash` | Append-only history |
| `traceability.md` | Which requirement maps to which behavior? | `spec-hash`, `statements`, `automated`, `manual`, `open-gaps`, requirement rows | 001: 4/4 automated; 002: summary 2/2 automated |

Sources: [artifacts.json](specs/001-zuraffa-7-family-alignment/tdd/artifacts.json#L1-L1), [provenance-ledger.json](specs/001-zuraffa-7-family-alignment/tdd/provenance-ledger.json#L1-L87), [typed-ledger.md](specs/001-zuraffa-7-family-alignment/tdd/typed-ledger.md#L1-L5), [ui-ledger.md](specs/001-zuraffa-7-family-alignment/tdd/ui-ledger.md#L1-L5), [run-state.json](specs/001-zuraffa-7-family-alignment/tdd/run-state.json#L1-L10), [journal.schema.json](specs/001-zuraffa-7-family-alignment/tdd/journal.schema.json#L1-L80), [cycle-log.md](specs/001-zuraffa-7-family-alignment/tdd/cycle-log.md#L1-L15), [traceability.md](specs/001-zuraffa-7-family-alignment/tdd/traceability.md#L1-L21)

`artifacts.json` binds a behavior to its **runnable identity**, not merely to a test file. The `runnable_test_name` includes the file, the behavior id, and the behavior text, while `gen_fingerprint` provides a generated-artifact fingerprint. `provenance-ledger.json` operates one level lower: it records each realized file with a `diffHash`, the adapter that wrote it, and the realization timestamp. In 001 the A1 test and subject appear twice with different diff hashes, which makes the ledger a history of file realization rather than a single snapshot.

Sources: [artifacts.json](specs/001-zuraffa-7-family-alignment/tdd/artifacts.json#L1-L1), [provenance-ledger.json](specs/001-zuraffa-7-family-alignment/tdd/provenance-ledger.json#L5-L36)

The typed and UI ledgers are empty in both features. Their JSON files are `[]`, and their Markdown tables contain only headers. That is the recorded state: no typed or UI surface rows are present. It should not be silently converted into a claim that such surfaces exist or that coverage is complete.

Sources: [typed-ledger.json](specs/001-zuraffa-7-family-alignment/tdd/typed-ledger.json#L1-L1), [ui-ledger.json](specs/001-zuraffa-7-family-alignment/tdd/ui-ledger.json#L1-L1), [typed-ledger.md](specs/002-one-dependency-umbrella/tdd/typed-ledger.md#L1-L5), [ui-ledger.md](specs/002-one-dependency-umbrella/tdd/ui-ledger.md#L1-L5)

The journal schema defines the cycle vocabulary: `cycle` is `engine`, `skin`, or `meta`; `phase` is `gate`, `drive`, `aggregate`, `prove`, or `reset`; and `gate_state` is `green`, `red`, `preflight_red`, or `not_assessed`. The schema description states that every cycle appends one entry and that `cycle-log.md` carries the same content as prose. The 001 journal shows a meta `reset` entry before the engine and skin drives; 002 begins directly with the engine drive.

Sources: [journal.schema.json](specs/001-zuraffa-7-family-alignment/tdd/journal.schema.json#L1-L80), [journal.json](specs/001-zuraffa-7-family-alignment/tdd/journal.json#L5-L83), [journal.json](specs/002-one-dependency-umbrella/tdd/journal.json#L5-L63)

## The Traceability Chain, End to End

Traceability is a chain of custody from requirement text to executable evidence. Each stage adds a different binding: the spec names the criterion, the traceability file maps it to a behavior, the lane plan routes that behavior, the artifact registry binds it to files, the provenance ledger records file hashes, and the journal/cycle log records the red and green evidence.

| Stage | Record | What it proves | Current example |
| --- | --- | --- | --- |
| 1 | `spec.md` | The acceptance scenario and its routing marker | A1–A4 are `Type: acceptance` |
| 2 | `traceability.md` | Every FR/AC statement maps to a behavior or manual declaration | 001: AC-1→A1 … AC-4→A4, all automated |
| 3 | `04-ENGINE.md` / `04-SKIN.md` | The behavior’s lane and plan placement | All current behaviors are in the engine plan |
| 4 | `artifacts.json` | The behavior’s test path, subject path, and runnable name | A1 binds to `a1_test.dart` and `a1_subject.dart` |
| 5 | `provenance-ledger.json` | The realized files and their diff hashes | A1 test/subject entries with `adapter: gen` |
| 6 | `cycle-log.md` / `journal.json` | The command, exit code, subject hash, and cycle gate | A1 red exit 1, then green exit 0 |
| 7 | `verification.md` | The verify gate and evidence binding | 001 gate `pass`, mutation score `1.0000` |

Sources: [spec.md](specs/001-zuraffa-7-family-alignment/spec.md#L5-L14), [traceability.md](specs/001-zuraffa-7-family-alignment/tdd/traceability.md#L5-L19), [04-ENGINE.md](specs/001-zuraffa-7-family-alignment/tdd/04-ENGINE.md#L9-L23), [artifacts.json](specs/001-zuraffa-7-family-alignment/tdd/artifacts.json#L1-L1), [provenance-ledger.json](specs/001-zuraffa-7-family-alignment/tdd/provenance-ledger.json#L5-L20), [cycle-log.md](specs/001-zuraffa-7-family-alignment/tdd/cycle-log.md#L45-L116), [verification.md](specs/001-zuraffa-7-family-alignment/tdd/verification.md#L1-L20)

The traceability file is explicitly hash-bound. It records `spec-hash`, statement counts, automated/manual counts, and open gaps, and it states that `verify` re-checks the hash: a spec edited after planning is drift and requires re-planning with exit 3. The 001 record has four statements, four automated behaviors, zero manual declarations, and zero open gaps. The 002 summary reports two statements and two automated behaviors, but its two requirement rows have empty `status` cells; an auditor should read both the summary and the rows rather than treating either as the whole record.

Sources: [traceability.md](specs/001-zuraffa-7-family-alignment/tdd/traceability.md#L1-L21), [traceability.md](specs/002-one-dependency-umbrella/tdd/traceability.md#L5-L19)

Multiple `spec-hash` fields exist across the record set: the split receipt, the traceability file, and the verification report each carry a hash. They are not interchangeable aliases. The documented enforcement point is the traceability hash checked by `verify`; the other fields should be read as hashes bound to their own records and stages.

Sources: [split-receipt.json](specs/001-zuraffa-7-family-alignment/tdd/split-receipt.json#L6-L7), [traceability.md](specs/001-zuraffa-7-family-alignment/tdd/traceability.md#L5-L12), [verification.md](specs/001-zuraffa-7-family-alignment/tdd/verification.md#L62-L69)

## Current Repository State

The two features provide a clean comparison because both are all-CORE but have different behavior counts. In both cases the engine receipt is `green` and `complete`, while the skin receipt is also `green` and `complete` with zero behaviors. The contract has no BOTH rows and no adaptive slots.

| Feature | Lane split | Engine receipt | Skin receipt | Traceability |
| --- | --- | --- | --- | --- |
| 001 | CORE: A1–A4; SKIN: none | `green`, `complete`, behaviors A1–A4, `done: 4` | `green`, `complete`, behaviors `[]`, `done: 0` | 4 statements, 4 automated, 0 open gaps |
| 002 | CORE: A1–A2; SKIN: none | `green`, `complete`, behaviors A1–A2, `done: 2` | `green`, `complete`, behaviors `[]`, `done: 0` | Summary: 2 statements, 2 automated; row status cells blank |

Sources: [04-engine-receipt.json](specs/001-zuraffa-7-family-alignment/tdd/04-engine-receipt.json#L1-L22), [04-skin-receipt.json](specs/001-zuraffa-7-family-alignment/tdd/04-skin-receipt.json#L1-L17), [04-engine-receipt.json](specs/002-one-dependency-umbrella/tdd/04-engine-receipt.json#L1-L20), [04-skin-receipt.json](specs/002-one-dependency-umbrella/tdd/04-skin-receipt.json#L1-L17), [traceability.md](specs/002-one-dependency-umbrella/tdd/traceability.md#L5-L19)

A subtle counting rule matters when reading receipts: the engine receipts show `green: 0` while also showing `verdict: green`, `result: complete`, and `done: 4` or `done: 2`. The `green` counter is not the verdict. The terminal state is carried by `done`, while `verdict` and `result` carry the lane outcome.

Sources: [04-engine-receipt.json](specs/001-zuraffa-7-family-alignment/tdd/04-engine-receipt.json#L5-L19), [04-engine-receipt.json](specs/002-one-dependency-umbrella/tdd/04-engine-receipt.json#L5-L17)

The run-state files agree with the receipts: every behavior is `done`, and `dropped` is empty. The journal records the engine drive before the skin drive, with `gate_state: green`, no violations, and receipt references to `tdd/04-engine-receipt.json` and `tdd/04-skin-receipt.json`. The 001 journal additionally preserves the earlier meta reset, which is why its history has three entries rather than two.

Sources: [run-state.json](specs/001-zuraffa-7-family-alignment/tdd/run-state.json#L1-L10), [run-state.json](specs/002-one-dependency-umbrella/tdd/run-state.json#L1-L8), [journal.json](specs/001-zuraffa-7-family-alignment/tdd/journal.json#L25-L83), [journal.json](specs/002-one-dependency-umbrella/tdd/journal.json#L5-L63)

## Operational Rules for Advanced Developers

The records imply a small set of audit rules. A behavior must be declared in a lane or the plan refuses it; the engine lane must remain Flutter-free; a BOTH behavior must appear on both sides of the seam; and a spec edit after planning is drift until `verify` is satisfied. The contract’s `contract_schema: null` is not evidence that the contract file is absent, and an empty typed/UI ledger is not evidence of hidden coverage.

| Rule | Evidence in the record | Practical consequence |
| --- | --- | --- |
| Declare every behavior in a lane | Template: undeclared behavior refuses the plan | Add the lane row before planning |
| Keep engine pure Dart | Engine plan: noFlutter guard rejects Flutter references | Do not place Flutter imports in CORE subjects |
| Assert BOTH on both sides | Contract: engine copy in engine plan, skin copy in skin plan | A seam behavior needs two assertions |
| Re-plan after spec drift | Traceability: verify re-checks hash, exit 3 on drift | Treat the spec hash as a gate, not metadata |
| Preserve empty ledgers as empty | Typed/UI JSON are `[]`; Markdown has headers only | Do not invent surface rows |
| Re-certify hand changes | Cycle log records re-certification green with a new subject hash | Bind the new subject shape to passing evidence |

Sources: [spec-template.md](.specify/templates/spec-template.md#L198-L224), [04-ENGINE.md](specs/001-zuraffa-7-family-alignment/tdd/04-ENGINE.md#L1-L4), [04-CONTRACT.md](specs/001-zuraffa-7-family-alignment/tdd/04-CONTRACT.md#L17-L24), [traceability.md](specs/001-zuraffa-7-family-alignment/tdd/traceability.md#L1-L12), [typed-ledger.json](specs/001-zuraffa-7-family-alignment/tdd/typed-ledger.json#L1-L1), [cycle-log.md](specs/001-zuraffa-7-family-alignment/tdd/cycle-log.md#L45-L83)

The cycle log also demonstrates the expected red-to-green shape: an A1 red entry records `classification: assertionFailure`, `subject-hash`, the exact `dart test` command, `exit: 1`, and the `UnimplementedError` transcript; the later green entry records `exit: 0`, a new subject hash, and the passing transcript. The `prev-hash`/`hash` pair links entries into an append-only chain, while the journal provides the machine-readable cycle-level view.

Sources: [cycle-log.md](specs/001-zuraffa-7-family-alignment/tdd/cycle-log.md#L5-L43), [cycle-log.md](specs/001-zuraffa-7-family-alignment/tdd/cycle-log.md#L81-L116)

## Next Steps

For the generated test/subject mechanics behind `artifacts.json`, continue with [Generated Tests, Paired Subjects, and Honest Red](17-generated-tests-paired-subjects-and-honest-red). For the proof records that sit beside the journal and ledgers, continue with [Receipts and Provenance Tracking](19-receipts-and-provenance-tracking). For the requirement grammar that feeds traceability, see [Spec Records and Acceptance Scenarios](16-spec-records-and-acceptance-scenarios).