# guardproof

A pattern for Claude Code guards you can trust, with two worked examples and the script that proves
every guard has a test.

A guard is a hook that refuses a tool call. An instruction in a CLAUDE.md can be ignored; a refused
call cannot. The harder problem is trust: a deny gate that has quietly stopped denying is worse than
no gate, because the habit of trusting it survives. The pattern has three parts:

1. **Declare how it fails.** Each guard opens with `FAIL-OPEN` or `FAIL-CLOSED` and the reason.
2. **Name the way out.** Every refusal says what to do instead.
3. **Prove it from the guard's side.** `scripts/guard-coverage.sh` fails the build if any guard has no suite.

## The proof harness

`scripts/guard-coverage.sh` finds every script that declares itself a gate with a `# guard:` line in
its first ten lines and fails unless it has a suite in `hooks/tests/` or `scripts/tests/`, or a line
in `hooks/tests/.untested` giving a reason. It walks from the guard to the suite, because a test
runner that globs suites cannot see a guard that has none. The harness is itself a guard, with its
own suite.

```
bash scripts/guard-coverage.sh --list     # every gate and the suite that proves it
bash scripts/guard-coverage.sh            # exit 1 if any gate is unproved
```

## Two worked examples

| Guard | Refuses | Fails |
|---|---|---|
| `hooks/test-db-guard.sh` | A test run (`pytest`, `vitest`, `npm test`, `go test`, ...) whose `DATABASE_URL` names a host that is not local, because a test suite truncates what it touches | closed when a URL is set and unreadable |
| `hooks/protected-branch-guard.sh` | Edits on the default branch (read from `origin/HEAD`, not hardcoded); a pull-request merge by the agent | open |

43 checks across three suites: `bash hooks/tests/<name>.test.sh`, each runs alone and offline.

## Install

Needs bash, git and jq.

1. Copy `hooks/` into `~/.claude/hooks/`.
2. Merge `settings.example.json` into `~/.claude/settings.json`.
3. Check it: `bash scripts/guard-coverage.sh` prints `untested: 0`.

Escape hatches are explicit and say so on stderr: `GUARDPROOF_OFF=1`, `GUARDPROOF_DB_ALLOW`.

## Limits

These are seatbelts, not a sandbox. Detection reads the command text, so a determined shell
construction (a command assembled in variables, an encoded string, a script that does the merge)
gets past it. `DESIGN.md` says where and why.

MIT, see [LICENSE](LICENSE). Design notes: [DESIGN.md](DESIGN.md).
