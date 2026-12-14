"""Adapter between Claude Code's hook protocol and the guardrail domain."""

from __future__ import annotations

import json
import sys
from collections.abc import Mapping
from typing import Any, Optional, TextIO

from guardrails.decisions import Decision

HOOK_EVENT_NAME = "PreToolUse"
OUTPUT_KEY = "hookSpecificOutput"
EVENT_KEY = "hookEventName"
DECISION_KEY = "permissionDecision"
REASON_KEY = "permissionDecisionReason"
EXIT_SUCCESS = 0


class InvalidHookInput(ValueError):
    """Raised when stdin does not contain the expected hook payload."""


def read_payload(stream: TextIO) -> Mapping[str, Any]:
    """Read and validate the JSON object Claude Code sends on stdin."""
    try:
        payload = json.loads(stream.read())
    except (json.JSONDecodeError, TypeError) as error:
        raise InvalidHookInput("hook input is not valid JSON") from error
    if not isinstance(payload, dict):
        raise InvalidHookInput("hook input must be a JSON object")
    return payload


def emit(decision: Decision, stream: Optional[TextIO] = None) -> None:
    """Print the PreToolUse decision object expected by Claude Code."""
    stream = stream or sys.stdout
    output = {
        OUTPUT_KEY: {
            EVENT_KEY: HOOK_EVENT_NAME,
            DECISION_KEY: decision.permission.value,
            REASON_KEY: decision.reason,
        }
    }
    stream.write(json.dumps(output) + "\n")
    stream.flush()
