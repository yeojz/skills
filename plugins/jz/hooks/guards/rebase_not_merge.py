"""Deny merging into a feature branch; the house workflow rebases and keeps history linear.

The correction had to be typed in three repositories before this guard
existed, and the desktop app's own "merge the base branch in" prompt lands
here too. Any `git merge` is denied, apart from `--ff-only`, which creates
no merge commit and is how the pr skill's cleanup brings the default
branch's checkout level, and `--abort`. A `git pull` is denied unless it
says `--rebase`, `--rebase=true`, `--rebase=interactive` or `-r`, whatever
the configuration says, so the line itself shows what it does;
`--rebase=false` merges and `--rebase=merges` keeps merge commits. A
`git rebase` that recreates merge commits, `--rebase-merges` or `-r`, is
denied too: a plain rebase already flattens them.
"""

from guards import Deny

NAME = "rebase-not-merge"

LINEAR_PULL = r"--rebase(?:=(?:true|interactive|i))?|-r"
KEEPS_MERGES = r"--rebase-merges(?:=\S+)?|-[A-Za-z]*r[A-Za-z]*"


def check(context):
    if any(not piece.flag(r"--ff-only|--abort") for piece in context.running("git", "merge")):
        return Deny("Blocked: the house workflow rebases and never merges a branch in.",
                    "Run git fetch origin <base> && git rebase origin/<base> instead; a default branch's own checkout "
                    "may run git merge --ff-only origin/<base>.")
    if any(not piece.flag(LINEAR_PULL) for piece in context.running("git", "pull")):
        return Deny("Blocked: this git pull merges the remote branch in or keeps its merge commits.",
                    "Run git pull --rebase, or git fetch followed by git rebase.")
    if any(piece.flag(KEEPS_MERGES) for piece in context.running("git", "rebase")):
        return Deny("Blocked: git rebase --rebase-merges recreates merge commits, and the house workflow keeps history linear.",
                    "Run git rebase without --rebase-merges or -r; it replays the commits and drops the merges.")
    return None
