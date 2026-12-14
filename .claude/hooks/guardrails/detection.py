"""Pure predicates that recognize sensitive paths and shell tokens."""

from __future__ import annotations

import os

from guardrails import rules


def normalize_path(raw: str) -> str:
    """Normalize separators and strip a ``file://`` prefix."""
    path = (raw or "").replace("\\", rules.PATH_SEPARATOR)
    if path.startswith(rules.FILE_URI_PREFIX):
        path = path[len(rules.FILE_URI_PREFIX):]
    return path


def _basename(path: str) -> str:
    return path.rsplit(rules.PATH_SEPARATOR, 1)[-1]


def is_sensitive_path(raw: str) -> bool:
    """True when the path can expose secrets.

    Public templates (``.env.example`` and friends) and public keys
    (``*.pub``) are explicitly safe; every other ``.env`` variant is not.
    """
    path = normalize_path(raw)
    if not path:
        return False

    basename = _basename(path)
    if rules.ALLOWED_ENV_FILE.fullmatch(basename):
        return False
    if basename.lower().endswith(rules.PUBLIC_KEY_EXTENSION):
        return False
    if basename == rules.ENV_PREFIX:
        return True
    if basename.startswith(rules.ENV_PREFIX + rules.ENV_VARIANT_SEPARATOR):
        return True
    if basename in rules.SENSITIVE_BASENAMES:
        return True
    if os.path.splitext(basename)[1].lower() in rules.SENSITIVE_EXTENSIONS:
        return True

    return any(fragment in path for fragment in rules.SENSITIVE_PATH_FRAGMENTS)


def is_sensitive_token(token: str) -> bool:
    """True when a shell token refers to a sensitive file.

    Handles argument files (``@.env``), flags with values
    (``--env-file=.env``) and assignments (``SECRETS=.env``).
    """
    candidate = token
    if candidate.startswith(rules.ARGUMENT_FILE_PREFIX):
        candidate = candidate[len(rules.ARGUMENT_FILE_PREFIX):]
    candidate = rules.FLAG_WITH_VALUE.sub("", candidate, count=1)
    if rules.ENV_ASSIGNMENT.match(candidate):
        candidate = candidate.split(rules.ASSIGNMENT_SEPARATOR, 1)[1]
    return is_sensitive_path(candidate)
