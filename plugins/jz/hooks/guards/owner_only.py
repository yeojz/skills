"""Deny the actions that are the owner's alone and cannot be taken back.

Two kinds, both denied outright in every session, local or cloud, whatever
the go-ahead says, because an unattended run has no one to ask:

- Moving a default branch: a push to one, or merging a pull request. The
  default branch moves only when the owner merges a reviewed pull request
  on GitHub. A protected branch is main, master, develop or trunk, and
  whatever refs/remotes/origin/HEAD names. A push is denied when it names a
  protected branch, pushes every branch (--all, --branches, --mirror),
  picks its destination with --repo or a wildcard, or runs while a
  protected branch is checked out. A merge is `gh pr merge` in any form,
  `gh api` on a merge endpoint, or a GraphQL call carrying a merge
  mutation. Branch protection on GitHub is what holds; this is a guardrail
  against a mistake.
- The red lines: publishing a package with npm or pnpm, creating a GitHub
  release, pushing tags, `terraform apply` and `pulumi up`. Each is matched
  as whole words, so `npm run build`, `terraform plan` and `pulumi preview`
  pass. Deleting data, sessions or bots and spending money are left to the
  house rule in rules/decisions.md: a delete word next to `session` would
  deny `rm tests/session_test.py`.

A command the owner types with `!` does not pass through the hook. The
guard answers to its old names, protect-default-branches and red-lines, in
JZ_GUARDS and JZ_GUARDS_SKIP.
"""

import re

from guards import Deny

NAME = "owner-only"
ALIASES = ("protect-default-branches", "red-lines")

EVERY_BRANCH = r"--all|--branches|--mirror|--repo(?:=\S*)?|\S*\*\S*"
MERGE_ENDPOINT = re.compile(r"pulls/[^/\s]+/merge\b|/merges\b|\bmergePullRequest\b|\benablePullRequestAutoMerge\b|\bmergeBranch\b")
ADVICE = "Push the work to its own branch and open a pull request; the owner merges it."


def default_branch(context):
    """A Deny when the command moves a default branch, or None."""
    if context.runs("gh", "pr", "merge"):
        return Deny("Blocked: gh pr merge lands a pull request on the default branch, and merging is the owner's click on GitHub; "
                    "to disarm auto-merge, the owner runs gh pr merge --disable-auto themselves.", ADVICE)
    if context.runs("gh", "api") and MERGE_ENDPOINT.search(context.text):
        return Deny("Blocked: this gh api call merges a pull request or a branch, and merging is the owner's click on GitHub.", ADVICE)
    pushes = [piece for piece in context.running("git", "push") if not piece.flag(r"--dry-run|-n")]
    if not pushes:
        return None
    protected = context.protected_branches()
    named = sorted(name for name in protected
                   if any(piece.has(name) or piece.has("origin/" + name) for piece in pushes))
    if named:
        return Deny("Blocked: this push names %s, and the default branch moves only through a merged pull request." % ", ".join(named), ADVICE)
    if any(piece.flag(EVERY_BRANCH) for piece in pushes):
        return Deny("Blocked: this push selects its branches wholesale or by pattern, which reaches the default branch; "
                    "push one branch by name.", ADVICE)
    if context.branch in protected:
        return Deny("Blocked: this push runs with %s checked out, and the default branch moves only through a merged pull request." % context.branch,
                    "Check out a working branch first, then push it by name.")
    return None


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
    if line is not None:
        return Deny("Blocked: %s is a red line and needs a go-ahead from the owner that names it." % line,
                    "Stop and ask the owner; they run it themselves once agreed.")
    return default_branch(context)
