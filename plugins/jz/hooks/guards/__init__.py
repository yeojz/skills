"""The guards the Bash PreToolUse hook runs, and what they share.

A guard is a module with a NAME and a check(context) function that returns
None to allow the call, Deny(lines) to block it, or Ask(reason) to have the
host confirm it. The dispatcher in ../guard.py hands every guard the same
Context.

A guard reads the command as text. It asks whether a piece of the line
mentions `git` or `gh` and the operation it cares about, as whole words,
and nothing more: no shell parsing, no option tables. Two cheap passes keep
prose out of that match. Here-document bodies, and quoted strings that hold
whitespace (a commit message, a `--body`, a `python3 -c` script), are
blanked, unless a shell, `eval` or `ssh` earlier on the same stretch of
line would run them; a quoted single word such as "main" keeps its
content, since a ref has no spaces. The blanked text is then cut at `&&`,
`||`, `;`, `|`, `&`, parentheses, backticks and newlines, and a guard
judges each piece on its own, so a `--base main` on a later `gh` call does
not count against an earlier `git push`. Unquoted words still count:
`echo git push origin main` is denied, which costs a retry and is the safe
side. What a guard needs to know about the repository it asks git
directly, in the directory the payload names, through one runner that
switches off every program the repository's own configuration could make
git run.
"""

import os
import re
import subprocess

# A whole word: not glued to a letter, digit, underscore or hyphen on either
# side, nor followed by a dot, so `merge` is found in `git merge main` and not
# in `merge-base` or the config key `merge.conflictstyle`.
def word(text):
    return re.compile(r"(?<![\w-])%s(?![\w-]|\.\w)" % re.escape(text))


# A shell, eval or ssh earlier on the same stretch of line: what follows is run, not read.
RUNS_ITS_ARGUMENT = re.compile(r"(?<![\w.-])(?:sh|bash|zsh|dash|ksh|eval|ssh)(?![\w-])[^;&|\n()`]*$")
# `<<EOF`, `<<-EOF`, `<< 'EOF'`, `<<"EOF"`; not the `<<<` here-string.
HEREDOC = re.compile(r"(?<!<)<<-?[ \t]*(['\"]?)([A-Za-z_][\w.-]*)\1")
SEPARATORS = re.compile(r"&&|\|\||[;&|\n()`]")


def run_by_shell(before):
    """Whether the text just before a quote or here-document hands it to a shell on the same line."""
    return RUNS_ITS_ARGUMENT.search(before.rsplit("\n", 1)[-1]) is not None


def blank_heredocs(text):
    """The text with each here-document body emptied, unless a shell reads it.

    The terminator may be indented, as agents write it. A here-document
    whose terminator never comes is left as it is, the safe side.
    """
    out, position = [], 0
    for match in HEREDOC.finditer(text):
        if match.start() < position or run_by_shell(text[:match.start()]):
            continue
        body = text.find("\n", match.end())
        if body < 0:
            continue
        end = re.compile(r"^[ \t]*%s[ \t]*$" % re.escape(match.group(2)), re.M).search(text, body + 1)
        if end is None:
            continue
        out.append(text[position:body + 1])
        position = end.start()
    out.append(text[position:])
    return "".join(out)


def blank_quotes(text):
    """The text with each quoted string that holds whitespace emptied, unless a shell runs it.

    A quoted single word keeps its content without the quotes. A quote that
    never closes leaves the rest of the text as it is, the safe side.
    """
    out, i = [], 0
    while i < len(text):
        quote = text[i]
        if quote not in "'\"" or (i and text[i - 1] == "\\"):
            out.append(quote)
            i += 1
            continue
        j = i + 1
        while j < len(text) and (text[j] != quote or (quote == '"' and text[j - 1] == "\\")):
            j += 1
        if j >= len(text):
            out.append(text[i:])
            break
        inner = text[i + 1:j]
        if run_by_shell("".join(out)):
            out.append(text[i:j + 1])
        elif re.search(r"\s", inner):
            out.append(quote + quote)
        else:
            out.append(inner)
        i = j + 1
    return "".join(out)


def command_text(text):
    """The text a guard matches: continuations joined, here-document bodies and quoted prose blanked."""
    return blank_quotes(blank_heredocs(text.replace("\\\n", " ")))


