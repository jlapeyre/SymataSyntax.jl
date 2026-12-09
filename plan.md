# Plan: get SymataSyntax.jl working again

Written 2026-12-08. I read this repository, the local Symata checkout (`../Symata`: version
0.6.0 plus 19 unreleased commits) and the source of Mathics3 10.0.1. I also ran some tests in
a scratch environment outside this repository (Appendix C). When I wrote it, this file was the
only change made to the repository.

## Status, 2026-12-08: Phases 0, 1 and 3 are done; 0.6.0 is released

Each theme was done on its own branch, merged into `master` with `--no-ff`. Everything was pushed
to GitHub with the 0.6.0 release. Symata is unchanged: I used the registered Symata 0.6.0.

**Release 0.6.0** (after Phase 1, the same day):

- MIT license. The Python code derived from Mathics was rewritten, and the Mathics shell loop
  moved to Julia.
- The README was rewritten.
- `symata-changes.md` describes the changes in Symata.
- The workaround `connect_to_symata()` lets `MmaSyntax()`, `GetMma()` and `Mathics()` work from
  Symata 0.6.0 without changing Symata.
- `SYMATASYNTAX_VERSION` comes from Project.toml. The module docstring was fixed.
- Obsolete files were deleted. GitHub Actions CI was added.
- Tag `v0.6.0`. Registered in LapeyreRegistry.
- The stash was dropped, and merged branches were deleted.

**Phase 0.**

- The uncommitted 2020 change to `src/mathics.jl` (an `add_builtin` experiment) is saved in
  `stash@{0}`, not discarded. Drop it with `git stash drop` if you agree.
- Branch `pythoncall` starts from `upgrade`. This plan is committed.

**Phase 1.** I did steps 1–10 of Section 5.

- From Julia, these work: `mmasyntax_REPL()`, `mathics_REPL()`,
  `mathics_read_evaluate_single_line`, `symata_expr_to_mma_string` and `read_file`.
- From Symata, `MmaSyntax()`, `Mathics()` and `GetMma()` still fail as described in Section 2.3.
  They need Phase 2.
- Tests: 58 tests pass on Julia 1.10.12, 1.12.7 and 1.13.4. CondaPkg supplied Python 3.14.10,
  Mathics3 10.0.1 and SymPy 1.14.0. They also pass on 1.13.4 with a separate Python venv
  (Python 3.13.11, SymPy 1.14.0). Mathics3 10.0.1 is now installed there with pip, which added
  packages and changed none.
- Load times on Julia 1.13:
  - `using Symata`: 2.4 s.
  - `using SymataSyntax`: 2.8 s more.
  - Each of the two Mathics3 sessions: 0.6–0.8 s, on first use.
- Manual checks in a terminal (tmux, Julia 1.13). These work:
  - Mma shell:
    - multi-line input;
    - an empty line;
    - a syntax-error message;
    - `f[x_] := x^2`, then `f[3]`;
    - `%`;
    - arrow-key history;
    - TAB completion;
    - Ctrl-D to leave;
    - Ctrl-C during a Symata computation.
  - Mathics shell:
    - independence from Symata;
    - `Print`;
    - recursion to `f[400]`;
    - `Quit[]` and `Exit[]`, which return to Julia; the Mathics3 session keeps its definitions.
  - Ctrl-C at a prompt, and in the Mathics shell, has problems (Section 10).

Findings:

1. **SymataSyntax cannot be precompiled.** Symata 0.6.0's `__init__` evaluates code into module
   Symata: `@eval pycopy!(...)` in `init_sympy`, and `@eval` in `populate_rewrite_dict`. Julia
   forbids this while it precompiles any package that depends on Symata ("Evaluation into the
   closed module `Symata` breaks incremental compilation"). So SymataSyntax is
   `__precompile__(false)`, and each `using SymataSyntax` prints three `Info` lines about skipping
   precompilation. This needs a fix in Symata, now Phase 2 step 8.
2. **Ctrl-C** (Section 10):
   - At the Mma prompt, Ctrl-C discards the line, but only when you press Enter.
   - Five quick Ctrl-C at a prompt crash Julia.
   - In the Mathics shell, Ctrl-C has no immediate effect. Since the shell loop moved to Julia
     (below), an interrupt is reported after the input during which it happened.
3. **Python environment.** `JULIA_CONDAPKG_BACKEND=Null` with `JULIA_PYTHONCALL_EXE` pointing to a
   venv makes PythonCall use that venv, so Mathics3 must be installed there
   (`python -m pip install Mathics3 packaging`). Otherwise `using SymataSyntax` fails, with a
   message saying how to fix it. Without these variables, CondaPkg installs Python and Mathics3 in
   `.CondaPkg/`.
4. Symata's `trysymataevaluate` prints every error with `println(e)` and then rethrows it. For
   errors other than interrupts, the Mma shell prints the error again in full, with `showerror`.
5. In the Mma shell and the single-line functions, Julia now prints Mathics3's messages. The Mathics
   shell still prints them from Python.

Decisions (Section 11): I followed the recommended choices for 1–5:

- 1: the change is stashed, not discarded.
- 4: I kept Python readline for Phase 1. After the Ctrl-C tests, I recommend the Julia REPL mode
  (Section 10).
- 5: at first I set the license field to GPL-3.0-or-later. You then chose MIT (below).

Decisions 6–8 are still open.

**After Phase 1 (2026-12-08): MIT license.** You prefer the MIT license, as for Symata.

- The old `pysrc/symatapy.py` contained code adapted from Mathics' terminal shell, which is
  GPL-3.0-or-later. That was the only obstacle. I replaced the file with new, smaller code:
  - `PromptFeeder` reads the terminal;
  - `MessageCollector` keeps the messages.
- The Mathics shell's loop is now in Julia (`mathics_repl_step`), like the Mma shell's.
- `LICENSE.md` and Project.toml now say MIT. `LICENSE.md` notes that versions before 0.6.0 were
  GPL, and that Mathics3 is a GPL dependency installed separately.
- Tests: 65 pass.

## Next steps (2026-12-08, for a fresh session)

**0.6.0 is released** (2026-12-08). The tag `v0.6.0` is on GitHub, and 0.6.0 is registered in
LapeyreRegistry (registry commit 626e0a6, tree hash 6b3a2bbb…). CI passed on Julia 1.10, 1 and
pre on Ubuntu, and on 1 on macOS and Windows. Installing from the registry was checked in a fresh
environment.

The user's decisions are in the status section below. Remaining work, in order:

1. ~~**Release 0.6.0, on Mathics3.**~~ Done. After the release, the user ran `MmaSyntax()` in
   a fresh environment without `using SymataSyntax`, and got Symata's "Cannot load ... into
   module Symata" error. That is the expected limitation of the workaround: SymataSyntax must be
   loaded first. Only the Symata fix (`symata-changes.md`, Section 1) lets `MmaSyntax()` load it.
   The README now says this prominently. What the release included:
   - Add the workaround of `symata-changes.md` Section 5 to SymataSyntax's `__init__`, with
     tests. It needs no change to Symata. Then `MmaSyntax()`, `GetMma()` and `Mathics()` work
     from Symata, after `using Symata, SymataSyntax`.
   - Version 0.6.0. `SYMATASYNTAX_VERSION` read from Project.toml.
   - Delete `REQUIRE`, `.travis.yml`, `appveyor.yml` and `.codecov.yml`. Add GitHub Actions CI.
   - README: the Symata commands work after `using SymataSyntax`; install from LapeyreRegistry.
   - `symata-changes.md`: say that 0.6.0 has the workaround.
   - Push `master` (the user approved this for the release). Tag `v0.6.0`. Register in
     LapeyreRegistry with LocalRegistry.jl, using the `https://` repository URL. Push the registry.
2. **Symata.** The user takes `symata-changes.md` to the agents working on Symata. Never change
   Symata from here.
3. **On hold** (the user, 2026-12-08: "forget about it for the time being"). **0.7: a parser
   and printer written in Julia, on Mathics3-Scanner.** I checked this on 2026-12-08.
   - Mathics3-Scanner 10.0.1, the latest release (7 May 2026), has no parser.
   - It has a tokenizer: `mathics_scanner.tokeniser.Tokeniser(feeder)`, with
     `mathics_scanner.feed.SingleLineFeeder(text, container)`. For
     `f[x_] := x^2 + 3/4 // N; #1 & /@ {2.5`20, "s"}` it gives tokens like
     `Symbol:f OpenSquare Pattern:x_ CloseSquare SetDelayed Symbol:x Power Number:2 Plus …
     Postfix Symbol:N Semicolon Slot:#1 Function Map OpenCurly Number:2.5`20 RawComma String:"s"`.
   - It has tables. In `data/operators.json`, the keys include `flat-binary-operators`,
     `left-binary-operators`, `right-binary-operators`, `non-associative-binary-operators`,
     `prefix-operators`, `postfix-operators`, `ternary-operators`, `operator-precedences` and
     `operator-to-string`. There are also named-character tables.
   - Its runtime dependencies are PyYAML, chardet and click. It is GPL-3.0-or-later; use it only
     as a dependency.
   - Mathics3's parser is `mathics/core/parser/parser.py`: 1,472 lines, GPL, building an AST in
     `ast.py`. Do not port it, which would make our code GPL. Write original code from the
     grammar and the tables.
   - Load time: importing the scanner takes 0.02 s. Importing Mathics3 and loading its builtins
     takes 1.2 s, and each `Definitions` 0.8 s more.
   - Plan:
     - parse directly to Symata expressions (`Mxpr`);
     - test against the current Mathics3 path on many inputs, comparing the results;
     - then write a printer for Mathematica syntax;
     - then make Mathics3 optional, needed only for `mathics_REPL()`.
