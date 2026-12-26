# Git and PR workflow

- Check the current branch before the first edit.
- Detect the repo's default branch from `origin` with `git ls-remote --symref origin HEAD`. Never assume it is `main`.
- Create a branch before editing. Never edit on the default branch.
- If you have already edited on the default branch, move the changes onto a new branch before committing.
- Never use a bare `git stash`; the stash is shared across worktrees.

- Write commit subjects as Conventional Commits.
- Write the PR title as a Conventional Commit subject (why: PRs squash-merge into the default branch).
- Keep the commit body to why the change was made, not a list of touched files.

- Limit the PR body to summary, trade-offs, follow-ups and verification, plus requirements and decisions when the branch serves a spec. Verification records the commands that ran, each with its exit code.
- Do not add a test plan section.
- Do not paste chat narrative or session transcript.
- Do not add security-review commentary.
- Do not state a release-type opinion; that decision belongs to the repo owner.
- Open PRs as drafts unless told otherwise.

- Commit as the identity whose credentials push the commit: the owner when the session pushes with the owner's own SSH key or token, otherwise the identity the harness configured. Never set another person's name or email as the author.
- Add attribution lines, such as a co-author trailer or an agent session link, only as the host's own instructions give them; its attribution setting decides whether there are any. Never invent one, and never name a person as co-author who did not ask for it.

- Never stage `.claude/`, `docs/plans/` or `.plans/`.
- Stage only the files you changed for this task. Never `git add -A` blindly.
- Never pass `--no-verify`.
- Fix what the hook reports instead of bypassing it.

- Keep history linear: rebase, never merge a branch in. No `git merge` other than `--ff-only`, no `git pull` without `--rebase`, and no `git rebase --rebase-merges`; the `rebase-not-merge` guard denies the rest.
- Push a branch without asking; it can be withdrawn. Force-push only with `--force-with-lease=<branch>:<sha>`, which fails safe and needs no question. Marking a PR ready and any other force push need a go-ahead that names them, and one go-ahead covers everything it names.
- Never push to the default branch, `main`, `master`, `develop`, `trunk` or whatever `origin/HEAD` names, and never merge a PR or arm auto-merge, even when asked; the owner merges on GitHub. The `protect-default-branches` guard denies both.
- Mark a PR ready only when the go-ahead or the brief named it, and only when `verify`, every CI check and a review by a fresh reviewer who is not the author have all passed on the PR's exact head commit.
- When a ready PR needs rework, mark it back to draft before the first fix commit, and mark it ready again under the rule above once the fix is pushed; the go-ahead that made it ready still covers that. Rework is a change to the diff because a review asked for one, a check failed on a defect, or the scope changed; a rebase or a rerun of a flaky check is not.
- Never force-push without first stating exactly which commits will be discarded.
- Never rewrite history that is already on a shared branch without asking.
- Do not generate a CHANGELOG or migration guide unless asked.
