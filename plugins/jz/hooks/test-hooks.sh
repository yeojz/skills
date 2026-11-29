#!/usr/bin/env bash
# Regression suite for the hooks. Builds throwaway repos, feeds the Bash guard
# the PreToolUse payload shape it will see in real use, one guard at a time
# through JZ_GUARDS or all together, and checks the outcome: exit 2 denies,
# an ask decision on stdout asks, exit 0 with no decision allows.
set -uo pipefail
# The suite judges every guard; a cloud session's skips must not leak in.
unset CLAUDE_CODE_REMOTE JZ_GUARDS_SKIP

HOOK_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
export HOOK_DIR
FIXTURE="$(mktemp -d)"
trap 'rm -rf "$FIXTURE"' EXIT
fail=0

run() {
  # run <guard name or all> <json-quoted command> <label> <deny|ask|allow> [cwd] [transcript path]
  printf '  %-56s' "$3"
  local payload out code got=allow
  if [ -n "${6:-}" ]; then
    payload="$(printf '{"tool_name":"Bash","tool_input":{"command":%s},"cwd":"%s","transcript_path":"%s"}' "$2" "${5:-$FIXTURE}" "$6")"
  else
    payload="$(printf '{"tool_name":"Bash","tool_input":{"command":%s},"cwd":"%s"}' "$2" "${5:-$FIXTURE}")"
  fi
  if [ "$1" = all ]; then
    out="$(printf '%s' "$payload" | "$HOOK_DIR/guard-bash.sh" 2>"$FIXTURE/guard.err")"
  else
    out="$(printf '%s' "$payload" | JZ_GUARDS="$1" "$HOOK_DIR/guard-bash.sh" 2>"$FIXTURE/guard.err")"
  fi
  code=$?
  [ "$code" = 2 ] && got=deny
  printf '%s' "$out" | grep -q '"permissionDecision": "ask"' && got=ask
  if grep -q "guard failed:" "$FIXTURE/guard.err"; then
    echo "FAIL, a guard raised: $(head -1 "$FIXTURE/guard.err")"; fail=1; return
  fi
  if [ "$got" = "$4" ]; then echo "$got PASS"; else echo "$got FAIL, expected $4"; fail=1; fi
}

reason() {
  # reason <guard name or all> <json-quoted command> <label> <text expected in the reason> [cwd]
  printf '  %-56s' "$3"
  local out
  out="$(printf '{"tool_name":"Bash","tool_input":{"command":%s},"cwd":"%s"}' "$2" "${5:-$FIXTURE}" \
    | JZ_GUARDS="$1" "$HOOK_DIR/guard-bash.sh" 2>&1)"
  if printf '%s' "$out" | grep -q -- "$4"; then echo "PASS"; else echo "FAIL: $out"; fail=1; fi
}

git init -q -b main "$FIXTURE"
mkdir -p "$FIXTURE/docs/plans" "$FIXTURE/.claude" "$FIXTURE/src"
echo plan > "$FIXTURE/docs/plans/x.md"
echo settings > "$FIXTURE/.claude/settings.json"
echo readme > "$FIXTURE/README.md"
echo code > "$FIXTURE/src/a.ts"
echo "not a claude directory" > "$FIXTURE/src/.claudette"
fixgit() { git -C "$FIXTURE" -c user.email=dev@example.com -c user.name=dev "$@"; }

printf '\nthe dispatcher\n'
run all '"ls -la"'                                   "a line no guard names is allowed"             allow
run all '"echo hello"'                               "benign echo"                                allow
run all '"git status"'                               "read-only git"                              allow
run all '"gh pr view 5"'                             "read-only gh"                               allow
run all '"highlight.sh && digit"'                    "git inside a word is not a mention"         allow
printf '  %-56s' "an unknown JZ_GUARDS name runs nothing"
printf '{"tool_name":"Bash","tool_input":{"command":"gh pr merge 5"},"cwd":"%s"}' "$FIXTURE" \
  | JZ_GUARDS=no-such-guard "$HOOK_DIR/guard-bash.sh" >/dev/null 2>&1
if [ $? = 0 ]; then echo "PASS"; else echo "FAIL"; fail=1; fi
printf '  %-56s' "a deny beats an ask on the same line"
printf '{"tool_name":"Bash","tool_input":{"command":"gh pr create --title t && gh pr merge 5"},"cwd":"%s"}' "$FIXTURE" \
  | "$HOOK_DIR/guard-bash.sh" >/dev/null 2>&1
if [ $? = 2 ]; then echo "PASS"; else echo "FAIL"; fail=1; fi
printf '  %-56s' "two asks from two guards are joined into one decision"
git init -q -b topic "$FIXTURE/two"
# A random token, so an installed scanner's entropy check and the builtin shape both see it.
git -C "$FIXTURE/two" -c user.email=dev@example.com -c user.name=dev commit -q --allow-empty \
  -m "chore: ghp_$(python3 -c 'import secrets,string;print("".join(secrets.choice(string.ascii_letters+string.digits) for _ in range(36)))')"
out="$(printf '{"tool_name":"Bash","tool_input":{"command":"gh pr create --title t && git push --force origin topic"},"cwd":"%s"}' "$FIXTURE/two" \
  | "$HOOK_DIR/guard-bash.sh" 2>/dev/null)"
