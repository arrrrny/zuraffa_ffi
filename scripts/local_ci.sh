#!/bin/sh
# Thin adapter over the fleet CI engine (zuraffa_ci): runs this repository's
# GitHub workflow locally, step by step, without GitHub.
#
#   ./scripts/local_ci.sh              # every job of the pull_request workflow
#   ./scripts/local_ci.sh --plan       # print every step that would run
#   ./scripts/local_ci.sh --job test   # one job only (repeatable)
#   ./scripts/local_ci.sh --optimal    # pick --parallel from this machine
#
# Exit codes: 0 pass, 1 a step failed, 2 configuration/usage error,
# 3 inconclusive (every matching job was off-platform), 4 aborted.
set -eu

if ! command -v local_ci >/dev/null 2>&1; then
  if [ -x "$HOME/.pub-cache/bin/local_ci" ]; then
    PATH="$HOME/.pub-cache/bin:$PATH"
    export PATH
  else
    dart pub global activate zuraffa_ci '^1.0.0'
    PATH="$HOME/.pub-cache/bin:$PATH"
    export PATH
  fi
fi

exec local_ci "$@"
