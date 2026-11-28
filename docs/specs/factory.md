# Factory and intake

Status: criteria signed off 2026-11-28 (owner: "In addition to terraform, include pulumi up, otherwise looks fine")

Glossary: `CONTEXT.md`. ADRs: `docs/adr/`.

## Problem

The owner settles a spec with `grill` and `criteria`, and then has to stay in
the loop for every step: `coordinate` reports each pull request and waits for
a merge. A fully specified, machine-checkable spec cannot run from sign-off to
a finished product on its own, and a small bug fix has to go through a full
`grill` interview before anything can build it. A long run also has to stay
within one session's context without the owner managing it.

## Requirements

- **R1 Unattended run.** The owner points the factory at a spec whose status
  reads `criteria signed off`, and every eligible step is built, gated,
  reviewed and merged into an integration branch without a question to the
  owner. The run ends with one pull request from the integration branch to
  the default branch, and a table of every job with its verdicts.
- **R2 Script-owned state.** Every job's stage is recorded by one script that
  refuses a move its evidence does not support. A new session that runs the
  factory on the same spec resumes each job from its recorded stage.
- **R3 Deterministic gate.** A job reaches review only after a script has run
  the repository's declared checks and the step's criteria, read from the
  commit the run started from, on the job's pushed head. The gate fails a
  branch that edits a protected path, edits a file outside the step's Owns,
  or fails any check, and no reviewer starts on a failed gate.
- **R4 Routed review.** Each step's Risk and Surfaces, recorded in the spec,
  decide which reviewers run, through a table in one config file. Every
  reviewer runs at the review tier of `rules/models.md` or above; risk
  changes the number of reviewers, never their tier.
- **R5 Sha-pinned merge.** A job merges only when its gate, every review and
  the approver's decision name the same head commit, after the branch is
  synced with the integration branch and gated again. The merge script
  refuses a pull request whose base is a protected branch.
- **R6 Escalation.** A job that meets a hard escalation condition or
  reaches an ADR-tier fork stops at `needs-owner` with one specific
  question, and jobs that do not depend on it keep running. The owner's
  answer, given in their own words, starts the next round. A job that uses
  its last fix round is set aside instead, as R17 describes (amended by D2).
- **R7 Circuit breakers.** The run stops starting new jobs when the
  configured number of infrastructure failures happen in a row, or when the
  configured concurrency is in use, and it says which condition stopped it.
  An infrastructure failure is the gate, git or GitHub erroring, or a
  failed check that also fails on the job's diff base, the integration
  branch without the job's change. A gate run or merge that ends without an
  infrastructure failure resets the count. A job's own failed gate, its
  review changes and its questions to the owner never trip the breaker
  (amended by D2, D11).
- **R8 Eligibility.** A step with an owner review gate, an inspection-only
  criterion or a new dependency is not started by the factory. The plan
  lists each such step with the reason, and it stays available to
  `coordinate`.
- **R9 Intake.** The owner names a request as typed text, a failing command or
  an issue number, and `intake` answers with one of three outcomes: a spec to
  approve, the fewest questions that only the owner can answer, or a
  rejection with the reason. Nothing starts intake except the owner's
  request.
- **R10 Intake approval.** An accepted request is shown to the owner on one
  screen: the problem, the cause with its file and line and the pasted
  failing output for a bug, the requirements, the criteria, what is out of
  scope and every decision made for the owner. The spec's status becomes
  `criteria signed off` only on the owner's approval, and the factory refuses
  it before that.
- **R11 One bug or a batch.** A single approved bug runs as one job whose pull
  request targets the default branch and stops at merge-ready. Several bugs
  approved in one reply share one integration branch and one final pull
  request.
- **R12 Handsfree answers for the owner.** Any skill started through `handsfree` has its
  design questions answered without the owner. `handsfree` writes its own pick
  for every question before it reads the asking skill's recommendation. An
  ADR-tier question always gets a second opinion from another model, and
  any other question gets one when the first two picks differ. Every answer
  is logged with a number, the options, each pick and the reason. A question
  whose picks do not settle it under the decision rules, a new dependency,
  and a question only the owner can answer go to the owner, collected and
  asked once. `handsfree` never answers a sign-off, a merge, or a remote write
  that asks.
- **R14 Overturning.** A spec produced through `handsfree` lists its decisions
  with ADR-tier ones first. The owner overturns any decision by its number
  and letter, and the affected requirements, criteria and steps are
  rewritten before approval is asked again.