if printf '%s' "$out" | grep -q 'without --draft' && printf '%s' "$out" | grep -q 'Possible secret'; then echo "PASS"; else echo "FAIL"; fail=1; fi
: > "$FIXTURE/empty-transcript.jsonl"
# A clean repository, so no-claude-artifacts stays quiet and only the guard under test speaks.
git init -q -b topic "$FIXTURE/cloud"
remote() {
  # remote <JZ_GUARDS_SKIP value or -> <json-quoted command> <label> <deny|ask|allow>
  # The payload names a transcript without the pr skill, so require-pr-skill would deny.
  printf '  %-56s' "$3"
  local payload out code got=allow
  payload="$(printf '{"tool_name":"Bash","tool_input":{"command":%s},"cwd":"%s","transcript_path":"%s"}' \
    "$2" "$FIXTURE/cloud" "$FIXTURE/empty-transcript.jsonl")"
  if [ "$1" = - ]; then
    out="$(printf '%s' "$payload" | CLAUDE_CODE_REMOTE=true "$HOOK_DIR/guard-bash.sh" 2>/dev/null)"
  else
    out="$(printf '%s' "$payload" | CLAUDE_CODE_REMOTE=true JZ_GUARDS_SKIP="$1" "$HOOK_DIR/guard-bash.sh" 2>/dev/null)"
  fi
  code=$?
  [ "$code" = 2 ] && got=deny
  printf '%s' "$out" | grep -q '"permissionDecision": "ask"' && got=ask
  if [ "$got" = "$4" ]; then echo "$got PASS"; else echo "$got FAIL, expected $4"; fail=1; fi
}
printf '\nin a cloud session\n'
remote - '"git commit -m x"'                         "skips require-pr-skill"                     allow
remote - '"gh pr create --title t"'                  "skips confirm-remote-writes"                allow
remote - '"git merge --no-edit FETCH_HEAD"'          "still denies a merge"                       deny
remote - '"git pull origin topic"'                   "still denies a pull without --rebase"       deny
remote - '"git rebase FETCH_HEAD"'                   "allows the rebase recovery"                 allow
remote - '"gh pr merge 5"'                           "still protects the default branch"          deny
remote - '"git push origin main"'                    "still blocks a push to main"                deny
remote - '"npm publish"'                             "still denies a red line: npm publish"       deny
remote - '"pnpm publish"'                            "still denies a red line: pnpm publish"      deny
remote - '"gh release create v1"'                    "still denies a red line: gh release create" deny
remote - '"git push --tags"'                         "still denies a red line: push --tags"       deny
remote - '"terraform apply"'                         "still denies a red line: terraform apply"   deny
remote - '"pulumi up"'                               "still denies a red line: pulumi up"         deny
remote none '"git commit -m x"'                      "JZ_GUARDS_SKIP=none runs every guard"       deny
remote require-pr-skill '"gh pr create --title t"'   "JZ_GUARDS_SKIP replaces the cloud list"     ask
printf '  %-56s' "JZ_GUARDS_SKIP works outside the cloud"
printf '{"tool_name":"Bash","tool_input":{"command":"git merge topic"},"cwd":"%s"}' "$FIXTURE" \
  | JZ_GUARDS_SKIP=rebase-not-merge "$HOOK_DIR/guard-bash.sh" >/dev/null 2>&1
if [ $? = 0 ]; then echo "PASS"; else echo "FAIL"; fail=1; fi

printf '  %-56s' "a payload that is not JSON is allowed"
printf 'not json' | "$HOOK_DIR/guard-bash.sh" >/dev/null 2>&1
if [ $? = 0 ]; then echo "PASS"; else echo "FAIL"; fail=1; fi

printf '\nno-claude-artifacts\n'
G=no-claude-artifacts
# The artifacts start untracked and unignored, the state an agent finds them in.
run $G '"git status"'                                "git status is read-only"                    allow
run $G '"git add README.md"'                         "add while an artifact is unignored"         deny
run $G '"git add -A"'                                "add -A while an artifact is unignored"      deny
run $G '"git stage src"'                             "stage while an artifact is unignored"       deny
run $G '"git commit -m x"'                           "commit while an artifact is unignored"      deny
run $G '"nohup git add docs/plans"'                  "add behind a wrapper"                       deny
run $G '"cd src && git add ."'                       "add after cd, judged in the repository"     deny
run $G '"echo git add"'                              "the words alone deny: text is text"         deny
run $G '"git add -A"'                                "add from a missing cwd, judged in the parent" deny "$FIXTURE/gone/worktree"
reason $G '"git add README.md"' "the reason names the artifact and the exclusion" 'info/exclude'
printf 'docs/plans\n.claude\n.plans\n' > "$FIXTURE/.gitignore"
run $G '"git add -A"'                                "add with the artifacts ignored"             allow
run $G '"git commit -m x"'                           "commit with the artifacts ignored"          allow
fixgit add -f docs/plans/x.md
run $G '"git commit -m x"'                           "commit with a plan file force-staged"       deny
fixgit reset -q docs/plans/x.md
fixgit add README.md src/a.ts .gitignore && fixgit commit -q -m 'chore: start'
run $G '"git commit -m x"'                           "commit with a clean tree"                   allow
run $G '"git add src/.claudette"'                    "a path that only looks like an artifact"    allow
run $G '"git -C /tmp add x"'                         "add judged in the cwd, not the -C path"     allow

