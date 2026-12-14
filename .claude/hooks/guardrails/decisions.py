"""Domain objects describing what the guardrail decided and why."""

from __future__ import annotations

from dataclasses import dataclass
from enum import Enum


class PermissionDecision(str, Enum):
    """Decision values accepted by Claude Code's PreToolUse hook output."""

    DENY = "deny"
    ASK = "ask"
    ALLOW = "allow"


@dataclass(frozen=True)
class Decision:
    """A single guardrail verdict plus the message shown to the agent."""

    permission: PermissionDecision
    reason: str
