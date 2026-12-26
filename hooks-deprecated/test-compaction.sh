#!/usr/bin/env bash
# Regression suite for the deprecated compaction hooks. Builds throwaway repos
# with flow markers and checks what each hook prints for them.
set -uo pipefail

HOOK_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
FIXTURE="$(mktemp -d)"
trap 'rm -rf "$FIXTURE"' EXIT
fail=0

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
