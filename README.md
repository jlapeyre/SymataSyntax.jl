# SymataSyntax

Mathematica syntax for [Symata](https://github.com/jlapeyre/Symata.jl).

SymataSyntax lets you type input and read output in Mathematica syntax, while
[Symata](https://github.com/jlapeyre/Symata.jl) does all the evaluation. It uses the Python package
[Mathics3](https://mathics.org) to parse the input and to format the output.

It provides:

- a Mathematica-syntax shell, which shares its state with Symata;
- reading and evaluating Mathematica-syntax files;
- a Mathics3 shell, in which Mathics3 itself evaluates, independently of Symata.

SymataSyntax and Symata are unrelated to Mathematica and the Wolfram Language. They are not
supported by Wolfram Research in any way. Only the syntax is shared.

## Status

Version 0.6.0 is in development. It works with Julia 1.10 and later, Symata 0.6, and Mathics3
10. The functions below work from Julia.

The Symata commands `MmaSyntax()`, `GetMma()` and `Mathics()` do not work yet: Symata 0.6.0
cannot load SymataSyntax. The Mathematica-syntax mode in Jupyter is also not working yet. See
[plan.md](plan.md) for the state of the work.

## Installation

SymataSyntax is not registered. Install it, and Symata, like this:

```julia
julia> import Pkg

julia> Pkg.add("Symata")

julia> Pkg.add(url="https://github.com/jlapeyre/SymataSyntax.jl")
```

SymataSyntax calls Python through [PythonCall](https://github.com/JuliaPy/PythonCall.jl), as
Symata does. By default, the first `using SymataSyntax` installs Python, SymPy and Mathics3 in
a private Conda environment, through [CondaPkg](https://github.com/JuliaPy/CondaPkg.jl). This is
a large download: Mathics3 also brings NumPy, SciPy and other packages.

If you use your own Python instead (by setting `JULIA_CONDAPKG_BACKEND=Null` and
`JULIA_PYTHONCALL_EXE`), install Mathics3 into it:

```
python -m pip install Mathics3 packaging
```

## Use

Load both packages:

```julia
julia> using Symata, SymataSyntax
```

### The Mathematica-syntax shell

`mmasyntax_REPL()` starts a shell that reads and prints Mathematica syntax. Symata evaluates
the input, and its state is shared with Symata's own mode. Type `ctrl-d` to return to Julia.

```
julia> mmasyntax_REPL()
In[1]:= ex = Table[x^i, {i, 1, 5}]
Out[1]= {x, x ^ 2, x ^ 3, x ^ 4, x ^ 5}

In[2]:= Integrate[Sin[x]^2, x]
Out[2]= x / 2 - Cos[x] Sin[x] / 2

In[3]:=                  (type ctrl-d here)

julia>                   (type = to enter Symata mode)

symata 3> ex
Out(3) = [x,x^2,x^3,x^4,x^5]
```

The shell has line editing, history, and completion of names with the TAB key. To continue an
expression on the next line, leave it incomplete; an empty line ends the input. You can leave
and enter the shell as often as you like.

### Files

`SymataSyntax.read_file` reads a file of Mathematica-syntax expressions and evaluates each one
with Symata. It returns the value of the last expression.

```julia
julia> SymataSyntax.read_file("myfile.m")
```

### Translating expressions

`symata_expr_to_mma_string` formats a Symata expression in Mathematica syntax:

```julia
julia> symata_expr_to_mma_string(Symata.symparseeval("Integrate(x^2, x)"))
"x ^ 3 / 3"
```

### The Mathics3 shell

`mathics_REPL()` starts a Mathics3 shell. Here Mathics3 does the evaluation. It is independent of
Symata: a variable set in one is not seen by the other. Type `ctrl-d`, `Quit[]` or `Exit[]` to
return to Julia. The Mathics3 session keeps its definitions for the next `mathics_REPL()`.

```
julia> mathics_REPL()
In[1]:= Integrate[Sin[x]^2, x]
Out[1]= x / 2 - Sin[2 x] / 4
```

`mathics_read_evaluate_single_line` evaluates one expression in the same Mathics3 session, and
returns the result as a string:

```julia
julia> mathics_read_evaluate_single_line("Integrate[Sin[x]^2, x]")
"x / 2 - Sin[2 x] / 4"
```

## Known problems

- Press `ctrl-c` only once at a prompt. A single `ctrl-c` takes effect when you press Enter: the
  line is discarded. Pressing `ctrl-c` several times in quick succession can crash Julia.
- A computation in the Mathics3 shell cannot be interrupted.
- Each `using SymataSyntax` prints a few lines about skipping precompilation. Symata 0.6.0 does
  not allow packages that depend on it to be precompiled.
- Output uses the Unicode characters of Mathics3 for some operators. For example, a rule prints as
  `x ⇾ 1`.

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
