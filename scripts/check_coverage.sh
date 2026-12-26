#!/usr/bin/env bash
# Fail-closed line-coverage gate for the zuraffa_ffi workspace (issue #22).
#
# Measures executable line coverage of every workspace package's lib/ with
# `zci coverage` — the repo's canonical measurement: it runs the suite with
# coverage, formats lcov, runs the completeness bootstrap (a throwaway test
# that imports every non-generated lib source, so an untested-but-uncompiled
# lib file cannot pass vacuously) and applies the zorphy/generated exemptions
# — merges the per-package lcov reports into coverage/lcov.info, and fails
# when the aggregate covered/total falls below the floor in coverage-floor.txt.
#
# coverage-floor.txt format: comments start with '#'; the last non-comment
# line is the floor as a percentage with 2 decimals (truncated, per the
# issue). The file also documents the measuring commit/OS and the raw
# covered/total counts for audit.
#
# Exit: 0 pass | 1 floor missing/malformed, lcov missing or total == 0, or
#       aggregate below floor | 2 setup error | 3 the suite itself failed
#       (coverage of a red suite is not a verdict).
#
# Assumes `dart pub get` has run at the workspace root (the CI job does); it
# pub-get's first if the root config is absent. Runs the full suite with
# coverage — this is the gate, not a changed-slice check.
set -u

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
FLOOR_FILE="${1:-$REPO_ROOT/coverage-floor.txt}"
OUT_DIR="${OUT_DIR:-$REPO_ROOT/coverage}" # gitignored artifact
WORK="$(mktemp -d "${TMPDIR:-/tmp}/zuraffa_ffi_coverage.XXXXXX")"
TEST_CONCURRENCY="${TEST_CONCURRENCY:-2}"
DART="${DART:-dart}"

cd "$REPO_ROOT" || exit 2

fail() { echo "FAIL: $*" >&2; exit 1; }

[ -f "$FLOOR_FILE" ] || fail "coverage-floor.txt not found: $FLOOR_FILE"

FLOOR="$(grep -vE '^[[:space:]]*(#|$)' "$FLOOR_FILE" | tail -n 1 | tr -d '[:space:]')"
[[ "$FLOOR" =~ ^[0-9]+(\.[0-9]+)?$ ]] \
  || fail "coverage-floor.txt has no numeric floor (last non-comment line: '$FLOOR')"

[ -f "$REPO_ROOT/.dart_tool/package_config.json" ] \
  || ( cd "$REPO_ROOT" && "$DART" pub get ) >/dev/null || { echo "FAIL: dart pub get failed" >&2; exit 2; }

# Workspace members, from the root pubspec's workspace: block.
mapfile -t PACKAGES < <(awk '
  /^workspace:[[:space:]]*$/ { inws = 1; next }
  inws && /^[[:space:]]*-[[:space:]]+/ { print $2; next }
  inws && !/^[[:space:]]*-/ { inws = 0 }
' pubspec.yaml)
[ "${#PACKAGES[@]}" -gt 0 ] || fail "no workspace packages found in pubspec.yaml"

mkdir -p "$OUT_DIR" "$WORK"
: > "$OUT_DIR/lcov.info"
TOTAL=0
COVERED=0

for pkg in "${PACKAGES[@]}"; do
  name="$(basename "$pkg")"
  info="$WORK/$name.info"
  echo "== $name =="
  ( cd "$pkg" && "$DART" run zuraffa_ci:zci coverage \
      --min 0 --lcov "$info" --test-concurrency "$TEST_CONCURRENCY" ) \
      > "$WORK/$name.log" 2>&1
  rc=$?
  if [ "$rc" -ne 0 ]; then
    tail -n 20 "$WORK/$name.log" >&2
    echo "FAIL: zci coverage failed for $pkg (exit $rc) — suite red or measurement error; log: $WORK/$name.log" >&2
    exit 3
  fi
  [ -s "$info" ] || fail "zci coverage produced no lcov for $pkg"

  pkg_lf=$(awk -F: '/^LF:/{s+=$2} END{print s+0}' "$info")
  pkg_lh=$(awk -F: '/^LH:/{s+=$2} END{print s+0}' "$info")
  echo "  $name: $pkg_lh/$pkg_lf lines"
  cat "$info" >> "$OUT_DIR/lcov.info"
  TOTAL=$((TOTAL + pkg_lf))
  COVERED=$((COVERED + pkg_lh))
done

[ "$TOTAL" -gt 0 ] || fail "merged coverage/lcov.info has total == 0"

# Truncate (never round) to 2 decimals, per the issue.
PCT_HUNDREDTHS=$(( COVERED * 10000 / TOTAL ))
PCT="$(printf '%d.%02d' $((PCT_HUNDREDTHS / 100)) $((PCT_HUNDREDTHS % 100)))"

echo "aggregate: $COVERED/$TOTAL lines = $PCT% (floor: $FLOOR%, truncated to 2dp)"

if awk -v m="$PCT" -v f="$FLOOR" 'BEGIN { exit !(m + 0 >= f + 0) }'; then
  echo "PASS: aggregate coverage $PCT% >= floor $FLOOR%"
  exit 0
fi
echo "FAIL: aggregate coverage $PCT% < floor $FLOOR%" >&2
exit 1
