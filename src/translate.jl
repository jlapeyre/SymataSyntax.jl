#### Mathics3 -> Symata

"""
    mathics_to_symata_symbol(name::String)

return the Symata symbol for the Mathics3 symbol name `name`. For now the context is
removed: ``"Global`x"`` and ``"System`Sin"`` give `:x` and `:Sin`.
"""
function mathics_to_symata_symbol(name::String)
    i = findlast('`', name)
    return Symbol(i === nothing ? name : name[nextind(name, i):end])
end

"""
    mathics_to_symata(ex::Py)

translate the Mathics3 expression `ex`, as returned by the Mathics3 parser, to a Symata
expression, without evaluating it. Python `None` (no input, or a syntax error) gives
`nothing`.

Symbols and numbers go through `Symata.extomx`, as the input of Symata's own syntax does: so
`I` gives the imaginary unit, `True` and `False` give `Bool`s, the options `BigIntInput` and
`BigFloatInput` are applied, and Symata functions written in Symata are autoloaded.
"""
function mathics_to_symata(ex::Py)
    # Expression includes ListExpression, and Symbol includes SymbolTrue and SymbolFalse:
    # test with isinstance, not with the name of the type.
    if pyisinstance(ex, py_Expression)
        head = mathics_to_symata(ex.head)   # The head may be compound: f'[x] is Derivative[1][f][x]
        args = [mathics_to_symata(e) for e in ex.elements]
        return mxpr(head, args...)
    elseif pyisinstance(ex, py_Symbol)
        return Symata.extomx(mathics_to_symata_symbol(pyconvert(String, ex.name)))
    elseif pyisinstance(ex, py_Integer)
        return Symata.extomx(pyconvert(Integer, ex.value))   # Int or BigInt
    elseif pyisinstance(ex, py_MachineReal)
        return Symata.extomx(pyconvert(Float64, ex.value))
    elseif pyisinstance(ex, py_PrecisionReal)
        return precisionreal_to_bigfloat(ex)
    elseif pyisinstance(ex, py_Rational)    # For example `1*^-3`
        value = ex.value                    # a SymPy Rational
        return pyconvert(Integer, value.p) // pyconvert(Integer, value.q)
    elseif pyisinstance(ex, py_Complex)
        return complex(mathics_to_symata(ex.real), mathics_to_symata(ex.imag))
    elseif pyisinstance(ex, py_String)
        return pyconvert(String, ex.value)
    elseif pyis(ex, pybuiltins.None)
        return nothing
    end
    error("SymataSyntax: unable to translate the Mathics3 object $ex of type ",
          pyconvert(String, pytype(ex).__name__))
end

# A number with more digits than a machine float, or with a precision mark, as in 1.5`20.
# Mathics3 stores it as a SymPy Float. Keep its precision.
function precisionreal_to_bigfloat(ex::Py)
    x = ex.value
    bits = pyconvert(Int, x._prec)
    return BigFloat(pyconvert(String, pystr(x)); precision=bits)
end

"""
    mmatosymata(s::AbstractString)

parse the Mathematica-syntax expression `s` with Mathics3 and translate it to a Symata
expression, without evaluating it. Return `nothing` if `s` is empty or has a syntax error.
Syntax-error messages are printed.
"""
function mmatosymata(s::AbstractString)
    repl = mma_repl()
    query = try
        new_evaluation(repl).parse(s)
    finally
        print_messages(repl)
    end
    return mathics_to_symata(query)
end

#### Symata -> Mathics3

## The result of a Symata evaluation is translated directly to Mathics3 objects, and then
## formatted by Mathics3. Mathics3 needs numbers as atoms: if `Rational[1, 2]` were left an
## expression, `Power[x, Rational[1, 2]]` would print as `x ^ 1 / 2` instead of `Sqrt[x]`.

