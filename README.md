# guardproof

Three small guards for Claude Code, and the harness that proves every guard has a test.

A guard is a hook that refuses a tool call. An instruction in a CLAUDE.md can be ignored; a refused
call cannot. The harder problem is trust: a deny gate that has quietly stopped denying is worse than
no gate, because the habit of trusting it survives. So each guard here declares how it fails, and a
script fails the build if any guard has no suite.

## The guards

| Guard | Refuses | Fails |
|---|---|---|
| `hooks/protected-branch-guard.sh` | Edits on the default branch (read from `origin/HEAD`, not hardcoded); a pull-request merge by the agent | open |
| `hooks/test-db-guard.sh` | A test run (`pytest`, `vitest`, `npm test`, `go test`, ...) whose `DATABASE_URL` names a host that is not local | closed when a URL is set and unreadable |
| `hooks/edit-scope-guard.sh` | Edits that resolve outside the project after symlinks and `..`, and anything inside `.git` | closed |

Each guard's first lines say what it denies, which way it fails, and why that way. Each refusal says
what to do instead.

## The proof

`scripts/guard-coverage.sh` finds every script that declares itself a gate with a `# guard:` line in
its first ten lines and fails unless it has a suite in `hooks/tests/` or `scripts/tests/`, or a line
in `hooks/tests/.untested` giving a reason. It walks from the guard to the suite, because a test
runner that globs suites cannot see a guard that has none. The harness is itself a guard, with its
own suite.

```
bash scripts/guard-coverage.sh --list     # every gate and the suite that proves it
bash scripts/guard-coverage.sh            # exit 1 if any gate is unproved
```

60 checks across four suites: `bash hooks/tests/<name>.test.sh`, each runs alone and offline.

## Install

Needs bash, git and jq.

1. Copy `hooks/` into `~/.claude/hooks/`.
2. Merge `settings.example.json` into `~/.claude/settings.json`.
3. Check it: `bash scripts/guard-coverage.sh` prints `untested: 0`.

Escape hatches are explicit and say so on stderr: `GUARDPROOF_OFF=1`, `GUARDPROOF_DB_ALLOW`,
`GUARDPROOF_EXTRA_ROOTS`.

## Limits

These are seatbelts, not a sandbox. Detection reads the command text, so a determined shell
construction (a command assembled in variables, an encoded string, a script that does the merge) gets past it. `DESIGN.md` says where
and why.

MIT, see [LICENSE](LICENSE). Design notes: [DESIGN.md](DESIGN.md).
