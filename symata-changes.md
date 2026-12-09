# Changes in Symata that SymataSyntax needs

This note is for whoever works on Symata. SymataSyntax does not change Symata.

Written 2026-12-08 against Symata 0.6.0 and SymataSyntax 0.6.0. The Symata files named here are
the same on Symata's `master` at that date (commit 4110fa0).

## Summary

1. **Loading** (needed for `MmaSyntax()`, `GetMma()`, `Mathics()`, `VersionInfo()` and Jupyter's
   Mma mode). Symata cannot load SymataSyntax. Replace `@eval using SymataSyntax` (Section 1).
2. **Precompilation** (optional). No package that depends on Symata can be precompiled, because
   Symata's `__init__` evaluates code into module Symata (Section 2).
3. **Small fixes**: version information, Jupyter, documentation (Section 3).
4. **Symata internals** that SymataSyntax uses, so that a refactor does not break it unnoticed
   (Section 4).

SymataSyntax 0.6.0 works around item 1 without any change to Symata (Section 5). The fix in
Symata is still the better solution. Section 5 says how the two interact.

## 1. Loading SymataSyntax

**Problem.** In `src/alternate_syntax.jl`, `_init_symatasyntax()` runs `@eval using SymataSyntax`.
On every supported Julia (1.10 and later), a package may load only the packages listed in its
Project.toml. So this fails, even when SymataSyntax is already loaded:

```
ArgumentError: Cannot load (`using/import`) module SymataSyntax into module Symata in package
Symata because package Symata does not have SymataSyntax in its dependencies
```

**Fix (recommended).** Load SymataSyntax by its package ID, and call it through the module that
`Base.require` returns:

```julia
const SYMATASYNTAX_PKGID =
    Base.PkgId(Base.UUID("ab9337c0-a3bb-11ea-0074-71f06c4b6191"), "SymataSyntax")
const symatasyntax_module = Ref{Union{Nothing,Module}}(nothing)

# Load SymataSyntax from the user's environment on first use.
function symatasyntax()
    m = symatasyntax_module[]
    m === nothing || return m
    m = Base.require(SYMATASYNTAX_PKGID)
    symatasyntax_module[] = m
    return m
end

call_symatasyntax(f::Symbol, args...) =
    Base.invokelatest(getproperty(symatasyntax(), f), args...)
```

Then:

- `MmaSyntax()` and `MmaSyntax(true)` call `call_symatasyntax(:mmasyntax_REPL)`;
- `Mathics()` calls `call_symatasyntax(:mathics_REPL)`;
- `GetMma(fname)` calls `call_symatasyntax(:read_file, fname)`.

Keep the warning for a failed load. Its text has a stray backtick ("SymataSyntax.jl`."). It should
say that SymataSyntax must be installed (`Pkg.add(url="https://github.com/jlapeyre/SymataSyntax.jl")`,
or from LapeyreRegistry once it is registered there).

**Drawbacks.** There is no performance cost: `invokelatest` adds one dynamic call per shell or
file, and loading takes as long as `using`. The drawbacks are small:

- Pkg does not check that the two versions are compatible. Symata cannot have a `[compat]` entry
  for a package that is not one of its dependencies.
- `Base.require(::PkgId)` is not declared public API. It has been stable for years, and many
  packages use it.
- SymataSyntax's UUID must never change. It has been the same since 2020.

**Alternative: a package extension.** Symata lists SymataSyntax under `[weakdeps]` and
`[extensions]` in its Project.toml, and an extension module in `ext/` defines the calls. Julia
loads the extension when both packages are loaded.

- Advantages: Pkg checks version compatibility (`[compat]`), and the code needs neither
  `Base.require` nor `invokelatest`.
- Disadvantages:
  - The user must run `using SymataSyntax` before `MmaSyntax()`, because an extension cannot load
    the package that triggers it.
  - It does not help with precompilation (Section 2). The extension is precompiled with Symata
    loaded, which hits the same error, and SymataSyntax itself cannot be precompiled yet.
  - It is a larger change to Symata.

## 2. Precompilation

**Problem.** Symata's `__init__` (through `do_init` and `init_sympy` in `src/sympy.jl`) evaluates
code into module Symata. Julia forbids this while precompiling a package that depends on Symata:

```
InitError: Evaluation into the closed module `Symata` breaks incremental compilation because
the side effects will not be permanent.
```

So SymataSyntax is `__precompile__(false)`. Each `using SymataSyntax` then prints three `Info`
lines about skipping precompilation. Any other package that depends on Symata would have the same
problem.

**Where.** These run during `__init__`:

