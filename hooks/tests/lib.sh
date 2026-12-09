#!/bin/bash
# lib.sh — helpers the suites share. Source it: . "$(dirname "$0")/lib.sh"
# Not a suite: only *.test.sh are suites.

PASS=0; FAIL=0
ck(){ # ck NAME CONDITION — evaluates CONDITION; prints ok/FAIL; the suite exits 1 on any FAIL
  local name="$1" cond="$2"
  if eval "$cond"; then PASS=$((PASS+1)); echo "ok   $name"; else FAIL=$((FAIL+1)); echo "FAIL $name"; fi
}
finish(){ echo "passed=$PASS failed=$FAIL"; [ "$FAIL" = 0 ]; }
denied(){ printf '%s' "$1" | grep -q '"permissionDecision":"deny"'; }
payload(){ # payload TOOL CWD KEY VALUE → a hook payload with one tool_input field
  jq -cn --arg t "$1" --arg c "$2" --arg k "$3" --arg v "$4" '{tool_name:$t,cwd:$c,tool_input:{($k):$v}}'
}
# path_without NAME — a PATH directory linking every command in /usr/bin and /bin except NAME,
# so a case can prove what a guard does when a tool is missing.
path_without(){ local d="$SB/path-without-$1" f
  if [ ! -d "$d" ]; then mkdir -p "$d"; for f in /usr/bin/* /bin/*; do [ "${f##*/}" = "$1" ] || [ -e "$d/${f##*/}" ] || ln -s "$f" "$d/${f##*/}"; done; fi
  printf '%s' "$d"; }
