# Symata's `__init__` evaluates code into module Symata (`@eval` in `init_sympy` and
# `populate_rewrite_dict`, Symata 0.6.0). Julia forbids that while precompiling a package that
# depends on Symata, so this package cannot be precompiled until Symata changes.
# See symata-changes.md, Section 2.
__precompile__(false)

"""
    SymataSyntax

Mathematica syntax for Symata. Input is parsed, and output formatted, by the Python
package Mathics3; Symata does all evaluation.

From Symata, after `using SymataSyntax`: `MmaSyntax()`, `GetMma(fname)`, `Mathics()`.
From Julia: [`mmasyntax_REPL`](@ref), [`mathics_REPL`](@ref),
[`mathics_read_evaluate_single_line`](@ref), [`symata_expr_to_mma_string`](@ref).
"""
module SymataSyntax

using Symata: Symata, Mxpr, mxpr, mhead, margs
import Symata: AbstractEvaluateOptions, simple, maybe_print_Out_label
using PythonCall: PythonCall, Py, pynew, pycopy!, pyimport, pyconvert, pyisinstance, pyis,
                  pytruth, pyhasattr, pycontains, pybuiltins, pystr, pytype, PyException

export mmasyntax_REPL, mathics_REPL, mathics_read_evaluate_single_line, symata_expr_to_mma_string

include("version.jl")
include("mathics.jl")
include("translate.jl")
include("repl.jl")
include("files.jl")
include("connect.jl")

function __init__()
    init_mathics()
    connect_to_symata()
end

end # module SymataSyntax