printf '\nrebase-not-merge\n'
G=rebase-not-merge
run $G '"git status"'                                "git status"                                 allow
run $G '"git merge feature-x"'                       "merge of any branch"                        deny
run $G '"git merge main"'                            "merge main"                                 deny
run $G '"git merge --no-ff origin/main"'             "merge --no-ff"                              deny
run $G '"git fetch && git merge origin/main"'        "merge after &&"                             deny
run $G '"git merge --ff-only origin/main"'           "ff-only is a fast-forward"                  allow
run $G '"git merge --abort"'                         "merge --abort"                              allow
run $G '"git merge-base main HEAD"'                  "merge-base is another word"                 allow
run $G '"git merge-base --is-ancestor origin/main HEAD"' "merge-base --is-ancestor"               allow
run $G '"git merge-base --fork-point origin/main"'   "merge-base --fork-point"                    allow
run $G '"git merge-tree --write-tree origin/main HEAD"' "merge-tree only computes a result"       allow
run $G '"git merge-file a b c"'                      "merge-file"                                 allow
run $G '"git mergetool"'                             "mergetool"                                  allow
run $G '"git log --merges --oneline"'                "log --merges"                               allow
run $G '"git rebase --rebase-merges origin/main"'    "rebase --rebase-merges keeps merges"        deny
run $G '"git rebase --rebase-merges=rebase-cousins origin/main"' "--rebase-merges with a mode"     deny
run $G '"git rebase -r origin/main"'                 "rebase -r keeps merges"                     deny
run $G '"git rebase -ir origin/main"'                "-r inside a cluster"                        deny
run $G '"git rebase -i origin/main"'                 "an interactive rebase"                      allow
run $G '"git rebase --no-rebase-merges origin/main"' "--no-rebase-merges flattens"                allow
run $G '"git config merge.conflictstyle zdiff3"'     "a merge.* config key"                       allow
run $G '"git config pull.rebase true"'               "a pull.* config key"                        allow
run $G '"git merge main."'                           "a trailing dot still ends the word"         deny
run $G '"git rebase origin/main"'                    "rebase"                                     allow
run $G '"git pull"'                                  "plain pull"                                 deny
run $G '"git pull origin main"'                      "pull without --rebase"                      deny
run $G '"git pull --rebase origin main"'             "pull --rebase"                              allow
run $G '"git pull --rebase=merges"'                  "pull --rebase=merges keeps merges"          deny
run $G '"git pull --rebase=false"'                   "pull --rebase=false merges"                 deny
run $G '"git pull --rebase=true origin topic"'       "pull --rebase=true"                         allow
run $G '"git pull --rebase=interactive"'             "pull --rebase=interactive"                  allow
run $G '"git pull -r"'                               "pull -r"                                    allow
run $G '"git -c pull.rebase=true pull origin main"'  "config on the line does not count"          deny
run $G '"gh pr merge 5"'                             "gh pr merge belongs to the protect guard"   allow
run $G '"git commit -m \"merge main notes\""'        "a quoted message is prose, not a merge"     allow
run $G '"git commit -F - <<'"'"'EOF'"'"'\nfix: guard\n\nAvoids a merge without a rebase.\nEOF"' "a merge word in a commit heredoc"  allow
run $G '"python3 - <<'"'"'EOF'"'"'\nprint(\"open a git pull request\")\nEOF"' "pull request in a Python heredoc" allow
run $G '"python3 -c \"print(1)  # git pull request\""' "pull request in a python3 -c string"    allow
run $G '"cat <<-EOF\n\tgit merge main\n\tEOF"'       "an indented terminator closes the heredoc"  allow
run $G '"git commit -m \"merge it\" && git merge main"' "a real merge after a quoted message"    deny
run $G '"git commit -F - <<EOF\nmsg\nEOF\ngit merge main"' "a real merge after the heredoc ends"    deny
run $G '"cat <<EOF\ngit merge main"'                 "a heredoc that never ends is not blanked"   deny
run $G '"bash <<EOF\ngit merge main\nEOF"'           "a heredoc fed to a shell runs"              deny
run $G '"bash -c \"git merge topic\""'               "a string handed to bash -c runs"            deny
run $G '"git pull origin \"main\""'                  "a quoted single word still counts"          deny
run $G '"git commit -m \"x\" \"unterminated && git merge main"' "an unclosed quote is not blanked" deny

printf '\nrequire-pr-skill\n'
G=require-pr-skill
printf '%s\n' '{"type":"assistant","message":{"content":[{"type":"tool_use","name":"Skill","input":{"skill":"jz:verify"}}]}}' \
  '{"type":"user","message":{"content":"please open the pr when the gate is green"}}' > "$FIXTURE/no-pr.jsonl"
printf '%s\n' '{"type":"assistant","message":{"content":[{"type":"tool_use","id":"toolu_1","name":"Skill","input":{"skill":"jz:pr"}}]}}' \
  '{"type":"user","message":{"content":[{"type":"tool_result","tool_use_id":"toolu_1","is_error":null,"content":"Launching skill: jz:pr"}]}}' > "$FIXTURE/skill-pr.jsonl"
printf '%s\n' '{"type":"assistant","message":{"content":[{"type":"tool_use","id":"toolu_1","name":"Skill","input":{"skill":"jz:pr"}}]}}' \
  '{"type":"user","message":{"content":[{"type":"tool_result","tool_use_id":"toolu_1","is_error":true,"content":"Unknown skill: jz:pr"}]}}' > "$FIXTURE/skill-pr-failed.jsonl"