- **R15 One coordinate mode.** `coordinate` on its own brings every ADR-tier
  fork to the owner. The same run started through `handsfree` has those forks
  answered as R12 describes, and reports each one in its next line to the
  owner.
- **R13 Bounded context.** Every agent's reply to the factory session is one
  line, every script prints one line per job, and the factory session reads
  no diff, log or file body during a run. What to do next comes from the job
  script after every finished job, so a session that was compacted or
  replaced continues the run with no hand-over note and no question to the
  owner.
- **R16 Worker ceiling.** A run builds at most three jobs at once unless the
  repository's factory config names another number, and never more than
  fifteen. A config that names more than fifteen is refused before anything
  is created, with one line naming the key, the value and the cap (D10).
- **R17 Set aside.** A job whose last round still fails its gate or its
  review is set aside with a one-line reason. It does not trip the circuit
  breaker, and every job that does not depend on it keeps draining. `status`
  and the briefing show a set-aside job apart from one waiting on a
  question, and the owner's answer gives it fresh rounds in the same run
  (D12).
- **R18 Red lines.** A shell command that publishes a package with npm or
  pnpm, creates a GitHub release, pushes tags, applies Terraform or runs
  `pulumi up` is denied before it runs, in every session the plugin loads
  in, local or cloud, by matching the command's text; `pulumi preview` is
  not denied. The house rules carry one line: delete no
  data, sessions or bots and spend no money without a go-ahead from the
  owner that names it (D3, D28; round 1, A3 and A5).
- **R19 Per-run lessons.** A run keeps a lessons file in its notes folder.
  When the same mistake is seen a second time in a run, a one-line entry is
  added by the builder that fixed it, saying where it went wrong and how to
  handle it next time (D13). Every
  builder reads the file before every round. After the run, `improve` offers
  to promote lessons into house rules, and promotes only those the owner
  approves.
- **R20 End-of-run briefing.** The factory's end-of-run report is the
  `status` table followed by a briefing of at most 100 words, a cap a script
  enforces (D14, D15). The briefing lists what merged, what was set aside
  and why, and the lessons added; for each decision waiting on the owner it
  gives a recommendation, the risks and the exact commands to run on
  approval. A fact nobody checked reads `unknown`.
- **R21 Flaky checks.** The gate runs a failed check a second time and logs
  both runs. A check that passes on the second run passes the gate and is
  recorded as flaky in the gate's report.
- **R22 Task restatement.** A spec written by `grill`, directly or through
  `intake`, states the task in at most three lines before its requirements.

## Out of scope

- Merging into the default branch. The owner merges the final pull request on
  GitHub; ADR-0001.
- A queue that drains on its own, a schedule, or a label that starts work. A
  run starts when the owner asks for one. Scheduling stays out (D9).
- Deploying anything.
- Cost per job. The subagent transcript format it would read is not a
  documented interface.
- A dashboard. The summary table and the end-of-run briefing of R20 are the
  report.
- A targeted blast-radius pass on a job's change. The gate already runs the
  full declared suite on every job (D8).
- Changing `coordinate` beyond moving its auto mode out. Its ledgers stay as
  they are; the gate script can be run by hand from either flow.
- Changing how `grill` interviews the owner. The interview stays for work the
  owner wants to settle in person; `intake` is the path that answers for
  them. Its spec template gains the task restatement of R22 and nothing
  else.

## Decisions

- Two flows share `grill` and `criteria`: `coordinate` keeps the owner in the
  loop, and `factory` runs unattended (round 1).
- The factory merges step pull requests into `factory/<spec-slug>`, and the
  owner merges one final pull request (round 2, Q1). ADR-0001.
- The builder, the reviewers and the approver are background subagents of
  the one session that runs the factory (round 1, Q2 option A).
- `factory` is a new skill with its own scripts, not a mode of `coordinate`
  (round 1, Q3 option A).
- Reviewers keep the review tier floor of `rules/models.md`; the light tier
  is used only for mechanical scans (round 2).
- `intake` takes only what the owner names, types or points to (round 4, Q4).
- The owner approves an intake spec before any build (round 4, Q5 option A).
- A request too large for one step stays in `intake`; the owner reads the
  finished spec and overturns what they disagree with (round 5).
- `handsfree` is its own skill: it answers in the owner's place for any skill
  that asks lettered questions, and it replaces `coordinate`'s auto mode
  (round 8). `coordinate`'s option review template moves to it.
