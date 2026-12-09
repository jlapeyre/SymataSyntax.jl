#### Shared by the two shells

is_python_exception(e, name::Symbol) =
    e isa PyException && pyisinstance(e.v, getproperty(pybuiltins, name))

is_interrupt(e) = e isa InterruptException || is_python_exception(e, :KeyboardInterrupt)

function report_error(e, io::IO=stderr)
    printstyled(io, "ERROR: "; color=:red, bold=true)
    showerror(io, e)
    println(io)
    return nothing
end

# Before each input, tell a terminal feeder (a `symatapy.PromptFeeder`) the number to show in
# the prompt. Other feeders, for example in the tests, have no prompt.
function begin_input(feeder::Py, n::Integer)
    pyhasattr(feeder, "begin_input") && feeder.begin_input(n)
    return nothing
end

"""
    read_query(repl::MathicsREPL, feeder::Py, io::IO)

read and parse one input from the Mathics3 line feeder `feeder`. Return the Mathics3
expression, or Python `None` for an empty input or a syntax error. Return `:eof` at the end
of input (ctrl-d), and `:continue` after an interrupt or an error. Mathics3 messages are printed
to `io`.
"""
function read_query(repl::MathicsREPL, feeder::Py, io::IO)
    try
        return new_evaluation(repl).parse_feeder(feeder)
    catch e
        is_python_exception(e, :EOFError) && return :eof
        # Julia delivers a ctrl-c pressed at the prompt only after Python returns the line.
        is_interrupt(e) ? println(io, "Interrupted: the input was discarded") : report_error(e)
        return :continue
    finally
        print_messages(repl, io)
    end
end

# Print `label`, then `text` with its continuation lines aligned under its first line, then
# an empty line.
function print_labeled(io::IO, label::AbstractString, text::AbstractString)
    printstyled(io, label; color=:blue)
    println(io, replace(text, "\n" => "\n" * " "^textwidth(label)))
    println(io)
    return nothing
end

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
    print_labeled(io, label, text)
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
    begin_input(feeder, n)
    flush(io)
    query = read_query(repl, feeder, io)
    query isa Symbol && return query
    ex = try
        mathics_to_symata(query)
    catch e
        report_error(e)
        return :continue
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

# Print the result of a Mathics3 evaluation (a `mathics.core.evaluation.Result`).
function print_mathics_result(result::Py, io::IO)
    text = result.result   # the formatted result, or None for Null
    pyis(text, pybuiltins.None) && return nothing
    s = pyconvert(String, pystr(text))
    if pyisinstance(result.last_eval, py_String)   # Show a string with quotes.
        s = string('"', replace(s, '\\' => "\\\\", '"' => "\\\""), '"')
    end
    n = pyconvert(Int, result.line_no)
    form = result.form     # for example "TeXForm", after `expr // TeXForm`
    label = pyis(form, pybuiltins.None) ? "Out[$n]= " : "Out[$n]//$(pyconvert(String, form))= "
    print_labeled(io, label, s)
    return nothing
end

"""
    mathics_repl_step(repl::MathicsREPL, feeder::Py; io::IO=stdout)

read one input from `feeder`, evaluate it with Mathics3 and print the result. Return `:eof`
at the end of input (ctrl-d), `:exit` after `Quit[]` or `Exit[]`, and `:continue` otherwise.
Messages and `Print` output are printed during the evaluation.
"""
function mathics_repl_step(repl::MathicsREPL, feeder::Py; io::IO=stdout)
    begin_input(feeder, pyconvert(Int, repl.definitions.get_line_no()) + 1)
    flush(io)
    query = read_query(repl, feeder, io)
    query isa Symbol && return query
    pyis(query, pybuiltins.None) && return :continue
    result = try
        new_evaluation(repl; echo=true).evaluate(query)
    catch e
        is_python_exception(e, :SystemExit) && return :exit   # Quit[] and Exit[]
        is_interrupt(e) ? println(io, "Interrupted") : report_error(e)
        return :continue
    end
    print_mathics_result(result, io)
    return :continue
end

"""
    mathics_REPL()

enter the Mathics3 shell. Evaluation is done by Mathics3, and is independent of Symata:
variables set in one are not seen by the other.

Type `ctrl-d`, `Quit[]` or `Exit[]` to leave the shell. The Mathics3 session continues: its
definitions are kept for the next `mathics_REPL()`. The Symata command `Mathics()` calls this
function.
"""
function mathics_REPL()
    repl = mathics_repl()
    while mathics_repl_step(repl, repl.shell) === :continue
    end
    println()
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
    evaluation = new_evaluation(repl)
    text = try
        query = evaluation.parse(String(s))
        pyis(query, pybuiltins.None) ? query : evaluation.evaluate(query).result
    finally
        print_messages(repl)
    end
    return pyis(text, pybuiltins.None) ? nothing : pyconvert(String, pystr(text))
end

## This wrapper allows printing in Jupyter without quotes.
struct MmaOutString
    s::String
end
Base.show(io::IO, s::MmaOutString) = println(io, s.s)
