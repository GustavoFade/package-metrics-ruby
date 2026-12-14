"""Requires explicit confirmation for outward-facing actions."""

from __future__ import annotations

from typing import Optional, Sequence

from guardrails import rules
from guardrails.decisions import Decision, PermissionDecision
from guardrails.invocation import ToolInvocation


class PublishingCommandPolicy:
    """Publishes, yanks and force-pushes must be confirmed by the user."""

    name = rules.PUBLISHING_POLICY

    def __init__(
        self,
        command_rules: Sequence[
            rules.CommandRule
        ] = rules.ACTIONS_REQUIRING_CONFIRMATION,
    ) -> None:
        self._command_rules = tuple(command_rules)

    def evaluate(self, invocation: ToolInvocation) -> Optional[Decision]:
        if not invocation.is_shell_command:
            return None

        for pattern, action in self._command_rules:
            if pattern.search(invocation.command):
                return Decision(
                    PermissionDecision.ASK,
                    rules.MESSAGE_NEEDS_CONFIRMATION.format(
                        policy=self.name, action=action
                    ),
                )
        return None
