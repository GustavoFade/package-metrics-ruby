# Message Craft and Tooling

Reference for the `committing-changes` skill.

## Contents

- [Chris Beams' seven rules](#chris-beams-seven-rules)
- [Imperative mood](#imperative-mood)
- [Writing the body](#writing-the-body)
- [Examples by scenario](#examples-by-scenario)
- [Built-in Git workflow](#built-in-git-workflow)
- [Linting commit messages](#linting-commit-messages)
- [Reviewing commits](#reviewing-commits)

## Chris Beams' seven rules

Adapted to Conventional Commits, where the header starts with `type(scope):`.

1. **Separate subject and body with a blank line.** Git tooling relies on it.
2. **Limit the subject to 50 characters.** Project adaptation: description ≤ 50
   when practical; complete header ≤ 72 (hard).
3. **Capitalize the subject line.** Project adaptation: the type/scope are
   lowercase by convention; keep the description lowercase too (matching
   commitlint's default `subject-case`). Capitalize proper nouns only.
4. **Do not end the subject with a period.**
5. **Use the imperative mood in the subject.**
6. **Wrap the body at 72 characters.**
7. **Use the body to explain what and why, not how.**

Chris Beams: "A diff will tell you what changed, but only the commit message can
properly tell you why."

## Imperative mood

Write the description as a command that completes the sentence:

> If applied, this commit will **\_\_\_\_\_\_**.

| Bad | Good |
| --- | --- |
| `added parser support` | `add parser support` |
| `fixes the zero division` | `fix zero division in instability` |
| `updating docs` | `update the configuration example` |
| `refactored graph` | `refactor graph traversal` |
| `removes dead code` | `remove dead code from the parser` |

Git's own messages use the imperative (`Merge branch …`, `Revert "…"`), so the
history reads consistently.

## Writing the body

Answer:

- What was the previous behavior or problem?
- Why is it changing (requirement, bug, constitution principle, benchmark)?
- What trade-off or alternative was rejected?
- Is there a migration step or a linked issue?

Do not narrate the implementation line by line; the diff does that.

Example:

```text
fix(parser): ignore constants from external gems

Namespace resolution treated every constant as internal, so references to
external gems inflated Ce and distorted instability. The graph now keeps only
constants that resolve to in-scope packages; unresolved constants are discarded.

Rejected alternative: filtering at metric-calculation time, which would have
left the graph semantically wrong for other consumers.

Refs: #42
```

## Examples by scenario

| Scenario | Message |
| --- | --- |
| New metric | `feat(metrics): calculate abstraction per package` |
| Bug in counting | `fix(graph): count distinct dependent packages only` |
| Extract class | `refactor(report): extract html renderer from the cli` |
| Faster parse | `perf(parser): memoize namespace resolution per analysis` |
| New spec | `test(metrics): cover zero-coupling instability` |
| Docs only | `docs(readme): document the distance threshold flag` |
| Formatting only | `style: normalize calculator indentation` |
| Add dependency | `build(deps): add prism runtime dependency` |
| Pipeline | `ci: add rubocop to the docker quality gate` |
| Release prep | `chore(release): bump version to 0.2.0` |
| Breaking CLI | `feat(cli)!: require an explicit output format` |
| Revert | `revert: remove the legacy report flag` |

## Built-in Git workflow

```sh
git add -p                          # stage one logical change
git diff --staged                   # verify exactly what will be committed
git commit                          # open the editor and write the message
git log --oneline -n 10             # review before pushing

git commit --fixup=<sha>            # follow-up fix for an earlier commit
git rebase -i --autosquash <base>   # fold fixups into place (local only)

git commit --amend                  # fix the last commit (local only)
git show --stat HEAD                # inspect what the commit contains
```

Guidelines:

- Commit messages are **English**; product documentation may be Portuguese.
- Keep the subject in the imperative and the body focused on why.
- Never amend or rebase shared history.
- Before pushing, ensure each commit builds and the suite is green.

## Linting commit messages

### commitlint (Node)

Standard enforcement for Conventional Commits:

```sh
npm install -D @commitlint/cli @commitlint/config-conventional
```

```js
// commitlint.config.js
export default {
  extends: ["@commitlint/config-conventional"],
  rules: {
    "header-max-length": [2, "always", 72],
    "body-max-line-length": [2, "always", 72],
    "subject-full-stop": [2, "never", "."],
    "type-enum": [
      2,
      "always",
      ["build", "chore", "ci", "docs", "feat", "fix", "perf", "refactor", "revert", "style", "test"],
    ],
    "scope-enum": [2, "always", ["cli", "parser", "graph", "metrics", "report", "config", "hooks", "deps", "spec"]],
  },
};
```

Hook with Husky:

```sh
npx husky init
echo 'npx --no -- commitlint --edit "$1"' > .husky/commit-msg
```

Default `@commitlint/config-conventional` behavior worth knowing:

- `type-enum` allows `build`, `chore`, `ci`, `docs`, `feat`, `fix`, `perf`,
  `refactor`, `revert`, `style`, `test`.
- `header-max-length` is 72.
- `subject-full-stop` forbids a trailing `.`.
- `subject-case` defaults to `never` for sentence/start/Pascal/upper case,
  which is why the project keeps the description lowercase.

Adding Node tooling to a Ruby gem is optional; adopt it only with team
agreement, or run it in CI.

### Alternatives

- **gitlint** (Python) with its conventional-commits rules.
- **A `commit-msg` hook in shell/Ruby** for a dependency-free check:

```sh
#!/bin/sh
# .git/hooks/commit-msg
subject=$(head -n 1 "$1")
pattern='^(feat|fix|docs|style|refactor|perf|test|build|ci|chore|revert)(\([a-z0-9-]+\))?!?: [a-z].{0,66}$'
printf '%s\n' "$subject" | grep -Eq "$pattern" || {
  echo "Invalid commit message. Expected: <type>(<scope>): <imperative description>" >&2
  exit 1
}
```

Hooks can be bypassed with `--no-verify`; do not bypass them without a reason,
and prefer CI enforcement for shared branches.

## Reviewing commits

```
Commit Review Progress:
- [ ] One logical change; no unrelated hunks
- [ ] Type matches the change; scope exists and is allowed
- [ ] Imperative, lowercase, no period; header ≤ 72
- [ ] Body explains why; lines ≤ 72; blank line after the header
- [ ] Breaking change marked with `!` and/or `BREAKING CHANGE:`
- [ ] Footers valid (Refs/Closes/Co-Authored-By)
- [ ] Message in English
- [ ] Tests and RuboCop green at that commit
- [ ] No secrets or generated files
```
