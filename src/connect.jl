#### Let the Symata commands MmaSyntax(), GetMma() and Mathics() find SymataSyntax

## Symata 0.6.0 loads SymataSyntax with `@eval using SymataSyntax` (`_init_symatasyntax` in
## Symata's src/alternate_syntax.jl). That fails on Julia 1.10 and later, because SymataSyntax
## is not a dependency of Symata. But Symata runs it only while its global
## `symatasyntax_inited` is false, and afterwards refers to the name `SymataSyntax` in its own
## module. So, once SymataSyntax is loaded, we define that name in Symata and set the flag.
## This changes Symata's state in the running session, not its files.
## See symata-changes.md, Sections 1 and 5.

"""
    connect_to_symata()

let the Symata commands `MmaSyntax()`, `GetMma()` and `Mathics()` use SymataSyntax, which must
already be loaded. Called by `__init__`. Return `true` if the connection was made, and `false`
if this Symata does not need it or does not allow it.
"""
function connect_to_symata()
    # Evaluating into another module is not allowed while a package is being precompiled.
    ccall(:jl_generating_output, Cint, ()) == 1 && return false
    # A Symata that loads SymataSyntax by itself (symata-changes.md, Section 1) should not have
    # this flag.
    isdefined(Symata, :symatasyntax_inited) || return false
    if isdefined(Symata, :SymataSyntax)
        # Already connected, or the name means something else: leave it.
        getfield(Symata, :SymataSyntax) === SymataSyntax || return false
    else
        Core.eval(Symata, :(const SymataSyntax = $SymataSyntax))
    end
    Symata.symatasyntax_inited = true
    return true
end