- `handsfree` takes any command: it wraps whichever skill the owner names,
  the factory included. Under it a factory job's ADR-tier fork is answered
  rather than parked, and a hard escalation condition still goes to the
  owner (round 9).
- `handsfree` never answers a question its own context framed. `grill` and
  `criteria` run as subagents and `handsfree` answers them; under `coordinate`
  the workers raise the forks and the session running `handsfree` answers them.
- `handsfree` is a second assessor on every question, never a pass-through
  (round 8). The decision rules: below the ADR tier, two matching picks
  decide and a second opinion breaks a split, with the dissent logged; at
  the ADR tier, the recommendation, `handsfree`'s pick and the second opinion
  must all match, otherwise the owner chooses.
- The second opinion comes from the other family where present, otherwise
  from this family, and it sees the question and options only. The majority
  rule below the ADR tier is the owner's choice (round 10, Q6 option A).
- Second opinions are asked once per round, covering every question in that
  round that needs one, never once per question.
- Below the ADR tier the second opinion comes from one assessor thread per
  run, at the standard tier, which reads the spec, the glossary and the ADRs
  once and works from the facts the asking skill gathered. At half its
  context it is retired and a new one starts from the decision log.
- An ADR-tier second opinion comes from a fresh session at the top tier that
  does its own research, since these are few and independence matters most
  there.
- A question the asking skill states as an assumption gets no second
  opinion; `handsfree` objects to it or lets it stand.
- `intake` writes no spec text itself. It investigates, reproduces a bug,
  then runs `grill` in spec mode and `criteria` through `handsfree`, so both
  skills run the same way on both paths. The owner's one approval of the
  intake spec is the sign-off `criteria` asks for (rounds 6 and 7).
- Each round passes through files: the asking skill writes its questions in
  one file and its recommendations in another and stops, and `handsfree` writes
  its picks, reads the recommendations, writes the answers and starts the
  skill again from the spec written so far. The session running `handsfree`
  holds the decisions, never the interview.
- `grill` gains two things: each question is marked ADR-tier or not, and a
  round can be written to files as above. Its interview of the owner is
  otherwise unchanged.
- An ADR from an `handsfree` decision carries the coordinator's family as its
  sign-off and an Opinions line giving each pick with its family: the
  coordinator, the worker and each second opinion.
- A new dependency chosen by `intake` is always listed as an ADR-tier
  decision, and a step that adds one stays ineligible for the factory.
- Each builder, reviewer and approver starts fresh and reads the spec step,
  the diff and the first lines of earlier verdict files. A fix round after a
  failed one starts a new builder from the pushed head rather than resuming
  the old one.
- Every file an agent writes opens with its verdict line and a summary of
  three to five bullets, and the gate's report holds the last 80 lines of a
  log with the full log beside it.
- A job branch is `factory-job/<spec-slug>/<job id>`, since git cannot hold
  both a branch `factory/<slug>` and one beneath it.
- An owner who accepts a hard escalation condition as it stands does so
  through the job script's `accept` command, which records what was accepted
  and lets the job merge; without it the unchanged condition would escalate
  again after every build round.
- `blocked` is reached only when the builder reports it cannot go on, or
  when the plan finds a job behind an ineligible step.
- The gate measures a job's diff against the integration branch and reads
  the spec, the criteria and `factory.json` at the run's base sha.
- The scripts are Python 3, which the hooks already require, and are written
  for this repository rather than copied from any other project.
- The builder does not edit the spec. The job script records each
  criterion's result, so the whole spec file is a protected path during a
  run.
- An approver is a fresh subagent at the top tier, or the other family where
  present, that reads the spec, the diff and the verdict files, and runs at
  least one criterion itself.
- Step pull requests merge into the integration branch as merge commits, so
  one step can be reverted on its own.

### Run guardrails (handsfree-factory)

Numbered as `docs/plans/handsfree-factory/decisions.tsv` numbers them. D1 to
D5 were decided by the owner before round 1 and D6 to D9 by the coordinator;
none is asked again. None earns an ADR: each is easy to reverse.

