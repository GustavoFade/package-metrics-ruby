"""Denies commands that can damage the host or the filesystem."""

from __future__ import annotations

from typing import Optional, Sequence

from guardrails import rules
from guardrails.decisions import Decision, PermissionDecision
from guardrails.invocation import ToolInvocation


class DestructiveCommandPolicy:
    """Matches shell commands against the destructive-command rule set."""

    name = rules.DESTRUCTIVE_COMMANDS_POLICY

    def __init__(
        self, command_rules: Sequence[rules.CommandRule] = rules.DESTRUCTIVE_COMMANDS
    ) -> None:
        self._command_rules = tuple(command_rules)

    def evaluate(self, invocation: ToolInvocation) -> Optional[Decision]:
        if not invocation.is_shell_command:
            return None

        for pattern, action in self._command_rules:
            if pattern.search(invocation.command):
                return Decision(
                    PermissionDecision.DENY,
                    rules.MESSAGE_DESTRUCTIVE_COMMAND.format(
                        policy=self.name, action=action
                    ),
                )
        return None
