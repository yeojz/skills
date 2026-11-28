# Context

Vocabulary for this repository. Terms only, no implementation.

| Term | Meaning | Avoid |
|---|---|---|
| Owner | The person who signs off specs and merges into the default branch | user, human |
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
| Red line | A command denied in every session by matching its text: npm or pnpm publish, a GitHub release, a tag push, a Terraform apply | forbidden command |
| Lesson | A one-line entry in a run's `lessons.md` on a mistake seen twice and how to handle it next time | learning, note |
| Briefing | The at most 100 words after the `status` table at the end of a run | summary, report |
