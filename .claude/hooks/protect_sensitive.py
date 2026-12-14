#!/usr/bin/env python3
"""Claude Code PreToolUse guardrail entrypoint.

Denies access to secret-bearing files, denies system-destructive commands and
asks for confirmation before publishing or force-pushing. The implementation
lives in ``guardrails/``; this entrypoint stays thin so policies can be tested
in isolation (see ``tests/test_guardrails.py``).
"""

from guardrails.cli import main

if __name__ == "__main__":
    main()