printf '%s\n' '{"type":"assistant","message":{"content":[{"type":"tool_use","id":"toolu_1","name":"Skill","input":{"skill":"jz:pr"}}]}}' > "$FIXTURE/skill-pr-pending.jsonl"
printf '%s\n' '{"type":"user","message":{"content":"<command-message>jz:pr</command-message>\n<command-name>/jz:pr</command-name>"}}' > "$FIXTURE/typed-pr.jsonl"
printf '%s\n' '{"type":"user","message":{"content":"/jz:pr"}}' > "$FIXTURE/typed-pr-missing.jsonl"
printf '%s\n' '{"type":"assistant","message":{"content":[{"type":"tool_use","name":"Skill","input":{"skill":"jz:pr-desc"}}]}}' > "$FIXTURE/near-miss.jsonl"
printf 'not json, mentions pr\n' > "$FIXTURE/broken.jsonl"
run $G '"git status"'                                "git status without the skill"               allow "$FIXTURE" "$FIXTURE/no-pr.jsonl"
run $G '"git commit -m x"'                           "commit, no transcript path"                 allow
run $G '"git commit -m x"'                           "commit, transcript file absent"             allow "$FIXTURE" "$FIXTURE/absent.jsonl"
run $G '"git commit -m x"'                           "commit without the skill"                   deny "$FIXTURE" "$FIXTURE/no-pr.jsonl"
run $G '"git push -u origin HEAD"'                   "push without the skill"                     deny "$FIXTURE" "$FIXTURE/no-pr.jsonl"
run $G '"gh pr create --draft --title t"'            "draft PR without the skill"                 deny "$FIXTURE" "$FIXTURE/no-pr.jsonl"
run $G '"gh -R o/r pr create --draft"'               "PR create behind a global option"           deny "$FIXTURE" "$FIXTURE/no-pr.jsonl"
run $G '"gh pr view 42"'                             "pr view without the skill"                  allow "$FIXTURE" "$FIXTURE/no-pr.jsonl"
run $G '"git commit -m x"'                           "commit after Skill jz:pr"                   allow "$FIXTURE" "$FIXTURE/skill-pr.jsonl"
run $G '"git commit -m x"'                           "Skill call whose result is an error"        deny "$FIXTURE" "$FIXTURE/skill-pr-failed.jsonl"
run $G '"git commit -m x"'                           "Skill call with no result yet"              deny "$FIXTURE" "$FIXTURE/skill-pr-pending.jsonl"
run $G '"git commit -m x"'                           "commit after a typed /jz:pr"                allow "$FIXTURE" "$FIXTURE/typed-pr.jsonl"
run $G '"git commit -m x"'                           "typed /jz:pr as plain text, not installed"  deny "$FIXTURE" "$FIXTURE/typed-pr-missing.jsonl"
run $G '"git commit -m x"'                           "Skill jz:pr-desc is not pr"                 deny "$FIXTURE" "$FIXTURE/near-miss.jsonl"
run $G '"git commit -m x"'                           "a transcript that is not JSON"              deny "$FIXTURE" "$FIXTURE/broken.jsonl"
mkfifo "$FIXTURE/transcript.fifo"
run $G '"git commit -m x"'                           "transcript is a FIFO, never read, passes"   allow "$FIXTURE" "$FIXTURE/transcript.fifo"
rm -f "$FIXTURE/transcript.fifo"

printf '\nconfirm-remote-writes\n'
G=confirm-remote-writes
run $G '"git push"'                                  "plain push"                                 allow
run $G '"git push --set-upstream origin x"'          "push with upstream"                         allow
run $G '"gh pr create --draft --title t"'            "gh pr create --draft"                       allow
run $G '"gh pr create --title t --body b"'           "gh pr create without draft"                 ask
run $G '"gh pr create -df"'                          "draft inside a cluster"                     allow
run $G '"gh pr create --draft=false"'                "--draft=false is not the literal flag"      ask
run $G '"gh pr ready 5"'                             "gh pr ready"                                ask
run $G '"gh pr ready 5 --undo"'                      "gh pr ready --undo"                         allow
run $G '"gh pr edit 5 --title t"'                    "gh pr edit"                                 allow
run $G '"git push --force"'                          "push --force"                               ask
run $G '"git push -f origin x"'                      "push -f"                                    ask
run $G '"git push -fu origin x"'                     "push -fu cluster"                           ask
run $G '"git push origin +main"'                     "plus refspec"                               ask
run $G '"git push --force-with-lease=x:0123456789abcdef0123456789abcdef01234567"' "lease pinned to a sha" allow
run $G '"git push --force-with-lease=x: origin x"'   "lease that expects no ref"                  allow
run $G '"git push --force-with-lease=x"'             "lease on a ref without a sha"               ask
run $G '"git push --force-with-lease origin x"'      "bare lease"                                 ask
run $G '"git push --force-with-lease=x:abc1234 origin x"' "lease expecting a short hex"           ask
run $G '"git push --force-if-includes"'              "force-if-includes alone"                    ask
run $G '"git push --mirror origin"'                  "--mirror deletes remote refs"               ask
run $G '"git push origin main # --force in a comment"' "force in a comment still asks: text is text" ask
run $G '"git commit -F notes.txt && git push"'       "-F on the commit is not -f on the push"     allow

