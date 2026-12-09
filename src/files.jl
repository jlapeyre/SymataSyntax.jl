#### Reading Mathematica-syntax files

"""
    EvaluateMmaSyntaxFile

options for `Symata.symataevaluate` when reading a file: line numbers do not advance and
nothing is printed.
"""
struct EvaluateMmaSyntaxFile <: AbstractEvaluateOptions end

simple(::EvaluateMmaSyntaxFile) = true
maybe_print_Out_label(::EvaluateMmaSyntaxFile) = nothing

"""
    read_file(fname)

read the Mathematica-syntax expressions in the file `fname`, evaluating each one with Symata
after reading it. Return the value of the last expression (`nothing` if it is `Null`).
Syntax errors are reported, and the expression is skipped.

The Symata command `GetMma(fname)` calls this function.
"""
function read_file(fname::AbstractString)
    repl = mma_repl()
    feeder = py_MultiLineFeeder(read(fname, String), String(fname))
    res = nothing
    while !pytruth(feeder.empty())
        ex = parse_next(repl, feeder)
        ex === nothing && continue
        res = Symata.symataevaluate(ex, EvaluateMmaSyntaxFile())
    end
    return res
end
