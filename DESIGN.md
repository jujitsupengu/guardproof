# Design notes

## 1. A guard declares how it fails

A hook that errors must either allow the call or refuse it. Leaving that to chance means the first
bug decides. Each guard opens with `FAIL-OPEN` or `FAIL-CLOSED` and a reason.

- `protected-branch-guard` fails open. It runs before every edit; if it broke and refused, the
  session would be unusable and the guard would be removed. A removed guard guards nothing.
- `edit-scope-guard` fails closed. It exists to stop writes outside the project, so "I could not
  resolve the path" must not read as "fine". A false refusal costs one retry with a plainer path.
- `test-db-guard` fails closed on exactly one case: a URL is set and its host cannot be read.
  Everything unrelated to a test run allows.

## 2. Derive, do not hardcode

The default branch comes from the clone (`origin/HEAD`). The guard names no repo, org or branch, so
the same file works in every checkout. When nothing can be derived it falls back to `main` and
`master` and does not guess further.

## 3. A refusal names the way out

"Denied" teaches nothing. Every refusal says the next command or the setting that changes the
outcome (`git switch -c`, `GUARDPROOF_DB_ALLOW`). The agent that reads it can recover without a human.

## 4. Prove the guard from the guard's side

A suite per guard is not enough: a guard added without a suite is invisible to a runner that globs
suites. `guard-coverage.sh` starts from the `# guard:` line and demands the suite. An excuse needs
a written reason, and an excuse with no reason does not count.

## 5. Test the refusal, not only the allow

The cases that matter are the near-misses: a user named `localhost` in front of a remote host, a
sibling folder sharing the project's name as a prefix, a symlink inside the project that points
outside, a new file in a folder that does not exist yet.

A lived example from building this repo: the first `test-db-guard` silently allowed everything on
macOS, because BSD `sed` has no `\|` alternation and the inline-URL extraction returned nothing.
The deny cases failed; an allow-only suite would have passed. Extended regular expressions (`sed -E`)
fixed it.

## 6. Honest limits

Command-text matching is evadable: a command assembled in variables at run time, an encoded string, or a script
that performs the merge all pass `protected-branch-guard`. Closing that needs parsing the command the way
the shell does, which this repository does not attempt. The guards are for the common mistake, not the
adversary, and the README says so.

## Not in this repository

The author runs further guards that are not published here (done-contracts before pipeline code,
plan structure, a local CI gate, and the ledger of past failures that justifies each rule).
