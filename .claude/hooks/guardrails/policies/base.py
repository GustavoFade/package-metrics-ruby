"""Policy contract shared by every guardrail concern."""

from __future__ import annotations

from typing import Optional, Protocol

from guardrails.decisions import Decision
from guardrails.invocation import ToolInvocation


class Policy(Protocol):
    """A single guardrail rule set.

    Returning ``None`` means "this policy does not apply"; the evaluator then
    asks the next policy. Returning a ``Decision`` ends the evaluation.
    """

    name: str

    def evaluate(self, invocation: ToolInvocation) -> Optional[Decision]:
        ...
