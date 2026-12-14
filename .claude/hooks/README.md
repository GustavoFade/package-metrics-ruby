# Project guardrails (Claude Code hooks)

`.claude/settings.json` installs a `PreToolUse` hook for
`Read|Edit|Write|NotebookEdit|Glob|Grep|Bash`. Every matching call runs
`protect_sensitive.py`, which reads the JSON payload from stdin and prints a
decision.

## Decisions

| Decision | Meaning |
| --- | --- |
| `deny` | The action is blocked: sensitive file or destructive command. |
| `ask` | The action requires explicit confirmation: publishing or force push. |
| silence (exit 0) | No decision; normal permission flow applies. |

Invalid input or hook failure blocks (`onFailure: "block"`): fail closed.

## Structure (SOLID)

| Module | Responsibility |
| --- | --- |
| `protect_sensitive.py` | Thin entrypoint; only delegates to `guardrails.cli`. |
| `guardrails/hook_io.py` | Claude Code protocol adapter (stdin/stdout JSON). |
| `guardrails/invocation.py` | `ToolInvocation`: normalized view of the call, without knowing each tool's schema. |
| `guardrails/detection.py` | Pure predicates: `is_sensitive_path`, `is_sensitive_token`. |
| `guardrails/rules.py` | **All** constants, regexes, and messages. No magic strings in policies. |
| `guardrails/policies/` | One class per concern: sensitive files, destructive commands, publishing. |
| `guardrails/policies/base.py` | `Policy` contract (Protocol). |
| `guardrails/evaluator.py` | Composes policies in order; first decision wins. |
| `guardrails/registry.py` | Wiring: injects the default policies. |
| `guardrails/cli.py` | Application flow: input → policies → output. |
| `tests/test_guardrails.py` | Unit tests with `unittest` (no external dependencies). |

The order in `registry.default_policies()` is intentional: hard denials first
(`destructive-commands`, `sensitive-files`) and confirmation last
(`publishing-actions`).

## How to extend

- New sensitive file/extension/path fragment → constant in `rules.py`
  (`SENSITIVE_BASENAMES`, `SENSITIVE_EXTENSIONS`, `SENSITIVE_PATH_FRAGMENTS`).
- New destructive command → `DESTRUCTIVE_COMMANDS` tuple.
- New action requiring confirmation → `ACTIONS_REQUIRING_CONFIRMATION` tuple.
- New policy category → implement `Policy` under `guardrails/policies/` and
  register it in `guardrails/registry.py`; `evaluator.py` does not change.

## Tests

```bash
python3 -m unittest discover -s .claude/hooks/tests -v
```

## Limits

This is a guardrail, not a sandbox: the agent can edit these files and obfuscated
paths can evade the analysis. For hard enforcement, use managed settings
(`allowManagedHooksOnly`). Environment variables containing secrets
(`echo $API_KEY`) are not inspected.
