using SymataSyntax
using Symata
using PythonCall: pytruth
using Test

import SymataSyntax: mmatosymata, symata_expr_to_mma_string, read_file, mma_repl,
    mma_repl_step, mathics_repl, mathics_repl_step, py_MultiLineFeeder

# Evaluate Mathematica-syntax input with Symata, and format the result in Mathematica syntax.
function mma(s)
    res = Symata.symataevaluate(mmatosymata(s), Symata.EvaluateJuliaSyntaxSimple())
    return res === nothing ? nothing : symata_expr_to_mma_string(res)
end

# Parse quietly: syntax-error messages go to devnull.
quietparse(s) = redirect_stdout(() -> mmatosymata(s), devnull)

const testfiles = joinpath(@__DIR__, "files")

@testset "SymataSyntax" begin

@testset "Mathics3" begin
    @test startswith(SymataSyntax.mathics_version(), "10.")
end

@testset "Mathematica syntax to Symata" begin
    @test mmatosymata("f[x_] := x^2") ==
        mxpr(:SetDelayed, mxpr(:f, mxpr(:Pattern, :x, mxpr(:Blank))), mxpr(:Power, :x, 2))
    @test mmatosymata("{1, 2.5, \"s\"}") == mxpr(:List, 1, 2.5, "s")
    @test mmatosymata("x /. x -> 1") == mxpr(:ReplaceAll, :x, mxpr(:Rule, :x, 1))
    @test mmatosymata("#^2 &") == mxpr(:Function, mxpr(:Power, mxpr(:Slot, 1), 2))
    @test mmatosymata("f'[x]") == mxpr(mxpr(mxpr(:Derivative, 1), :f), :x)
    @test mmatosymata("System`Sin[Global`y]") == mxpr(:Sin, :y)
    @test mmatosymata("True") === true
    @test mmatosymata("False") === false
    @test mmatosymata("I") == im
    @test mmatosymata("\"str\"") == "str"
    @test mmatosymata("10^30") == mxpr(:Power, 10, 30)
    @test mmatosymata("1000000000000000000000000000000") == big(10)^30
    @test mmatosymata("1*^-3") === 1//1000
    x = mmatosymata("1.5`20")
    @test x isa BigFloat && x == big"1.5" && precision(x) >= 66
    @test mmatosymata("") === nothing
    @test quietparse("x +* ") === nothing
end