4. Phase 4 items (Section 8) and the Ctrl-C problems (Section 10; a Julia REPL mode, Phase 5).

## Summary

SymataSyntax gives Symata a Mathematica-syntax front end:

- a shell inside Symata (`MmaSyntax()`);
- reading files (`GetMma`);
- a plain Mathics shell (`Mathics()`);
- Mathematica-syntax output in Jupyter.

It uses the Python package Mathics to parse input and to format output. Symata does all the
evaluation.

It last worked in 2018, with Julia 0.7, PyCall and Mathics 1.0. The `upgrade` branch (2020)
started a port to Julia 1.x and stopped at a segfault in `Definitions(add_builtin=True)`. Today
it cannot work, for four independent reasons:

1. Symata 0.5 and later call Python through PythonCall. This package uses PyCall.
2. The Python package is now Mathics3 10.0.1. Every part of its API that this package uses has
   moved or changed.
3. Symata cannot load SymataSyntax: `@eval using SymataSyntax` inside Symata fails on every
   current Julia, because SymataSyntax is not a dependency of Symata.
4. The translation and output code has bugs that would remain after 1–3 are fixed.

What the scratch tests showed (Appendix C):

- Mathics3 10.0.1 works under PythonCall 0.9.37 on Julia 1.10 and 1.13, with Python 3.13 and
  3.15. `Definitions(add_builtin=True)` works once `import_and_load_builtins()` has been called.
  The 2020 segfault did not reproduce.
- A 40-line prototype parses input with Mathics, converts it to a Symata expression, evaluates it
  with Symata 0.6, converts the result to Mathics objects and formats it with Mathics. It gave
  correct output for all 11 test inputs (Appendix B).

So the port is mostly mechanical. The real work is rewriting the two converters, plus a small
change in Symata.

Phases:

0. Housekeeping.
1. Get it working in this repository: PythonCall, Mathics3, converters, tests. After this phase,
   `mmasyntax_REPL()` and the other entry points work when called from Julia.
2. Small changes in Symata, so that `MmaSyntax()`, `GetMma()`, `Mathics()` and `VersionInfo()`
   work from Symata.
3. Minimal cleanups: README, license metadata, CI, badges, obsolete files. Release.
4. Easy bugs and small improvements.
5. Larger work and open design questions.

## 1. Current state

| File | State |
|:-----|:------|
| `src/SymataSyntax.jl` | The module. Has `__precompile__(false)` and `using PyCall`. A debugging `py"""..."""` block from 2020 is still in `__init__` (lines 24–32). |
| `src/mathics.jl` | Everything else: Python setup, the REPL structs, Mathics→Symata translation, the Mma-syntax REPL loop, `mathics_REPL`, `read_file`. Debugging `@info` and `@show` lines from 2020 remain (lines 191–218). |
| `src/version.jl` | `SYMATASYNTAX_VERSION = v"0.4.0"`. Symata's `VersionInfo()` prints it. |
| `pysrc/symatapy.py` | Python helpers: `SymataTerminalShell`, `mathics_shell` and `read_and_evaluate`. The shell is a modified copy of the shell in Mathics 1.0's `main.py`, so it is GPL. Mixes Python 2 and 3 code through `six`. |
| `Project.toml` | Added in 2020. `license = "MIT"`, but LICENSE.md is GPL-3.0+. `version = "0.0.1"`. Deps: Symata, PyCall, Conda. The only compat entry is `julia = "1"`. |
| `REQUIRE` | Obsolete (Julia 0.7 era). |
| `.travis.yml`, `appveyor.yml`, `.codecov.yml` | Obsolete CI: travis-ci.org is gone, and `Pkg.dir` no longer exists. |
| `test/runtests.jl` | `using Base.Test` (removed in Julia 0.7) and `@test 1 == 2`. |
| `README.md` | Describes Julia 0.7, `REQUIRE`, `Pkg.clone`, Conda.jl and `pip install mathics`. Several typos. The badges are commented out. |
| `LICENSE.md` | GPL-3.0-or-later, "Copyright (c) 2016-2018". |

Git:

- The current branch is `upgrade` (pushed as `origin/upgrade`). It has 3 commits from 2020 on top
  of `master`: the new Project.toml, the change from `x[:attr]` to `x.attr`, and the segfault
  investigation.