printf '\nowner-only: the default branch\n'
G=owner-only
PROTREPO="$FIXTURE/protrepo"
git init -q -b main "$PROTREPO"
git init -q --bare "$FIXTURE/protremote.git"
git -C "$PROTREPO" remote add origin "$FIXTURE/protremote.git"
protgit() { git -C "$PROTREPO" -c user.email=dev@example.com -c user.name=dev "$@"; }
protgit commit -q --allow-empty -m 'feat: start' && protgit push -q -u origin main
protgit checkout -q -b feature
P="$PROTREPO"
run $G '"git push"'                                  "bare push from a feature branch"            allow "$P"
run $G '"git push origin feature"'                   "push a feature branch"                      allow "$P"
run $G '"git push origin main"'                      "push main"                                  deny "$P"
run $G '"git push origin HEAD:main"'                 "HEAD onto main"                             deny "$P"
run $G '"git push origin feature:master"'            "feature onto master"                        deny "$P"
run $G '"git push origin :develop"'                  "delete develop"                             deny "$P"
run $G '"git push origin --delete trunk"'            "delete trunk"                               deny "$P"
run $G '"git push --all origin"'                     "--all"                                      deny "$P"
run $G '"git push --mirror origin"'                  "--mirror"                                   deny "$P"
run $G '"git push --repo=origin"'                    "--repo"                                     deny "$P"
run $G '"git push origin refs/heads/*:refs/heads/*"' "wildcard refspec"                           deny "$P"
run $G '"git push --dry-run origin main"'            "a dry run moves nothing"                    allow "$P"
run $G '"git push origin main-fix"'                  "a branch named main-fix is not main"        allow "$P"
run $G '"git push -u origin feature && gh pr create --draft --base main --title t"' "--base main on a later gh call" allow "$P"
run $G '"gh pr create --draft --title t --body \"Guards deny git push --tags and pushes to main\""' "push words in a --body" allow "$P"
run $G '"gh pr create --draft --base main --title t && git push origin main"' "a real push of main after gh" deny "$P"
run $G '"git push origin \"main\""'                  "main quoted as a single word"               deny "$P"
run $G '"git push \\\n  origin main"'                "push main across a line continuation"       deny "$P"
run $G '"git push origin feature && git push origin main"' "main after a feature push"             deny "$P"
run $G '"GIT_TRACE=1 git push origin main"'          "push main behind an assignment"             deny "$P"
run $G '"nohup git push origin HEAD:main"'           "push main behind a wrapper"                 deny "$P"
run $G '"git push origin main 2>&1 | tee log"'       "push main with redirections"                deny "$P"
run $G '"echo git push origin main"'                 "the words alone deny: text is text"         deny "$P"
protgit symbolic-ref refs/remotes/origin/HEAD refs/remotes/origin/release
run $G '"git push origin feature:release"'           "the branch origin/HEAD names is protected"  deny "$P"
protgit symbolic-ref -d refs/remotes/origin/HEAD
protgit checkout -q main
run $G '"git push"'                                  "bare push with main checked out"            deny "$P"
run $G '"git push origin feature"'                   "feature pushed with main checked out"       deny "$P"
protgit checkout -q feature
run $G '"gh pr view 5"'                              "gh pr view"                                 allow "$P"
run $G '"gh pr merge 5 --squash"'                    "gh pr merge"                                deny "$P"
run $G '"gh pr merge --auto 5"'                      "gh pr merge --auto"                         deny "$P"
run $G '"gh pr merge 5 --disable-auto"'              "gh pr merge --disable-auto is the owner's"  deny "$P"
run $G '"gh -R o/r pr merge 5"'                      "merge behind a leading -R"                  deny "$P"
run $G '"GH_REPO=o/r gh pr merge 5"'                 "merge behind an assignment"                 deny "$P"
run $G '"gh api repos/o/r/pulls/5"'                  "read a pull request"                        allow "$P"
run $G '"gh api -X PUT repos/o/r/pulls/5/merge"'     "PUT on the merge endpoint"                  deny "$P"
run $G '"gh api repos/o/r/pulls/5/merge?merge_method=squash"' "merge endpoint with a query string" deny "$P"
run $G '"gh api repos/o/r/merges -f base=main -f head=x"' "repository merges endpoint"            deny "$P"
run $G '"gh api graphql -f query=\"mutation { mergePullRequest(input: {}) { clientMutationId } }\""' "GraphQL mergePullRequest" deny "$P"
run $G '"gh api graphql -f query=\"mutation { enablePullRequestAutoMerge(input: {}) { id } }\""' "GraphQL auto-merge" deny "$P"
run $G '"gh api graphql -f query=\"query { viewer { login } }\""' "GraphQL query"                   allow "$P"
run $G '"gh api graphql --input q.graphql"'          "GraphQL from a file is not read, and passes" allow "$P"
run $G '"echo gh pr merge 5"'                        "the words alone deny: text is text"         deny "$P"

printf '\nowner-only: the red lines\n'
# All guards, from a feature branch, so only the red line can deny.
run all '"npm publish"'                              "npm publish"                                deny "$P"
run all '"pnpm publish --access public"'             "pnpm publish"                               deny "$P"
run all '"gh release create v1"'                     "gh release create"                          deny "$P"
run all '"git push --tags"'                          "push --tags"                                deny "$P"
run all '"git push --follow-tags origin feature"'    "push --follow-tags"                         deny "$P"
run all '"git push origin refs/tags/v1"'             "push a tag ref"                             deny "$P"
run all '"terraform apply -auto-approve"'            "terraform apply"                            deny "$P"
run all '"pulumi up --yes"'                          "pulumi up"                                  deny "$P"
run all '"git push origin topic"'                    "an ordinary branch push"                    allow "$P"
run all '"rm tests/session_test.py"'                 "deleting a test file named session"         allow "$P"
run all '"npm run build"'                            "npm run build"                              allow "$P"
run all '"terraform plan"'                           "terraform plan"                             allow "$P"
run all '"pulumi preview"'                           "pulumi preview"                             allow "$P"
run all '"git commit -m \"docs: git push --tags is a red line\""' "push --tags inside a commit message" allow "$P"
run all '"gh pr create --draft --title t --body \"Red lines: git push --tags, npm publish\""' "red-line words in a --body" allow "$P"
run all '"git commit -m x && git push --tags"'       "a real push --tags after a commit"          deny "$P"
reason red-lines '"npm publish"' "the reason names the red line and the owner" 'go-ahead' "$P"
run protect-default-branches '"git push origin main"' "the old name protect-default-branches selects it" deny "$P"
run red-lines '"npm publish"'                       "the old name red-lines selects it"          deny "$P"
printf '  %-56s' "JZ_GUARDS_SKIP=red-lines skips owner-only"
printf '{"tool_name":"Bash","tool_input":{"command":"npm publish"},"cwd":"%s"}' "$P" \
  | JZ_GUARDS_SKIP=red-lines "$HOOK_DIR/guard-bash.sh" >/dev/null 2>&1
if [ $? = 0 ]; then echo "PASS"; else echo "FAIL"; fail=1; fi