- **D1, ADR tier.** Worker count. A default 3 with a hard cap of 15, B default 6 with cap 15, C as is. Recommendation A, handsfree A. Chosen: A, owner. R16.
- **D2, ADR tier.** Circuit breaker. A keep as is, B count infrastructure failures only, C remove. Recommendation B, handsfree B. Chosen: B, owner: a check failing twice for the same reason, or the gate or git erroring, counts; a slice still red after `max_rounds` is set aside with a one-line reason and does not trip it. R6, R7, R17.
- **D3, ADR tier.** Red lines. A a house rule only, B guards, C a simple guard for the clear commands plus a rule. Recommendation C, handsfree C. Chosen: C, owner: a simple command-text match, no parser, as the guards since PR 50 already work. R18.
- **D4, ADR tier.** Lessons. A a per-run `lessons.md`, B `improve` only. Recommendation A, handsfree A. Chosen: A, owner. R19.
- **D5, ADR tier.** Briefing. A extend the factory's end-of-run report, B a new skill. Recommendation A, handsfree A. Chosen: A, owner. R20.
- **D6.** The spec template of `grill`, which `intake` also fills, gets a task restatement of at most three lines. Chosen by the coordinator. R22.
- **D7.** The gate reruns a failed check once and logs both runs; a pass on the rerun is recorded as flaky. Chosen by the coordinator. R21.
- **D8.** No targeted blast-radius pass, since the gate already reruns the full suite. Chosen by the coordinator.
- **D9.** Scheduling is out of scope and stays out. Chosen by the coordinator.

Round 1 (`round-1-questions.md`). The assumptions stood except A3: the
owner objected that a delete word next to `session` or `bot` would deny
ordinary commands such as `rm tests/session_test.py`. The Bash guard keeps
only the four clear commands, and deleting sessions or bots moved to the
house rule, A5 widened; the host already asks before its own delete-session
tool. Also standing: the `breaker` key stays a count, now of infrastructure
failures in a row (A1); a last round ending `GATE: FAIL` or `VERDICT:
CHANGES` is set aside, while `STATUS: BLOCKED`, `STATUS: FORK` and hard
escalation conditions stop as before (A2); the guard is not in
`REMOTE_SKIPS` and denies rather than asks (A4); `lessons.md` sits in the
never-staged run folder and is written only through `job lesson`, which
drops a duplicate (A6); the rerun covers declared checks and criterion
commands, not path violations or `ESCALATE` lines (A7); the restatement is
a `## Task` section between the glossary line and `## Problem` (A8); Steps
10 to 15 carry no review gate (A9). None of D10 to D24 earns an ADR.

- **D10.** Concurrency above 15 in `factory.json`. A refuse the run with one line, B lower it to 15 with a note, C lower it silently. Recommendation A, handsfree A. Chosen: A. R16.
- **D11.** What else counts as an infrastructure failure. A only a script erroring, B the same check with the same last line failing in two jobs in a row, C a failed check that also fails on the job's diff base. Recommendation B, handsfree C, second opinion (Codex) C. Chosen: C; dissent B, no extra run. R7.
- **D12.** How a set-aside job is recorded. A a new resting stage `set-aside` that `job answer` resumes with fresh rounds, B `needs-owner` with a `set aside:` note, C a final `set-aside` stage. Recommendation A, handsfree A. Chosen: A. R17.
- **D13.** Who writes a lesson. A the fix-round builder through `job lesson`, B the job script, C the reviewers, D a light-tier subagent. Recommendation A, handsfree A. Chosen: A. R19.
- **D14.** Source of the briefing's recommendation and risks. A lines 4 and 5 (`RECOMMEND:`, `RISKS:`) of the file that stopped the job, assembled and capped by a new `job brief` command, B one end-of-run subagent, C the factory session. Recommendation A, handsfree A. Chosen: A. R20.
- **D15.** What the 100-word cap covers. A the whole reply, with the table in `status.md`, B the briefing only, after the `status` table. Recommendation A, handsfree B, second opinion (Codex) B. Chosen: B; dissent A, a shorter last screen. R20.
- **D16.** Which tool calls the red-line guard sees. A Bash only, B Bash plus a matcher on delete-session tools. Recommendation A, handsfree A. Chosen: A, with the A3 objection. R18.
- **D17.** Owner review of Step 9. A none, B owner reviews before it lands, so the factory does not build it (R8). Recommendation B, handsfree B. Chosen: B.
- **D18.** Step 9 Risk and Surfaces. A low/none, B medium/none, C medium/security, D high/security. Recommendation C, handsfree C. Chosen: C.
- **D19.** Step 10 Risk and Surfaces. A low/none, B medium/none, C medium/security, D high/none. Recommendation A, handsfree A. Chosen: A.
- **D20.** Step 11 Risk and Surfaces. A low/none, B medium/none, C medium/security, D high/security. Recommendation B, handsfree B. Chosen: B.
- **D21.** Step 12 Risk and Surfaces. A low/none, B medium/none, C high/none, D high/security. Recommendation C, handsfree C. Chosen: C.
- **D22.** Step 13 Risk and Surfaces. A low/none, B medium/none, C medium/security, D high/none. Recommendation B, handsfree B. Chosen: B.
- **D23.** Step 14 Risk and Surfaces. A low/none, B medium/none, C medium/security, D high/none. Recommendation A, handsfree A. Chosen: A.
- **D24.** Step 15 Risk and Surfaces. A low/none, B medium/none, C low/ui. Recommendation A, handsfree A. Chosen: A.

