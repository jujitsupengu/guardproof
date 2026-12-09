#!/bin/bash
# protected-branch-guard.test.sh — suite for hooks/protected-branch-guard.sh. Run: bash hooks/tests/protected-branch-guard.test.sh
set -u
HERE="$(cd "$(dirname "$0")" && pwd)"; GUARD="$HERE/../protected-branch-guard.sh"
SB=$(mktemp -d "${TMPDIR:-/tmp}/pbg.XXXXXX"); trap 'rm -rf "$SB"' EXIT
. "$HERE/lib.sh"
G(){ git -c user.name=t -c user.email=t@t -C "$1" "${@:2}" >/dev/null 2>&1; }
run(){ "$GUARD" 2>"$SB/err"; }

# A clone whose origin names 'trunk' as the default branch, and one with no origin at all.
git init -q --bare -b trunk "$SB/origin.git"
git clone -q "$SB/origin.git" "$SB/clone" 2>/dev/null; G "$SB/clone" checkout -b trunk
echo a > "$SB/clone/a.txt"; G "$SB/clone" add a.txt; G "$SB/clone" commit -m init; G "$SB/clone" push -u origin trunk
G "$SB/clone" remote set-head origin trunk
git init -q -b main "$SB/solo"; echo a > "$SB/solo/a.txt"; G "$SB/solo" add a.txt; G "$SB/solo" commit -m init
mkdir "$SB/plain"

ck "P1 edit on the default branch read from origin/HEAD (trunk): denied" 'denied "$(payload Edit "$SB/clone" file_path "$SB/clone/a.txt" | run)"'
ck "P2 the reason names the way out"                                    'payload Edit "$SB/clone" file_path "$SB/clone/a.txt" | run | grep -q "git switch -c"'
G "$SB/clone" checkout -b work
ck "P3 edit on a work branch: allowed"                                  '[ -z "$(payload Edit "$SB/clone" file_path "$SB/clone/a.txt" | run)" ]'
ck "P4 a new file in a new folder on a work branch: allowed"            '[ -z "$(payload Write "$SB/clone" file_path "$SB/clone/new/dir/b.txt" | run)" ]'
G "$SB/clone" checkout trunk
ck "P5 a new file in a new folder on the default branch: denied"        'denied "$(payload Write "$SB/clone" file_path "$SB/clone/new/dir/b.txt" | run)"'
ck "P6 no origin: main is still protected"                              'denied "$(payload Edit "$SB/solo" file_path "$SB/solo/a.txt" | run)"'
G "$SB/solo" checkout -b feature
ck "P7 no origin, other branch: allowed"                                '[ -z "$(payload Edit "$SB/solo" file_path "$SB/solo/a.txt" | run)" ]'
G "$SB/solo" checkout --detach
ck "P8 detached HEAD is not protected"                                  '[ -z "$(payload Edit "$SB/solo" file_path "$SB/solo/a.txt" | run)" ]'
ck "P9 a path outside any work tree: allowed"                           '[ -z "$(payload Edit "$SB/plain" file_path "$SB/plain/x.txt" | run)" ]'

ck "M1 gh pr merge: denied"                  'denied "$(payload Bash "$SB" command "gh pr merge 12 --squash" | run)"'
ck "M2 REST merge endpoint: denied"          'denied "$(payload Bash "$SB" command "gh api -X PUT repos/o/r/pulls/12/merge" | run)"'
ck "M3 GraphQL merge mutation: denied"       'denied "$(payload Bash "$SB" command "gh api graphql -f query=\"mutation { mergePullRequest(input:{pullRequestId:1}) { clientMutationId } }\"" | run)"'
ck "M4 auto-merge arming: denied"            'denied "$(payload Bash "$SB" command "gh pr merge 12 --auto" | run)"'
ck "M5 gh pr create: allowed"                '[ -z "$(payload Bash "$SB" command "gh pr create --fill" | run)" ]'
ck "M6 gh pr view: allowed"                  '[ -z "$(payload Bash "$SB" command "gh pr view 12" | run)" ]'

ck "F1 no jq: fail-open, says so on stderr"  'payload Edit "$SB/clone" file_path "$SB/clone/a.txt" | PATH="$(path_without jq)" "$GUARD" 2>"$SB/err" | grep -q . ; [ $? -ne 0 ] && grep -q "fail-open: jq missing" "$SB/err"'
ck "F2 GUARDPROOF_OFF=1 allows and says so" 'payload Edit "$SB/clone" file_path "$SB/clone/a.txt" | GUARDPROOF_OFF=1 "$GUARD" 2>"$SB/err" | grep -q . ; [ $? -ne 0 ] && grep -q "off by GUARDPROOF_OFF" "$SB/err"'
finish
