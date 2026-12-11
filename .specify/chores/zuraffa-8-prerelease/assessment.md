# Chore Assessment: zuraffa-8-prerelease

## Source

User request: migrate the zuraffa_ffi family to the zuraffa 8 pre-release line
(`8.0.0-dev.N`). Evidence that it is needed: the failed forklift pool task
`Implement issue arrrrny/html_to_markdown_ffi#16` is blocked because no
zuraffa_ffi 8.x release exists and zuraffa_ffi_platform 7.x pins zuraffa ^7.5.0.

## Verdict

- **Verdict**: in scope (maintenance chore)
- **Size**: small
- **Slug**: `zuraffa-8-prerelease`

## Scope

In scope:

- Mono-align the workspace root and all five family packages to
  `8.0.0-dev.23` (the latest published zuraffa core dev; the fleet's
  mono-version policy shares one version number across the family).
- Move `zuraffa` to `^8.0.0-dev.23` and all in-family constraints to
  `^8.0.0-dev.23`.
- Keep the family test harness working on a pre-release version string.
- CHANGELOG entries for every package and the root.

Out of scope:

- Publishing the packages (release gate / publish flow).
- Merging the PR (the forklift pool owns the PR).

## Risks

- `zuraffa` 8 dropped its `get_it` dependency and barrel export
  (arrrrny/zuraffa#2414); consumers of `GetIt` need a direct `get_it`
  dependency.
- Pre-release versions break naive `split('.')` version parsing in the TDD
  harness.
