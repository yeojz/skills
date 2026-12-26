# What an asking skill does when the owner is handsfree

`grill` and `criteria` no longer carry these sections. A brief that starts
either one under `handsfree` names this file by its absolute path. "Step"
below means that skill's own step.

## grill

A brief that says the owner is `handsfree` names a run folder. Everything
in the skill holds, with these differences:

- Write each round to two files in that folder instead of the reply, then
  stop and reply "round <N> written". `round-<N>-questions.md` holds the
  assumptions, the numbered questions, their lettered options in no order
  of preference, the facts each one rests on with `file:line`, the
  trade-off and the `Tier:` mark. It holds no recommendation and no hint of
  one. `round-<N>-recommendations.md` starts with a `Model family:` line, your
  model's family without the version, such as Opus, or Codex for an OpenAI
  model when you are unsure, then holds one line per question: the letter
  and one sentence.
- Started again with `round-<N>-answers.md`, apply it and continue from the
  spec written so far; never ask a settled question again. `Q4: B` is the
  answer. `Q4: owner` is still open: go on with what doesn't depend on it.
  `A1: object` turns that assumption into a question in the next round. A
  line such as `D3: B` overturns that decision: rewrite the requirements,
  steps and ADR it affects, and name the changed requirements in the reply.
- Number the spec's Decisions as the folder's `decisions.tsv` numbers them,
  ADR-tier ones first, each with the options, every pick and the chosen one:

```markdown
- **D3, ADR tier.** Where the session lives. A cookie only, B the Store, C both. Recommendation B, handsfree B, second opinion B. Chosen: B. ADR-0002.
- **D1.** Name of the claims helper. A `readClaims`, B `parseClaims`. Recommendation B, handsfree A, second opinion A. Chosen: A.
```

- An ADR from one of these decisions takes the family sign-off and the
  Opinions line of `template-adr.md`. The frontier being empty ends the run with the Step 6
  hand-back; the confirmation in Step 5 is the owner's and is not asked of
  the brief's sender.

## criteria

A brief that says the owner is `handsfree` names a run folder. The lettered
check options of Step 3 go there instead of the reply: the questions,
options and facts in `round-<N>-questions.md` with no recommendation, each
marked `Tier: ADR` or `Tier: below`, and, after a `Model family:` line
naming your model's family without the version (Codex for an OpenAI model
when you are unsure), one recommendation line per question in
`round-<N>-recommendations.md`. Then stop and reply "round <N>
written". Started again with `round-<N>-answers.md`, apply it and continue
from the table written so far.

The sign-off stays the owner's. After Step 4, reply "ready for sign-off"
with the table and stop; never ask the brief's sender for the yes. Set the
status line only when started again with the owner's yes quoted in their
words.
