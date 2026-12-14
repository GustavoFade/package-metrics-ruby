"""Default policy composition (the guardrail's wiring root)."""

from __future__ import annotations

from typing import Tuple

from guardrails.policies.base import Policy
from guardrails.policies.destructive_commands import DestructiveCommandPolicy
from guardrails.policies.publishing import PublishingCommandPolicy
from guardrails.policies.sensitive_files import SensitiveFilesPolicy


def default_policies() -> Tuple[Policy, ...]:
    """Order matters: hard denials first, confirmation prompts last."""
    return (
        DestructiveCommandPolicy(),
        SensitiveFilesPolicy(),
        PublishingCommandPolicy(),
    )
