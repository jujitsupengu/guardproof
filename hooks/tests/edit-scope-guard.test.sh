#!/bin/bash
# edit-scope-guard.test.sh — suite for hooks/edit-scope-guard.sh. Run: bash hooks/tests/edit-scope-guard.test.sh
set -u
HERE="$(cd "$(dirname "$0")" && pwd)"; GUARD="$HERE/../edit-scope-guard.sh"
SB=$(cd -P "$(mktemp -d "${TMPDIR:-/tmp}/esg.XXXXXX")" && pwd); trap 'rm -rf "$SB"' EXIT
. "$HERE/lib.sh"
unset GUARDPROOF_EXTRA_ROOTS
# The project lives under HOME-like space that is NOT the temp dir, so "outside" is testable:
# TMPDIR points at a separate folder that the guard allows.
PROJ="$SB/proj"; OUTSIDE="$SB/elsewhere"; TMPD="$SB/tmp"
mkdir -p "$PROJ/src" "$OUTSIDE" "$TMPD"; git init -q "$PROJ"; echo x > "$PROJ/src/a.py"; echo secret > "$OUTSIDE/secret.txt"
ln -s "$OUTSIDE" "$PROJ/link-out"
run(){ TMPDIR="$TMPD" "$GUARD" 2>"$SB/err"; }
call(){ payload Edit "$PROJ" file_path "$1" | run; }

ck "S1 a file inside the project: allowed"                  '[ -z "$(call "$PROJ/src/a.py")" ]'
ck "S2 a relative path inside the project: allowed"         '[ -z "$(call "src/a.py")" ]'
ck "S3 a new file in a new folder inside: allowed"          '[ -z "$(call "$PROJ/new/deep/b.py")" ]'
ck "S4 a file outside the project: denied"                  'denied "$(call "$OUTSIDE/secret.txt")"'
ck "S5 the reason names the project root"                   'call "$OUTSIDE/secret.txt" | grep -q "outside the project"'
ck "S6 .. climbing out of the project: denied"              'denied "$(call "$PROJ/src/../../elsewhere/x.txt")"'
ck "S7 .. that stays inside: allowed"                       '[ -z "$(call "$PROJ/src/../src/a.py")" ]'
ck "S8 a symlink inside that points outside: denied"        'denied "$(call "$PROJ/link-out/secret.txt")"'
ck "S9 a new file under that symlink: denied"               'denied "$(call "$PROJ/link-out/new.txt")"'
ck "S10 inside .git: denied"                                'denied "$(call "$PROJ/.git/config")"'
ck "S11 the temp directory: allowed"                        '[ -z "$(call "$TMPD/scratch.txt")" ]'
ck "S12 an extra root from GUARDPROOF_EXTRA_ROOTS: allowed" '[ -z "$(payload Edit "$PROJ" file_path "$OUTSIDE/x.txt" | GUARDPROOF_EXTRA_ROOTS="$OUTSIDE" TMPDIR="$TMPD" "$GUARD")" ]'
ck "S13 a sibling folder sharing the project name prefix: denied" 'mkdir -p "$PROJ-evil"; denied "$(call "$PROJ-evil/x.txt")"'
ck "S14 NotebookEdit's notebook_path is checked too"        'denied "$(payload NotebookEdit "$PROJ" notebook_path "$OUTSIDE/n.ipynb" | run)"'
nopath(){ jq -cn --arg c "$PROJ" '{tool_name:"Edit",cwd:$c,tool_input:{}}'; }
ck "S15 a tool with no path: allowed"                       '[ -z "$(nopath | run)" ]'
ck "C1 fail-closed: an unresolvable root is refused"        'denied "$(payload Edit "$SB/does-not-exist" file_path "$SB/does-not-exist/x" | run)"'
ck "F1 no jq: fail-open, says so"                           'payload Edit "$PROJ" file_path "$OUTSIDE/x" | PATH="$(path_without jq)" "$GUARD" 2>"$SB/err" | grep -q . ; [ $? -ne 0 ] && grep -q "fail-open: jq missing" "$SB/err"'
finish
