# Atomic Commits

Reference for the `committing-changes` skill.

## Contents

- [Definition](#definition)
- [Granularity](#granularity)
- [What belongs in one commit](#what-belongs-in-one-commit)
- [What never belongs in a commit](#what-never-belongs-in-a-commit)
- [Splitting a mixed working tree](#splitting-a-mixed-working-tree)
- [Keeping every commit green](#keeping-every-commit-green)
- [Cleaning local history](#cleaning-local-history)
- [Pre-commit checklist](#pre-commit-checklist)

## Definition

An atomic commit is **one coherent, self-contained logical change**. It is not
"one file" or "one line": a feature may touch several files, and a one-line
change may still mix two unrelated fixes.

A commit is atomic when:

- it has a single reason to exist;
- the repository builds and the relevant tests pass at that commit;
- it can be reviewed without understanding unrelated changes;
- it can be reverted without undoing unrelated work;
- `git bisect` can blame it for exactly one behavior.

## Granularity

- Commit the **smallest complete increment**, not microscopic fragments. A
  refactor split into ten commits that each break the build is not atomic.
- Commit often locally; shape the history before sharing it.
- Do not push WIP commits to a shared branch. If you need a checkpoint, use a
  private branch and squash/fixup before opening the PR.
- If writing a concise summary is impossible, the commit is probably too large.

## What belongs in one commit

| Change | Same commit? |
| --- | --- |
| Production code + its tests | Yes — behavior and proof of behavior |
| Production code + README update for that behavior | Usually yes (the PR must include both) |
| New feature + unrelated bug fix | No — split |
| Refactor + behavior change | No — refactor first, then feature/fix |
| Formatting + logic | No — `style:` separately |
| Dependency bump + code using the new version | No — `build(deps):` then `feat:`/`fix:` |
| Spec + implementation that makes it pass | Yes, once green (see below) |
| Generated files, lockfile churn for one dependency | Yes, with the dependency change |

## What never belongs in a commit

- `.env`, credentials, private keys, tokens, `config/master.key`;
- generated output (`pkg/`, `tmp/`, coverage, build artifacts);
- `vendor/bundle` unless the project intentionally vendors;
- editor/OS files (`.DS_Store`, `.idea/`, `.vscode/` unless team-shared);
- large binaries, dumps and logs;
- debug leftovers (`binding.pry`, `puts`, commented-out code);
- unrelated formatting caused by an editor or linter.

Check `.gitignore` before adding a new kind of artifact. The project hooks also
deny reading or staging secret files.

## Splitting a mixed working tree

### Stage hunks interactively

```sh
git add -p                      # select hunks for this commit
git diff --staged               # review exactly what will be committed
git commit
git add -p                      # next logical change
```

Useful variants:

```sh
git add -N <file>               # intent-to-add, then use -p
git restore --staged <file>     # unstage everything from a file
git reset -p                    # unstage selected hunks
git stash push -p -m "other change"  # park unrelated hunks
```

### Commit only selected paths

```sh
git commit -- path/to/file1 path/to/file2
```

This commits the working-tree contents of those paths, ignoring what is staged
for other files. Review the result with `git show`; prefer `git add -p` when
you need hunk-level control.

### Split by intent, then verify

Example: a working tree containing a new metric, its spec, a README paragraph and
an unrelated formatting change becomes four commits:

```text
test(metrics): cover distance from the main sequence
feat(metrics): calculate distance from the main sequence
docs(readme): document the distance metric
style(metrics): normalize calculator formatting
```

## Keeping every commit green

The project follows Red-Green-Refactor: write the failing spec first. But a
commit that contains **only** the failing spec is red, and shared history must
stay green.

Options:

1. Write the spec, watch it fail, implement, and commit spec + implementation
   together once green. (Preferred.)
2. Keep the red spec uncommitted while iterating; commit only when green.
3. If you must checkpoint, commit locally and use `git commit --fixup` /
   autosquash so the red state never reaches the shared branch.

Before each commit: run the focused specs; run the full suite when the change
crosses layers or touches shared code. Run RuboCop when configured.

## Cleaning local history

Only rewrite commits that have **not** been pushed to a shared branch.

```sh
git commit --amend                     # fix the last commit (message or content)
git commit --fixup=<sha>               # mark a follow-up fix
git rebase -i --autosquash <base>      # fold fixups into their targets
git rebase -i HEAD~3                   # reorder/squash/reword local commits
```

Rules:

- Never `--amend` or `rebase` a commit others may have based work on.
- Never force-push a shared branch; if force-with-lease is truly needed, get
  explicit confirmation.
- Prefer adding a new commit over rewriting history once the branch is shared.

## Pre-commit checklist

```
Atomic Commit Progress:
- [ ] `git status` shows only intended files
- [ ] `git diff --staged` matches one logical change
- [ ] No secrets, generated artifacts or debug leftovers
- [ ] Focused specs pass; full suite if the change is risky
- [ ] RuboCop clean (when configured)
- [ ] Header is type(scope): imperative, lowercase, ≤ 72 chars, no period
- [ ] Body explains why; blank line after the header
- [ ] Breaking change marked with `!` and/or `BREAKING CHANGE:`
- [ ] Footers (Refs, attribution) included when applicable
```
