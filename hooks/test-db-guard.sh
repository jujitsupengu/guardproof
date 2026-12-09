#!/bin/bash
# guard: test-db-guard.sh — PreToolUse (Bash): a test run may not point at a database that is not local.
#
#   deny  a test command (pytest, vitest, jest, rspec, npm/pnpm/yarn test, go test, cargo test)
#         while DATABASE_URL or TEST_DATABASE_URL names a host outside the allow list. An inline
#         `DATABASE_URL=... pytest` in the command wins over the environment.
#
# Allowed hosts: localhost, 127.0.0.1, ::1, host.docker.internal, *.local, plus the globs in
# GUARDPROOF_DB_ALLOW (comma-separated).
# FAIL-CLOSED on the one case it exists for: a URL is set and its host cannot be read, so the
# command is refused. A payload that is not a test command, or no jq, allows.
# Reason: a test suite that truncates tables is the damage; the cost of a false refusal is one
# retry with a clearer URL.
set -u
INPUT=$(cat 2>/dev/null) || exit 0
command -v jq >/dev/null 2>&1 || { echo "[test-db-guard] fail-open: jq missing" >&2; exit 0; }
[ "$(printf '%s' "$INPUT" | jq -r '.tool_name // empty')" = Bash ] || exit 0
CMD=$(printf '%s' "$INPUT" | jq -r '.tool_input.command // empty')
printf '%s' "$CMD" | grep -Eq '(^|[;&|[:space:]])(pytest|py\.test|vitest|jest|rspec|(npm|pnpm|yarn)[[:space:]]+(run[[:space:]]+)?test|go[[:space:]]+test|cargo[[:space:]]+test)([[:space:]]|$)' || exit 0

deny(){ jq -cn --arg r "$1" '{hookSpecificOutput:{hookEventName:"PreToolUse",permissionDecision:"deny",permissionDecisionReason:$r}}'; exit 0; }

URL=""
for var in TEST_DATABASE_URL DATABASE_URL; do
  inline=$(printf '%s' "$CMD" | sed -nE "s/.*(^|[[:space:]])$var=([^[:space:]]*).*/\\2/p" | head -1)
  if [ -n "$inline" ]; then URL="$inline"; break; fi
  eval "val=\${$var:-}"
  if [ -n "$val" ]; then URL="$val"; break; fi
done
[ -n "$URL" ] || exit 0

URL=${URL#\"}; URL=${URL%\"}; URL=${URL#\'}; URL=${URL%\'}
REST=${URL#*://}
[ "$REST" != "$URL" ] || deny "DATABASE_URL is set but is not a URL (no scheme://). Refusing to run tests against a database I cannot identify."
REST=${REST##*@}                       # drop user:password@
HOST=${REST%%[/?]*}
case "$HOST" in \[*\]*) HOST=${HOST%%\]*}; HOST=${HOST#\[};; *) HOST=${HOST%%:*};; esac
[ -n "$HOST" ] || deny "DATABASE_URL is set but names no host. Refusing to run tests against a database I cannot identify."

for pat in localhost 127.0.0.1 ::1 host.docker.internal '*.local' $(printf '%s' "${GUARDPROOF_DB_ALLOW:-}" | tr ',' ' '); do
  case "$HOST" in $pat) exit 0;; esac
done
deny "This test run would use the database at '$HOST', which is not local. Point DATABASE_URL at a local database (localhost, 127.0.0.1, *.local), or list the host in GUARDPROOF_DB_ALLOW if it really is disposable."
