# -*- coding: utf-8 -*-
"""
Python helpers for SymataSyntax.jl, for Mathics3 (the Python package ``mathics``).

``TerminalShell`` and ``mathics_shell`` are derived from the terminal interface of
Mathics: ``mathics/main.py`` in Mathics 1.0, now ``mathics/__main__.py`` in Mathics3.
Mathics is Copyright (C) 2011-2026 The Mathics3 Team and is licensed under the GNU
General Public License, version 3 or later. So is this file.

Do not use the interactive loop in ``mathics.__main__``: it installs a Python SIGINT
handler, which would replace Julia's.
"""

import locale
import os
import re
import sys

import mathics_scanner.location
from mathics_scanner.location import ContainerKind

from mathics import settings
from mathics.core.evaluation import Evaluation, Output
from mathics.core.parser import MathicsLineFeeder
from mathics.core.symbols import SymbolNull, strip_context

# `readline` is imported only when a shell runs in a terminal: importing it elsewhere can
# print "Cannot read termcap database".
readline = None


def import_readline():
    global readline
    if readline is None:
        try:
            import readline as rl
        except ImportError:  # For example, on Windows
            return None
        readline = rl
    return readline

COLOR_SCHEMES = {
    "NOCOLOR": (["", "", "", ""], ["", "", "", ""]),
    "LINUX": (
        ["\033[32m", "\033[1m", "\033[22m", "\033[39m"],
        ["\033[31m", "\033[1m", "\033[22m", "\033[39m"],
    ),
    "LIGHTBG": (
        ["\033[34m", "\033[1m", "\033[22m", "\033[39m"],
        ["\033[31m", "\033[1m", "\033[22m", "\033[39m"],
    ),
}


class TerminalShell(MathicsLineFeeder):
    """
    Read Mathematica-syntax input from the terminal, one line at a time.

    The input prompt is ``In[n]:= ``. By default ``n`` is the next Mathics3 line
    number. After ``set_inputno(n)`` it is ``n``: SymataSyntax sets it to Symata's
    line number.

    ``colors`` is "Linux", "LightBG", "NoColor", or None to choose from the terminal.
    """

    def __init__(
        self, definitions, colors=None, want_readline=True, want_completion=True
    ):
        super().__init__([], ContainerKind.STREAM)
        self.input_encoding = locale.getpreferredencoding()
        self.definitions = definitions
        self.lineno = 0
        self.inputno = None

        self.using_readline = (
            want_readline
            and sys.stdin.isatty()
            and sys.stdout.isatty()
            and import_readline() is not None
        )
        self.want_completion = want_completion
        self.completion_candidates = []
        self.ansi_color_re = re.compile("\033\\[[0-9;]+m")

        if colors is None:
            terminal_supports_color = (
                sys.stdout.isatty() and os.getenv("TERM") != "dumb"
            )
            colors = "Linux" if terminal_supports_color else "NoColor"
        if sys.platform == "win32":
            try:
                from colorama import init as colorama_init
            except ImportError:
                colors = "NoColor"
            else:
                colorama_init()

        term_colors = COLOR_SCHEMES.get(colors.upper())
        if term_colors is None:
            raise ValueError(
                "The 'colors' argument must be one of {0} or None".format(
                    list(COLOR_SCHEMES.keys())
                )
            )
        self.incolors, self.outcolors = term_colors

    # Line numbers and prompts

    def get_last_line_number(self):
        return self.definitions.get_line_no()

    def set_inputno(self, n):
        self.inputno = n

    def reset_lineno(self):
        self.lineno = 0

    def get_in_prompt(self):
        if self.inputno is None:
            n = self.get_last_line_number() + 1
        else:
            n = self.inputno
        if self.lineno > 0:
            return " " * len("In[{0}]:= ".format(n))
        return "{1}In[{2}{0}{3}]:= {4}".format(n, *self.incolors)

    def get_out_prompt(self, form=None):
        n = self.get_last_line_number()
        if form:
            return "{1}Out[{2}{0}{3}]//{5}= {4}".format(n, *self.outcolors, form)
        return "{1}Out[{2}{0}{3}]= {4}".format(n, *self.outcolors)

    def to_output(self, text, form=None):
        n = self.get_last_line_number()
        newline = "\n" + " " * len("Out[{0}]= ".format(n))
        if form:
            newline += (len(form) + 2) * " "
        return newline.join(text.splitlines())

    # Output

    def out_callback(self, out):
        print(self.to_output(str(out)), flush=True)

    def print_result(self, result, strict_wl_output=False):
        if result is None or result.last_eval is SymbolNull:
            print("", flush=True)
            return

        form = result.form
        last_eval = result.last_eval
        eval_type = None
        if last_eval is not None:
            try:
                eval_type = last_eval.get_head_name()
            except Exception:
                print(sys.exc_info()[1], flush=True)
                return

        out_str = str(result.result)
        if eval_type == "System`String" and not strict_wl_output:
            out_str = '"' + out_str.replace('"', r"\"") + '"'
        if eval_type == "System`Graph":
            out_str = "-Graph-"

        print(
            self.get_out_prompt(form) + self.to_output(out_str, form) + "\n",
            flush=True,
        )

    # Input

    def read_line(self, prompt):
        if self.using_readline:
            return self.rl_read_line(prompt)
        # Without readline, write the prompt and read the line ourselves, so that the
        # prompt is flushed even when stdout is not a terminal.
        sys.stdout.write(prompt)
        sys.stdout.flush()
        line = sys.stdin.readline()
        if line == "":
            raise EOFError
        return line.rstrip("\n")

    def rl_read_line(self, prompt):
        # Readline settings are global. Two shells may exist, so set the completer
        # for this one each time.
        if self.want_completion:
            readline.set_completer(self.complete_symbol_name)
            # Make _ a delimiter, but not $ or `
            readline.set_completer_delims(" \t\n_~!@#%^&*()-=+[{]}\\|;:'\",<>/?")
            readline.parse_and_bind("tab: complete")
        # Wrap ANSI colour sequences in \001 and \002, so readline
        # knows that they're nonprinting.
        prompt = self.ansi_color_re.sub(lambda m: "\001" + m.group(0) + "\002", prompt)
        return input(prompt)

    def feed(self):
        result = self.read_line(self.get_in_prompt()) + "\n"
        if mathics_scanner.location.TRACK_LOCATIONS:
            self.container.append(self.source_text)
        if result == "\n":
            return ""  # end of input
        self.lineno += 1
        return result

    def empty(self):
        return False

    # Completion of symbol names (Mathics3 names)

    def complete_symbol_name(self, text, state):
        try:
            return self._complete_symbol_name(text, state)
        except Exception:
            # any exception thrown inside the completer gets silently
            # thrown away otherwise
            print("Unhandled error in readline completion")

    def _complete_symbol_name(self, text, state):
        # The readline module calls this function repeatedly,
        # increasing 'state' each time and expecting one string to be
        # returned per call.
        if state == 0:
            self.completion_candidates = self.get_completion_candidates(text)
        try:
            return self.completion_candidates[state]
        except IndexError:
            return None

    def get_completion_candidates(self, text):
        matches = self.definitions.get_matching_names(text + "*")
        if "`" not in text:
            matches = [strip_context(m) for m in matches]
        return matches