class Piece:
    """One stretch of the blanked command between shell separators, matched as text."""

    def __init__(self, text):
        self.text = text

    def has(self, *words):
        """Whether the piece names every word given, as whole words."""
        return all(word(text).search(self.text) for text in words)

    def runs(self, *words):
        """Whether the piece mentions git or gh and every word given."""
        return bool(GIT_OR_GH.search(self.text)) and self.has(*words)

    def flag(self, pattern):
        """Whether an option spelled by `pattern` (a regex) stands on its own in the piece."""
        return re.search(r"(?<!\S)(?:%s)(?!\S)" % pattern, self.text) is not None


GIT_OR_GH = re.compile(r"(?<![\w.-])(git|gh)(?![\w-])")
COMMON_DEFAULTS = ("main", "master", "develop", "trunk")
GIT_TIMEOUT_SECONDS = 10
# Configuration that would make a read-only git call run a program from the
# repository's own config: the filesystem monitor, signature display, hooks.
SAFE_CONFIG = ["-c", "core.fsmonitor=false", "-c", "log.showSignature=false", "-c", "core.hooksPath=/dev/null"]


class Deny:
    """Block the call. `lines` go to stderr, the first one the reason."""

    def __init__(self, *lines):
        self.lines = list(lines)


class Ask:
    """Have the host confirm the call, giving `reason`."""

    def __init__(self, reason):
        self.reason = reason


class Context:
    """The PreToolUse payload: the command text, where it runs, and the session transcript.

    `text` is the command as sent. `pieces` are its blanked stretches (see
    the module docstring); has, running and runs search them, and a guard
    that also needs an option reads it from the same piece.
    """

    def __init__(self, event):
        event = event if isinstance(event, dict) else {}
        tool_input = event.get("tool_input")
        command = tool_input.get("command") if isinstance(tool_input, dict) else None
        self.text = command if isinstance(command, str) else ""
        self.pieces = [Piece(part) for part in SEPARATORS.split(command_text(self.text)) if part.strip()]
        self.transcript_path = event.get("transcript_path")
        self.cwd = start_directory(event.get("cwd"))
        self._branch = None

    def has(self, *words):
        """Whether one piece names every word given, as whole words."""
        return any(piece.has(*words) for piece in self.pieces)

    def running(self, *words):
        """The pieces that mention git or gh and every word given."""
        return [piece for piece in self.pieces if piece.runs(*words)]

    def runs(self, *words):
        """Whether one piece mentions git or gh and every word given."""
        return bool(self.running(*words))

    def git(self, *args):
        """The stripped output of a read-only git call in the command's directory, or None when it fails."""
        env = dict(os.environ, GIT_OPTIONAL_LOCKS="0", GIT_TERMINAL_PROMPT="0", GIT_PAGER="cat", GIT_EDITOR="true")
        try:
            out = subprocess.run(["git", "--no-pager", "-C", self.cwd] + SAFE_CONFIG + list(args),
                                 stdin=subprocess.DEVNULL, capture_output=True, text=True, errors="replace",
                                 env=env, timeout=GIT_TIMEOUT_SECONDS)
        except (OSError, subprocess.SubprocessError):
            return None
        return out.stdout.strip() if out.returncode == 0 else None

    @property
    def branch(self):
        """The checked-out branch, or None when detached or outside a repository."""
        if self._branch is None:
            self._branch = self.git("symbolic-ref", "-q", "--short", "HEAD") or ""
        return self._branch or None

    def protected_branches(self):
        """main, master, develop, trunk, and whatever origin/HEAD names."""
        names = set(COMMON_DEFAULTS)
        head = self.git("symbolic-ref", "-q", "--short", "refs/remotes/origin/HEAD")
        if head:
            names.add(head.split("/", 1)[-1])
        return names


def start_directory(cwd):
    """The event's cwd, or its nearest existing ancestor when a removed worktree is still being named, else the process's own."""
    if isinstance(cwd, str) and cwd:
        here = os.path.abspath(cwd)
        while not os.path.isdir(here):
            parent = os.path.dirname(here)
            if parent == here:
                break
            here = parent
        return here
    try:
        return os.getcwd()
    except OSError:
        return os.sep
