#=
copiar.jl — vuelve a copiar ficheros que tienen que ser IGUALES que su original (la regla «copias» del panel).
(En Julia desde PLAN_SISTEMA_JULIA.md, F1: hace lo mismo que copiar.py.)

    julia --project=Julia/Servidor herramientas/comprobar/copiar.jl <original> <copia> [<original> <copia> ...]
                                                                                              (rutas desde la raíz)

Cada par puede ser de ficheros o de CARPETAS (la copia queda igual que el original: lo que sobra se quita). P. ej. las
librerías que un
libro copia de otro proyecto. Solo copia dentro del libro. Desde el panel: `Copiar.copiar(raiz, pares)`.
=#
isdefined(Main, :Comun) || Base.include(Main, joinpath(@__DIR__, "..", "comun", "Comun.jl"))

module Copiar

using Main.Comun

struct FueraDelLibro <: Exception
    ruta::String
end
Base.showerror(io::IO, e::FueraDelLibro) = print(io, ta("fuera del libro: {ruta}"; ruta = e.ruta))

function dentro(raiz, ruta)
    r = normpath(joinpath(raiz, ruta))
    raiz_n = normpath(raiz)
    (startswith(relpath(r, raiz_n), "..") || isabspath(relpath(r, raiz_n))) && throw(FueraDelLibro(ruta))
    return r
end
igual(a, b) = isfile(b) && read(a) == read(b)

"""
    copiar(raiz, pares; io = stdout) -> Int

Copia cada par (original => copia, rutas desde la raíz) y cuenta lo que dice en `io`. Devuelve cuántos ficheros cambió.
"""
function copiar(raiz, pares; io = stdout)
    total = 0
    for (original, copia) in pares
        a, b = dentro(raiz, original), dentro(raiz, copia)
        if isdir(a)                                          # una CARPETA: se deja la copia como el original (espejo)
            cambios = 0
            for (d, _, fs) in walkdir(a), f in fs
                o = joinpath(d, f)
                c = joinpath(b, relpath(o, a))
                if !igual(o, c)
                    mkpath(dirname(c))
                    cp(o, c; force = true)
                    cambios += 1
                end
            end
            if isdir(b)
                for (d, _, fs) in walkdir(b), f in fs
                    c = joinpath(d, f)
                    if !ispath(joinpath(a, relpath(c, b)))
                        rm(c)                                # (sobra en la copia: ya no está en el original)
                        cambios += 1
                    end
                end
            end
            println(io, cambios > 0 ? "✓ $original/ → $copia/ (" * ta("{n} ficheros cambiados"; n = cambios) * ")" :
                                      "= $copia/ (" * ta("ya era igual") * ")")
            total += cambios
            continue
        end
        if igual(a, b)
            println(io, "= $copia (" * ta("ya era igual") * ")")
            continue
        end
        mkpath(dirname(b))
        cp(a, b; force = true)
        println(io, "✓ $original → $copia")
        total += 1
    end
    return total
end

function main(args)
    if isempty(args) || isodd(length(args))
        println(stderr, "uso: copiar.jl <original> <copia> [<original> <copia> ...]   (rutas desde la raíz)")
        return 1
    end
    try
        copiar(RAIZ_SISTEMA, [args[i] => args[i+1] for i in 1:2:length(args)])
    catch e
        e isa FueraDelLibro || rethrow()
        println(stderr, sprint(showerror, e))
        return 1
    end
    return 0
end

end # module Copiar

abspath(PROGRAM_FILE) == (@__FILE__) && exit(Copiar.main(ARGS))
