# <Short title of the decision>

Sign-off: <the git user.name of the person who chose, or the coordinator's model family with no version, such as Opus>
<A family sign-off only: Opinions: coordinator <pick> (<model family>); worker <pick> (<model family>); reviewer <pick> (<model family>)>

<One to three sentences: the context, what was decided, and why.>

<!--
File name: docs/adr/NNNN-<slug>.md, numbered one above the highest existing.

Write an ADR only when all three hold:
1. Hard to reverse: changing the decision later costs something real.
2. Surprising without context: a future reader would wonder why it was done this way.
3. A real trade-off: there were genuine alternatives and one was picked for specific reasons.

Sign-off is always present and never edited later. A person's choice reads
their `git config user.name`, for example `Sign-off: Jane Doe`, with no
Opinions line. A decision made without the owner names the model family of
the coordinator that decided it, one word such as `Opus`, `Sonnet` or
`Codex`, never the version. The Opinions line under it lists every pick that
was asked, in this order: the coordinator's own, the worker's (the asking
skill's session), then one `reviewer` entry per second opinion. Each family
is the one that session reported for itself, never assumed; one that did not
report reads `unreported`. For example
`Opinions: coordinator B (Opus); worker B (Sonnet); reviewer A (Codex)`.
Someone who disagrees with a family sign-off writes a new ADR that
supersedes it.

Optional sections, only when they add something:
- Status frontmatter (proposed, accepted, deprecated, superseded by ADR-NNNN) when decisions get revisited.
- Considered options, when the rejected alternatives are worth remembering.
- Consequences, when a downstream effect is not obvious.

What qualifies: architectural shape, integration patterns between contexts, technology choices with lock-in, boundary and scope decisions (the explicit no is as valuable as the yes), deliberate deviations from the obvious path, constraints not visible in the code, rejected alternatives whose rejection is not obvious.
Delete this comment before saving.
-->
