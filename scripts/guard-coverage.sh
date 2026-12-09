#!/bin/bash
# guard: guard-coverage.sh — which gates have a suite, and which are running unproved.
#
# A deny gate that has quietly stopped denying is worse than no gate, because the habit of
# trusting it survives. A test runner that globs suites cannot see a guard with no suite. This
# walks the other way: every script that declares itself a gate with a `# guard:` line in its
# first ten lines must have a suite, or an entry in hooks/tests/.untested carrying a reason.
#
#   guard-coverage.sh            UNTESTED lines, excused lines, then `untested: N`; exit 1 if N>0
#   guard-coverage.sh --quiet    the count line only
#   guard-coverage.sh --list     every declared gate and the suite that proves it
#
# A suite proves gate N when hooks/tests or scripts/tests holds N.test.sh, N.test.cjs, or
# N.<anything>.test.{sh,cjs}. An excuse is a line `NAME  reason` in hooks/tests/.untested.
# GUARDPROOF_ROOT relocates the tree (the suite's own sandbox uses it).
# FAIL-CLOSED: the count is the exit status, so a CI step running this fails on any unproved gate.
set -u
ROOT="${GUARDPROOF_ROOT:-$(cd "$(dirname "$0")/.." && pwd)}"
EXCUSE="$ROOT/hooks/tests/.untested"
MODE="${1:-}"

suite_for(){ # suite_for NAME → the first suite path that proves it, or nothing
  local n="$1" d f
  for d in "$ROOT/hooks/tests" "$ROOT/scripts/tests"; do
    [ -d "$d" ] || continue
    for f in "$d/$n.test.sh" "$d/$n.test.cjs" "$d/$n".*.test.sh "$d/$n".*.test.cjs; do
      [ -f "$f" ] && { printf '%s\n' "${f#"$ROOT"/}"; return 0; }
    done
  done
  return 1
}
excuse_for(){ # excuse_for NAME → the reason it is allowed no suite, or nothing
  [ -f "$EXCUSE" ] || return 1
  sed -n "s/^[[:space:]]*$1[[:space:]][[:space:]]*//p" "$EXCUSE" | sed 's/[[:space:]]*$//' | grep -v '^$' | head -1
}

N=0
for s in "$ROOT"/hooks/*.sh "$ROOT"/hooks/*.cjs "$ROOT"/scripts/*.sh; do
  [ -f "$s" ] || continue
  head -10 "$s" | grep -Eq '^[[:space:]]*(#|//|\*|/\*)[[:space:]]*guard:' || continue
  name=$(basename "$s"); name="${name%.sh}"; name="${name%.cjs}"
  if T=$(suite_for "$name"); then
    [ "$MODE" = "--list" ] && printf 'proved   %-26s %s\n' "$name" "$T"
  elif R=$(excuse_for "$name"); [ -n "$R" ]; then
    [ "$MODE" = "--quiet" ] || printf 'excused  %-26s %s\n' "$name" "$R"
  else
    N=$((N+1))
    [ "$MODE" = "--quiet" ] || printf 'UNTESTED %-26s no %s.test.sh, and no reason in hooks/tests/.untested\n' "$name" "$name"
  fi
done
printf 'untested: %s\n' "$N"
[ "$N" = 0 ]
