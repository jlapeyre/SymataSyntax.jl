#### The Mathematica-syntax shell: Mathics3 parses and formats, Symata evaluates

"""
    EvaluateMmaSyntax

options for `Symata.symataevaluate` in the Mathematica-syntax shell: as at Symata's own
prompt, line numbers advance and results are saved for `Out`.
"""
struct EvaluateMmaSyntax <: AbstractEvaluateOptions end

simple(::EvaluateMmaSyntax) = false
# The shell prints the `Out[n]= ` label itself, with the result.
maybe_print_Out_label(::EvaluateMmaSyntax) = nothing

is_python_exception(e, name::Symbol) =
    e isa PyException && pyisinstance(e.v, getproperty(pybuiltins, name))

is_interrupt(e) = e isa InterruptException || is_python_exception(e, :KeyboardInterrupt)

function report_error(e, io::IO=stderr)
    printstyled(io, "ERROR: "; color=:red, bold=true)
    showerror(io, e)
    println(io)
    return nothing
end

"""
    parse_next(repl::MathicsREPL, feeder::Py; io::IO=stdout)

read one expression from the Mathics3 line feeder `feeder`, and translate it to Symata.
Return `nothing` for an empty input or a syntax error. Mathics3 messages are printed to `io`.
"""
function parse_next(repl::MathicsREPL, feeder::Py; io::IO=stdout)
    query = try
        new_evaluation(repl).parse_feeder(feeder)
    finally
        print_messages(repl, io)
    end
    return mathics_to_symata(query)
end

function print_result(repl::MathicsREPL, res, n::Integer, io::IO)
    label = "Out[$n]= "
    text = try
        format_mathics(symata_to_mathics(res, repl.definitions), repl; io)
    catch e
        @warn "Unable to print the result in Mathematica syntax" exception = e
        print(io, label)
        Symata.symprintln(res)
        println(io)
        return nothing
    end
    # Align continuation lines with the first, as Mathics3 does.
    println(io, label, replace(text, "\n" => "\n" * " "^length(label)))
    println(io)
    return nothing
end

"""
    mma_repl_step(repl::MathicsREPL, feeder::Py; io::IO=stdout)

read one Mathematica-syntax input from `feeder`, evaluate it with Symata and print the
result. Return `:eof` at the end of input (ctrl-d), `:exit` after `ExitMathics[]`, and
`:continue` otherwise. Errors and interrupts are reported and give `:continue`.
"""
function mma_repl_step(repl::MathicsREPL, feeder::Py; io::IO=stdout)
    n = Symata.get_line_number()
    is_shell = pyhasattr(feeder, "set_inputno")
    is_shell && feeder.set_inputno(n)
    flush(io)
    ex = try
        parse_next(repl, feeder; io)
    catch e
        is_python_exception(e, :EOFError) && return :eof
        # Julia delivers a ctrl-c pressed at the prompt only after Python returns the line.
        is_interrupt(e) ? println(io, "Interrupted: the input was discarded") : report_error(e)
        return :continue
    finally
        is_shell && feeder.reset_lineno()
    end
    ex === nothing && return :continue
    ex isa Mxpr && mhead(ex) === :ExitMathics && return :exit
    res = try
        Symata.symataevaluate(ex, EvaluateMmaSyntax())   # Symata's evaluation sequence
    catch e
        # Symata has already printed the exception (`println(e)` in `trysymataevaluate`).
        # Print other errors again, in full.
        is_interrupt(e) || report_error(e)
        return :continue
    end
    res === nothing || print_result(repl, res, n, io)
    return :continue
end

"""
    mmasyntax_REPL()

enter a shell in which input and output use Mathematica syntax. Input is parsed and output is
formatted by Mathics3, but all evaluation is done by Symata. Symata's state is shared with
Symata's own prompt.

Type `ctrl-d` to leave the shell. The Symata command `MmaSyntax()` calls this function.
"""
function mmasyntax_REPL()
    repl = mma_repl()
    while mma_repl_step(repl, repl.shell) === :continue
    end
    println()
    return nothing
end

#### The Mathics3 shell: independent of Symata

"""
    mathics_REPL()

enter the Mathics3 shell. Evaluation is done by Mathics3, and is independent of Symata:
variables set in one are not seen by the other.

Type `ctrl-d` to leave the shell. The Symata command `Mathics()` calls this function.
"""
function mathics_REPL()
    repl = mathics_repl()
    flush(stdout)
    symatapy.mathics_shell(repl.shell)
    return nothing
end

"""
    mathics_read_evaluate_single_line(s::AbstractString)

parse the Mathematica-syntax expression `s`, evaluate it with Mathics3 (not Symata), and
return the result formatted as a `String`. Return `nothing` if there is no result (a syntax
error, or `Null`). This uses the same Mathics3 session as [`mathics_REPL`](@ref).

# Examples
```julia
julia> mathics_read_evaluate_single_line("MathMLForm[Table[i, {i,3}]]")
```
"""
function mathics_read_evaluate_single_line(s::AbstractString)
    repl = mathics_repl()
    result = try
        symatapy.read_and_evaluate(new_evaluation(repl), s)
    finally
        print_messages(repl)
    end
    return pyis(result, pybuiltins.None) ? nothing : pyconvert(String, result)
end

## This wrapper allows printing in Jupyter without quotes.
struct MmaOutString
    s::String
end
Base.show(io::IO, s::MmaOutString) = println(io, s.s)
