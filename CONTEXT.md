# Context

Vocabulary for this repository. Terms only, no implementation.

| Term | Meaning | Avoid |
|---|---|---|
| Owner | The person who signs off specs and merges into the default branch | user, human |
| Gate | A condition that must hold before work moves on, proven by output from the commit it is about | check, step |
| Fresh reviewer | A session or subagent that wrote none of the change and was given none of the author's reasoning | second pair of eyes |
| Red line | A command denied in every session by matching its text: npm or pnpm publish, a GitHub release, a tag push, a Terraform apply | forbidden command |
| Deprecated | Kept in the repository and in no install, so no session loads it | archived, legacy |
