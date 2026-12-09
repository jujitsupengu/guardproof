#!/bin/bash
# guard: edit-scope-guard.sh — PreToolUse (Edit|Write|MultiEdit|NotebookEdit): edits stay inside the project.
#
#   deny  a target path that resolves outside the project root (the git top level of the payload's
#         cwd, else the cwd), after symlinks and `..` are resolved
#   deny  any target inside a .git directory
#   allow the temp directory and the roots listed in GUARDPROOF_EXTRA_ROOTS (colon-separated)
#
# FAIL-CLOSED: a path that cannot be resolved is refused. Reason: this guard exists to stop an
# agent writing outside its project, so "I could not tell" must not read as "fine". The cost of a
# false refusal is that the agent names a plainer path.
set -u
INPUT=$(cat 2>/dev/null) || exit 0
command -v jq >/dev/null 2>&1 || { echo "[edit-scope-guard] fail-open: jq missing" >&2; exit 0; }
deny(){ jq -cn --arg r "$1" '{hookSpecificOutput:{hookEventName:"PreToolUse",permissionDecision:"deny",permissionDecisionReason:$r}}'; exit 0; }

FILE=$(printf '%s' "$INPUT" | jq -r '.tool_input.file_path // .tool_input.notebook_path // empty')
[ -n "$FILE" ] || exit 0
CWD=$(printf '%s' "$INPUT" | jq -r '.cwd // empty'); [ -n "$CWD" ] || CWD=$PWD
ROOT=$(git -C "$CWD" rev-parse --show-toplevel 2>/dev/null || printf '%s' "$CWD")
ROOT=$(cd -P "$ROOT" 2>/dev/null && pwd) || deny "Cannot resolve the project root '$ROOT'."

case "$FILE" in /*) ABS=$FILE;; *) ABS="$CWD/$FILE";; esac
# Resolve the deepest existing ancestor physically (symlinks followed), then re-append the rest.
HEAD=$ABS; TAIL=""
while [ ! -e "$HEAD" ] && [ "$HEAD" != / ] && [ -n "$HEAD" ]; do TAIL="/$(basename "$HEAD")$TAIL"; HEAD=$(dirname "$HEAD"); done
if [ -e "$HEAD" ] && [ ! -d "$HEAD" ]; then TAIL="/$(basename "$HEAD")$TAIL"; HEAD=$(dirname "$HEAD"); fi
PHYS=$(cd -P "$HEAD" 2>/dev/null && pwd) || deny "Cannot resolve '$FILE'. Use a plainer path inside the project."
# Collapse . and .. in the not-yet-existing tail lexically.
OUT=$PHYS; IFS=/; for part in ${TAIL#/}; do
  case "$part" in ''|.) ;; ..) OUT=$(dirname "$OUT");; *) OUT="$OUT/$part";; esac
done; unset IFS
RESOLVED=$OUT

case "$RESOLVED/" in */.git/*) deny "'$RESOLVED' is inside a .git directory. Git state is changed with git commands, not file edits.";; esac
case "$RESOLVED/" in "$ROOT"/*) exit 0;; esac
TMP=$(cd -P "${TMPDIR:-/tmp}" 2>/dev/null && pwd)
for r in "$TMP" /tmp /private/tmp $(printf '%s' "${GUARDPROOF_EXTRA_ROOTS:-}" | tr ':' ' '); do
  [ -n "$r" ] && case "$RESOLVED/" in "$r"/*) exit 0;; esac
done
deny "'$RESOLVED' is outside the project ($ROOT). Edit files inside the project, or add the folder to GUARDPROOF_EXTRA_ROOTS if the task really needs it."