- Uncommitted: `src/mathics.jl` lines 35–36, an indentation change and a commented-out
  `add_builtin=true` line. It was an experiment, and the port rewrites this function anyway.
- `v0.7-beta-dev`, `v0.7-beta-rel` and `origin/interface` date from 2016–2018 and look superseded
  by `master`. Check before deleting them.
- Tags `v0.4.0` and `v0.5.0` exist (2018), but the version numbers disagree. At tag `v0.4.0`,
  `version.jl` says `0.3.0-dev.018`. At tag `v0.5.0` it says `0.4.0`. Project.toml says `0.0.1`.
  The next release should therefore be 0.6.0.
- SymataSyntax is not registered in General, and Symata does not depend on it.

## 2. What is broken, in detail

### 2.1 PyCall → PythonCall

- Symata 0.5 and later use PythonCall (`Symata/src/sympy.jl`), with a `CondaPkg.toml` listing
  sympy and mpmath. PythonCall's documentation says PyCall and PythonCall can share a session only
  if both use the same Python interpreter. By default they don't.
- Both Symata and PyCall export `pytypeof`. With `using Symata; using PyCall` in the same module,
  the unqualified `pytypeof` at `src/mathics.jl:96` is an error.
- `pyimport_conda` and the Conda.jl install hints no longer apply. Worse, the error path at
  `src/mathics.jl:69` calls `Conda.bin_dir` while `using Conda` is commented out. A missing Mathics
  would therefore raise `UndefVarError` instead of printing the hint.
- Every PyCall idiom needs a replacement (table in Appendix A.1). Two traps:
  - Every attribute access and every call returns a `Py`, so values must be converted explicitly
    with `pyconvert`.
  - `!` is not defined for `Py`. `while ! feeder.empty()` at `src/mathics.jl:278` would throw
    `MethodError`; use `pytruth`.

### 2.2 Mathics 1.0 → Mathics3 10.0.1

The PyPI package `Mathics` stopped at 1.0 (2016). Its successor is `Mathics3` 10.0.1, on PyPI
and on conda-forge (per-Python builds for 3.11–3.14, plus a noarch build). It is still imported
as `mathics`, is licensed GPL-3.0-or-later, and requires Python ≥ 3.11. The changes that affect
this package (details in Appendix A.2):

- `mathics.main` is gone. `TerminalShell` and `TerminalOutput` moved to `mathics.__main__`, and
  importing that module has side effects.
- `Definitions(add_builtin=True)` raises `ValueError` unless
  `mathics.core.load_builtin.import_and_load_builtins()` was called first. The 2020 code passes
  `add_builtin=false` to avoid the segfault. Without builtins nothing gets formatted:
  `Times[2, Power[x, 2]]` prints as itself instead of `2 x ^ 2` (checked).
- `Expression.leaves` was renamed `Expression.elements`.
- Lists are now `ListExpression`, and `True`/`False` are `BooleanType`. The code dispatches on the
  exact type name (`mathicstype(ex) == "Expression"`), so lists fall through to the `.value`
  branch and come back as a Python tuple.
- `mathics.core.parser.FileLineFeeder` is now `MathicsFileLineFeeder`, and the feeder constructors
  changed.
- `strip_context` moved to `mathics.core.symbols`.
- `six` is no longer installed; Mathics3 is Python 3 only.
- The PyPI wheel of Mathics3 10.0.1 omits its dependency `packaging`. Without `packaging`, one
  builtin module (`numbers.numbertheory`) fails to load with a printed warning: 1596 builtins
  instead of 1619. The conda-forge package does list `packaging`.

### 2.3 Symata cannot load SymataSyntax

- `Symata/src/alternate_syntax.jl` loads the package with `@eval using SymataSyntax` inside module
  Symata. Since Julia 1.0 a package can only load its own dependencies, so this fails with
  "Package Symata does not have SymataSyntax in its dependencies". I checked this on Julia 1.10,
  1.12 and 1.13. It is the problem the README's note about adding SymataSyntax to Symata's
  `REQUIRE` file was working around.
- The fix is `Base.require(Base.PkgId(uuid, "SymataSyntax"))`, which loads the package from the
  user's environment. Calls into it must then go through `Base.invokelatest` (world age); only one
  of the four calls does today. I checked this on the same Julia versions with throwaway packages.
- `VersionInfo()` (`Symata/src/kernelstate.jl`) concatenates a `String` with
  `SymataSyntax.mathics.__version__`, which is a `Py` under PythonCall. That throws `MethodError`,
  which is caught, and it prints "mathics version unavailable".
- `Symata/src/Jupyter/isymata.jl` calls `Symata.symata_expr_to_mma_string`, but that function is
  defined in SymataSyntax, not in Symata.
- The Jupyter Mma input path (`SymataSyntax.mmatosymata`) was removed from Symata during the IJulia
  update (Symata commit 752fd70). Only the output side remains, and its non-IJulia branch returns
  `nothing`.

### 2.4 Bugs in translation and output (independent of the port)

- **Input.** Symata's `extomx` maps `I` to `complex(0,1)` and `True`/`False` to `Bool`, and applies
  the `BigIntInput` and `BigFloatInput` options. `mathics_to_symata` builds an `Mxpr` directly, and
  `extomx` is the identity on an `Mxpr`, so none of this happens.
- **Output.** This covers `symata_expr_to_mma_string` and the REPL loop at
  `src/mathics.jl:213–217`. The Symata result is printed as a FullForm string, which Mathics then
  parses back. `Rational[1, 2]` and `Complex[0, 1]` come back as unevaluated expressions, not as
  numbers, and the formatter treats them that way (both checked):
  - `Power[x, Rational[1, 2]]` prints as `x ^ 1 / 2`, which is wrong.
  - `Complex[0, 1]` prints as `Complex[0, 1]` instead of `I`.

  Building Mathics atoms directly gives `Sqrt[x]` and `I`.
- **`read_file` (`GetMma`).**
  - `pybuiltin("file")` exists only in Python 2 (line 274).
  - `symataevaluate` calls `maybe_print_Out_label(opts)`, and there is no method for
    `EvaluateMmaSyntaxFile`. (The `Symata.prompt` method it replaced is commented out at line 262.)
    So `GetMma` would throw `MethodError`.
  - It returns the second-to-last result, not the last one as documented (line 283).
  - The file is never closed.
- **REPL loop.**
  - After a parse error, `ex` is `nothing` (the value of `@warn`), and that gets evaluated.
  - An empty or invalid line, for which Mathics returns `None`, is evaluated too.
  - An error thrown during Symata evaluation exits the mode.

## 3. Target

