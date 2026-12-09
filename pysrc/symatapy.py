# This file is part of SymataSyntax.jl. MIT license: see LICENSE.md.
"""
Python helpers for SymataSyntax.jl.

SymataSyntax drives Mathics3 (the Python package ``mathics``) from Julia. The
read-eval-print loops are written in Julia. This module has only the two pieces that
must be Python classes:

- ``PromptFeeder`` gives the Mathics3 parser lines typed at the terminal;
- ``MessageCollector`` receives Mathics3 messages and ``Print`` output.
"""

import os
import sys

from mathics.core.evaluation import Output
from mathics.core.parser import MathicsLineFeeder
from mathics.core.symbols import strip_context

# Characters that end a symbol name, for completion. `$` and the context mark ` are
# parts of names; `_` starts a pattern.
_NAME_DELIMITERS = " \t\n()[]{},;:+-*/^=<>!?@#%&|~'\"_\\."

# Readline treats text between these two characters as taking no space on the screen.
_RL_HIDE_START, _RL_HIDE_END = "\001", "\002"


def _use_color():
    return (
        sys.stdout.isatty()
        and os.environ.get("TERM") != "dumb"
        and "NO_COLOR" not in os.environ
    )


class PromptFeeder(MathicsLineFeeder):
    """
    Read Mathematica-syntax input from the terminal for the Mathics3 parser.

    Julia calls ``begin_input(n)`` before each input. The first line is read after the
    prompt ``In[n]:= ``, and further lines of an incomplete expression after a blank
    prompt of the same width. An empty line ends the input.

    In a terminal, lines are read with GNU readline, if Python has it: this gives line
    editing, history, and completion of the names in ``definitions`` with TAB.
    """

    def __init__(self, definitions, color=None):
        super().__init__("<stdin>")
        self.definitions = definitions
        self.number = 1
        self.color = _use_color() if color is None else color
        self.readline = None
        if sys.stdin.isatty() and sys.stdout.isatty():
            try:
                import readline
            except ImportError:  # For example, on Windows
                pass
            else:
                self.readline = readline
        self._matches = []

    def begin_input(self, n):
        """Start reading a new input, numbered ``n`` in the prompt."""
        self.number = n
        self.lineno = 0

    def prompt(self):
        text = "In[{}]:= ".format(self.number)
        if self.lineno > 0:
            return " " * len(text)
        if not self.color:
            return text
        start, end = "\033[32m", "\033[39m"  # green, then the default color
        if self.readline is not None:
            start = _RL_HIDE_START + start + _RL_HIDE_END
            end = _RL_HIDE_START + end + _RL_HIDE_END
        return start + text + end

    def feed(self):
        if self.readline is not None:
            self._set_up_completion()
        # input() uses readline once the module is imported. It raises EOFError at the end
        # of input (ctrl-d).
        line = input(self.prompt())
        self.lineno += 1
        if line == "":
            return ""  # tells the parser that the input has ended
        return line + "\n"

    def empty(self):
        return False

    # Completion of names. Readline's settings are global, so they are set before each line.

    def _set_up_completion(self):
        rl = self.readline
        rl.set_completer(self.complete)
        rl.set_completer_delims(_NAME_DELIMITERS)
        if "libedit" in (rl.__doc__ or ""):  # macOS
            rl.parse_and_bind("bind ^I rl_complete")
        else:
            rl.parse_and_bind("tab: complete")

    def complete(self, text, state):
        """The readline completer: return the ``state``-th name that starts with ``text``."""
        try:
            if state == 0:
                names = self.definitions.get_matching_names(text + "*")
                if "`" not in text:
                    names = {strip_context(name) for name in names}
                self._matches = sorted(names)
            if state < len(self._matches):
                return self._matches[state]
        except Exception:  # readline would hide the error and stop completing
            pass
        return None


class MessageCollector(Output):
    """
    Receive Mathics3 messages and ``Print`` output.

    By default, keep them, and ``take()`` returns them: Julia prints them, in order with
    its own output. With ``echo=True``, print them at once, so that ``Print`` shows
    progress during a long evaluation.
    """

    def __init__(self, echo=False):
        self.echo = echo
        self.pending = []

    def out(self, out):
        text = str(out)
        if self.echo:
            print(text, flush=True)
        else:
            self.pending.append(text)

    def take(self):
        """Return the kept messages, and forget them."""
        texts, self.pending = self.pending, []
        return texts
