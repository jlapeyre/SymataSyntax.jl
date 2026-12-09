#### Python objects
##
## They are created empty here and filled in by `init_mathics`, called from `__init__`.

"""
    mathics

the Python module `mathics` (Mathics3), as a `PythonCall.Py`.
"""
const mathics = pynew()

# The Python module in this package's `pysrc` directory.
const symatapy = pynew()

# Mathics3 classes, for translating expressions.
const py_Expression = pynew()      # also the base class of ListExpression
const py_ListExpression = pynew()
const py_Symbol = pynew()          # also the base class of SymbolTrue and SymbolFalse
const py_Integer = pynew()
const py_Rational = pynew()
const py_MachineReal = pynew()
const py_PrecisionReal = pynew()
const py_Complex = pynew()
const py_String = pynew()
const py_Definitions = pynew()
const py_Evaluation = pynew()
const py_MultiLineFeeder = pynew()
const py_sympy_Float = pynew()

const pysrc_dir = normpath(joinpath(@__DIR__, "..", "pysrc"))

python_executable() = try
    pyconvert(String, pyimport("sys").executable)
catch
    "unknown"
end

function mathics_import_error_message()
    return """
        SymataSyntax could not import the Python package `mathics` (Mathics3).
        Python in use: $(python_executable())
        * By default, CondaPkg installs Mathics3 from conda-forge, as listed in
          SymataSyntax's CondaPkg.toml. This does not happen if JULIA_CONDAPKG_BACKEND
          is `Null` or JULIA_PYTHONCALL_EXE is set.
        * If you use your own Python (JULIA_PYTHONCALL_EXE), install Mathics3 there:
          `python -m pip install Mathics3 packaging`"""
end

"""
    init_mathics()

import Mathics3 and this package's Python module, and load the Mathics3 builtins.
Called when SymataSyntax is loaded.
"""
function init_mathics()
    try
        pycopy!(mathics, pyimport("mathics"))
    catch
        @error mathics_import_error_message()
        rethrow()
    end
    # `Definitions(add_builtin=True)` fails unless the builtins are loaded first. Loading them
    # twice prints a warning.
    load_builtin = pyimport("mathics.core.load_builtin")
    if !pytruth(load_builtin.mathics3_builtins_modules)
        load_builtin.import_and_load_builtins()
    end

    atoms = pyimport("mathics.core.atoms")
    pycopy!(py_Expression, pyimport("mathics.core.expression").Expression)
    pycopy!(py_ListExpression, pyimport("mathics.core.list").ListExpression)
    pycopy!(py_Symbol, pyimport("mathics.core.symbols").Symbol)
    pycopy!(py_Integer, atoms.Integer)
    pycopy!(py_Rational, atoms.Rational)
    pycopy!(py_MachineReal, atoms.MachineReal)
    pycopy!(py_PrecisionReal, atoms.PrecisionReal)
    pycopy!(py_Complex, atoms.Complex)
    pycopy!(py_String, atoms.String)
    pycopy!(py_Definitions, pyimport("mathics.core.definitions").Definitions)
    pycopy!(py_Evaluation, pyimport("mathics.core.evaluation").Evaluation)
    pycopy!(py_MultiLineFeeder, pyimport("mathics.core.parser").MathicsMultiLineFeeder)
    pycopy!(py_sympy_Float, pyimport("sympy").Float)

    syspath = pyimport("sys").path
    pycontains(syspath, pysrc_dir) || syspath.insert(0, pysrc_dir)
    pycopy!(symatapy, pyimport("symatapy"))
    return nothing
end

"""
    mathics_version()

return the version of Mathics3, as a `String`.
"""
mathics_version() = pyconvert(String, mathics.__version__)

#### Mathics3 sessions

"""
    MathicsREPL

the Mathics3 objects for one session: `definitions` (with the builtins), `shell` (reads
lines from the terminal, a `symatapy.PromptFeeder`) and `output` (keeps messages, which
`print_messages` prints).
"""
struct MathicsREPL
    definitions::Py
    shell::Py
    output::Py
end

function MathicsREPL()
    definitions = py_Definitions(add_builtin=true)
    shell = symatapy.PromptFeeder(definitions)
    output = symatapy.MessageCollector()
    return MathicsREPL(definitions, shell, output)
end

"""
    new_evaluation(repl::MathicsREPL; echo=false)

return a new Mathics3 `Evaluation` for `repl`. Its messages go to `repl.output`, or with
`echo=true` are printed at once by Python.
"""
function new_evaluation(repl::MathicsREPL; echo::Bool=false)
    output = echo ? symatapy.MessageCollector(echo=true) : repl.output
    return py_Evaluation(repl.definitions, output=output)
end

"""
    print_messages(repl::MathicsREPL, io::IO=stdout)

print the Mathics3 messages (for example syntax errors) collected for `repl`.
"""
function print_messages(repl::MathicsREPL, io::IO=stdout)
    for line in repl.output.take()
        println(io, pyconvert(String, line))
    end
    return nothing
end

# The sessions are created when first used. Each takes about a second.
const _mma_repl = Ref{Union{Nothing,MathicsREPL}}(nothing)
const _mathics_repl = Ref{Union{Nothing,MathicsREPL}}(nothing)

function _get_repl!(r::Ref{Union{Nothing,MathicsREPL}})
    repl = r[]
    if repl === nothing
        repl = MathicsREPL()
        r[] = repl
    end
    return repl
end

"""
    mma_repl()

return the Mathics3 session used to read and print Mathematica syntax for Symata. Nothing is
evaluated in it. It is separate from the session of [`mathics_REPL`](@ref).
"""
mma_repl() = _get_repl!(_mma_repl)

"""
    mathics_repl()

return the Mathics3 session in which [`mathics_REPL`](@ref) and
[`mathics_read_evaluate_single_line`](@ref) evaluate.
"""
mathics_repl() = _get_repl!(_mathics_repl)
