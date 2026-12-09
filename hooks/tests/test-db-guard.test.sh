#!/bin/bash
# test-db-guard.test.sh — suite for hooks/test-db-guard.sh. Run: bash hooks/tests/test-db-guard.test.sh
set -u
HERE="$(cd "$(dirname "$0")" && pwd)"; GUARD="$HERE/../test-db-guard.sh"
SB=$(mktemp -d "${TMPDIR:-/tmp}/tdg.XXXXXX"); trap 'rm -rf "$SB"' EXIT
. "$HERE/lib.sh"
unset DATABASE_URL TEST_DATABASE_URL GUARDPROOF_DB_ALLOW
bash_call(){ payload Bash "$SB" command "$1" | "$GUARD" 2>"$SB/err"; }
with_env(){ env "$@"; }

ck "T1 pytest with an inline remote URL: denied"           'denied "$(bash_call "DATABASE_URL=postgres://u:p@db.prod.example.com:5432/app pytest -q")"'
ck "T2 the reason names the host"                          'bash_call "DATABASE_URL=postgres://u:p@db.prod.example.com/app pytest" | grep -q "db.prod.example.com"'
ck "T3 pytest with an inline local URL: allowed"           '[ -z "$(bash_call "DATABASE_URL=postgres://u:p@localhost:5432/app_test pytest")" ]'
ck "T4 127.0.0.1 and *.local: allowed"                     '[ -z "$(bash_call "DATABASE_URL=postgres://127.0.0.1/app pytest")" ] && [ -z "$(bash_call "DATABASE_URL=postgres://u@box.local/app pytest")" ]'
ck "T5 IPv6 loopback: allowed"                             '[ -z "$(bash_call "DATABASE_URL=postgres://[::1]:5432/app pytest")" ]'
ck "T6 a user named like a safe host does not fool it"     'denied "$(bash_call "DATABASE_URL=postgres://localhost:pw@db.example.com/app pytest")"'
ck "T7 npm test, go test, cargo test all count as tests"   '( for c in "npm test" "npm run test" "go test ./..." "cargo test" "vitest run"; do denied "$(bash_call "DATABASE_URL=postgres://h.example.com/a $c")" || exit 1; done )'
ck "T8 not a test command: allowed even with a remote URL" '[ -z "$(bash_call "DATABASE_URL=postgres://h.example.com/a psql -c select")" ]'
ck "T9 'pytest' inside another word is not a test run"     '[ -z "$(bash_call "DATABASE_URL=postgres://h.example.com/a echo mypytestfile")" ]'
ck "T10 TEST_DATABASE_URL from the environment: denied"    'denied "$(TEST_DATABASE_URL=postgres://h.example.com/a bash_call "pytest")"'
ck "T11 inline value wins over a remote environment URL"   '[ -z "$(DATABASE_URL=postgres://h.example.com/a bash_call "DATABASE_URL=postgres://localhost/a pytest")" ]'
ck "T12 no URL anywhere: allowed"                          '[ -z "$(bash_call "pytest")" ]'
ck "T13 a host on GUARDPROOF_DB_ALLOW: allowed"            '[ -z "$(GUARDPROOF_DB_ALLOW="*.disposable.dev" bash_call "DATABASE_URL=postgres://x.disposable.dev/a pytest")" ]'
ck "C1 fail-closed: a URL with no scheme is refused"       'denied "$(bash_call "DATABASE_URL=db.example.com/app pytest")"'
ck "C2 fail-closed: a URL with no host is refused"         'denied "$(bash_call "DATABASE_URL=postgres:///app pytest")"'
ck "F1 no jq: fail-open, says so"                          'payload Bash "$SB" command "DATABASE_URL=postgres://h.example.com/a pytest" | PATH="$(path_without jq)" "$GUARD" 2>"$SB/err" | grep -q . ; [ $? -ne 0 ] && grep -q "fail-open: jq missing" "$SB/err"'
finish
