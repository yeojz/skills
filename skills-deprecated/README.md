# Deprecated skills

Four skills that drove a spec's work across many sessions. They are kept for
reference and are in no install: the plugin is `plugins/jz/`, and these sit
outside it.

| Skill | What it did | Use now |
|---|---|---|
| `coordinate` | One worker session per step and one reviewer per pull request, tracked in ledgers | Ask for the steps; `implement` builds each and `review` judges it from a fresh reviewer |
| `factory` | An unattended run of every eligible step into `factory/<slug>` | The same |
| `handsfree` | Answered another skill's design questions in the owner's place | Say in the request which decisions the session may make |
| `intake` | Turned a named bug or request into a spec for one approval | `debug` for a bug, `grill` in spec mode for a request |

Two of their rules live on in the `verify`, `review` and `pr` gates: the
reviewer is never the author, and a result counts only for the exact commit it
ran on.

## Run one again

Link it into your own skills directory from a checkout, then start a new
session. Link `factory` along with `coordinate`, whose script imports from it:

```bash
mkdir -p ~/.claude/skills
for name in coordinate factory; do ln -s "$PWD/skills-deprecated/$name" ~/.claude/skills/"$name"; done
```

It loads as `/coordinate`, without the `jz:` prefix. `handsfree` starts
`grill` and `criteria` with [asking-skills.md](handsfree/asking-skills.md),
which holds the sections those two used to carry, and `intake` needs
`handsfree`. These links to live files are gone:

- `handoff` no longer reads a run's `decisions.tsv`, and `improve` no longer
  reads a run's `lessons.md`.
- The Opinions line of `template-adr.md` has `session` and `reviewer` entries,
  not `coordinator` and `worker`.
- `rules/models.md` has no "coordinating tier"; it is strong.

The
`flow.md` markers they write are read only by the hooks in
[hooks-deprecated/](../hooks-deprecated/README.md).

`make test-deprecated` runs their script suites. `make validate` and CI do not.

## How they ran

A spec's steps run through `/coordinate` from a session in the target
repository. It starts one worker session per step and one reviewer per PR,
reports one line per PR at merge-ready, and leaves the merge to you. Its
`unit` script holds the run's state and checks each report and review from
files, so the session can run for a long time and pick up after a
compaction from one command.

Two more ways to run a spec, for when you would rather not be in the loop:

- `/factory docs/specs/<slug>.md` runs every eligible step unattended.
  Scripts hold the state and the pass or fail verdict, each step is built,
  gated, reviewed and approved by fresh subagents, and the step pull
  requests merge into `factory/<slug>`. You merge one final pull request.
  A step with an owner review gate, an inspection-only criterion or no
  criterion stays with `coordinate`.
- `/handsfree <command>` wraps any of these commands and answers its
  design questions in your place, as a second assessor: `handsfree grill`,
  `handsfree coordinate docs/specs/<slug>.md`. A new dependency, a sign-off,
  a merge and a question only you can answer still come to you.
- `/intake` takes a bug or request you name, investigates and reproduces
  it, runs `grill` and `criteria` through `handsfree`, and shows you one
  finished spec to approve or overturn by decision number.

A signed-off spec can run two ways. `coordinate` keeps you in the loop and
you merge each pull request. `factory` runs unattended and you merge once:

```
grill -> criteria -> coordinate          you merge every step
grill -> criteria -> factory             you merge one final pull request
intake -> factory                        you approve one spec, then merge
handsfree <command>                      any of the above, with the design
                                         questions answered for you
```

Two ways in, one spec out. Rounded boxes are agents, plain boxes are scripts
or files, and the shaded boxes are where the run waits on you:

```mermaid
flowchart LR
  idea([A feature or design]) --> grill["grill: you answer each round"]:::you
  grill --> criteria(["criteria: a check per requirement"])
  criteria --> signoff["You sign off"]:::you
  bug([A bug or request you name]) --> intake(["intake: investigates, reproduces"])
  intake --> hf(["handsfree runs grill and criteria"])
  hf --> approve["You approve, or overturn a decision"]:::you
  approve -- "overturned: affected parts rewritten" --> hf
  intake -- "questions only you can answer, or rejected" --> bug
  signoff --> spec["Signed-off spec"]
  approve --> spec
  classDef you fill:#f1b24c,stroke:#9a5200,color:#1b1305
```

The same spec, driven two ways:

