"""Deny the commands that publish, release or spend: the owner's red lines.

Publishing a package with npm or pnpm, creating a GitHub release, pushing
tags, `terraform apply` and `pulumi up` cannot be taken back once they run,
and an unattended run has no one to ask. Each is matched as whole words in
the command text, like the other guards, so `npm run build`, `terraform
plan` and `pulumi preview` pass. Deleting data, sessions or bots and
spending money are left to the house rule in rules/decisions.md: a delete
word next to `session` would deny `rm tests/session_test.py`. The guard
denies rather than asks and runs in a cloud session too.
"""

from guards import Deny

NAME = "red-lines"


def red_line(context):
    """The red line the command crosses, or None."""
    if context.has("npm", "publish") or context.has("pnpm", "publish"):
        return "publishing a package"
    if context.runs("gh", "release", "create"):
        return "creating a GitHub release"
    if any(piece.flag(r"--tags|--follow-tags") or "refs/tags/" in piece.text for piece in context.running("git", "push")):
        return "pushing tags"
    if context.has("terraform", "apply"):
        return "terraform apply"
    if context.has("pulumi", "up"):
        return "pulumi up"
    return None


def check(context):
    line = red_line(context)
    if line is None:
        return None
    return Deny("Blocked: %s is a red line and needs a go-ahead from the owner that names it." % line,
                "Stop and ask the owner; they run it themselves once agreed.")