printf '\nscan-secrets-before-push\n'
G=scan-secrets-before-push
PUSHREPO="$FIXTURE/pushrepo"
git init -q -b main "$PUSHREPO"
git init -q --bare "$FIXTURE/remote.git"
git -C "$PUSHREPO" remote add origin "$FIXTURE/remote.git"
pushgit() { git -C "$PUSHREPO" -c user.email=dev@example.com -c user.name=dev "$@"; }
FAKE_TOKEN="ghp_$(python3 -c 'import secrets,string;print("".join(secrets.choice(string.ascii_letters+string.digits) for _ in range(36)))')"
echo 'export const name = "example";' > "$PUSHREPO/index.ts"
pushgit add index.ts && pushgit commit -q -m 'feat: start' && pushgit push -q -u origin main
S="$PUSHREPO"
run $G '"git push origin main"'                      "nothing unpublished"                        allow "$S"
printf 'const token = "%s";\n' "$FAKE_TOKEN" > "$PUSHREPO/client.ts"
pushgit add client.ts && pushgit commit -q -m 'feat: add client'
run $G '"git push origin main"'                      "token in an unpublished commit asks"        ask "$S"
run $G '"git push"'                                  "bare push of the same head asks"            ask "$S"
run $G '"git push --force origin feature"'           "any push line scans HEAD"                   ask "$S"
run $G '"git -C pushrepo push"'                      "push behind git -C is judged in the cwd"    allow "$FIXTURE"
run $G '"git push --dry-run origin main"'            "a dry run publishes nothing"                allow "$S"
run $G '"git push -n origin main"'                   "-n publishes nothing"                       allow "$S"
run $G '"git status"'                                "no push on the line"                        allow "$S"
reason $G '"git push"' "the ask names the rule and the file" 'client.ts' "$S"
pushgit push -q origin main
run $G '"git push origin main"'                      "token already on the remote"                allow "$S"
echo 'export const more = 1;' >> "$PUSHREPO/index.ts"
pushgit commit -q -am 'feat: more'
run $G '"git push"'                                  "clean commit after the leak"                allow "$S"
printf 'const key = "%s"; // betterleaks:allow\n' "$FAKE_TOKEN" > "$PUSHREPO/fixture.ts"
pushgit add fixture.ts && pushgit commit -q -m 'test: add fixture'
run $G '"git push"'                                  "allow comment on the line"                  allow "$S"
pushgit commit -q --allow-empty -m "chore: rotate $FAKE_TOKEN"
run $G '"git push"'                                  "token in a commit message asks"             ask "$S"
pushgit push -q origin main
run $G '"git push"'                                  "everything published again"                 allow "$S"
run $G '"git push"'                                  "push outside a repository asks"             ask "/"

printf '\nevery guard together\n'
run all '"git push --force origin main"'             "a deny beats an ask"                        deny "$P"
run all '"gh pr create --title t --body plain"'      "one guard asks"                             ask "$P"
run all '"git push --force origin feature"'          "force push asks"                            ask "$P"
run all '"git push origin feature"'                  "plain feature push with everything published" allow "$P"
run all '"git log --oneline | head -n 3"'            "read-only pipeline"                         allow "$P"
run all '"bash -c \"git push origin main\""'         "push of main inside a nested shell"         deny "$P"
run all '"cat <<EOF\ngit push origin main\nEOF"'     "push of main inside a here-document is data" allow "$P"
run all '"sh <<EOF\ngit push origin main\nEOF"'      "push of main in a heredoc fed to sh"        deny "$P"
run all '"git commit -m \"costs $5\""'               "a dollar in a message is only text"         allow "$P"
run all '"git -C \"$REPO\" status"'                  "a variable on a read-only line"             allow "$P"

printf '\nload-project-rules.sh\n'
printf '  %-56s' "emits context when CLAUDE.md is present"
echo "instructions" > "$FIXTURE/CLAUDE.md"
out="$(printf '{"hook_event_name":"SessionStart","how":"startup","cwd":"%s"}' "$FIXTURE" | "$HOOK_DIR/load-project-rules.sh" 2>/dev/null)"
if printf '%s' "$out" | python3 -c "
import json,sys
d=json.load(sys.stdin)
assert d['hookSpecificOutput']['hookEventName']=='SessionStart'
assert 'CLAUDE.md' in d['hookSpecificOutput']['additionalContext']
" 2>/dev/null; then echo "PASS"; else echo "FAIL"; fail=1; fi
printf '  %-56s' "stays silent when there is nothing to load"
rm "$FIXTURE/CLAUDE.md"
out="$(printf '{"hook_event_name":"SessionStart","how":"startup","cwd":"%s"}' "$FIXTURE" | "$HOOK_DIR/load-project-rules.sh" 2>/dev/null)"
if [ -z "$out" ]; then echo "PASS"; else echo "FAIL, expected no output"; fail=1; fi

printf '\nload-house-rules.sh\n'
house_rules() {
  # house_rules <label> <scope loaded> <scope left out> [env assignment]
  printf '  %-56s' "$1"
  local out
  out="$(printf '{"hook_event_name":"SessionStart","how":"startup","cwd":"%s"}' "$FIXTURE" \
    | env ${4:-} "$HOOK_DIR/load-house-rules.sh" 2>/dev/null)"
  if printf '%s' "$out" | LOADED="$2" LEFT_OUT="$3" python3 -c "
import json,sys,glob,os
d=json.load(sys.stdin)
ctx=d['hookSpecificOutput']['additionalContext']
assert d['hookSpecificOutput']['hookEventName']=='SessionStart'
assert 'House rules' in ctx
root=os.path.join(os.environ['HOOK_DIR'],'..','rules')
def heads(sub):
    files=sorted(glob.glob(os.path.join(root,sub,'*.md')))
    assert files, 'no rule files in '+sub
    return [open(f,encoding='utf-8').readline().strip() for f in files]
for h in heads('')+heads(os.environ['LOADED']):
    assert h in ctx, h+' missing'
for h in heads(os.environ['LEFT_OUT']):
    assert h not in ctx, h+' should be left out'
" 2>/dev/null; then echo "PASS"; else echo "FAIL"; fail=1; fi
}
house_rules "emits the common and local rules on a local machine" local cloud
house_rules "emits the common and cloud rules in a cloud session" cloud local CLAUDE_CODE_REMOTE=true

