"""Normalized, tool-agnostic view of a Claude Code tool call."""

from __future__ import annotations

from collections.abc import Mapping
from dataclasses import dataclass
from typing import Any, Tuple

BASH_TOOL_NAME = "Bash"
COMMAND_INPUT_KEY = "command"
PATH_INPUT_KEYS = ("file_path", "path", "notebook_path")


@dataclass(frozen=True)
class ToolInvocation:
    """The tool name and the payload fields the guardrails care about.

    Policies depend on these properties instead of knowing each tool's own
    request schema (Read uses ``file_path``, Grep uses ``path``, and so on).
    """

    tool_name: str
    tool_input: Mapping[str, Any]

    @classmethod
    def from_payload(cls, payload: Mapping[str, Any]) -> "ToolInvocation":
        tool_name = payload.get("tool_name")
        tool_input = payload.get("tool_input")
        return cls(
            tool_name=tool_name if isinstance(tool_name, str) else "",
            tool_input=tool_input if isinstance(tool_input, Mapping) else {},
        )

    @property
    def is_shell_command(self) -> bool:
        return self.tool_name == BASH_TOOL_NAME

    @property
    def command(self) -> str:
        value = self.tool_input.get(COMMAND_INPUT_KEY, "")
        return value if isinstance(value, str) else ""

    @property
    def paths(self) -> Tuple[str, ...]:
        values = (self.tool_input.get(key) for key in PATH_INPUT_KEYS)
        return tuple(value for value in values if isinstance(value, str) and value)
