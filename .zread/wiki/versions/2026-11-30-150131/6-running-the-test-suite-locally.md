This page is the practical, first-timer's guide to getting a green (or honestly red) test run on your own machine. It covers the one command that runs everything, the smaller commands you will use far more often, the two configuration files that silently change what "the suite" means, and how to read the failures you are most likely to meet on day one. Everything here is verifiable from the repository's own scripts and configuration; nothing depends on a CI system, because this repository has no `.github` directory — the suite is defined entirely by `scripts/test_all.sh` and `dart_test.yaml`.

Sources: [test_all.sh](scripts/test_all.sh#L1-L26), [dart_test.yaml](dart_test.yaml#L1-L25)

## Before You Run Anything: One Setup Step

The repository is a **pub workspace**, not five independent packages. The root `pubspec.yaml` names itself `zuraffa_ffi_workspace`, sets `publish_to: none`, and lists exactly five members under `workspace:`. That single declaration is what makes one resolution cover the whole family, and it is why the first command you run is always the same one, from the repository root:

```sh
cd /path/to/zuraffa_ffi
dart pub get
```

Run it **at the root, never inside a member package**. A member-level resolution can succeed against a different version graph than the one the family actually ships, and the tests that assert the family's shared constraint will then be measuring the wrong thing. The root also carries the development dependencies the suite needs — `test: ^1.25.0`, `coverage: ^1.15.1`, `mutation_test: ^1.8.1`, `build_runner`, `json_serializable`, and `lints` — so a root-level `pub get` is what puts the runner on your path. The toolchain requirement is Dart `^3.11.0`, declared identically at the root and in every member.

Sources: [pubspec.yaml](pubspec.yaml#L1-L44), [pubspec.yaml](packages/zuraffa_ffi/pubspec.yaml#L8-L24)

## The One Command That Runs the Whole Family

When a beginner asks "how do I run the tests?", the correct answer in this repository is a script, not a bare `dart test`:

```sh
bash scripts/test_all.sh
```

The reason is structural and worth internalising before anything else: **`dart test` only ever covers the package it runs in.** The root suite and each member's suite are separate runs, so the family's suite is defined as the root run plus one run per member. The script encodes exactly that, and it does three more things you would otherwise have to remember yourself.

```mermaid
flowchart TD
    A["bash scripts/test_all.sh"] --> B["Resolve ROOT<br/>(parent of scripts/)"]
    B --> C["run ROOT<br/>dart test --concurrency=2"]
    C --> D{"packages/*/pubspec.yaml<br/>exists?"}
    D -- yes --> E["run that member<br/>dart test --concurrency=2"]
    E --> D
    D -- no more --> F{"any run failed?"}
    F -- yes --> G["exit 1"]
    F -- no --> H["exit 0"]
```

Read the diagram as a loop with a memory. The loop walks `packages/*/` and skips any directory without a `pubspec.yaml`, so adding a sixth member requires no edit to the script. The memory is the `status` variable: a failure in any single run sets it, the loop keeps going so you see *all* the breakage in one pass rather than stopping at the first red package, and the script exits non-zero at the end. The `set -uo pipefail` line means an unset variable or a broken pipe fails loudly instead of being silently absorbed.

Sources: [test_all.sh](scripts/test_all.sh#L8-L25)

Two habits follow directly. First, **the flag `--concurrency=2` is passed explicitly on every run**, which is a fleet-wide guard rather than a repo preference: one un-capped test fan once starved the shared host's services (load 260), so concurrency is capped at 2 and the flag must be passed every time. Second, because the flag is explicit, the effective concurrency of the family suite is 2 even though `dart_test.yaml` declares `concurrency: 4` — the command-line flag wins over the config file, and the script's value is the one that applies.

Sources: [AGENTS.md](AGENTS.md#L153-L173), [dart_test.yaml](dart_test.yaml#L4-L8)

## The Commands You Will Actually Use Day to Day

The full-family script is the right answer before a commit and the wrong answer while you are iterating on one behavior. The table below is the working set, and it mirrors the command contract recorded in the project's own TDD profile.

| Goal | Directory | Command |
| --- | --- | --- |
| Resolve the whole family | repository root | `dart pub get` |
| Run the entire family suite | repository root | `bash scripts/test_all.sh` |
| Run only the root baseline | repository root | `dart test --concurrency=2` |
| Run one member's tests | `packages/<name>` | `dart test --concurrency=2` |
| Run one whole file | repository root | `dart test --concurrency=2 test/tdd/001-zuraffa-7-family-alignment/a1_test.dart` |
| Run one test by name | repository root | `dart test --concurrency=2 <file> --plain-name "<substring>"` |
| Coverage | repository root | `dart test --concurrency=2 --coverage` then `dart run coverage:format_coverage` |

Sources: [tdd-profile.md](.specify/memory/tdd-profile.md#L14-L33), [test_all.sh](scripts/test_all.sh#L13-L23)

The `--plain-name` flag takes a substring, so you do not need the full test title. The generated acceptance tests are named after their behavior id, which makes the substring short and predictable — `--plain-name "A1"` selects every A1 test in the file. If you prefer the short form, `-j 2` is the same flag as `--concurrency=2`.

Sources: [a1_test.dart](test/tdd/002-one-dependency-umbrella/a1_test.dart#L21-L36), [AGENTS.md](AGENTS.md#L164-L167)

## What "the Suite" Actually Contains

Knowing the shape of the suite turns a wall of output into a map. There are two tiers of tests, and they live in different places for a reason.

| Tier | Location | Files | What it proves |
| --- | --- | --- | --- |
| Root baseline | `test/` | `bootstrap_smoke_test.dart` | The pure-Dart runner itself is wired and green on day zero |
| Root TDD acceptance | `test/tdd/<spec>/` | `001-…/a1–a4_test.dart`, `002-…/a1–a2_test.dart` | Workspace-level acceptance scenarios, one file per behavior id |
| App-facing package | `packages/zuraffa_ffi/test/` | `ffi_service_test.dart`, `ffi_value_test.dart` | Service lifecycle and the value codec contract |
| Shared core | `packages/zuraffa_ffi_platform/test/` | `platform_ffi_envelope_test.dart` | Envelope contract: timeouts, payload decoding, error funneling |
| Platform adapters | `packages/zuraffa_ffi_{android,ios,macos}/test/` | one adapter test each | Adapter behavior over a fake injected channel |

Sources: [bootstrap_smoke_test.dart](test/bootstrap_smoke_test.dart#L1-L16), [ffi_value_test.dart](packages/zuraffa_ffi/test/ffi_value_test.dart#L1-L23), [platform_ffi_envelope_test.dart](packages/zuraffa_ffi_platform/test/platform_ffi_envelope_test.dart#L1-L3), [android_ffi_adapter_test.dart](packages/zuraffa_ffi_android/test/android_ffi_adapter_test.dart#L1-L3)

The root TDD tests are **generated**, and their headers say so: `GENERATED TEST — zfa tdd gen A1`. Each one imports a *paired subject* from `lib/tdd/<spec>/` and asserts that the subject reports no violations. Treat both `lib/tdd/` and `test/tdd/` as committed build output — the smoke test's own comment is explicit that it is regenerated by `zfa tdd init` and must not be hand-edited.

Sources: [a1_test.dart](test/tdd/002-one-dependency-umbrella/a1_test.dart#L1-L19), [bootstrap_smoke_test.dart](test/bootstrap_smoke_test.dart#L1-L1)

## Test Tiers: Why Some Tests Do Not Run by Default

`dart_test.yaml` is the second file that changes the meaning of a run, and it is the one beginners trip over. It declares two tags, `slow` and `integration`, and then **excludes the slow tier from the default run**:

```yaml
tags:
  slow:
  integration:

exclude_tags: slow

presets:
  integration:
    include_tags: integration
    exclude_tags: "false"
```

The practical consequence: a plain `dart test` or `bash scripts/test_all.sh` silently omits every test tagged `slow`, and the only way to reach the integration lane is the explicit preset `dart test --preset=integration`. The tags are declared up front precisely so that a test using one never prints the "unspecified tag" warning. One reassurance for your first week: no test file in the repository currently carries either tag, so today the default run covers everything that exists — the tiers are a declared capacity, not an active filter.

Sources: [dart_test.yaml](dart_test.yaml#L10-L25)

The rest of the file is a short table of runner knobs worth knowing because they explain output you might otherwise misread.

| Key | Value | What it means for you |
| --- | --- | --- |
| `color` | `true` | Colored output; expect ANSI codes if you pipe to a file |
| `concurrency` | `4` | Config default — overridden to 2 by the script's explicit flag |
| `timeout` | `30s` | A test that hangs fails after 30 seconds rather than hanging your terminal |
| `retry` | `0` | No automatic re-runs; a flaky test is reported as a failure, not hidden |
| `pause_after_load` | `false` | The run does not stop to wait for a debugger |

Sources: [dart_test.yaml](dart_test.yaml#L1-L8)

## Reading a Failure: Honest Red Is Not a Bug

Your first red run is very likely to be *correct*. The generated acceptance tests are designed to be **honest red** on first execution: the paired subject is a stub, so the test fails through a normal assertion rather than a compile error, a load error, a skip, or a placeholder. Each generated test carries a guard that makes this explicit — it calls the subject, catches `UnimplementedError`, and asserts that no such error escaped — and then asserts the real observable outcome.

```dart
final Object? result = (() {
  try {
    subject.subject_a1();
    return null;
  } on UnimplementedError catch (error) {
    return error;
  }
})();
expect(result, isNot(isA<UnimplementedError>()));
expect(subject.subject_a1(), isEmpty);
```

Read that as a two-part contract. The first assertion says "the subject must be implemented, not a stub". The second says "and once implemented, it must find no violations". A failure on the first is a signal to implement the subject; a failure on the second is a real finding about the family. The subjects themselves are hand-written and injectable, so the failure paths are exercised too — a test can hand the subject a deliberately broken entry point and assert the exact violation string it produces.

Sources: [a1_test.dart](test/tdd/002-one-dependency-umbrella/a1_test.dart#L8-L36), [a1_subject.dart](lib/tdd/002-one-dependency-umbrella/a1_subject.dart#L1-L14)

There is one governance rule you must know before you touch a red test, because it overrides everything else in this repository. On **any** misfire — test failure, compilation error, runtime crash, unexpected output — you stop at the first one, report it with the failing command and expected-versus-actual output, continue with a documented workaround so the task can pass, and leave a code comment explaining the workaround. "Skip the failing test quietly" is not an available move; "skip it with a comment and a report" is.

Sources: [AGENTS.md](AGENTS.md#L19-L37)

## Static Analysis and Coverage

Tests are one of two quality gates; the other is static analysis, and the project's recorded gate is **errors-only** (`dart analyze` configured through `analysis_options.yaml`). Coverage is opt-in and two-step: run with `--coverage`, then format the output with the `coverage` package that the root already declares as a dev dependency.

```sh
dart analyze
dart test --concurrency=2 --coverage
dart run coverage:format_coverage
```

Treat these as the pre-commit trio alongside `bash scripts/test_all.sh`. The deeper treatment of what each gate blocks belongs to [Static Analysis and Coverage Gates](21-static-analysis-and-coverage-gates); the concurrency rationale behind the flag belongs to [Test Layout and the Concurrency Guard](20-test-layout-and-the-concurrency-guard).

Sources: [tdd-profile.md](.specify/memory/tdd-profile.md#L5-L12), [pubspec.yaml](pubspec.yaml#L18-L25)

## Troubleshooting the Runs You Will Actually See

| Symptom | Most likely cause | What to do |
| --- | --- | --- |
| Only a handful of tests ran | You are in a member directory, or you ran bare `dart test` at the root | Use `bash scripts/test_all.sh` for the family; `dart test` is per-package by design |
| A test is missing from the output | It is tagged `slow` and excluded by default | Run `dart test --preset=integration` for the integration lane |
| `UnimplementedError` or a violation-list failure | The paired subject is still a stub — expected honest red | Implement the subject in `lib/tdd/<spec>/`; do not edit the generated test |
| "Unspecified tag" warning | A test used a tag not declared in `dart_test.yaml` | Declare it under `tags:` in `dart_test.yaml` |
| The host grinds during a run | Concurrency raised above the fleet cap | Keep `--concurrency=2`; never raise it on a host that also runs the pool |
| `pub get` resolves differently than a teammate's | Resolution ran inside a member package | Re-run `dart pub get` from the repository root |
| A zuraffa-related crash or assertion | A framework misfire | Stop, report to `arrrrny/zuraffa`, work around it, and comment the workaround |

Sources: [test_all.sh](scripts/test_all.sh#L4-L23), [dart_test.yaml](dart_test.yaml#L10-L25), [AGENTS.md](AGENTS.md#L19-L37), [a1_test.dart](test/tdd/002-one-dependency-umbrella/a1_test.dart#L8-L13)

## Where to Go Next

You now have the full local loop: resolve at the root, run the family with the script, narrow to a file or a name while iterating, and read red as information rather than noise. The natural next reads are [Generated Tests, Paired Subjects, and Honest Red](17-generated-tests-paired-subjects-and-honest-red) for the mechanics behind the failures you just saw, [Test Layout and the Concurrency Guard](20-test-layout-and-the-concurrency-guard) for why the suite is shaped this way, and [Static Analysis and Coverage Gates](21-static-analysis-and-coverage-gates) for the second gate. If you have not yet internalised the workspace topology that makes `test_all.sh` necessary, [Repository and Pub Workspace Map](5-repository-and-pub-workspace-map) is the page to read first; for runnable sample code to test against, see [Examples and Known Documentation Gaps](7-examples-and-known-documentation-gaps).