| | |
|:--|:--|
| Julia | ≥ 1.10, the same as Symata. Test on 1.10, 1 (currently 1.13) and pre. |
| Symata | 0.6 (compat `"0.6"`). The internals used here exist in 0.6.0 and are unchanged on master. |
| Python bridge | PythonCall 0.9 (compat `"0.9"`). No PyCall, no Conda. |
| Mathics | Mathics3 ≥ 10.0.1, < 11, from conda-forge through `CondaPkg.toml`. |
| Python | Whatever CondaPkg resolves (Symata's environment currently gets 3.15). Mathics3 10.0.1 works on 3.13 and 3.15, so no pin is needed. |

## 4. Phase 0: housekeeping

- Decide what to do with the uncommitted change in `src/mathics.jl`. I suggest discarding it.
- Start a branch (e.g. `pythoncall`) from `upgrade`, which already has Project.toml and the
  `x.attr` syntax. Merge it into `master` with `--no-ff` at the end of each phase, following your
  git conventions.
- Commit this plan, or move it to `dev/plan.md`.
- The Symata changes (Phase 2) belong in the Symata repository, on their own branch. Symata's
  CLAUDE.md rules for multiple agents apply there.

## 5. Phase 1: get it working (this repository)

The steps are ordered so that each one can be tested.

1. **Dependencies.**
   - Project.toml:
     - Deps: `PythonCall` and `Symata`. Drop `PyCall` and `Conda`.
     - Compat: `julia = "1.10"`, `PythonCall = "0.9"`, `Symata = "0.6"`, `Test = "1"`.
     - `license = "GPL-3.0-or-later"` (see 7.2) and `version = "0.6.0-DEV"`.
   - A new `CondaPkg.toml`:
     ```toml
     [deps]
     mathics3 = ">=10.0.1,<11"
     ```
     CondaPkg merges it with Symata's (sympy, mpmath) into a single environment. The
     requirements are compatible: Mathics3 needs sympy ≥ 1.13, Symata needs ≥ 1.9.
   - Users who set their own Python (`JULIA_PYTHONCALL_EXE`) install it themselves with
     `pip install Mathics3 packaging`.
2. **Module and Python setup** (`src/SymataSyntax.jl` and the top of `src/mathics.jl`).
   - Remove:
     - `__precompile__(false)`;
     - the debugging `py"""` block and `myget_defs`;
     - the unused imports `isymata_mma_mode` and `symata_to_mma_fullform_string`;
     - `isinteractive`, which is Base's; use `Base.isinteractive`.
   - Import an explicit list, as Symata's `sympy.jl` does:
     `using PythonCall: Py, pynew, pycopy!, pyimport, pyconvert, pyisinstance, pytruth, pybuiltins, PyException`.
   - Declare `const` handles with `pynew()` and fill them in `__init__` with `pycopy!`. They cover
     the modules `mathics` and `symatapy`, plus the classes used for dispatch and construction:
     `Expression`, `ListExpression`, `Symbol`, `Integer`, `Rational`, `MachineReal`,
     `PrecisionReal`, `Complex`, `String`, `Evaluation`, `Definitions`, `MathicsFileLineFeeder`
     and `MathicsMultiLineFeeder`.
   - `init_mathics()` does the following, in order:
     - Import `mathics`. On failure, print an error that says how to fix it and rethrow. With
       CondaPkg, the fix is `CondaPkg.status()` / `CondaPkg.resolve()`; with your own Python, it
       is `pip install Mathics3 packaging`.
     - Call `import_and_load_builtins()`, unless
       `mathics.core.load_builtin.mathics3_builtins_modules` is already non-empty (it logs a
       warning if called twice).
     - Add `pysrc` to the Python path with `sys.path.insert(0, abspath(...))`.
   - Make `MathicsREPL` a struct with `Py` fields. Create the Symata-mode REPL in `__init__`.
     Create the Mathics-mode REPL lazily, on the first `mathics_REPL()` call. Each
     `Definitions(add_builtin=True)` takes about 0.7 s, and the builtins import about 1.1 s.
3. **Python helper** (`pysrc/symatapy.py`): port it to Mathics3 and Python 3.
   - Drop `six`, the `__future__` imports and the Python 2 branch in `rl_read_line`.
   - Fix the imports: `strip_context` from `mathics.core.symbols`, `MathicsLineFeeder` from
     `mathics.core.parser`, `Output` from `mathics.core.evaluation`.
   - Define `TerminalOutput(Output)` in this file (four lines, as in `mathics/__main__.py`)
     instead of importing it from `mathics.main`. Do not call `mathics.__main__`'s
     `interactive_eval_loop`: it installs a Python SIGINT handler, which would replace Julia's.
   - Base the shell on `MathicsLineFeeder`. The existing `super().__init__('<stdin>')` call still
     works, because the positional argument is now `container`.
   - Use one shell class for both REPLs, with a flag that chooses Symata's or Mathics' line
     number. The old code used `mathics.main.TerminalShell` for the Mathics shell.
   - Keep `mathics_shell` (the Mathics-mode loop) and `read_and_evaluate`. In `read_and_evaluate`,
     handle `result is None` (a syntax error).
   - Update the header comment: the code is derived from Mathics 1.0's `main.py` and now follows
     Mathics3's `mathics/__main__.py`. It is GPL.
4. **Input converter, Mathics → Symata** (`mathics_to_symata`). Dispatch with `pyisinstance`, in
   this order:

   | Mathics object | Symata value |
   |:---------------|:-------------|
   | `Expression` (includes `ListExpression`) | `mxpr(head, args...)`. Convert the head recursively, because composite heads occur (`f'[x]` is `Derivative[1][f][x]`). |
   | `Symbol` (includes `BooleanType`) | Strip the context, then apply `Symata.extomx`, which gives `I` → `im` and `True` → `true`. |
   | `Integer` | `pyconvert(Integer, x.value)` (an `Int` or a `BigInt`), then `extomx` (for BigIntInput). |
   | `MachineReal` | `pyconvert(Float64, x.value)`, then `extomx` (for BigFloatInput). |
   | `PrecisionReal` (`1.5``20`, or a decimal with many digits) | A `BigFloat` with that precision: either `Symata.pytosj` on the sympy Float, or parse its string. |
   | `Rational` (`1*^-3` parses to `Rational[1, 1000]`) | A Julia `Rational`. |
   | `String` | `String`. |
   | `None` | `nothing`, which the caller skips. |
   | anything else | An error naming the Python type. |

   Keep stripping contexts for now; Phase 5 deals with contexts.
5. **Output converter, Symata → Mathics** (`symata_to_mathics`). It replaces the FullForm-string
   round trip.

   | Symata value | Mathics object |
   |:-------------|:---------------|
   | `Mxpr` with head `:List` | `ListExpression(...)` |
   | any other `Mxpr` | `Expression(head, args...)`, with the head converted (a Symbol, or composite) |
   | `Symbol` | `Symbol(definitions.lookup_name(name))`, which gives ``System`Sin`` or ``Global`x`` |
   | `Bool` | ``System`True`` or ``System`False`` |
   | `Integer`, `BigInt` | `Integer` |
   | `Rational` | `Rational(num, den)` |
   | `Complex` | `Complex(re, im)`, with both parts converted |
   | `Float64` | `MachineReal`. `Inf`, `-Inf` and `NaN` become `DirectedInfinity[1]`, `DirectedInfinity[-1]` and `Indeterminate`. |
   | `BigFloat` | `PrecisionReal(sympy.Float(string(x), digits))` |
   | `String` | `String` |
   | Julia arrays | nested `ListExpression` |
   | anything else | Fall back to Symata's printer, as the REPL loop already does. |

   Then format with `pyconvert(String, evaluation.format_output(m))`. `symata_expr_to_mma_string`
   returns a `String`. The default format, `"text"`, is OutputForm, which prints rules with the
   Unicode arrow `⇾` (see Phase 4).
6. **REPL loop** (`mmasyntax_REPL`).
   - Remove the `@info` and `@show` lines.
   - Structure each iteration as:
     - Read and parse. On EOFError, exit. On a Julia `InterruptException`, show a new prompt. On
       any other error, print it and continue.
     - Skip `None`.
     - Translate.
     - Evaluate inside `try`; on an error, print it and continue.
     - Print the result.
   - Test for EOF with `e isa PyException && pyisinstance(e.v, pybuiltins.EOFError)`.
   - Print the label as `Out[n]= `, in Mathics' style to match its `In[n]:= `.
     `Symata.maybe_print_Out_label(::EvaluateMmaSyntax)` does this.
   - Put the loop body in a function that takes a feeder, so that tests can drive it with a
     `MathicsMultiLineFeeder`.
7. **Files** (`read_file` / `GetMma`).
   - Add `Symata.maybe_print_Out_label(::EvaluateMmaSyntaxFile) = nothing`.
   - Read the file in Julia and feed it with `MathicsMultiLineFeeder(read(fname, String), fname)`.
     That leaves no Python file handle to close. Otherwise, open it with `pybuiltins.open` inside
     `try`/`finally`.
   - Loop with `while !pytruth(feeder.empty())`, skip `None`, and return the last result that is
     not `nothing`.
8. **Mathics shell and single-line evaluation.** `mathics_REPL()` builds the Mathics REPL on first
   use. `mathics_read_evaluate_single_line` returns a `String`, or `nothing` on a syntax error.
9. **Tests** (`test/runtests.jl`). None of these needs a terminal.
   - The package loads, and the Mathics version is ≥ 10.
   - The input converter, on a table of inputs: lists, `True`, `I`, patterns (`f[x_]`), `#^2 &`,
     `f'[x]`, `a -> b`, `x /. x -> 1`, big integers, `1.5``20`, strings.
   - The output converter: `Sqrt[x]`, `1 / x`, `Pi / 3`, `I`, `x + 2 I`, `{1, 2.5, s}`, rules,
     big integers, BigFloat.
   - End to end: the inputs of Appendix B, including `f[x_] := x^2` followed by `f[3]`.
   - `GetMma` on a fixture file, `test/files/sample.m`.
   - `mathics_read_evaluate_single_line("1 + 1") == "2"`.
   - The REPL loop, driven by a feeder.
10. **Manual checks in a terminal.** These are hard to automate.
    - Start the Mma shell with `using Symata, SymataSyntax; mmasyntax_REPL()`, both from the Julia
      REPL and from Symata mode.
    - Multi-line input, an empty line, and a syntax-error message.
    - Ctrl-D to exit, and Ctrl-C both at the prompt and during a long computation.
    - Arrow keys, history and TAB completion.
    - `mathics_REPL()`, and `Quit[]` / `Exit[]` inside it.
    - Deep recursion in the Mathics shell: `f[0] = 0; f[n_] := f[n-1]; f[400]`.

After Phase 1 the package works from Julia, before any change to Symata.

## 6. Phase 2: changes in Symata

These go in `../Symata`, on a branch, followed by a Symata release (0.6.1 or 0.7.0). Not by
me: you asked me not to change Symata. [symata-changes.md](symata-changes.md) describes them
for whoever does. It also describes a workaround in SymataSyntax that needs no change to Symata.

1. In `src/alternate_syntax.jl`, replace `@eval using SymataSyntax` with:
   ```julia
   const SYMATASYNTAX_PKGID =
       Base.PkgId(Base.UUID("ab9337c0-a3bb-11ea-0074-71f06c4b6191"), "SymataSyntax")
   const symatasyntax_module = Ref{Union{Nothing,Module}}(nothing)

   function symatasyntax()
       m = symatasyntax_module[]
       m === nothing || return m
       m = Base.require(SYMATASYNTAX_PKGID)   # loads it from the user's environment
       symatasyntax_module[] = m
       return m
   end

   call_symatasyntax(f::Symbol, args...) =
       Base.invokelatest(getproperty(symatasyntax(), f), args...)
   ```
   Then call `call_symatasyntax(:mmasyntax_REPL)`, `call_symatasyntax(:mathics_REPL)` and
   `call_symatasyntax(:read_file, fname)`. Keep the warning for a failed load, with updated install
   instructions. After this change, the UUID in this package's Project.toml must never change.
2. In `src/kernelstate.jl` (`VersionInfo`), use the module from step 1, and get the Mathics version
   as a `String` (for example from a new `SymataSyntax.mathics_version()`).
3. In `src/Jupyter/isymata.jl`:
   - call `symata_expr_to_mma_string` through step 1;
   - fix "Mathematic syntax" in the warning;
   - make the non-IJulia branch return something.
4. Documentation for `MmaSyntax`, `Mathics`, `GetMma` and `SymataSyntax` (`@sjdoc`): mention
   Mathics3 and how to install it, and fix "return to the Symata" → "return to Symata".
5. Optional: a fallback `maybe_print_Out_label(::AbstractEvaluateOptions) = nothing`, so that a new
   options type does not need its own method.
6. Update the Mathematica-syntax items in Symata's `dev/plan.md` and `dev/bugsandtodo.md`.
7. List in Symata's `dev/core.md` the internals that SymataSyntax uses (Appendix A.3), so that a
   Symata refactor does not break it unnoticed.
8. Let packages that depend on Symata be precompiled (found in Phase 1). Symata's `__init__` must
   not evaluate code into module Symata:
   - In `init_sympy`, replace `@eval pycopy!($(Symbol("sympy_", s)), sympy.$s)` with
     `pycopy!(getfield(@__MODULE__, Symbol("sympy_", s)), getproperty(sympy, s))`.
   - In `populate_rewrite_dict`, likewise avoid `@eval`.

   Then remove `__precompile__(false)` from SymataSyntax.

## 7. Phase 3: minimal cleanups

### 7.1 README

Done after Phase 1: I rewrote the README for 0.6 (status, installation, use, known problems,
license). When CI exists, add its badge. The notes below describe the old README.

Rewrite the installation and status sections, and fix the rest:

- Lines 5–9: commented-out Travis, Coveralls and Codecov badges, all with http links (and Travis
  is gone). Replace them with a GitHub Actions CI badge, plus Codecov if coverage is uploaded.
- Line 11: "Juilia `v.0.7`". The whole paragraph (lines 11–16) is obsolete: `REQUIRE`, Julia 0.7,
  Julia 0.6.
- Lines 26–59 ("Requirements"): `Pkg.clone`, `Pkg.checkout`, "requires a development version of
  Symata", Conda.jl, `pip install mathics` and the `~/.julia/v0.6` path are all obsolete. Replace
  them with:
  - `Pkg.add(url=...)`, or `Pkg.add("SymataSyntax")` once registered;
  - a note that CondaPkg installs Mathics3 automatically;
  - the `JULIA_PYTHONCALL_EXE` recipe, as in Symata's README.

  Smaller fixes in the same section: line 43 has a double space; line 48 `Using Conda` →
  `using Conda`; line 53 "can by installed" → "can be installed".
- Lines 65–68: "The command \nThe command `MmaSyntax()`" is duplicated and the sentence is broken.
  Lines 66 and 68 also say the same thing.
- Lines 70–81: rerun the example with the new version and paste the real output.
- Line 83: explain why it is `MmaSyntax(True)` (typed in Symata syntax) but `MmaSyntax[False]`
  (typed in Mma syntax).
- Line 96: "the Symata and mathics processes cannot communicate". They are one process, with
  separate state.
- Lines 99–114:
  - "mathics" → "Mathics3", "sympy" → "SymPy";
  - links http → https (sympy.org, mpmath.org, mathics.org);
  - line 108: "is reimplementation" → "is a reimplementation";
  - line 109: "Neither mathics nor Symata are" → "is", and "the Wolfram company" → "Wolfram
    Research";
  - line 112: "rather slow in many cases, and is very slow in many cases" is garbled;
  - line 113: "by factors of perhaps of 5 to 1000";
  - the performance comparison dates from 2016: recheck it or drop it.
- Lines 116–118 (a research notebook, optimizing Symata) are about Symata and date from 2016. Drop
  them.
- Add a short "From Julia" section (`mmasyntax_REPL()`, `mathics_REPL()`,
  `symata_expr_to_mma_string`), and a note on the license.

### 7.2 License

- Done after Phase 1: SymataSyntax is now MIT (see the status at the top).
  - The Python code derived from Mathics was replaced, so nothing in the package is derived from
    GPL code.
  - Mathics3 itself stays GPL-3.0-or-later. Users install it separately (CondaPkg or pip), and
    SymataSyntax does not distribute it.

### 7.3 Package files

- Delete `REQUIRE`, `.travis.yml` and `appveyor.yml`. Delete `.codecov.yml` unless coverage is
  used.
- Add `.github/workflows/CI.yml`, modeled on Symata's: 1.10, 1 and pre on Ubuntu; 1 on macOS and
  Windows. Also add `TagBot.yml` and Dependabot for the actions. Mathics3 has conda-forge builds
  for macOS and Windows. Python on Windows has no `readline`; the shell already falls back to
  `input()`.
- `.gitignore`: add `Manifest.toml`, `.CondaPkg/`, `__pycache__/` and `LocalPreferences.toml`.
- `src/version.jl`: `const SYMATASYNTAX_VERSION = pkgversion(@__MODULE__)`, so it cannot drift from
  Project.toml. Symata prints this constant.
- Remove commented-out code and stale FIXMEs: `src/mathics.jl` lines 34 and 36–37, 150–153, 168–173 and
  261–262; `src/SymataSyntax.jl` lines 20–23.
- Docstrings: the docstring of `mathics_read_evaluate_single_line(s::String)` names the argument
  `s`, but the code calls it `instr`. Add docstrings for `symata_expr_to_mma_string` and
  `read_file`.
- `Base.show(io, ::MmaOutString)` uses `println`; `show` should not add a newline.

### 7.4 Release

Version 0.6.0. Registration (in General, in your LapeyreRegistry, or not at all) is one of the
decisions in Section 11.

## 8. Phase 4: easy bugs and small improvements (after it works)

I expect these; confirm each by testing.

- `%`, `%%` and `%n` parse to `Out[]`, `Out[-2]` and `Out[n]`. Symata's `Out` takes a positive
  line number, so translate the first two.
- `a < b > c` parses to `Inequality[a, Less, b, Greater, c]`, and Symata has no `Inequality`.
  Translate it to `And[...]`, or implement `Inequality` in Symata.
- `?Sym` parses to `Information[...]`. Map it to Symata's help.
- Output: Mathics' OutputForm uses Unicode (`x ⇾ 1`). Decide whether you want ASCII (`->`), and
  find how to get it (for example through `$CharacterEncoding`; this needs checking).
- Strings print without quotes in the Mma shell, as in Mathematica's OutputForm. The Mathics shell
  prints them with quotes, as Mathics3's own shell does. Decide which you want, and make the two
  shells agree.
- `Series[Exp[x], {x, 0, 3}]` prints `1 + x + x ^ 2 / 2 + Order[x ^ 3, {x, 0}]`: Symata's
  result holds SymPy's order term, not a `SeriesData`.
- TAB completion in the Mma shell offers Mathics' names. Make it offer Symata's.
- The Mma shell keeps no history file. (Mathics' own shell uses `~/.config/Mathics3/history`.)
- Ctrl-C (see Section 10).
- Mathics' messages, such as syntax errors: Julia prints them in the Mma shell and in the
  single-line functions (done in Phase 1). Check that they appear in Jupyter.
- `ExitMathics` is an undocumented way out of the Mma shell. Document it or remove it.
- Load `symatapy` by its file path (with `importlib`), instead of adding `pysrc` to `sys.path`
  under a generic module name.
- Load time: `Definitions(builtin_filename=...)` caches the builtins in a pickle file. Measure
  whether it helps.
- Rewrite some Symata tests (`symata_test/*.sj`) in Mma syntax to find translation gaps: Symata
  names that differ from Mathematica's, and heads that Symata represents differently.

## 9. Phase 5: larger work and design questions

- **A Julia REPL mode instead of Python readline.** Today the Mma shell reads lines with Python's
  `input()`, from inside a Julia REPL evaluation. A mode in Julia's REPL would get Julia's history,
  completion and Ctrl-C handling. It could be its own mode like Symata's `=` mode, or Symata mode
  using the Mathics parser when `MmaSyntax()` is on. It needs a way to detect incomplete input
  with the Mathics parser. I recommend it if the Ctrl-C and terminal problems of Section 10 show
  up.
- **Jupyter.**
  - Restore the Mma input mode in Symata's cell handler (`eval_symata_string`), parsing with
    SymataSyntax.
  - Compare TeX output through Mathics' `TeXForm` with Symata's own LaTeX.
- **Contexts.** Map Mathics contexts to Symata's `Qsym` instead of stripping them.
- **Symata ↔ Mathics.** With both converters in place, Symata could call Mathics for functions it
  lacks (for example a `MathicsEvaluate[expr]`), and the Mathics shell could see Symata's values.
- **Long term.** Symata's `dev/plan.md` lists a Mathematica parser written in Julia as an option.
  With one, input would no longer need Mathics: SymataSyntax would only format output, or would
  not be needed at all. Symata's plan leaves open whether this belongs in a separate package or in
  Symata; the Python dependency argues for a separate package.

## 10. Risks and unknowns

- **Terminal and Ctrl-C.** Python's `input()` runs inside a Julia REPL evaluation. Embedded Python
  normally runs without its own SIGINT handler, so Ctrl-C at the Mma prompt goes to Julia. Julia
  cannot interrupt a blocked C call, and after repeated Ctrl-C it force-throws, possibly through
  Python frames.

  Tested in Phase 1 (tmux, Julia 1.13):
  - Mma shell, during a Symata computation: works. Symata prints `InterruptException()`, and the
    shell continues.
  - Mma shell, at the prompt: nothing visible happens, and the typed text stays. On Enter, Julia
    delivers the interrupt, and the shell discards the line and prints "Interrupted: the input was
    discarded".
  - Mma shell, at the prompt, five quick Ctrl-C: Julia prints "WARNING: Force throwing a SIGINT"
    and throws from inside Python's readline. Python then segfaults in `PyObject_Malloc`, and the
    Julia session dies.
  - Mathics shell (as tested, when its loop still ran in Python): Ctrl-C at the prompt or during a
    computation had no visible effect. The loop now runs in Julia, so a pending interrupt is
    reported after each input. A Mathics3 computation still cannot be interrupted.
    - A burst of Ctrl-C during a computation force-threw `InterruptException` out of the Python
      call, which left the shell. Python still worked afterwards, but its state is not guaranteed.
    - In another run, an `InterruptException` without the force warning ended the shell during a
      computation. One earlier Ctrl-C at the prompt was pending at that time. I have not explained
      this.

  Fixes:
  - Read lines in Julia: the REPL mode of Phase 5. That fixes Ctrl-C at both prompts. I now
    recommend doing it soon after Phase 2.
  - Interrupting a Mathics3 computation needs Python to raise `KeyboardInterrupt`. That would mean
    forwarding Julia's interrupt to Python, for example with `PyErr_SetInterrupt`. This is
    untested.
- **stdout from two runtimes.** Python and Julia both write to file descriptor 1. When stdout is
  not a terminal (Jupyter, pipes), Python buffers its output, so text can appear late or out of
  order. Flush Python's stdout, or print only from Julia.
- **Mathics3 API churn.** Between major versions it moved `main.py`, renamed `leaves` and changed
  the feeders. Pin `<11`; the tests will catch breakage.
- **Symata internals.** SymataSyntax uses unexported Symata functions (Appendix A.3).
- **Environment size.** Mathics3 brings numpy, scipy, pillow, pint and more into the CondaPkg
  environment shared with Symata. The first load downloads them.
- **Deep recursion.** Mathics raises Python's recursion limit to match `$RecursionLimit`. On a
  Julia task's stack that might crash. Test it in the Mathics shell.
- **The 2020 segfault.** It did not reproduce, but it happened under PyCall with Mathics 1.1, so
  its cause is still unknown.

## 11. Decisions for you

1. Discard the uncommitted change in `src/mathics.jl`? (Recommended.)
2. Get Mathics3 from conda-forge through `CondaPkg.toml` (recommended), or from pip?
3. Produce output by converting directly to Mathics objects? (Recommended; the string round trip
   prints wrong results.)
4. Keep the Python readline shells for Phase 1 and decide on a Julia REPL mode after testing Ctrl-C
   (recommended), or build the Julia REPL mode now?
5. ~~Set the license field to GPL-3.0-or-later, matching LICENSE.md and Mathics?~~ Decided: MIT.
6. Release as 0.6.0? Register in General, in LapeyreRegistry, or not at all?
7. Change Symata's loader as in Phase 2 (`Base.require` by UUID), and make a Symata release for it?
8. ASCII or Unicode operators in output?
9. Delete the old branches (`v0.7-beta-dev`, `v0.7-beta-rel`, `interface`)?

## 12. Branches, commits, releases

Your rule is to release small cleanups with little effect on behavior first. Here the package does
not work at all, so a release of cleanups alone would give users nothing. I suggest:

1. Branch `pythoncall` (from `upgrade`): Phase 1, in small commits — deps and CondaPkg, the Python
   helper, init, the input converter, the output converter, the REPL loop, files, tests. Merge into
   `master` with `--no-ff`.
2. A Symata branch for Phase 2, then a Symata release.
3. Branch `cleanup`: Phase 3 (README, license, CI, files). Merge, tag v0.6.0, and register if you
   choose to.
4. Branches for the Phase 4 items, released as v0.6.x or v0.7.0.

## Appendix A: API changes

### A.1 PyCall → PythonCall

| PyCall (current code) | PythonCall |
|:----------------------|:-----------|
| `PyCall.PyNULL()` and `copy!(o, x)` | `pynew()` and `pycopy!(o, x)` |
| `PyObject` | `Py` |
| `PyCall.pyimport_conda("mathics", "mathics")` | `pyimport("mathics")`, plus `CondaPkg.toml` |
| `py"""..."""` | `pyexec` / `@pyexec` (here, just delete the debugging block) |
| `pytypeof(x).__name__ == "Expression"` | `pyisinstance(x, Expression)` |
| `x.attr` returns a converted Julia value | `x.attr` returns a `Py`: convert with `pyconvert(String, x.name)`, `pyconvert(Integer, x.value)`, `pytruth(...)` |
| `! feeder.empty()` | `!pytruth(feeder.empty())` (`!` is not defined for `Py`) |
| `isa(e, PyCall.PyError) && pystring(e.val) == "EOFError()"` | `e isa PyException && pyisinstance(e.v, pybuiltins.EOFError)` |
| `pybuiltin("file")(fname)` (Python 2) | `pybuiltins.open(fname)`, or read the file in Julia |
| `push!(pyimport("sys")."path", dir)` | `pyimport("sys").path.insert(0, dir)` |
| `pystring(x)` | `pyconvert(String, x)`, or `pystr(String, x)` |
| `hasproperty(x, :value)` | Still works, but `Expression` also has `.value`. Use `pyisinstance`. |

### A.2 Mathics 1.0 → Mathics3 10.0.1

| Used here | Mathics3 10.0.1 |
|:----------|:----------------|
| PyPI `mathics` (≤ 1.0) | PyPI and conda-forge `Mathics3`; still `import mathics` |
| `mathics.main.TerminalShell`, `mathics.main.TerminalOutput` | `mathics.main` is gone. The classes are in `mathics.__main__`, whose import calls `import_and_load_builtins()` and sets up `~/.config/Mathics3`. |
| `Definitions(add_builtin=True)` | Call `mathics.core.load_builtin.import_and_load_builtins()` once first; otherwise it raises `ValueError`. |
| `mathics.core.parser.LineFeeder`, `FileLineFeeder` | `MathicsLineFeeder`, `MathicsFileLineFeeder` (also `MathicsSingleLineFeeder`, `MathicsMultiLineFeeder`). The base classes in `mathics_scanner.feed` take `(container, container_kind)`. |
| `mathics.core.expression.strip_context` | `mathics.core.symbols.strip_context` |
| `Expression.leaves` | `Expression.elements` |
| Type name `Expression` | Lists are `ListExpression`, a subclass |
| Type name `Symbol` | `True`/`False` are `BooleanType` (a `SymbolConstant`), which has `.value` |
| `Evaluation.parse`, `parse_feeder`, `format_output`, `evaluate(q, timeout=)` | Still present |
| `settings.TIMEOUT` | Still present (`None`) |
| `Result.result` | Still present. Mathics' shell now also uses `result.last_eval` and `result.form`. |
| `six` | Not a dependency; Python 3 only |
| Dependencies | The PyPI wheel lacks `packaging`; the conda-forge package has it |

Timings on this machine (Python 3.13): `import_and_load_builtins()` takes about 1.1 s, and each
`Definitions(add_builtin=True)` takes 0.65–0.85 s.

### A.3 Symata internals used by SymataSyntax

- Not exported: `AbstractEvaluateOptions`, `simple`, `maybe_print_Out_label`,
  `do_we_print_Out_label`, `get_line_number`, `Null`, `symataevaluate`, `extomx` (new),
  `EvaluateJuliaSyntaxSimple`.
- Exported: `mxpr`, `mhead`, `margs`, `Mxpr`, `symprintln`, `pytosj`.
- No longer needed after the port: `SymataIO.symata_to_mma_fullform_string`, `isymata_mma_mode`.

All of these exist in Symata 0.6.0 and are unchanged on master.

## Appendix B: prototype (tested)

This ran against Symata master with PythonCall, Python 3.13 and Mathics3 10.0.1 on Julia 1.13. It
is a sketch: it lacks `ListExpression` on output, `PrecisionReal`, `Rational` input, `BigFloat`,
the `extomx` options and error handling.

```julia
using Symata, PythonCall
pyimport("mathics.core.load_builtin").import_and_load_builtins()
D  = pyimport("mathics.core.definitions").Definitions(add_builtin=true)
EV = pyimport("mathics.core.evaluation").Evaluation(D)
MS = pyimport("mathics.core.symbols"); MA = pyimport("mathics.core.atoms")
ME = pyimport("mathics.core.expression")

stripctx(s) = Symbol(last(split(s, '`')))

function m2s(ex::Py)                          # Mathics -> Symata
    if pyisinstance(ex, ME.Expression)        # includes ListExpression
        return mxpr(m2s(ex.head), [m2s(e) for e in ex.elements]...)
    elseif pyisinstance(ex, MS.Symbol)        # includes BooleanType (True, False)
        s = stripctx(pyconvert(String, ex.name))
        return s === :True ? true : s === :False ? false : s === :I ? complex(0, 1) : s
    elseif pyisinstance(ex, MA.Integer);     return pyconvert(Integer, ex.value)
    elseif pyisinstance(ex, MA.MachineReal); return pyconvert(Float64, ex.value)
    elseif pyisinstance(ex, MA.String);      return pyconvert(String, ex.value)
    else error("unhandled $(pytype(ex))")
    end
end

msym(s::Symbol) = MS.Symbol(D.lookup_name(string(s)))   # Symata -> Mathics
s2m(x::Symata.Mxpr) = ME.Expression(mhead(x) isa Symbol ? msym(mhead(x)) : s2m(mhead(x)),
                                    [s2m(a) for a in margs(x)]...)
s2m(x::Symbol)   = msym(x)
s2m(x::Bool)     = msym(x ? :True : :False)
s2m(x::Integer)  = MA.Integer(x)
s2m(x::Rational) = MA.Rational(numerator(x), denominator(x))
s2m(x::Complex)  = MA.Complex(s2m(real(x)), s2m(imag(x)))
s2m(x::Float64)  = MA.MachineReal(x)
s2m(x::String)   = MA.String(x)
mma_string(x) = pyconvert(String, EV.format_output(s2m(x)))

res = Symata.symataevaluate(m2s(EV.parse("Integrate[Sin[x]^2, x]")),
                            Symata.EvaluateJuliaSyntaxSimple())
mma_string(res)   # "x / 2 - Cos[x] Sin[x] / 2"
```

Results (input → Symata evaluates → formatted by Mathics):

| Input | Output |
|:------|:-------|
| `Table[x^i, {i,1,5}]` | `{x, x ^ 2, x ^ 3, x ^ 4, x ^ 5}` |
| `Expand[(a+b)^3]` | `a ^ 3 + 3 a ^ 2 b + 3 a b ^ 2 + b ^ 3` |
| `Integrate[Sin[x]^2, x]` | `x / 2 - Cos[x] Sin[x] / 2` |
| `f[x_] := x^2`, then `f[3]` | (Null), then `9` |
| `Sqrt[x] + 1/x + I` | `I + 1 / x + Sqrt[x]` |
| `{True, 1/3, 2.5, "s"}` | `{True, 1 / 3, 2.5, s}` |
| `Map[#^2 &, {1,2,3}]` | `{1, 4, 9}` |
| `Factor[x^2 - 1]` | `(-1 + x) (1 + x)` |
| `x /. x -> 2` | `2` |
| `D[Sin[x], x]` | `Cos[x]` |

## Appendix C: what was checked, and how

All checks ran on 2026-12-08 in a scratch directory outside this repository. Nothing was
installed into the repository or into your Julia environments, and the scripts were not kept.

- Read the wheels of Mathics3 10.0.1, Mathics3-Scanner 10.0.1 and mathicsscript 10.0.0.
- In a Python 3.13 venv with `pip install Mathics3==10.0.1`: probed the API (parsing, the types of
  the parsed objects, `format_output` of parsed FullForm strings versus atoms built directly, and
  the `ValueError` without `import_and_load_builtins()`).
- PythonCall 0.9.37 on Julia 1.10 and 1.13, using that venv (`JULIA_PYTHONCALL_EXE`,
  `JULIA_CONDAPKG_BACKEND=Null`): loading builtins, parsing, evaluating in Mathics, formatting,
  `pyisinstance` dispatch, and `!` on `Py` (which throws `MethodError`).
- Symata (local master) together with PythonCall and Mathics3 on Julia 1.13: the loop in
  Appendix B.
- Python 3.15.2 (the Python of Symata's CondaPkg environment) in a venv with Mathics3: builtins
  load and evaluation works.
- Two throwaway packages, A and B. `@eval using B` inside A fails on Julia 1.10, 1.12 and 1.13;
  `Base.require(PkgId)` followed by `invokelatest` works.
- The conda-forge API: the builds of `mathics3` 10.0.1 and their dependencies.

Not checked:

- anything that needs a terminal (readline, Ctrl-C, history);
- Jupyter;
- macOS and Windows;
- CondaPkg resolving `mathics3` together with Symata's dependencies (I used a venv instead).
