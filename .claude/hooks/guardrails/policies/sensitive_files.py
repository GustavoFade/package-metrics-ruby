"""Denies access to files that commonly hold secrets."""

from __future__ import annotations

from typing import Optional, Tuple

from guardrails import rules
from guardrails.decisions import Decision, PermissionDecision
from guardrails.detection import is_sensitive_path, is_sensitive_token
from guardrails.invocation import ToolInvocation


class SensitiveFilesPolicy:
    """Blocks file tools on secret files and shell commands that mention them."""

    name = rules.SENSITIVE_FILES_POLICY

    def evaluate(self, invocation: ToolInvocation) -> Optional[Decision]:
        if invocation.is_shell_command:
            return self._evaluate_command(invocation.command)
        return self._evaluate_paths(invocation.paths)

    def _evaluate_command(self, command: str) -> Optional[Decision]:
        for token in rules.SHELL_TOKEN.findall(command):
            if is_sensitive_token(token):
                return Decision(
                    PermissionDecision.DENY,
                    rules.MESSAGE_SENSITIVE_COMMAND.format(
                        policy=self.name, token=token
                    ),
                )
        return None

    def _evaluate_paths(self, paths: Tuple[str, ...]) -> Optional[Decision]:
        for path in paths:
            if is_sensitive_path(path):
                return Decision(
                    PermissionDecision.DENY,
                    rules.MESSAGE_SENSITIVE_PATH.format(policy=self.name, path=path),
                )
        return None
