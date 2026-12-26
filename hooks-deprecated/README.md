# Deprecated hooks

Two compaction hooks and the module behind them, kept for reference and wired
into nothing.

| File | Event | What it did |
|---|---|---|
| `pre-compact.sh` | PreCompact | Told the summary what to keep, and named the folder of each flow this session marked as running |
| `resume-after-compact.sh` | SessionStart, matcher `compact` | Sent the session back to those folders after a compaction |
| `flows.py` | | Found the folders by their `flow.md` markers |

Only the skills in [skills-deprecated/](../skills-deprecated/README.md) write
those markers. Without them the hooks print a general reminder to keep the
branch, the task list and open questions, which a compaction summary covers
already. The part worth keeping, writing each decision to a file as it is
agreed, is a line in `plugins/jz/rules/decisions.md`. The house rules still
arrive after a compaction, because `load-house-rules.sh` runs on every
SessionStart.

To run them again, register the two scripts by absolute path under `hooks` in
your own `~/.claude/settings.json`. `make test-deprecated` runs their suite.