@testset "Symata to Mathematica syntax" begin
    @test symata_expr_to_mma_string(mxpr(:Power, :x, 1//2)) == "Sqrt[x]"
    @test symata_expr_to_mma_string(mxpr(:Power, :x, -1)) == "1 / x"
    @test symata_expr_to_mma_string(mxpr(:Times, 1//3, :Pi)) == "Pi / 3"
    @test symata_expr_to_mma_string(complex(0, 1)) == "I"
    @test symata_expr_to_mma_string(im) == "I"
    @test symata_expr_to_mma_string(mxpr(:Plus, :x, mxpr(:Times, 2, im))) == "x + 2 I"
    @test symata_expr_to_mma_string(mxpr(:List, 1, 2.5, "s")) == "{1, 2.5, s}"
    @test symata_expr_to_mma_string(big(10)^30) == "1000000000000000000000000000000"
    @test symata_expr_to_mma_string(4//2) == "2"
    @test symata_expr_to_mma_string(true) == "True"
    @test symata_expr_to_mma_string([1, 2, 3]) == "{1, 2, 3}"
    @test symata_expr_to_mma_string(NaN) == "Indeterminate"
    @test startswith(symata_expr_to_mma_string(big"1.5"), "1.5")
end

@testset "Evaluate with Symata" begin
    @test mma("Table[x^i, {i,1,5}]") == "{x, x ^ 2, x ^ 3, x ^ 4, x ^ 5}"
    @test mma("Expand[(a+b)^3]") == "a ^ 3 + 3 a ^ 2 b + 3 a b ^ 2 + b ^ 3"
    @test mma("Integrate[x^2, x]") == "x ^ 3 / 3"
    @test mma("Sqrt[x] + 1/x + I") == "I + 1 / x + Sqrt[x]"
    @test mma("I^2") == "-1"
    @test mma("1/3 + 1/6") == "1 / 2"
    @test mma("Map[#^2 &, {1,2,3}]") == "{1, 4, 9}"
    @test mma("Factor[x^2 - 1]") == "(-1 + x) (1 + x)"
    @test mma("D[Sin[x], x]") == "Cos[x]"
    @test mma("x /. x -> 2") == "2"
    @test mma("{True, 1/3, 2.5, \"s\"}") == "{True, 1 / 3, 2.5, s}"
    @test mma("N[Pi, 30]") == "3.14159265358979323846264338328"
    @test mma("ssTestF[x_] := x^2") === nothing
    @test mma("ssTestF[3]") == "9"
end

@testset "Shell" begin
    repl = mma_repl()
    input = """
        ssTestG[x_] := x + 1
        ssTestG[2]
        {1,
         2}
        x +*
        ExitMathics[]
        notread
        """
    feeder = py_MultiLineFeeder(input, "test")
    io = IOBuffer()
    statuses = [mma_repl_step(repl, feeder; io) for _ in 1:5]
    out = String(take!(io))
    @test statuses == [:continue, :continue, :continue, :continue, :exit]
    @test occursin(r"Out\[\d+\]= 3\n", out)
    @test occursin(r"Out\[\d+\]= \{1, 2\}\n", out)
    @test occursin("Syntax::sntxf", out)
    @test !pytruth(feeder.empty())  # The line after ExitMathics[] is not read
end

@testset "Read a file" begin
    @test read_file(joinpath(testfiles, "sample.m")) == 9
    @test mma("ssTestB") == "1 + 2 y + y ^ 2"
    @test mma("ssTestSum") == "6"
    @test read_file(joinpath(testfiles, "null_last.m")) === nothing
    @test mma("ssTestC") == "5"
end

@testset "Mathics3 shell" begin
    repl = mathics_repl()
    input = """
        msTestA = 6;
        msTestA + 1
        "ab"
        x // TeXForm
        x +* 
        Quit[]
        notread
        """
    feeder = py_MultiLineFeeder(input, "test")
    io = IOBuffer()
    statuses = [mathics_repl_step(repl, feeder; io) for _ in 1:6]
    out = String(take!(io))
    @test statuses == [:continue, :continue, :continue, :continue, :continue, :exit]
    @test occursin(r"Out\[\d+\]= 7\n", out)
    @test occursin(r"Out\[\d+\]= \"ab\"\n", out)
    @test occursin(r"Out\[\d+\]//TeXForm= x\n", out)
    @test occursin("Syntax::sntxf", out)
    @test !pytruth(feeder.empty())  # The line after Quit[] is not read
    # The session continues after Quit[].
    @test mathics_read_evaluate_single_line("msTestA") == "6"
end

@testset "Symata commands" begin
    # connect_to_symata(), called when SymataSyntax is loaded, lets Symata find SymataSyntax.
    @test isdefined(Symata, :SymataSyntax) && Symata.SymataSyntax === SymataSyntax
    @test Symata.symatasyntax_inited === true
    @test Symata._init_symatasyntax() === true
    @test SymataSyntax.connect_to_symata()   # A second call does no harm.
    sample = joinpath(testfiles, "sample.m")
    @test Symata.symparseeval("GetMma($(repr(sample)))") == 9
    out = mktemp() do path, io
        redirect_stdout(() -> Symata.symparseeval("VersionInfo()"), io)
        close(io)
        read(path, String)
    end
    @test occursin(string(SymataSyntax.SYMATASYNTAX_VERSION), out)
end

@testset "Evaluate with Mathics3" begin
    @test mathics_read_evaluate_single_line("1 + 1") == "2"
    @test mathics_read_evaluate_single_line("Integrate[Sin[x]^2, x]") == "x / 2 - Sin[2 x] / 4"
    @test mathics_read_evaluate_single_line("y = 1;") === nothing
    # The Mathics3 session is independent of Symata.
    @test mathics_read_evaluate_single_line("ssTestF[3]") == "ssTestF[3]"
end

end
