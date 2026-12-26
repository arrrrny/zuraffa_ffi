#!/bin/sh
# The local gate: zuraffa_ci reproduces this repository's pull_request workflows.
#
#   ./scripts/local_ci.sh              # every job of the pull_request workflow
#   ./scripts/local_ci.sh --dry-run    # print the standardized job plan, run nothing
#   ./scripts/local_ci.sh --job test   # one job only (repeatable)
#
# Exit codes: 0 pass, 1 a step failed, 2 configuration/usage error,
# 3 inconclusive (every matching job was off-platform), 4 aborted.
set -eu

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
PATH="${PUB_CACHE:-$HOME/.pub-cache}/bin:$PATH"
export PATH

# The pin the engine guard enforces. The workspace resolves zuraffa_ci ^1.5.8;
# the pin is its floor (caret semantics: 1.5.8 satisfies ^1.5.7). Override
# ZURAFFA_CI_VERSION to run a different engine.
: "${ZURAFFA_CI_VERSION:=^1.5.7}"
export ZURAFFA_CI_VERSION

# The adapter runs the globally activated zuraffa_ci. zci_engine_guard activates
# the pin when the activated engine does not satisfy it, and fails with the
# remedy otherwise, so no stranger engine ever runs this gate.
. "$ROOT_DIR/scripts/zci_engine.sh"
zci_engine_guard || exit 2

cd "$ROOT_DIR"
exec dart pub global run zuraffa_ci:local_ci --repo "$ROOT_DIR" "$@"