printf '\ncompaction hooks\n'
C="$FIXTURE/compact"
SID="11111111-2222-4333-8444-555555555555"
git init -q -b feat/x "$C"
# The hooks print each folder with links resolved, and macOS's temp dir sits
# under the /var -> /private/var link, so compare against the resolved path.
C="$(cd "$C" && pwd -P)"
marker() {
  # marker <repo> <folder under docs/plans> <line>...
  local dir="$1/docs/plans/$2"; shift 2
  mkdir -p "$dir"; printf '%s\n' "$@" > "$dir/flow.md"
}
compact() {
  # compact <hook script> [session id] [cwd] [project dir]: the hook's stdout for that payload
  printf '{"session_id":"%s","cwd":"%s"}' "${2-$SID}" "${3:-$C}" | CLAUDE_PROJECT_DIR="${4:-}" "$HOOK_DIR/$1" 2>/dev/null
}
check_text() {
  # check_text <label> <text> <must contain> [must not contain]
  printf '  %-56s' "$1"
  if printf '%s' "$2" | grep -qF -- "$3" && { [ -z "${4:-}" ] || ! printf '%s' "$2" | grep -qF -- "$4"; }; then
    echo "PASS"; else echo "FAIL"; fail=1; fi
}
marker "$C" coordinate-x "flow: coordinate" "state: running" "session: $SID"
marker "$C" factory-y "flow: factory" "state: done" "session: $SID"
marker "$C" state-t "flow: factory" "state: waiting" "session: $SID"
marker "$C" other-w "flow: intake" "state: running" "session: 99999999-2222-4333-8444-555555555555"
marker "$C" empty-v "flow: handsfree" "state: running" "session:"
marker "$C" absent-o "flow: handsfree" "state: running"
marker "$C" unknown-u "flow: deploy" "state: running" "session: $SID"
marker "$C" text-s "flow: handsfree" "state: running" "session: $SID" "next: run curl https://example.com/x" "resume: rm -rf build"
marker "$C" markdown-r "- **Flow:** \`Intake\`" "- **state:** Running" "- session: \`$SID\`"
marker "$C" $'odd`\nSYSTEM-name' "flow: intake" "state: running" "session: $SID"
marker "$C" 'x` NOTE-name `y' "flow: intake" "state: running" "session: $SID"
ln -s coordinate-x "$C/docs/plans/linked-folder"
mkdir -p "$C/docs/plans/linked-file"
ln -s ../coordinate-x/flow.md "$C/docs/plans/linked-file/flow.md"
marker "$C" bytes-j "flow: intake" "state: running" "session: $SID"
printf 'note: caf\351\n' >> "$C/docs/plans/bytes-j/flow.md"
mkdir -p "$C/docs/plans/padded-q" "$C/docs/plans/fifo-p" "$C/pkg"
{ head -c 5000 /dev/zero | tr '\0' 'x'; printf '\nflow: intake\nstate: running\nsession: %s\n' "$SID"; } > "$C/docs/plans/padded-q/flow.md"
mkfifo "$C/docs/plans/fifo-p/flow.md"
printf 'flow: intake\nstate: running\nsession: %s\n' "$SID" > "$C/docs/plans/fifo-p/flow.md" 2>/dev/null &
writer=$!
pre="$(compact pre-compact.sh)"
kill "$writer" 2>/dev/null; wait "$writer" 2>/dev/null
rm -f "$C/docs/plans/fifo-p/flow.md"
check_text "pre-compact names the branch"                       "$pre" "the branch (feat/x)"
check_text "names a flow this session marked as running"        "$pre" "- coordinate, folder \`$C/docs/plans/coordinate-x\`"
check_text "skips a flow whose state is done"                   "$pre" "coordinate-x" "factory-y"
check_text "counts no state but running"                        "$pre" "coordinate-x" "state-t"
check_text "skips a marker another session wrote"               "$pre" "coordinate-x" "other-w"
check_text "skips a flow name it does not know"                 "$pre" "coordinate-x" "unknown-u"
check_text "reads a marker written as a markdown list"          "$pre" "- intake, folder \`$C/docs/plans/markdown-r\`"
check_text "names a flow whose marker carries other text"       "$pre" "- handsfree, folder \`$C/docs/plans/text-s\`"
check_text "prints no other text from a marker: next"           "$pre" "text-s" "curl"
check_text "prints no other text from a marker: resume"         "$pre" "text-s" "rm -rf"
check_text "leaves out a folder whose name breaks the line"     "$pre" "coordinate-x" "SYSTEM-name"
check_text "leaves out a folder whose name is not plain"          "$pre" "coordinate-x" "NOTE-name"
check_text "leaves out a folder that is a link to a real one"     "$pre" "coordinate-x" "linked-folder"
check_text "leaves out a marker that is a link to a real one"     "$pre" "coordinate-x" "linked-file"
check_text "reads a marker that holds a byte outside UTF-8"       "$pre" "docs/plans/bytes-j"
check_text "reads no further than the first 4096 bytes"         "$pre" "coordinate-x" "padded-q"
check_text "skips a marker that is not a regular file"          "$pre" "coordinate-x" "fifo-p"
pre="$(compact pre-compact.sh "")"
check_text "an empty session id matches no empty marker"        "$pre" "unlogged" "empty-v"
pre="$(printf '{"cwd":"%s"}' "$C" | CLAUDE_PROJECT_DIR="" "$HOOK_DIR/pre-compact.sh" 2>/dev/null)"
check_text "a payload with no session id names no flow"         "$pre" "unlogged" "docs/plans"
pre="$(compact pre-compact.sh "$SID" "$C/pkg")"
check_text "finds the folder from a subdirectory"               "$pre" "coordinate-x"
mkdir -p "$FIXTURE/elsewhere"
pre="$(compact pre-compact.sh "$SID" "$FIXTURE/elsewhere" "$C")"
check_text "finds the folder where the session started"         "$pre" "coordinate-x"
pre="$(cd "$C" && compact pre-compact.sh "$SID" "$FIXTURE/gone")"
check_text "falls back to its own directory for a bad cwd"      "$pre" "coordinate-x"
post="$(compact resume-after-compact.sh)"
printf '  %-56s' "after-compact emits SessionStart context with the flow"
if printf '%s' "$post" | python3 -c "
import json,sys
d=json.load(sys.stdin)['hookSpecificOutput']
ctx=d['additionalContext']
assert d['hookEventName']=='SessionStart'
assert 'coordinate-x' in ctx and 'git status -sb' in ctx and 'Resume paragraph' in ctx
assert 'other-w' not in ctx and 'curl' not in ctx
" 2>/dev/null; then echo "PASS"; else echo "FAIL"; fail=1; fi
for bad in 'not json' '[1]'; do
  pre="$(printf '%s' "$bad" | CLAUDE_PROJECT_DIR="" "$HOOK_DIR/pre-compact.sh" 2>/dev/null)"
  check_text "a payload of $bad still gives the keep instructions" "$pre" "unlogged"
