#!/bin/bash
# guard-coverage.test.sh — suite for scripts/guard-coverage.sh. Run: bash scripts/tests/guard-coverage.test.sh
set -u
HERE="$(cd "$(dirname "$0")" && pwd)"; GC="$HERE/../guard-coverage.sh"
SB=$(mktemp -d "${TMPDIR:-/tmp}/gc.XXXXXX"); trap 'rm -rf "$SB"' EXIT
. "$HERE/../../hooks/tests/lib.sh"
T="$SB/tree"; mkdir -p "$T/hooks/tests" "$T/scripts/tests"
gc(){ GUARDPROOF_ROOT="$T" "$GC" "$@"; }

printf '#!/bin/bash\n# guard: alpha.sh — a gate\nexit 0\n' > "$T/hooks/alpha.sh"
printf '#!/bin/bash\n# not a gate: only a helper\nexit 0\n' > "$T/hooks/helper.sh"
ck "G1 a gate with no suite is UNTESTED and the exit is 1"   'out=$(gc); rc=$?; [ $rc = 1 ] && printf "%s" "$out" | grep -q "UNTESTED alpha" && printf "%s" "$out" | grep -q "untested: 1"'
ck "G2 a script with no guard: line is not counted"          '! gc | grep -q helper'
printf '#!/bin/bash\n' > "$T/hooks/tests/alpha.test.sh"
ck "G3 a suite named after the gate proves it, exit 0"       'out=$(gc); rc=$?; [ $rc = 0 ] && printf "%s" "$out" | grep -q "untested: 0"'
ck "G4 --list shows the gate and its suite"                  'gc --list | grep -q "proved   alpha.*hooks/tests/alpha.test.sh"'
rm "$T/hooks/tests/alpha.test.sh"; printf '#!/bin/bash\n' > "$T/hooks/tests/alpha.extra.test.sh"
ck "G5 a suite named alpha.<anything>.test.sh also proves it" 'gc --quiet | grep -q "untested: 0"'
rm "$T/hooks/tests/alpha.extra.test.sh"
printf 'alpha  runs only inside a vendor VM we cannot start here\n' > "$T/hooks/tests/.untested"
ck "G6 an excuse with a reason passes and is printed"        'out=$(gc); rc=$?; [ $rc = 0 ] && printf "%s" "$out" | grep -q "excused  alpha.*vendor VM"'
printf 'alpha\n' > "$T/hooks/tests/.untested"
ck "G7 an excuse with no reason does not count"              '! gc --quiet'
: > "$T/hooks/tests/.untested"
printf '#!/bin/bash\n\n\n\n\n\n\n\n\n\n\n# guard: late.sh\n' > "$T/scripts/late.sh"
ck "G8 a guard: line past the tenth line is not read"        '! gc | grep -q late'
printf '// guard: beta.cjs — a JS gate\n' > "$T/hooks/beta.cjs"
ck "G9 a .cjs gate is found and also needs a suite"          'gc | grep -q "UNTESTED beta"'
ck "G10 --quiet prints only the count line"                  '[ "$(gc --quiet)" = "untested: 2" ]'
finish
