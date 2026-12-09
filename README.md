# SymataSyntax

[![CI](https://github.com/jlapeyre/SymataSyntax.jl/actions/workflows/CI.yml/badge.svg)](https://github.com/jlapeyre/SymataSyntax.jl/actions/workflows/CI.yml)

Mathematica syntax for [Symata](https://github.com/jlapeyre/Symata.jl).

With SymataSyntax you type input and read output in Mathematica syntax, while Symata does all the
evaluation. The Python package [Mathics3](https://mathics.org) parses the input and formats the
output.

SymataSyntax provides:

- a Mathematica-syntax mode in Symata, which shares Symata's state;
- reading and evaluating Mathematica-syntax files;
- a Mathics3 shell, in which Mathics3 itself evaluates, independently of Symata.

SymataSyntax and Symata are unrelated to Mathematica and the Wolfram Language, and are not
supported by Wolfram Research in any way. Only the syntax is shared.

## Installation

SymataSyntax requires Julia 1.10 or later and Symata 0.6. It is registered in
[LapeyreRegistry](https://github.com/jlapeyre/LapeyreRegistry). Symata is registered in Julia's
General registry. In Julia's package mode (type `]`):

```
pkg> registry add https://github.com/jlapeyre/LapeyreRegistry

pkg> add Symata SymataSyntax
```

Like Symata, SymataSyntax calls Python through
[PythonCall](https://github.com/JuliaPy/PythonCall.jl). By default, the first
`using SymataSyntax` installs Python, SymPy and Mathics3 in a private Conda environment, through
[CondaPkg](https://github.com/JuliaPy/CondaPkg.jl). This is a large download: Mathics3 brings
NumPy, SciPy and other packages.

If you use your own Python instead (by setting `JULIA_CONDAPKG_BACKEND=Null` and
`JULIA_PYTHONCALL_EXE`), install Mathics3 into it:

```
python -m pip install Mathics3 packaging
```

## Use from Symata

**Load SymataSyntax yourself, before using it from Symata.** With Symata 0.6, `MmaSyntax()`,
`GetMma()` and `Mathics()` cannot load it for you.

```julia
julia> using Symata, SymataSyntax
```

Then type `=` at the `julia>` prompt to enter Symata mode.

If you call `MmaSyntax()` without loading SymataSyntax, Symata prints a warning, "Unable to load
'SymataSyntax'", and an error, "Cannot load (`using/import`) module SymataSyntax into module
Symata". Then run `using SymataSyntax` at the `julia>` prompt and try again. There is no need to
restart Julia.

### Mathematica-syntax mode

`MmaSyntax()` enters Mathematica-syntax mode. Symata evaluates the input, so values set in one
mode are seen in the other. Type `ctrl-d` to return to Symata mode.

```
symata 1> a = 2
Out(1) = 2

symata 2> MmaSyntax()
In[2]:= Expand[(a + x)^2]
Out[2]= 4 + 4 x + x ^ 2

In[3]:= ex = Table[x^i, {i, 1, 5}]
Out[3]= {x, x ^ 2, x ^ 3, x ^ 4, x ^ 5}

In[4]:=                  (type ctrl-d)

symata 4> ex
Out(4) = [x,x^2,x^3,x^4,x^5]
```

The mode has line editing, history, and completion of names with the TAB key. To continue an
expression on the next line, leave it incomplete. An empty line ends the input.

### Files

`GetMma("file.m")` reads a file of Mathematica-syntax expressions, evaluates each one with
Symata, and returns the value of the last one.

### The Mathics3 shell

`Mathics()` enters a Mathics3 shell. Here Mathics3 does the evaluation, independently of Symata:
a variable set in one is not seen by the other. Type `ctrl-d`, `Quit[]` or `Exit[]` to return.
The Mathics3 session keeps its definitions for the next time.

```
symata 5> Mathics()
In[1]:= Integrate[Sin[x]^2, x]
Out[1]= x / 2 - Sin[2 x] / 4
```

## Use from Julia

| Function | Does |
|:---------|:-----|
| `mmasyntax_REPL()` | Mathematica-syntax mode, like `MmaSyntax()` |
| `SymataSyntax.read_file("file.m")` | read a file, like `GetMma` |
| `mathics_REPL()` | the Mathics3 shell, like `Mathics()` |
| `symata_expr_to_mma_string(ex)` | format a Symata expression in Mathematica syntax |
| `mathics_read_evaluate_single_line(s)` | evaluate the string `s` with Mathics3, and return the result as a string |

```julia
julia> symata_expr_to_mma_string(Symata.symparseeval("Integrate(x^2, x)"))
"x ^ 3 / 3"

julia> mathics_read_evaluate_single_line("Integrate[Sin[x]^2, x]")
"x / 2 - Sin[2 x] / 4"
```

## Known problems

- With Symata 0.6, you must run `using SymataSyntax` before `MmaSyntax()`, `GetMma()` or
  `Mathics()` (see above).
- Press `ctrl-c` only once at a prompt. It takes effect when you press Enter: the line is
  discarded. Pressing `ctrl-c` several times quickly can crash Julia.
- A computation in the Mathics3 shell cannot be interrupted.
- Output uses the Unicode characters of Mathics3 for some operators. For example, a rule prints as
  `x ⇾ 1`.
- Each `using SymataSyntax` prints a few lines about skipping precompilation, because Symata 0.6
  does not allow packages that depend on it to be precompiled.
- Mathematica syntax in Jupyter does not work yet.
- `VersionInfo()` in Symata cannot show the version of Mathics3.

The first and the last three need changes in Symata, described in [symata-changes.md](symata-changes.md).
[plan.md](plan.md) records the state of development and the plans: next, a parser written in
Julia, so that the large Mathics3 package becomes optional.

## How it works with Symata 0.6

Symata 0.6 tries to load SymataSyntax in a way that current Julia does not allow. So, when
SymataSyntax is loaded, it connects itself to Symata (`SymataSyntax.connect_to_symata()`).
This changes only Symata's state in the running session, not Symata's files. This is why
`using SymataSyntax` must come before `MmaSyntax()`.

## Acknowledgments

SymataSyntax and Symata rely on these projects:

- [Mathics3](https://mathics.org), a free implementation of the Mathematica language in Python;
- [SymPy](https://www.sympy.org), a Python library for symbolic mathematics;
- [mpmath](https://mpmath.org), a Python library for arbitrary-precision arithmetic.

## License

SymataSyntax is licensed under the MIT license: see [LICENSE.md](LICENSE.md). Versions before
0.6.0 were licensed under the GNU General Public License, version 3 or later.

Mathics3 is licensed under the GNU General Public License, version 3 or later. It is not part of
SymataSyntax: it is installed separately, by CondaPkg or by pip.