Round 2 (`round-2-questions.md`), on the criteria. Assumptions A1 to A4
stood. None of D25 to D27 earns an ADR.

- **D25.** What the 100-word cap does to a brief that would go over (C20.3). A `job brief` exits 1 with one line naming the word count, B cut at 100 words with a marker, C a fixed share per part. Recommendation A, handsfree B, second opinion (Codex) A. Chosen: A; dissent B, an unattended run should always leave a briefing. R20.
- **D26.** How the check sees a builder read `lessons.md` before every round (C19.2). A grep the builder template, B the line that starts or resumes a build round names `lessons.md`, C both. Recommendation B, handsfree B. Chosen: B. R19.
- **D27.** Whether a GitHub error gets its own row under R7. A no extra row, since it reaches the same counter C7.2 covers, B a row C7.5 for two refused merges in a row. Recommendation A, handsfree A. Chosen: A. R7.

Round 3 (`round-3-answers.md`), the owner's reply to the criteria. D28 does
not earn an ADR.

- **D28.** Whether the red-line guard also denies `pulumi up`. The owner's: "In addition to terraform, include pulumi up, otherwise looks fine". Chosen: `pulumi up` is denied next to `terraform apply`; `pulumi preview` stays allowed. R18, Step 9.

## Criteria

Draft, for R6, R7 and R16 to R22 only; criteria for the other requirements
were never written and are not part of this pass. `F` is
`plugins/jz/skills/factory/scripts/test-factory.sh` and `H` is
`plugins/jz/hooks/test-hooks.sh`, both run by `make test`; a test check
passes when every named case prints `PASS` and the suite exits 0. Seams:
`job` and `gate` through `F` for R6, R7, R16, R17, R19 to R21; the Bash
hook `guard-bash.sh` through `H` for R18; the rule and template files for
the rest. Round 2 settled C19.2 and C20.3 and added no row under R7 (D25 to
D27).

