Every change in this repository passes through **two quality gates** that sit beside the test suite: a **static analysis gate** (`dart analyze`) that blocks on compiler-grade errors, and a **coverage gate** that measures how much of the code the tests actually execute. They are deliberately different in kind — one is a *blocking* policy with a recorded threshold, the other is an *opt-in measurement* with no numeric cutoff — and understanding that difference is the whole point of this page. By the end you will know what each gate runs, where its configuration lives, what it blocks, and how to read a failure without guessing.

Sources: [tdd-profile.md](.specify/memory/tdd-profile.md#L5-L12), [pubspec.yaml](pubspec.yaml#L18-L25)

## Two Gates, Two Different Jobs

The repository records both gates in a single machine-readable profile, and the contrast between them is explicit there: static analysis is configured through `analysis_options.yaml` and carries an `analyze-gate` policy, while coverage is a two-command sequence with no threshold attached. The table below isolates the dimensions that matter before the detail sections expand each one.

| Dimension | Static analysis gate | Coverage gate |
| --- | --- | --- |
| Command | `dart analyze` | `dart test --concurrency=2 --coverage`, then `dart run coverage:format_coverage` |
| Configuration | `analysis_options.yaml` (per member package) | `dart_test.yaml` runner settings + `coverage` dev dependency |
| Blocking behavior | **Yes** — recorded policy is `errors-only` | **No numeric threshold** — it measures, it does not fail |
| Output | Terminal diagnostics | `coverage/` directory (git-ignored) |
| Scope | The package you run it in | The package you run it in |
| Recorded key | `analyze-gate: errors-only` | `coverage: 'dart test --concurrency=2 --coverage'` |

Sources: [tdd-profile.md](.specify/memory/tdd-profile.md#L24-L33), [pubspec.yaml](pubspec.yaml#L18-L25)

Read the "Blocking behavior" row carefully, because it is the most common source of confusion. The static analysis gate is a *policy* with a named threshold (`errors-only`), so it can be tightened or relaxed by editing one key. The coverage gate has **no threshold at all** in this repository — running it produces a report, and nothing in the recorded configuration turns a low percentage into a failure. The blocking evidence gate in this project is the TDD verification report (mutation score, restoration checks), which is a separate artifact covered in [Receipts and Provenance Tracking](19-receipts-and-provenance-tracking).

Sources: [tdd-profile.md](.specify/memory/tdd-profile.md#L24-L33), [verification.md](specs/001-zuraffa-7-family-alignment/tdd/verification.md#L1-L20)

## The Static Analysis Gate: `dart analyze` at Errors-Only

Static analysis is the first gate because it is the cheapest: `dart analyze` parses the package and reports diagnostics without running a single test. The project's recorded policy is **`errors-only`** — the analyzer's *errors* block the gate, while *warnings* and *infos* are reported but do not fail it. The profile states this as a deliberate, reversible choice: the key `analyze-gate: errors-only` carries the comment that setting it to `warnings-blocking` restores "the legacy warnings-blocking gate". That single line is the entire policy surface; there is no separate CI config file in this repository to keep in sync.

Sources: [tdd-profile.md](.specify/memory/tdd-profile.md#L9-L9), [tdd-profile.md](.specify/memory/tdd-profile.md#L32-L32)

Configuration lives in `analysis_options.yaml`, and here the repository has a structural asymmetry worth internalising early. **The workspace root ships no `analysis_options.yaml` at all** — a root-level `dart analyze` therefore runs on the analyzer's built-in defaults. Each of the **five member packages** carries its own one-line file that opts into the shared lint set: `include: package:lints/recommended.yaml`. The `lints` package is declared as a dev dependency at the root (`lints: ^4.0.0`) and in the app-facing and shared-core packages, so the recommended ruleset resolves from the workspace lockfile rather than being vendored per package.

Sources: [analysis_options.yaml](packages/zuraffa_ffi/analysis_options.yaml#L1-L1), [analysis_options.yaml](packages/zuraffa_ffi_platform/analysis_options.yaml#L1-L1), [pubspec.yaml](pubspec.yaml#L18-L19), [pubspec.yaml](packages/zuraffa_ffi/pubspec.yaml#L22-L24)

The practical consequence is that **"clean at the root" and "clean in a member" are different claims**. Because the root has no `analysis_options.yaml`, it does not apply `lints/recommended.yaml`; a member package does. When a beginner sees `dart analyze` pass at the root but a member package report lint findings, that is not a contradiction — it is the configuration asymmetry above, and the fix is to run the analyzer *inside* the member that owns the `analysis_options.yaml`.

Sources: [analysis_options.yaml](packages/zuraffa_ffi/analysis_options.yaml#L1-L1), [analysis_options.yaml](packages/zuraffa_ffi_android/analysis_options.yaml#L1-L1), [analysis_options.yaml](packages/zuraffa_ffi_ios/analysis_options.yaml#L1-L1), [analysis_options.yaml](packages/zuraffa_ffi_macos/analysis_options.yaml#L1-L1)

The diagram below traces the gate from invocation to verdict. Read it as a decision tree: the *scope* you run in selects which configuration applies, and the *policy key* then decides whether a non-error diagnostic is fatal.

```mermaid
flowchart TD
    A["dart analyze"] --> B{"scope has an<br/>analysis_options.yaml?"}
    B -- "member package" --> C["include:<br/>package:lints/recommended.yaml"]
    B -- "workspace root" --> D["no file -> analyzer defaults"]
    C --> E{"analyze-gate policy"}
    D --> E
    E -- "errors-only (recorded)" --> F["block on errors only"]
    E -- "warnings-blocking (legacy)" --> G["block on warnings + infos too"]
    F --> H["gate verdict"]
    G --> H
```

Sources: [tdd-profile.md](.specify/memory/tdd-profile.md#L9-L9), [tdd-profile.md](.specify/memory/tdd-profile.md#L32-L32), [analysis_options.yaml](packages/zuraffa_ffi/analysis_options.yaml#L1-L1)

One motivating data point explains why the fleet treats this gate seriously at all: the most recent changelog entry records a fleet-wide push to clear analyzer infos specifically to reach a **50/50 static analysis** score on pub.dev, alongside adding pana-recognized example files. Static analysis is therefore not a formality here — it is part of the published package's public quality signal.

Sources: [CHANGELOG.md](CHANGELOG.md#L3-L3)

## The Coverage Gate: Measure, Then Format

Coverage is the second gate, and it is **two steps by design** because `dart test` emits a raw coverage file that is not yet human- or tool-readable. Step one runs the suite with `--coverage`, which writes a `coverage/` directory; step two runs `dart run coverage:format_coverage` to convert that raw output into LCOV. The `coverage` package that provides the formatter is already a root dev dependency (`coverage: ^1.15.1`, resolved to `1.16.0` in the lockfile), so no extra install is required after a root `dart pub get`.

Sources: [tdd-profile.md](.specify/memory/tdd-profile.md#L11-L12), [pubspec.yaml](pubspec.yaml#L24-L24), [pubspec.lock](pubspec.lock#L164-L171)

The raw `coverage/` directory is **scratch state, not a committed artifact** — `.gitignore` lists `coverage/` alongside `.dart_tool/` and `build/`. This is a meaningful contrast with the TDD receipts, which are deliberately *not* ignored and are committed as auditable build output. Coverage is regenerated on demand and thrown away; receipts are kept. If you ever need to prove coverage to someone, you re-run the two commands rather than digging a stale directory out of git history.

Sources: [.gitignore](.gitignore#L1-L5), [19-receipts-and-provenance-tracking](19-receipts-and-provenance-tracking)

Two properties of the coverage run are inherited rather than configured anew. First, **coverage is package-scoped exactly like the test suite**: `dart test` only covers the package it runs in, so a family-wide coverage picture requires one `--coverage` run per package, mirroring what `scripts/test_all.sh` does for tests. Second, the coverage command **inherits the runner settings** in `dart_test.yaml` — the same `timeout: 30s`, `retry: 0`, and `concurrency` defaults apply, which is why the recorded coverage command pins `--concurrency=2` explicitly rather than trusting the config default of `4`.

Sources: [test_all.sh](scripts/test_all.sh#L1-L7), [dart_test.yaml](dart_test.yaml#L4-L8), [tdd-profile.md](.specify/memory/tdd-profile.md#L21-L22)

The flow below shows why two commands are unavoidable. The prerequisite to reading it is simply that `dart test` does not print a coverage percentage — it writes raw data, and only the formatter turns that data into a standard report.

```mermaid
flowchart LR
    A["dart test --concurrency=2 --coverage"] --> B["coverage/ (raw, git-ignored)"]
    B --> C["dart run coverage:format_coverage"]
    C --> D["coverage/lcov.info"]
    D --> E["read or archive<br/>(never committed)"]
```

Sources: [tdd-profile.md](.specify/memory/tdd-profile.md#L21-L22), [.gitignore](.gitignore#L3-L3)

Because there is no numeric threshold, the coverage gate's job is **information, not enforcement**. A beginner should read a coverage report as "here is what the tests touched", and treat the *blocking* question — "is this change actually proven?" — as the TDD verification report's job, which records a `gate: pass` and a mutation score of `1.0000` over the subject scope. Those two artifacts answer different questions and should not be conflated.

Sources: [verification.md](specs/001-zuraffa-7-family-alignment/tdd/verification.md#L1-L20), [19-receipts-and-provenance-tracking](19-receipts-and-provenance-tracking)

## The Pre-Commit Trio

In practice the two gates are run alongside the test suite as a three-command pre-commit habit. The table below is the whole loop; each row is scoped to the package you invoke it in, except the suite script, which fans out across the workspace.

| Gate | Command | Scope of effect |
| --- | --- | --- |
| Static analysis | `dart analyze` | The package you run it in |
| Full test suite | `bash scripts/test_all.sh` | Root baseline + all five member packages |
| Coverage | `dart test --concurrency=2 --coverage` then `dart run coverage:format_coverage` | The package you run it in |

Sources: [tdd-profile.md](.specify/memory/tdd-profile.md#L14-L22), [test_all.sh](scripts/test_all.sh#L13-L23), [6-running-the-test-suite-locally](6-running-the-test-suite-locally)

The reason the suite row uses a script while the other two use bare commands is the workspace topology: `dart test` and `dart analyze` are both package-scoped, but only the test side has a script that walks every member. If you want a family-wide analysis or coverage pass, you repeat the command per package yourself — there is no `analyze_all.sh` or `coverage_all.sh` in `scripts/`.

Sources: [test_all.sh](scripts/test_all.sh#L13-L23), [tdd-profile.md](.specify/memory/tdd-profile.md#L18-L20)

## Reading and Troubleshooting the Gates

Most confusion at this stage is diagnostic, not conceptual. The table below maps the symptoms a beginner actually hits to their structural cause, so a surprising result is read as information rather than noise.

| Symptom | Most likely cause | What to do |
| --- | --- | --- |
| `dart analyze` prints warnings/infos but the gate still "passes" | Policy is `errors-only` | Expected; set `analyze-gate: warnings-blocking` to make them fatal |
| Clean at the root, findings inside a member | Root has no `analysis_options.yaml`; the member includes `lints/recommended.yaml` | Run `dart analyze` inside that member package |
| `coverage/` is empty or absent | `dart test` ran without `--coverage` | Re-run with `--coverage` |
| `coverage:format_coverage` not found | `coverage` dev dependency not resolved | `dart pub get` at the workspace root |
| Coverage report covers only one package | `dart test` is package-scoped | Repeat the two-step run per package |

Sources: [tdd-profile.md](.specify/memory/tdd-profile.md#L9-L12), [tdd-profile.md](.specify/memory/tdd-profile.md#L32-L32), [analysis_options.yaml](packages/zuraffa_ffi/analysis_options.yaml#L1-L1), [pubspec.yaml](pubspec.yaml#L24-L24)

## Where the Gates Sit in the Wider Quality Story

These two gates are the *static* half of the repository's quality posture; the *dynamic* half is the test suite and its concurrency guard, and the *evidentiary* half is the TDD receipt chain. The gates do not replace either — `dart analyze` proves the code compiles cleanly, coverage describes what ran, and the verification report proves the behavior is pinned by mutation-tested subjects. Keeping those three roles distinct is what makes a red result actionable instead of ambiguous.

Sources: [verification.md](specs/001-zuraffa-7-family-alignment/tdd/verification.md#L1-L20), [20-test-layout-and-the-concurrency-guard](20-test-layout-and-the-concurrency-guard)

## Where to Go Next

You now have both gates: an errors-only static analysis policy configured per member package, and an opt-in two-step coverage measurement that informs rather than blocks. To see the beginner-facing command walkthrough that this page deepens, return to [Running the Test Suite Locally](6-running-the-test-suite-locally). For why the coverage and test commands carry `--concurrency=2` and how the runner config interacts with that flag, continue to [Test Layout and the Concurrency Guard](20-test-layout-and-the-concurrency-guard). To understand the blocking evidence gate that coverage deliberately does not duplicate, read [Receipts and Provenance Tracking](19-receipts-and-provenance-tracking) and [Engine/Skin Contract, Ledgers, and Traceability](18-engine-skin-contract-ledgers-and-traceability). When you are ready to see how these gates relate to release quality signals, move on to [Publish Pipeline and Mono-Version Policy](22-publish-pipeline-and-mono-version-policy), and for the fleet rules that sit behind the concurrency and misfire policies, see [Agent Governance and Fleet-Wide Rules](23-agent-governance-and-fleet-wide-rules).