```mermaid
flowchart TB
  spec["Signed-off spec"] --> pick
  spec --> plan
  subgraph coordinate ["coordinate: you stay in the loop"]
    pick(["Coordinator picks ready steps"]) --> worker(["Worker session builds the step"])
    worker -- "report file" --> check["unit script: report against the brief and the pull request"]
    check -- "refused, one line" --> worker
    check --> reviewer(["Fresh reviewer session"])
    reviewer -- "review file" --> verdict["unit script: verdict on the reviewed head"]
    verdict -- "fix round, max 3" --> worker
    verdict --> ready(["Coordinator reports merge-ready"])
    ready --> merge1["You merge each pull request"]:::you
    worker -- "ADR-tier fork" --> fork1["You choose"]:::you
    next["unit next: one line per step"] --> pick
  end
  subgraph factory ["factory: runs unattended"]
    plan["Plan: one job per eligible step"] --> builder(["Builder subagent, draft PR"])
    builder --> gate["Gate: checks, criteria, Owns"]
    gate -- "fail" --> builder
    gate -- "pass, on the pushed head" --> reviewers(["Routed reviewers, in parallel"])
    reviewers -- "changes, max 3 rounds" --> builder
    reviewers -- "all pass" --> approver(["Approver, fresh context"])
    approver -- "approve, same head commit" --> merge2["Merge into factory/slug"]
    merge2 -- "all jobs merged" --> final["Open the final pull request"]
    final --> merge3["You merge once"]:::you
    builder -- "ADR-tier fork" --> owner["Needs-owner: one question to you"]:::you
    gate -- "hard escalation condition" --> owner
    reviewers -- "last round used" --> owner
    approver -- "escalate" --> owner
  end
  plan -- "ineligible steps" --> pick
  classDef you fill:#f1b24c,stroke:#9a5200,color:#1b1305
```

How `handsfree` answers a question for you:

```mermaid
flowchart LR
  ask(["Asking skill: grill, criteria, a worker"]) --> q["Questions, options, facts"]
  ask --> rec["Recommendations"]
  q --> own(["handsfree makes its own pick first"])
  own --> cmp(["handsfree compares the picks"])
  rec --> cmp
  cmp -- "below ADR tier, picks match" --> done["Decided, logged with every pick"]
  cmp -- "below ADR tier, picks differ" --> thread(["Assessor thread: standard tier, one per run"])
  thread -- "majority decides" --> done
  cmp -- "ADR-tier, always" --> fresh(["Fresh top-tier session, own research"])
  fresh -- "all three match" --> done
  fresh -- "any differ" --> you["You choose: collected, asked once"]:::you
  cmp -- "new dependency, or only you can answer" --> you
  done -- "answers file; the skill starts again" --> ask
  classDef you fill:#f1b24c,stroke:#9a5200,color:#1b1305
```

## Vocabulary

Terms these skills use, beside those in [CONTEXT.md](../CONTEXT.md).

| Term | Meaning | Avoid |
|---|---|---|
| Flow | A path from a settled spec to merged work: `coordinate` or `factory` | pipeline, mode |
| Job | One spec step being taken through the factory | task, unit |
| Stage | Where a job stands, as recorded by the job script | state, status |
| Gate | The script that runs the declared checks and the step's criteria on a job's pushed head and prints pass or fail | checks, CI |
| Protected path | A file a job's branch may not edit, such as the spec or the factory's config | locked file |
| Builder | The subagent that implements a job's step | worker |
| Approver | The fresh subagent that decides whether a reviewed job merges or goes to the owner | final reviewer |
| Integration branch | `factory/<spec-slug>`, where the factory merges a run's step pull requests | staging branch |
| Final pull request | The one pull request from the integration branch to the default branch, merged by the owner | release PR |
| Needs-owner | The stage of a job that waits on one specific question to the owner | escalated, needs-human |
| Intake | The skill that turns a request the owner names into a spec for approval, running `grill` and `criteria` through handsfree | triage |
| Handsfree | The skill that wraps any command and answers its design questions in the owner's place, as a second assessor | auto, autopilot, auto mode |
| Second opinion | A pick on one question from another model that sees the options and not the recommendation | option review |
| Hard escalation condition | A property of a diff or step that sends a job to needs-owner whatever the approver says | |
| Set aside | The stage of a job whose last fix round still failed its gate or review; the owner's answer gives it fresh rounds | failed, abandoned |
| Infrastructure failure | The gate, git or GitHub erroring, or a failed check that also fails on the job's diff base; what the circuit breaker counts | flake, outage |
| Flaky check | A check that fails and then passes when the gate runs it again on the same head | intermittent |
| Lesson | A one-line entry in a run's `lessons.md` on a mistake seen twice and how to handle it next time | learning, note |
| Briefing | The at most 100 words after the `status` table at the end of a run | summary, report |
