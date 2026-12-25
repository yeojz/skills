---
name: implement
description: Use when building the steps of a spec, or working through a written plan, remediation list or phased task document item by item, with status written back per item. Triggers on requests like "implement step 2", "execute the plan", "work through @docs/plans/...", "continue with the plan", "write the test first", "TDD", "red green refactor", or when the user asks which items are complete, skipped or blocked.
---

# implement

## Overview

Builds a spec's steps, or a plan's items, against evidence: each check is
seen failing before the build and passing after it, and the result is written
back and committed before the next item starts. It runs through everything in
scope and stops only for a decision that is the owner's or a check it cannot
get to pass.

## Workflow

### Step 1: Fix the scope

Read the whole spec or plan, print its items with their numbers, and say
which are in scope: what the request names, or everything not yet done. Ask
when an item's meaning is unclear; never reconstruct a plan from memory.

A spec's status line must read `criteria signed off`; otherwise run the
`criteria` skill first. A request with neither spec nor plan, such as "write
the test first for X", is one item whose check is a test. Branch before the
first edit, as the `pr` skill's Worktree or Cloud session section describes.

### Step 2: Per item, see it fail, build, prove

1. **Read the files it names.** If it is already satisfied, record that with
   the command that shows it and move on.
2. **See each check fail.** For a spec step, the checks are the criteria of
   every requirement it serves; a requirement with none stops the step: hand
   it to `criteria` and go on with the rest. Run each and record `fail` or
   `not met`. Write a missing test now, with the repo's own test script. It
   must fail on its assertion; stub past an import or type error first. One
   that passes at once proves nothing until you know why. Test one behaviour
   per test, through the code's public interface, and assert on the result,
   never on a mock; mock only what is slow or external.
3. **Build the least change that passes.** Note anything adjacent under
   Follow-ups. Never change an expected value, skip a test or loosen a type
   to get green.
4. **Prove it** with the `verify` skill, then write the status back: each
   criterion's Status cell (`pass`, `fail`, `met`, `not met`) and the step's
   Status line, or a line under a plan's item. Never put a sha in the spec,
   since a squash merge orphans it.
5. **Commit** the item through the `pr` skill, with its status when that is in
   the spec, then start the next item without asking. A plan's status stays
   uncommitted: never stage `docs/plans/`. In a cloud session, push after
   each commit, since unpushed work is lost with the session. An owner
   who names a pause ("stop after 2") gets it.

| Status | When |
|---|---|
| `done` | Built or already satisfied, and `verify` passed |
| `blocked` | A check still fails after `verify`'s three attempts, or a prerequisite is missing; name the command and what blocks it |
| `skipped` | The owner said so; record the reason |
| `not started` | Out of scope this run |

**Stop on a check that still fails** after those attempts: commit nothing of
that item, leave its edits in the tree, and report what was tried and what
would unblock it. Going on would build on a failing suite. An item blocked
before anything was built, by a missing criterion or prerequisite, does not
stop the run: go on with those that do not depend on it.

**Stop for the owner** when the build forces a choice that is hard to
reverse, surprising and a real trade-off: put it as lettered options, then
write the answer as an ADR from the `grill` skill's `template-adr.md`, signed
off by the person who chose, and link it from the step.

### Step 3: Report

One row per item, out-of-scope ones included, with its status and evidence,
then the counts. Name every item that is not done; never write "all done".

## Common Mistakes

| Mistake | Fix |
|---|---|
| Building before the checks were seen failing | Run them first; write the missing test first |
| Building a step whose requirement has no criterion | Hand it to `criteria` |
| Pausing to ask whether to commit or go on | Commit and go on; stop only for the owner's decision or a check that still fails |
| Deciding a hard-to-reverse fork alone | Lettered options, then the ADR |
| Status written in a batch at the end | Write it back with each item's commit |
