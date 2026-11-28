# <Scope name>

Status: draft
<!-- `criteria` changes this to "criteria signed off <date>"; `implement` reads it before starting. -->

Glossary: `CONTEXT.md`. ADRs: `docs/adr/`.

## Task

<The task in the owner's terms, at most three lines: what is to be built or fixed, and for whom.>

## Problem

<Who has the problem and what it costs them, in two or three sentences.>

## Requirements

- **R1 <Name>.** <An outcome someone can observe: what they do, and what they see happen.>
- **R2 <Name>.** <...>

## Out of scope

- <What this spec deliberately does not do, and why.>

## Decisions

- <Decision> (round <n>, <letter>). ADR-<NNNN> when it has one.

## Criteria

<Written by the `criteria` skill. Leave empty in `grill`.>

## Steps

### Step 1: <Vertical slice, named for what it delivers>

- Status: not started
- Serves: R1
- Blocked by: none
- Owns: <packages, directories or files>
- You see: <one observable result>
- ADRs: <ADR-NNNN, or none>
- Review gate: <owner reviews before merge, or none>
- Risk: <low, medium or high>
- Surfaces: <none, ui, security, or ui, security>

<!--
Rules:
- Requirements are numbered R1, R2 and never renumbered; a dropped one stays with "(dropped: <reason>)".
- A step can be demoed or checked on its own and fits in one fresh session. Prefactoring goes first.
- Every step carries a Risk line and a Surfaces line, each asked in the round that settled the step. Risk is high for data, money, auth, migrations, concurrency or anything hard to undo. Surfaces lists ui when someone sees the change on a screen and security for auth, permissions, input reaching a query, shell or HTML, secrets or payments.
- A spec written through `handsfree` numbers its Decisions `D1`, `D2` as the run's decision log does, ADR-tier ones first, each with the options, every pick and the chosen one.
- The Task section restates the task in at most three lines, so a reader can check the spec answers what was asked.
- No file paths or code in Requirements; they describe outcomes, and code changes.
Delete this comment before saving.
-->
