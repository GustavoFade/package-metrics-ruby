"""Ordered composition of guardrail policies."""

from __future__ import annotations

from typing import Optional, Sequence

from guardrails.decisions import Decision
from guardrails.invocation import ToolInvocation
from guardrails.policies.base import Policy


class GuardrailEvaluator:
    """Evaluates policies in order and stops at the first decision.

    Depends only on the ``Policy`` contract, so new policies are added by
    composition (see ``guardrails.registry``) without changing this class.
    """

    def __init__(self, policies: Sequence[Policy]) -> None:
        self._policies = tuple(policies)

    def evaluate(self, invocation: ToolInvocation) -> Optional[Decision]:
        for policy in self._policies:
            decision = policy.evaluate(invocation)
            if decision is not None:
                return decision
        return None