"""
    symata_to_mathics(x, definitions::Py)

translate the Symata expression `x` to a Mathics3 expression. A symbol gets the context that
the Mathics3 `definitions` give it: ``System` `` for Mathics3 builtins, otherwise the current
context, usually ``Global` ``.
"""
function symata_to_mathics(mx::Mxpr, defs::Py)
    args = [symata_to_mathics(a, defs) for a in margs(mx)]
    head = mhead(mx)
    head === :List && return py_ListExpression(args...)
    return py_Expression(symata_to_mathics(head, defs), args...)
end

symata_to_mathics(s::Symbol, defs::Py) = py_Symbol(defs.lookup_name(string(s)))
symata_to_mathics(x::Bool, defs::Py) = symata_to_mathics(x ? :True : :False, defs)
symata_to_mathics(x::Integer, defs::Py) = py_Integer(x)

function symata_to_mathics(x::Rational, defs::Py)
    isone(denominator(x)) && return py_Integer(numerator(x))
    return py_Rational(numerator(x), denominator(x))
end

symata_to_mathics(x::Complex, defs::Py) =
    py_Complex(symata_to_mathics(real(x), defs), symata_to_mathics(imag(x), defs))
# `im` is a Complex{Bool}. Its parts must be numbers, not True and False.
symata_to_mathics(x::Complex{Bool}, defs::Py) = symata_to_mathics(Complex{Int}(x), defs)

function _nonfinite_to_mathics(x::AbstractFloat, defs::Py)
    isnan(x) && return symata_to_mathics(:Indeterminate, defs)
    return py_Expression(symata_to_mathics(:DirectedInfinity, defs), py_Integer(x > 0 ? 1 : -1))
end

function symata_to_mathics(x::AbstractFloat, defs::Py)
    isfinite(x) || return _nonfinite_to_mathics(x, defs)
    return py_MachineReal(Float64(x))
end

function symata_to_mathics(x::BigFloat, defs::Py)
    isfinite(x) || return _nonfinite_to_mathics(x, defs)
    digits = max(1, round(Int, precision(x) * log10(2)))
    return py_PrecisionReal(py_sympy_Float(string(x), digits))
end

symata_to_mathics(x::Irrational{:π}, defs::Py) = symata_to_mathics(:Pi, defs)
symata_to_mathics(x::Irrational{:ℯ}, defs::Py) = symata_to_mathics(:E, defs)
symata_to_mathics(x::Irrational, defs::Py) = symata_to_mathics(Float64(x), defs)
symata_to_mathics(x::AbstractString, defs::Py) = py_String(String(x))
symata_to_mathics(::Nothing, defs::Py) = symata_to_mathics(:Null, defs)

symata_to_mathics(x::AbstractVector, defs::Py) =
    py_ListExpression((symata_to_mathics(e, defs) for e in x)...)
symata_to_mathics(x::AbstractMatrix, defs::Py) =
    py_ListExpression((symata_to_mathics(r, defs) for r in eachrow(x))...)

# Anything else (a Julia function, a Python object, ...) is shown as a string.
symata_to_mathics(x, defs::Py) = py_String(string(x))

"""
    format_mathics(m::Py, repl::MathicsREPL=mma_repl(); io::IO=stdout)

format the Mathics3 expression `m` in Mathematica syntax (`OutputForm`) and return a `String`.
Mathics3 messages are printed to `io`.
"""
function format_mathics(m::Py, repl::MathicsREPL=mma_repl(); io::IO=stdout)
    s = try
        new_evaluation(repl).format_output(m)
    finally
        print_messages(repl, io)
    end
    pyis(s, pybuiltins.None) && error("SymataSyntax: Mathics3 was unable to format $m")
    return pyconvert(String, s)
end

"""
    symata_expr_to_mma_string(mx)

return the Symata expression `mx` formatted in Mathematica syntax, as a `String`. The
formatting is done by Mathics3.

# Examples
```julia
julia> symata_expr_to_mma_string(Symata.symparseeval("Integrate(x^2, x)"))
"x ^ 3 / 3"
```
"""
function symata_expr_to_mma_string(mx)
    repl = mma_repl()
    return format_mathics(symata_to_mathics(mx, repl.definitions), repl)
end