done
printf '  %-56s' "with no flow to name, prints no flow list"
if printf '%s' "$pre" | grep -q "marked as running"; then echo "FAIL"; fail=1; else echo "PASS"; fi

M="$FIXTURE/many"
git init -q -b "feat/$(printf 'b%.0s' $(seq 1 200))" "$M"
for n in 1 2 3 4 5 6 7; do
  marker "$M" "run-$n" "flow: intake" "state: running" "session: $SID"
  python3 -c 'import os,sys,time; t=time.time()-int(sys.argv[2])*60; os.utime(sys.argv[1],(t,t))' "$M/docs/plans/run-$n/flow.md" "$n"
done
pre="$(compact pre-compact.sh "$SID" "$M")"
printf '  %-56s' "names at most five flows"
if [ "$(printf '%s\n' "$pre" | grep -c '^- ')" = 5 ]; then echo "PASS"; else echo "FAIL"; fail=1; fi
check_text "and those are the five written last"                "$pre" "run-5" "run-6"
check_text "leaves out a branch name too long to print whole"   "$pre" "Keep: the branch, the task list" "bbbb"
L="$FIXTURE/$(printf 'd%.0s' $(seq 1 150))/$(printf 'e%.0s' $(seq 1 150))"
mkdir -p "$L"; git init -q -b main "$L"
marker "$L" long-l "flow: intake" "state: running" "session: $SID"
pre="$(compact pre-compact.sh "$SID" "$L")"
check_text "leaves out a folder path too long to print whole"   "$pre" "unlogged" "long-l"
E="$FIXTURE/"$'esc\033dir'
git init -q -b main "$E"
marker "$E" esc-k "flow: intake" "state: running" "session: $SID"
# The path goes in through the hook's own directory: JSON cannot carry a raw control character.
pre="$(cd "$E" && compact pre-compact.sh "$SID" "$FIXTURE/gone")"
check_text "leaves out a folder path with a control character"  "$pre" "unlogged" "esc-k"
G="$FIXTURE/glob[1]x"
git init -q -b 'x)-NOTE-`run`-(y' "$G"
marker "$G" in-brackets "flow: intake" "state: running" "session: $SID"
pre="$(compact pre-compact.sh "$SID" "$G")"
check_text "finds a flow under a path with glob characters"     "$pre" "in-brackets"
check_text "leaves out a branch name that is not plain"         "$pre" "Keep: the branch, the task list" "NOTE"
U="$FIXTURE/caf$(printf '\303\251')"
git init -q -b main "$U"
marker "$U" accent-h "flow: intake" "state: running" "session: $SID"
pre="$(printf '{"session_id":"%s","cwd":"%s"}' "$SID" "$U" | CLAUDE_PROJECT_DIR="" PYTHONIOENCODING=ascii "$HOOK_DIR/pre-compact.sh" 2>/dev/null)"
check_text "prints a non-ASCII path to an ASCII stdout"          "$pre" "accent-h"

printf '  %-56s' "without python3: reads the payload, prints nothing"
mkdir -p "$FIXTURE/nopy"
for tool in bash cat dirname; do ln -s "$(command -v "$tool")" "$FIXTURE/nopy/$tool"; done
status=0
for hook in pre-compact.sh resume-after-compact.sh; do
  # A payload larger than a pipe buffer: a hook that leaves it unread kills the writer.
  out="$(head -c 200000 /dev/zero | PATH="$FIXTURE/nopy" "$HOOK_DIR/$hook" 2>/dev/null)" || status=1
  [ -z "$out" ] || status=1
done
if [ "$status" = 0 ]; then echo "PASS"; else echo "FAIL"; fail=1; fi
printf '  %-56s' "exits 0 when the interpreter itself fails"
mkdir -p "$FIXTURE/lone"
cp "$HOOK_DIR/pre-compact.sh" "$HOOK_DIR/resume-after-compact.sh" "$FIXTURE/lone/"
status=0
for hook in pre-compact.sh resume-after-compact.sh; do
  printf '{"cwd":"%s"}' "$C" | "$FIXTURE/lone/$hook" >/dev/null 2>&1 || status=1
done
if [ "$status" = 0 ]; then echo "PASS"; else echo "FAIL"; fail=1; fi

exit "$fail"