class TerminalOutput(Output):
    """Send messages and Print output to the shell, which prints them."""

    def __init__(self, shell):
        self.shell = shell

    def max_stored_size(self, output_settings):
        return None

    def out(self, out):
        return self.shell.out_callback(out)


class CollectOutput(Output):
    """
    Keep messages and Print output as strings. SymataSyntax takes them with
    ``take()`` and prints them from Julia, so that they appear in order with Julia's
    output.
    """

    def __init__(self):
        self.lines = []

    def max_stored_size(self, output_settings):
        return None

    def out(self, out):
        self.lines.append(str(out))

    def take(self):
        lines = self.lines
        self.lines = []
        return lines


def mathics_shell(shell):
    """
    Run a Mathics3 read-eval-print loop in the terminal, with the definitions of
    ``shell``. Return at the end of input (ctrl-d), or on Quit[] or Exit[].
    """
    while True:
        try:
            evaluation = Evaluation(shell.definitions, output=TerminalOutput(shell))
            query = evaluation.parse_feeder(shell)
            if query is None:
                continue
            result = evaluation.evaluate(query, timeout=settings.TIMEOUT)
            if result is not None:
                shell.print_result(result)
        except KeyboardInterrupt:
            print("\nKeyboardInterrupt", flush=True)
        except (SystemExit, EOFError):
            print("", flush=True)
            break
        finally:
            shell.reset_lineno()


def read_and_evaluate(evaluation, text):
    """
    Parse ``text``, evaluate it with Mathics3 and return the result formatted as a
    string. Return None if there is no result (a syntax error, or Null).
    """
    query = evaluation.parse(text)
    if query is None:
        return None
    result = evaluation.evaluate(query, timeout=settings.TIMEOUT)
    if result is None:
        return None
    return result.result
