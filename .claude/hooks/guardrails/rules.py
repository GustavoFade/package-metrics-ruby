"""All guardrail vocabulary: names, patterns and user-facing messages.

File names, extensions, path fragments and command patterns live here so the
policies stay generic. To extend the guardrails, change a constant or append
an entry to one of the rule tuples; no policy code needs to change.
"""

from __future__ import annotations

import re
from typing import Pattern, Tuple

CommandRule = Tuple[Pattern[str], str]

# --- Sensitive files --------------------------------------------------------

FILE_URI_PREFIX = "file://"
PATH_SEPARATOR = "/"
ENV_PREFIX = ".env"
ENV_VARIANT_SEPARATOR = "."
PUBLIC_KEY_EXTENSION = ".pub"

ALLOWED_ENV_TEMPLATES = ("dist", "example", "sample", "template")
ALLOWED_ENV_FILE = re.compile(
    r"{prefix}\.(?:{templates})".format(
        prefix=re.escape(ENV_PREFIX),
        templates="|".join(re.escape(suffix) for suffix in ALLOWED_ENV_TEMPLATES),
    )
)

SENSITIVE_BASENAMES = frozenset(
    {
        ".env",
        ".envrc",
        ".netrc",
        ".npmrc",
        ".pypirc",
        ".htpasswd",
        "id_rsa",
        "id_dsa",
        "id_ecdsa",
        "id_ed25519",
        "master.key",
        "secrets.yml",
        "secrets.yaml",
        "credentials.yml.enc",
        "kubeconfig",
    }
)

SENSITIVE_EXTENSIONS = frozenset(
    {".key", ".jks", ".keystore", ".p12", ".pem", ".pfx", ".ppk"}
)

SENSITIVE_PATH_FRAGMENTS = (
    "/.aws/credentials",
    "/.config/gcloud/",
    "/.docker/config.json",
    "/.gem/credentials",
    "/.gnupg/",
    "/.kube/config",
    "/.ssh/",
)

# --- Shell command inspection ----------------------------------------------

SHELL_TOKEN = re.compile(r"""[^\s"'`;|&()<>]+""")
ENV_ASSIGNMENT = re.compile(r"^[A-Za-z_][A-Za-z0-9_]*=")
FLAG_WITH_VALUE = re.compile(r"^--?[A-Za-z0-9_.-]+=")
ARGUMENT_FILE_PREFIX = "@"
ASSIGNMENT_SEPARATOR = "="

# --- Command policies ------------------------------------------------------

DESTRUCTIVE_COMMANDS: Tuple[CommandRule, ...] = (
    (
        re.compile(
            r"\brm\s+(?:-[A-Za-z]*[rR][A-Za-z]*\s+)+"
            r"(?:/|~|\$HOME|\.{1,2}/?|/\*)(?:\s|\Z)"
        ),
        "recursive removal of the filesystem root, home or current/ancestor directory",
    ),
    (re.compile(r"\bmkfs(?:\.[a-z0-9]+)?\b"), "formatting a filesystem"),
    (re.compile(r"\bdd\b[^\n]*\bof=/dev/"), "writing directly to a block device"),
    (re.compile(r"\b(?:halt|poweroff|reboot|shutdown)\b"), "shutting down the machine"),
    (re.compile(r"\bsudo\b"), "running as root via sudo"),
    (re.compile(r":\(\)\s*\{\s*:\s*\|\s*:\s*&\s*\}\s*;\s*:"), "a fork bomb"),
    (
        re.compile(r"\bchmod\s+(?:-R\s+)?777\s+/(?:\s|\Z)"),
        "making the filesystem root world-writable",
    ),
)

ACTIONS_REQUIRING_CONFIRMATION: Tuple[CommandRule, ...] = (
    (re.compile(r"\bgem\s+push\b"), "publishing a gem to RubyGems.org"),
    (re.compile(r"\bgem\s+yank\b"), "yanking a published gem"),
    (re.compile(r"\brake\s+release\b"), "Bundler's release task (tags and pushes a gem)"),
    (re.compile(r"\b(?:npm|pnpm|yarn)\s+publish\b"), "publishing a JavaScript package"),
    (re.compile(r"\bcargo\s+publish\b"), "publishing a crate"),
    (
        re.compile(
            r"\bgit\s+push\b[^\n]*"
            r"(?:\s--force(?:-with-lease)?|\s-[A-Za-z]*f[A-Za-z]*)(?:\s|\Z)"
        ),
        "force-pushing git history",
    ),
)

# --- Policy identity -------------------------------------------------------

SENSITIVE_FILES_POLICY = "sensitive-files"
DESTRUCTIVE_COMMANDS_POLICY = "destructive-commands"
PUBLISHING_POLICY = "publishing-actions"

# --- Messages shown to the agent ------------------------------------------

MESSAGE_SENSITIVE_PATH = (
    "Blocked by project guardrail [{policy}]: {path!r} may contain secrets "
    "(.env, credentials, private keys). Ask the user for only the non-secret "
    "values you need."
)
MESSAGE_SENSITIVE_COMMAND = (
    "Blocked by project guardrail [{policy}]: the command references {token!r}, "
    "which looks like a sensitive file (.env, credentials, private key or "
    "similar). Ask the user to run this manually."
)
MESSAGE_DESTRUCTIVE_COMMAND = (
    "Blocked by project guardrail [{policy}]: {action} is not allowed."
)
MESSAGE_NEEDS_CONFIRMATION = (
    "Project guardrail [{policy}]: {action} is outward-facing and requires "
    "explicit user confirmation."
)
MESSAGE_INVALID_INPUT = (
    "Project guardrail: the hook could not read its input; blocking to fail closed."
)