| ID | Req | Scenario | Passes when | Check | Status |
|---|---|---|---|---|---|
| C6.1 | R6 | A job's last round ends with a `VERDICT: CHANGES` review | `advance build` is refused and points at `set-aside`; `advance set-aside` moves it there with the review file named, and it is not at needs-owner | test: `F`, case "a last round with review changes is set aside" | not written |
| C7.1 | R7 | Two jobs in a row stop on their own: one set aside after a failed last round, one at needs-owner on a fork (replaces the case "stop is the first line and names both jobs") | `next` prints no `stop` line and the next planned job starts | test: `F`, case "jobs that stop on their own failures leave the breaker closed" | not written |
| C7.2 | R7 | With `breaker` 2, the gate errors (exits 2) on two gate runs in a row | `next` opens with `stop` naming the infrastructure failures, and `advance <next job> build` is refused with the same reason | test: `F`, case "two gate errors in a row stop the run" | not written |
| C7.3 | R7 | With `breaker` 2, a declared check fails on a job's head and also on its diff base, in two gate runs in a row | `checks.md` records the diff-base run, and `next` opens with `stop` naming the infrastructure failures | test: `F`, case "a check that also fails on the diff base is an infrastructure failure" | not written |
| C7.4 | R7 | A gate error, then a gate run that ends without one, then another gate error | `next` prints no `stop` line | test: `F`, case "a clean gate run resets the infrastructure count" | not written |
| C16.1 | R16 | `factory.json` at the base sets `concurrency` to 20 | `job plan` exits 1 with one line naming `concurrency`, `20` and `15`, and no run folder, job or integration branch exists afterwards | test: `F`, case "a concurrency over 15 is refused before anything is created" | not written |
| C17.1 | R17 | A job's last round ends `GATE: FAIL` (replaces the case "a failed last round moves to needs-owner without a reason") | `advance set-aside` moves it with a one-line reason naming the failed file; `status` shows `set-aside` and the reason in a row apart from a needs-owner job; `next` gives it no `wait` line and starts the next planned job | test: `F`, case "a failed last round is set aside with its reason" | not written |
| C17.2 | R17 | The owner answers a set-aside job through `job answer` | the job resumes at build with `max_rounds` fresh rounds in the same run | test: `F`, case "the owner's answer gives a set-aside job fresh rounds" | not written |
| C18.1 | R18 | The Bash hook, all guards, gets `npm publish`, `pnpm publish`, `gh release create v1`, `git push --tags`, `terraform apply` and `pulumi up` | each is denied with a one-line reason, while `git push origin topic`, `rm tests/session_test.py`, `npm run build`, `terraform plan` and `pulumi preview` are still allowed | test: `H`, section "red-lines", one case per command | not written; probe: all six exit 0 today (`pulumi up` rechecked 2026-11-28) |
| C18.2 | R18 | The same six commands with `CLAUDE_CODE_REMOTE=true` | each is denied | test: `H`, section "in a cloud session", case "still denies a red line" per command | not written; probe: all six exit 0 today (`pulumi up` rechecked 2026-11-28) |
| C18.3 | R18 | The house rules loaded in every session | exactly one line in `plugins/jz/rules/*.md`, the common rules both sessions load, says to delete no data, sessions or bots and spend no money without the owner's go-ahead naming it | command: `grep -l 'spend no money' plugins/jz/rules/*.md` prints one file and `grep -c 'spend no money'` on it prints 1 | fail (no match) |
| C19.1 | R19 | `job lesson` is given a line for a running job, then the same line again | the run folder's `lessons.md` holds the line once, as one line | test: `F`, case "job lesson adds one line and drops a duplicate" | not written |
| C19.2 | R19 | A job's round 2 starts or resumes after `job lesson` has written `lessons.md` in its run folder | the line that starts or resumes the build round (`next`'s `start` or `resume` line, or `advance build`) names the path of `lessons.md`; with no `lessons.md` it names none | test: `F`, case "a build round names the lessons file" | not written |
| C19.3 | R19 | `improve` after a run whose `lessons.md` has entries | `improve` names `lessons.md`, offers each line as a house rule and promotes only those the owner approves, and an eval covers it | command: `grep -F lessons.md plugins/jz/skills/improve/SKILL.md plugins/jz/skills/improve/evals/evals.json` matches in both, and `make validate` exits 0 | fail (no match) |
| C20.1 | R20 | A run with one job merged, one set aside and one at needs-owner whose stopping file carries `RECOMMEND:` and `RISKS:` lines, and one lesson | `job brief` prints at most 100 words (`wc -w`) naming each job, the set-aside reason, the lesson, and for the waiting job its recommendation, risks and the exact `job answer` or `job accept` command | test: `F`, case "brief names each job within 100 words" | not written |
| C20.2 | R20 | The waiting job's file has no `RISKS:` line | the brief reads `unknown` for its risks | test: `F`, case "a fact nobody checked reads unknown" | not written |
| C20.3 | R20 | A run whose stopping files carry `RECOMMEND:` and `RISKS:` lines long enough that the brief would exceed 100 words | `job brief` exits 1 and prints one line naming the word count, and prints no briefing | test: `F`, case "an over-long brief is refused with its word count" | not written |
| C20.4 | R20 | The factory's end-of-run step | `SKILL.md` gives the report as the `status` table followed by the output of `job brief`, and nothing else | command: `grep -F 'job brief' plugins/jz/skills/factory/SKILL.md` matches | fail (no match) |
| C21.1 | R21 | A declared check that fails on its first run and passes on its second | `GATE: PASS`, the check's row in `checks.md` is marked flaky, and `checks.log` holds both runs | test: `F`, case "a check that passes on its rerun passes as flaky" | not written |
| C21.2 | R21 | A criterion command that fails on both runs | `GATE: FAIL` naming the criterion, and `checks.log` holds both runs | test: `F`, case "a criterion that fails twice fails with both runs logged" | not written |
| C22.1 | R22 | The spec template of `grill` and the intake approval template | `template-spec.md` has a `## Task` section, of at most three lines, after the glossary line and before `## Problem`, and `template-approval.md` shows it | command: `python3 -c "t=open('plugins/jz/skills/grill/template-spec.md').read(); assert 0 < t.find('## Task') < t.find('## Problem')"` and `grep -q 'Task' plugins/jz/skills/intake/template-approval.md` both exit 0 | fail (no match) |

