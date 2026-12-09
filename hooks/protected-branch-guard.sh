#!/bin/bash
# guard: protected-branch-guard.sh — PreToolUse (Edit|Write|MultiEdit|NotebookEdit|Bash).
#
#   deny  an edit to a file inside a git work tree whose current branch is the default branch
#   deny  a shell command that merges a pull request (gh pr merge, the REST /merge endpoint,
#         or the GraphQL merge mutations)
#
# The default branch is read from the clone (origin/HEAD), never written in this file; with no
# origin it falls back to main or master. A detached HEAD is not protected.
# FAIL-OPEN: no jq, no git, or a path outside any work tree allows the call and says so on stderr.
# Reason: a guard that breaks every edit when it breaks gets uninstalled, and then guards nothing.
# GUARDPROOF_OFF=1 disables it; the line on stderr says it did.
set -u
INPUT=$(cat 2>/dev/null) || exit 0
[ "${GUARDPROOF_OFF:-}" = 1 ] && { echo "[protected-branch-guard] off by GUARDPROOF_OFF" >&2; exit 0; }
command -v jq  >/dev/null 2>&1 || { echo "[protected-branch-guard] fail-open: jq missing"  >&2; exit 0; }
command -v git >/dev/null 2>&1 || { echo "[protected-branch-guard] fail-open: git missing" >&2; exit 0; }

deny(){ jq -cn --arg r "$1" '{hookSpecificOutput:{hookEventName:"PreToolUse",permissionDecision:"deny",permissionDecisionReason:$r}}'; exit 0; }

TOOL=$(printf '%s' "$INPUT" | jq -r '.tool_name // empty')

if [ "$TOOL" = Bash ]; then
  CMD=$(printf '%s' "$INPUT" | jq -r '.tool_input.command // empty')
  if printf '%s' "$CMD" | grep -Eq 'gh[[:space:]]+pr[[:space:]]+merge|pulls/[0-9]+/merge|mergePullRequest|AutoMerge'; then
    deny "Merging a pull request is yours to do, not the agent's. Open the PR, say it is ready, and stop."
  fi
  exit 0
fi

FILE=$(printf '%s' "$INPUT" | jq -r '.tool_input.file_path // .tool_input.notebook_path // empty')
[ -n "$FILE" ] || exit 0
DIR=$(dirname "$FILE")
while [ ! -d "$DIR" ] && [ "$DIR" != / ]; do DIR=$(dirname "$DIR"); done   # the file may not exist yet
git -C "$DIR" rev-parse --is-inside-work-tree >/dev/null 2>&1 || exit 0    # not a work tree: not ours to judge

BRANCH=$(git -C "$DIR" branch --show-current 2>/dev/null)
[ -n "$BRANCH" ] || exit 0                                                 # detached HEAD
DEFAULT=$(git -C "$DIR" symbolic-ref --quiet --short refs/remotes/origin/HEAD 2>/dev/null | sed 's|^origin/||')
if [ -n "$DEFAULT" ]; then PROTECTED="$DEFAULT"; else PROTECTED="main master"; fi
for p in $PROTECTED; do
  [ "$BRANCH" = "$p" ] && deny "This checkout is on '$BRANCH', the default branch. Edits land on a work branch: run  git switch -c <short-name>  and edit again."
done
exit 0
