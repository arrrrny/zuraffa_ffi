This page explains the mechanical core of the spec-driven TDD loop in this repository: how one acceptance criterion becomes a **generated test** bound to a **paired subject**, why the first execution of that pair is *supposed* to fail, and what "**honest red**" means as an evidence standard rather than a defect. It is an explanation page — it assumes you have read [Spec Records and Acceptance Scenarios](16-spec-records-and-acceptance-scenarios) and that you know how to run the suite from [Running the Test Suite Locally](6-running-the-test-suite-locally).

## The Pair: One Behavior, Two Files

Every acceptance behavior `An` is materialised as exactly two files that are generated together and must stay paired: a test under `test/tdd/<feature>/an_test.dart` and a subject under `lib/tdd/<feature>/an_subject.dart`. The test never contains the scenario logic; it imports the subject through the workspace package name (`package:zuraffa_ffi_workspace/tdd/...`) and asserts on what the subject returns. The subject is the only place the behavior is implemented, which is why the verification gate restores **subjects only, never tests**, when it proves the suite can fail.

Sources: [a1_test.dart](test/tdd/001-zuraffa-7-family-alignment/a1_test.dart#L15-L17), [verification.md](specs/001-zuraffa-7-family-alignment/tdd/verification.md#L35-L43)

The pairing is recorded, not implied. `artifacts.json` carries one record per behavior with `behavior_id`, `source_criterion`, `test_path`, `subject_path`, a `runnable_test_name` of the form `<file>::<id>::<description>`, ownership flags, and a `gen_fingerprint` that lets a later run detect whether the generated pair has drifted.

Sources: [artifacts.json](specs/001-zuraffa-7-family-alignment/tdd/artifacts.json#L1)

```mermaid
flowchart LR
    AC["spec.md<br/>acceptance criterion AC-n"] --> PLAN["tdd/04-ENGINE.md<br/>behavior row An"]
    PLAN --> GEN["zfa tdd gen An"]
    GEN --> TEST["test/tdd/&lt;feature&gt;/an_test.dart"]
    GEN --> SUBJ["lib/tdd/&lt;feature&gt;/an_subject.dart"]
    TEST -->|imports| SUBJ
    SUBJ -->|throws UnimplementedError| RED["honest red<br/>assertionFailure"]
    TEST -->|asserts on| OUT["List&lt;String&gt; violations<br/>empty = holds"]
```

## Anatomy of a Generated Test

A generated test opens with a fixed header block that is machine-readable before it is human-readable: `behavior_id`, `source_criterion`, `kind`, and a one-line `description` copied from the plan row. That header is the contract between the spec, the plan, and the file — the same `AC-n` and the same wording appear in `spec.md`, in the lane plan, and in the test.

Sources: [a1_test.dart](test/tdd/001-zuraffa-7-family-alignment/a1_test.dart#L1-L6), [04-ENGINE.md](specs/001-zuraffa-7-family-alignment/tdd/04-ENGINE.md#L9-L14)

| Header field | Meaning | Example |
| -- | -- | -- |
| `behavior_id` | The behavior this file certifies | `A1` |
| `source_criterion` | The acceptance criterion it traces to | `AC-1` |
| `kind` | The routing kind declared in the spec | `acceptance` |
| `description` | The behavior sentence from the plan | “every member declares the same `zuraffa` constraint…” |

The body of a generated test is deliberately minimal. It calls the subject inside a `try`/`catch` on `UnimplementedError`, asserts that no such error escaped, and then asserts the observable outcome. In the *generated* form the assertion set is the guard **only** — the declared outcome is deferred to the composition lane — and the file says so explicitly, noting that the vacuous-guard marker is deliberately absent.

Sources: [a1_test.dart](test/tdd/001-zuraffa-7-family-alignment/a1_test.dart#L22-L30), [tdd_gen-A1.json](.zfa/receipts/2026-10-21T00-33-28.758964Z-tdd_gen-A1.json#L17)

Once a behavior is hand-authored, the test grows a second and third layer without losing the first: the guard stays, the outcome assertion is added (`expect(subject.subject_a1(), isEmpty)`), and negative-path tests drive the subject's injectable seam with a deliberately broken family. The `zfa:tdd: An:hand` marker records that the hand step completed before the first red certification.

Sources: [a1_test.dart](test/tdd/001-zuraffa-7-family-alignment/a1_test.dart#L12-L12), [a1_test.dart](test/tdd/001-zuraffa-7-family-alignment/a1_test.dart#L31-L71)

| Aspect | Generated form | Hand-authored form |
| -- | -- | -- |
| Assertion set | `UnimplementedError` guard only | Guard + outcome + negative paths |
| Subject | Stub that throws | Scenario runner returning violations |
| Outcome location | Composition lane | In-file `expect(..., isEmpty)` |
| Marker | `GENERATED TEST` header | `+ zfa:tdd: An:hand` |

## Anatomy of the Paired Subject

The generated subject is a **minimal compilable stub**: it compiles cleanly, references no entity or use case, and throws `UnimplementedError('subject_an not implemented')`. That is the whole point — it must compile so the test can load, and it must throw so the test fails through an assertion rather than a load error. The subject name is derived from the behavior id and deliberately snake-cased, with the lint its shape provably trips suppressed in-file rather than renaming the contract surface.

Sources: [tdd_gen-A1.json](.zfa/receipts/2026-10-21T00-33-28.758964Z-tdd_gen-A1.json#L24)

The hand-implemented subject keeps the same signature but changes the return contract: `List<String> subject_an({...seams})` where an **empty list means the scenario holds** and every element is a human-readable violation. Each subject exposes one injectable seam so the failure paths are reachable from a test without mutating the repository — a `constraints` map for the manifest scenario, a `root` directory for the workspace and envelope scenarios, a `graph` map for the acyclic-graph scenario, and a `probe` object for the contract and umbrella scenarios.

Sources: [a1_subject.dart](lib/tdd/001-zuraffa-7-family-alignment/a1_subject.dart#L20-L45), [a2_subject.dart](lib/tdd/001-zuraffa-7-family-alignment/a2_subject.dart#L22-L29)

| Behavior | Seam | What a test injects |
| -- | -- | -- |
| A1 (001) | `constraints` | A family map with drifted or missing `zuraffa` constraints |
| A2 (001) | `root` | A synthetic workspace tree missing a lockfile or member |
| A3 (001) | `probe` | A `FfiContractProbe` with failing or unreachable parts |
| A4 (001) | `root` | A temp family tree declaring the envelope twice |
| A1 (002) | `probe` | An `UmbrellaProbe` with a failing registration runner |
| A2 (002) | `graph` | A dependency graph with a missing member or a cycle |

Sources: [a1_test.dart](test/tdd/001-zuraffa-7-family-alignment/a1_test.dart#L37-L47), [a3_test.dart](test/tdd/001-zuraffa-7-family-alignment/a3_test.dart#L35-L64), [a4_test.dart](test/tdd/001-zuraffa-7-family-alignment/a4_test.dart#L37-L85), [a1_test.dart](test/tdd/002-one-dependency-umbrella/a1_test.dart#L38-L70)

Two design consequences follow from the seam. First, the happy path reads the **shipped** state — the real pubspecs, the real workspace block, the real entry point — so the scenario fails the moment reality drifts, rather than validating a hand-kept copy. Second, the family's own mono version is the floor the constraint must admit, not a hard-coded release; the literal `7.2.0` pin went red the moment the train moved on.

Sources: [a1_subject.dart](lib/tdd/001-zuraffa-7-family-alignment/a1_subject.dart#L56-L68), [family_manifest.dart](lib/tdd/001-zuraffa-7-family-alignment/family_manifest.dart#L56-L69)

## Honest Red

**Honest red** is the property that the first execution of a generated pair fails *for the right reason*: through a normal assertion, not through an uncaught error, a compile or load error, a skip, or a placeholder. The generated header states the property in exactly those terms, and the cycle log records the classification that proves it held — `assertionFailure` — alongside the exiting code and the full transcript.

Sources: [a1_test.dart](test/tdd/002-one-dependency-umbrella/a1_test.dart#L8-L13), [cycle-log.md](specs/001-zuraffa-7-family-alignment/tdd/cycle-log.md#L5-L15)

The transcript is the evidence: `Expected: not <Instance of 'UnimplementedError'>` / `Actual: UnimplementedError:<UnimplementedError: subject_a1 not implemented>`, with `exit: 1`. A red that instead showed a missing import, a `package_config.json` failure, or a skipped test would be a *dishonest* red — it would prove the harness is broken, not that the behavior is unimplemented.

Sources: [cycle-log.md](specs/001-zuraffa-7-family-alignment/tdd/cycle-log.md#L25-L39)

| Failure shape | Classification | Verdict |
| -- | -- | -- |
| `Expected: not <Instance of 'UnimplementedError'>` | `assertionFailure` | Honest red — the pair is wired correctly |
| Compile / load error before any test body | not certifiable | Dishonest — fix the harness, re-run |
| Test skipped or marked pending | not certifiable | Dishonest — a skip proves nothing |
| Subject throws a non-`UnimplementedError` | not certifiable | Dishonest — the stub contract is broken |

Honest red is also what makes the later green meaningful. Because the red is bound to a **subject hash**, and the green entry binds the *new* subject hash with a passing transcript, the pair proves that the test existed and failed before the implementation existed — and that the implementation, not the test, is what changed.

Sources: [cycle-log.md](specs/001-zuraffa-7-family-alignment/tdd/cycle-log.md#L85-L116), [cycle-log.md](specs/001-zuraffa-7-family-alignment/tdd/cycle-log.md#L339-L371)

## The Certification Loop

The loop has four moves, and each one emits a receipt. `gen` creates the pair; `verify-red` runs the test and certifies the failure; the subject is hand-implemented; `make` runs the test again and certifies the green. When the subject's shape changes *after* a certified red, `--re-certify` re-binds the green evidence to the new shape — the receipt marks the transition with `sanctioned`, `hand_delta`, and `transition: re-certify`.

Sources: [tdd_verify-red-A1.json](.zfa/receipts/2026-10-21T06-49-40.562790Z-tdd_verify-red-A1.json#L1-L10), [tdd_verify-red_A1_--re-certify-A1.json](.zfa/receipts/2026-10-20T20-54-47.924788Z-tdd_verify-red_A1_--re-certify-A1.json#L8-L14)

```mermaid
sequenceDiagram
    participant Dev
    participant Zfa
    participant Test
    participant Subject
    Dev->>Zfa: zfa tdd gen A1
    Zfa->>Test: create generated test
    Zfa->>Subject: create throwing stub
    Dev->>Zfa: zfa tdd verify-red A1
    Zfa->>Test: run (dart test --concurrency=2)
    Test->>Subject: subject_a1()
    Subject-->>Test: UnimplementedError
    Test-->>Zfa: assertionFailure, exit 1
    Zfa->>Zfa: certify red (receipt + cycle-log)
    Dev->>Subject: hand-implement scenario
    Dev->>Zfa: zfa tdd make A1
    Zfa->>Test: run again
    Test->>Subject: subject_a1()
    Subject-->>Test: [] (no violations)
    Test-->>Zfa: green, exit 0
```

Two operational details are visible in the logs and worth internalising. Red runs can be **batched** — one runner invocation for several behaviors, recorded as `(batched red — one runner invocation for 3 behavior(s))` with `prev-hash: genesis` — and the runner is always invoked with `--concurrency=2` and a `--plain-name` filter, so a red is attributable to exactly one behavior.

Sources: [cycle-log.md](specs/001-zuraffa-7-family-alignment/tdd/cycle-log.md#L118-L143), [tdd-profile.md](.specify/memory/tdd-profile.md#L14-L22)

## Boundaries: What the Generator Will Not Do

The generator's refusals are as load-bearing as its outputs. A behavior whose lane is CORE may not reference Flutter at all — the `noFlutter` guard rejects it at plan time, which is why the engine plan for this feature contains only pure-Dart rows and the skin plan is empty. The acceptance subject intentionally references no entity, use case, or repository: it stands alone, because its job is to prove reachability, not to exercise the domain. And a scenario without a declared `**Type**` marker is refused by `--strict-routing` rather than guessed from prose.

Sources: [04-ENGINE.md](specs/001-zuraffa-7-family-alignment/tdd/04-ENGINE.md#L1-L3), [04-SKIN.md](specs/001-zuraffa-7-family-alignment/tdd/04-SKIN.md#L1-L6), [spec-template.md](.specify/templates/spec-template.md#L38-L52)

The practical rule for a human in the loop: **never edit a generated test to make it pass.** The red is the specification; the subject is the implementation surface. If a test looks wrong, the fix belongs in the subject or in the spec, and the change is re-certified rather than patched away.

Sources: [a1_test.dart](test/tdd/001-zuraffa-7-family-alignment/a1_test.dart#L8-L12), [verification.md](specs/001-zuraffa-7-family-alignment/tdd/verification.md#L35-L43)

## Where to Read the Evidence

| Artifact | What it proves |
| -- | -- |
| `specs/<feature>/tdd/cycle-log.md` | Append-only red/green transcript with subject hashes and exit codes |
| `specs/<feature>/tdd/artifacts.json` | The test↔subject pairing, ownership, and generation fingerprint |
| `specs/<feature>/tdd/run-state.json` | Per-behavior state (`done`) and any dropped behaviors |
| `.zfa/receipts/*-tdd_gen-*.json` | The exact bytes the generator wrote, with SHA-256 |
| `.zfa/receipts/*-tdd_verify-red*.json` | The certified red (or re-certification) and the files it touched |

Sources: [run-state.json](specs/001-zuraffa-7-family-alignment/tdd/run-state.json#L1-L10), [tdd_gen-A1.json](.zfa/receipts/2026-10-21T00-33-28.758964Z-tdd_gen-A1.json#L11-L18)

## Next Steps

Continue to [Engine/Skin Contract, Ledgers, and Traceability](18-engine-skin-contract-ledgers-and-traceability) for how the lane split and the ledgers referee these pairs, then to [Receipts and Provenance Tracking](19-receipts-and-provenance-tracking) for the full evidence chain. If you want the gate that consumes all of this, read [Static Analysis and Coverage Gates](21-static-analysis-and-coverage-gates); for why the suite is shaped the way it is, see [Test Layout and the Concurrency Guard](20-test-layout-and-the-concurrency-guard). To re-read how a behavior is declared before any of this runs, return to [Spec Records and Acceptance Scenarios](16-spec-records-and-acceptance-scenarios).