## Steps

### Step 1: Risk and Surfaces in the spec

- Status: built; no criteria were written or signed off
- Serves: R4, R8
- Blocked by: none
- Owns: `plugins/jz/skills/grill/template-spec.md`, `plugins/jz/skills/grill/SKILL.md`, `plugins/jz/skills/grill/evals/evals.json`
- You see: a spec written by `grill` carries a Risk line and a Surfaces line on every step, with the values the owner chose
- ADRs: none
- Review gate: none
- Risk: low
- Surfaces: none

### Step 2: The gate script

- Status: built; no criteria were written or signed off
- Serves: R3
- Blocked by: Step 1
- Owns: `plugins/jz/skills/factory/scripts/gate`, `plugins/jz/skills/factory/config.json`, the gate's tests, `Makefile`, `validate.sh`
- You see: the gate run by hand on a branch prints `GATE: PASS` or `GATE: FAIL` with the reason, and fails a branch that edits a criterion's check
- ADRs: none
- Review gate: none
- Risk: medium
- Surfaces: security

### Step 3: The job script

- Status: built; no criteria were written or signed off
- Serves: R2, R7, R8
- Blocked by: Step 1
- Owns: `plugins/jz/skills/factory/scripts/job`, the job script's tests
- You see: the plan command lists one job per eligible step and each ineligible step with its reason, and an illegal stage move is refused with the reason
- ADRs: none
- Review gate: none
- Risk: medium
- Surfaces: none

### Step 4: One job to merge-ready

- Status: built; no criteria were written or signed off
- Serves: R3, R4, R6, R13
- Blocked by: Step 2, Step 3
- Owns: `plugins/jz/skills/factory/SKILL.md`, `plugins/jz/skills/factory/evals/evals.json`, the builder, reviewer and approver briefs under `plugins/jz/skills/factory/`
- You see: the factory run on a one-step spec opens a pull request against the default branch, gates it, reviews it, and reports merge-ready or one question
- ADRs: none
- Review gate: owner reviews before merge
- Risk: medium
- Surfaces: none

### Step 5: Integration branch and the full run

- Status: built; no criteria were written or signed off
- Serves: R1, R5, R7
- Blocked by: Step 4
- Owns: the merge and final pull request commands of `plugins/jz/skills/factory/scripts/job`, the run section of `plugins/jz/skills/factory/SKILL.md`
- You see: the factory run on a three-step spec merges three step pull requests into `factory/<spec-slug>` and opens one final pull request against the default branch
- ADRs: ADR-0001
- Review gate: owner reviews before merge
- Risk: high
- Surfaces: security

### Step 6: The handsfree skill

- Status: built; no criteria were written or signed off
- Serves: R12, R14, R15
- Blocked by: Step 1
- Owns: `plugins/jz/skills/handsfree/`, `plugins/jz/skills/coordinate/`, the question tier mark and round files in `plugins/jz/skills/grill/SKILL.md` and its evals
- You see: `grill` started through `handsfree` produces a spec whose decisions are numbered with every pick, an ADR-tier decision shows three picks, and `coordinate` no longer has a Modes section
- ADRs: none
- Review gate: owner reviews before merge
- Risk: medium
- Surfaces: none

### Step 7: Intake

- Status: built; no criteria were written or signed off
- Serves: R9, R10, R11, R14
- Blocked by: Step 4, Step 6
- Owns: `plugins/jz/skills/intake/`
- You see: a typed bug report produces a one-step spec with a criterion seen failing, the factory refuses that spec until the owner approves it, and replying with a number and letter rewrites the steps that decision affects
- ADRs: none
- Review gate: owner reviews before merge
- Risk: medium
- Surfaces: none

### Step 8: Documentation

- Status: built; no criteria were written or signed off
- Serves: R1, R9
- Blocked by: Step 5, Step 7
- Owns: `README.md`, `AUTHORING.md`
- You see: the README's first-session walkthrough names both flows and says when to use each
- ADRs: none
- Review gate: none
- Risk: low
- Surfaces: none