- `init_sympy`: `@eval pycopy!($(Symbol("sympy_", s)), sympy.$s)` in a loop. Replace it with
  `pycopy!(getfield(@__MODULE__, Symbol("sympy_", s)), getproperty(sympy, s))`.
- `populate_rewrite_dict`: an `@eval` block defines five functions, `pytosj_greater_than` and
  so on, each time Symata loads. Define them at top level, and only fill the dictionary in
  `__init__`. In the same block, `$(eval(pyftype))` is `getfield(@__MODULE__, pyftype)`.
- `mk_mx_to_py_funcs`: `eval(pysym)` and `eval(Meta.parse("sympy." * pystr))`. Use
  `getfield(@__MODULE__, pysym)`, and look up the SymPy name with `getproperty`, one step for each
  dotted part.

Reading the code, I found no others, but this is not exhaustive. To test: make a small package
that depends on Symata and precompile it. Julia reports the first remaining `eval` only.

## 3. Small fixes

- `src/kernelstate.jl`, `VersionInfo`:
  - It prints `SymataSyntax.SYMATASYNTAX_VERSION`. Since 0.6.0 that is correct: it comes from
    SymataSyntax's Project.toml. Symata could also use `pkgversion(SymataSyntax)`.
  - `SymataSyntax.mathics.__version__` is now a Python object. `_vpad(...) * ` it fails, and it
    prints "mathics version unavailable". Use `SymataSyntax.mathics_version()`, which returns a
    `String`.
  - Both should go through the module of Section 1.
- `src/Jupyter/isymata.jl`, `symata_format_output`:
  - It calls `Symata.symata_expr_to_mma_string`, which Symata does not define. Call
    `symata_expr_to_mma_string` in SymataSyntax, through Section 1.
  - The non-IJulia branch returns nothing; its only line is commented out.
  - "Mathematic syntax" in the warning should be "Mathematica syntax".
- Documentation (`@sjdoc` for `MmaSyntax`, `Mathics` and `GetMma` in `src/alternate_syntax.jl`,
  and for `SymataSyntax` in `src/doc_wrappers.jl`):
  - Python's `mathics` is now Mathics3.
  - Say how to install SymataSyntax.
  - "Type `ctrl-d` to return to the Symata" should be "to return to Symata".
- Optional: add a fallback `maybe_print_Out_label(::AbstractEvaluateOptions) = nothing`, so that a
  new options type does not need its own method.

## 4. Symata internals used by SymataSyntax

- Not exported:
  - `AbstractEvaluateOptions`, `simple` and `maybe_print_Out_label`: SymataSyntax defines two
    options types, with methods for these.
  - `symataevaluate`, `extomx`, `get_line_number`.
  - Only in the tests and the README: `EvaluateJuliaSyntaxSimple`, `symparseeval`.
- Exported: `Mxpr`, `mxpr`, `mhead`, `margs`, `symprintln`.
- Only for the workaround of Section 5: the global `symatasyntax_inited`, and the name
  `SymataSyntax` that `src/alternate_syntax.jl` uses.

## 5. Workaround in SymataSyntax 0.6.0 (no change to Symata)

`_init_symatasyntax()` runs `@eval using SymataSyntax` only while the global
`symatasyntax_inited` is false. After that, Symata refers to the name `SymataSyntax` in its own
module. So, when SymataSyntax is loaded, its `__init__` calls `connect_to_symata()`
(`src/connect.jl`), which does two things:

- define the name `SymataSyntax` in module Symata: `Core.eval(Symata, :(const SymataSyntax = $SymataSyntax))`;
- set `Symata.symatasyntax_inited = true`.

This changes only Symata's state in the running session, not its files. It was tested with
Symata 0.6.0 on Julia 1.10 and 1.13: `MmaSyntax()`, `GetMma()`, `Mathics()` and `VersionInfo()`
work from Symata. SymataSyntax's tests check it, in the "Symata commands" test set.

`connect_to_symata()` does nothing, and returns `false`:

- while a package is being precompiled;
- if Symata has no global `symatasyntax_inited`;
- if Symata already has a name `SymataSyntax` for something other than this module.

Limitations:

- The user must load SymataSyntax first: `using Symata, SymataSyntax`.
- It depends on two Symata internals (Section 4).
- `VersionInfo()` still cannot print the Mathics3 version (Section 3).

**When Symata gets the fix of Section 1,** remove the global `symatasyntax_inited`. SymataSyntax
then sees that Symata loads it by itself, and `connect_to_symata()` does nothing. Do not define
a different global named `SymataSyntax` in Symata. If the flag must stay, the workaround is
harmless: it only sets the flag and defines `Symata.SymataSyntax` as the loaded module. Then,
in a later SymataSyntax release, raise the `[compat]` entry for Symata and delete
`src/connect.jl`.
