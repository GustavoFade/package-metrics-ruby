"""Application flow: hook input -> policies -> hook output."""

from __future__ import annotations

import sys
from typing import Optional, TextIO

from guardrails.decisions import Decision, PermissionDecision
from guardrails.evaluator import GuardrailEvaluator
from guardrails.hook_io import EXIT_SUCCESS, InvalidHookInput, emit, read_payload
from guardrails.invocation import ToolInvocation
from guardrails.registry import default_policies
from guardrails.rules import MESSAGE_INVALID_INPUT


def run(stdin: Optional[TextIO] = None, stdout: Optional[TextIO] = None) -> int:
    """Evaluate one hook call; silent output means "no decision"."""
    evaluator = GuardrailEvaluator(default_policies())
    try:
        payload = read_payload(stdin or sys.stdin)
        invocation = ToolInvocation.from_payload(payload)
    except InvalidHookInput:
        emit(
            Decision(PermissionDecision.DENY, MESSAGE_INVALID_INPUT),
            stdout or sys.stdout,
        )
        return EXIT_SUCCESS

    decision = evaluator.evaluate(invocation)
    if decision is not None:
        emit(decision, stdout or sys.stdout)
    return EXIT_SUCCESS


def main() -> None:
    raise SystemExit(run())