### Step 9: Red-line guard and house rule

- Status: not started
- Serves: R18
- Blocked by: none
- Owns: `plugins/jz/hooks/guards/red_lines.py`, `plugins/jz/hooks/guard.py`, `plugins/jz/hooks/test-hooks.sh`, `plugins/jz/rules/decisions.md`, the Enforcement table in `AUTHORING.md`
- You see: `npm publish`, `gh release create v1`, `git push --tags`, `terraform apply` and `pulumi up` are each denied with a one-line reason, locally and in a cloud session, while an ordinary branch push, `pulumi preview` and `rm tests/session_test.py` still pass
- ADRs: none
- Review gate: owner reviews before merge (D17); built through `coordinate`, not the factory
- Risk: medium
- Surfaces: security

### Step 10: Worker ceiling

- Status: not started
- Serves: R16
- Blocked by: none
- Owns: the plan command of `plugins/jz/skills/factory/scripts/job`, the job script's tests
- You see: `job plan` on a repository whose `factory.json` sets concurrency 20 is refused with one line naming `concurrency`, 20 and the cap of 15, and creates nothing
- ADRs: none
- Review gate: none
- Risk: low
- Surfaces: none

### Step 11: Rerun a failed check

- Status: not started
- Serves: R21
- Blocked by: none
- Owns: `plugins/jz/skills/factory/scripts/factorylib.py`, `plugins/jz/skills/factory/scripts/gate`, the gate's tests
- You see: a check that fails once and then passes leaves `GATE: PASS` with the check marked flaky in `checks.md`, and both runs in `checks.log`
- ADRs: none
- Review gate: none
- Risk: medium
- Surfaces: none

### Step 12: Infrastructure breaker and set aside

- Status: not started
- Serves: R6, R7, R17
- Blocked by: Step 10, Step 11
- Owns: the next, advance and status commands and the `set-aside` stage of `plugins/jz/skills/factory/scripts/job`, the diff-base run of a failed check in `plugins/jz/skills/factory/scripts/factorylib.py`, `plugins/jz/skills/factory/config.json`, the job script's tests, Steps 2, 5, 6 and 8 of `plugins/jz/skills/factory/SKILL.md`
- You see: a run where two jobs stay red after their last round keeps starting jobs and lists both as set aside with a reason, and a run where the gate errors twice in a row, or a check fails on both a job's head and its diff base twice in a row, prints `stop` naming the infrastructure failures
- ADRs: none
- Review gate: none
- Risk: high
- Surfaces: none

### Step 13: Per-run lessons

- Status: not started
- Serves: R19
- Blocked by: Step 12
- Owns: `plugins/jz/skills/factory/template-builder.md`, the lessons part of `plugins/jz/skills/factory/SKILL.md`, the `job lesson` command and the lessons path in the build-round lines of `plugins/jz/skills/factory/scripts/job`, the job script's tests, `plugins/jz/skills/improve/SKILL.md`, the evals of both skills
- You see: a run where the same gate failure happens in two rounds ends with one line in `lessons.md`, the next builder's brief names the file, and `improve` after the run offers that line as a house rule
- ADRs: none
- Review gate: none
- Risk: medium
- Surfaces: none

### Step 14: End-of-run briefing

- Status: not started
- Serves: R20
- Blocked by: Step 13
- Owns: Steps 9 and 10 of `plugins/jz/skills/factory/SKILL.md`, the `job brief` command of `plugins/jz/skills/factory/scripts/job`, `plugins/jz/skills/factory/template-builder.md`, `plugins/jz/skills/factory/template-approver.md`, the factory's evals
- You see: a finished run with one job done, one set aside and one waiting ends with the `status` table and a briefing of at most 100 words naming each, with a recommendation, risks and commands for the waiting one and `unknown` for a fact not checked
- ADRs: none
- Review gate: none
- Risk: low
- Surfaces: none

### Step 15: Task restatement in the spec template

- Status: not started
- Serves: R22
- Blocked by: none
- Owns: `plugins/jz/skills/grill/template-spec.md`, `plugins/jz/skills/grill/SKILL.md`, `plugins/jz/skills/grill/evals/evals.json`, `plugins/jz/skills/intake/template-approval.md`
- You see: a spec written by `grill` opens with a Task section of at most three lines, and the intake approval screen shows it
- ADRs: none
- Review gate: none
- Risk: low
- Surfaces: none
