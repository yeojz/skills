---
name: handoff
description: Use when a session is running out of context and the work has to continue somewhere else. Triggers on requests like "write a handoff", "handoff to another session", "context is getting low", "we are reaching context limits, can we handoff", "prepare a handover prompt", "write me a prompt to continue this in a new session", "pause and hand off", "do a summary, handoff and clear context", or when the user is about to clear and needs the state captured first.
---

# handoff

## Overview

Ends with one paste-ready prompt that lets a session with no memory of this
one continue the work. It points at what is already in files and carries only
what is not. An auto-compaction continues the work in the same session, so a
context limit alone is no reason to hand off.

## Workflow

### Step 1: Read the state, never recall it

```bash
base="$(git ls-remote --symref origin HEAD | sed -n 's|^ref: refs/heads/\([^[:space:]]*\)[[:space:]]*HEAD$|\1|p')"
git status -sb; git log --oneline "origin/$base..HEAD"; git diff --stat
gh pr view --json number,url,isDraft
```

No upstream means not pushed. In a cloud session look the PR up as the `pr`
skill's Cloud session section says; a failed lookup is `PR: not checked`,
never "no PR". Read the spec, its Decisions and any ADR the branch adds.
Uncommitted or unpushed work is lost with a cloud session: say so first and
offer to commit and push it through the `pr` skill. Until it is pushed, the
prompt carries the work itself when it is under about 50 lines:
`git diff "$(git merge-base "origin/$base" HEAD)"` and each untracked file
`git status` lists. Over that, list the paths and say they are lost unless
pushed.

### Step 2: Write the prompt

One fenced block, last in the reply, holding:

- the absolute repo path, the branch, its base, and whether it is pushed
- the files to read first: the spec, ADRs, the PR
- what is finished, each with the command that proved it and its result.
  Anything not proven in this session is `unverified`, with the command to
  run: a commit is not proof
- what remains, in order, each with its files and the check that means done;
  items that share no file, and where neither needs the other's output, may run
  in parallel, one subagent each; name which item waits for which
- decisions agreed in this session that no file holds, marked `unlogged`,
  each with where it belongs
- questions the owner still owes, as lettered options with a
  recommendation; never answer them
- the first command to run

Leave out a line with nothing real in it. A request for a short summary gets
at most three instructions. On macOS, offer to copy it with `pbcopy`, or just
do it when asked. Clearing context is the owner's action.

## Common Mistakes

| Mistake | Fix |
|---|---|
| Writing from memory | Run Step 1 and use its output |
| "The plan we discussed" | Name the file, or write the fact out |
| Repeating what the spec or PR already says | Point to it |
| An unproven item listed as finished | `unverified`, with its command |
