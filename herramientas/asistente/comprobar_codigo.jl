#=
comprobar_codigo.jl — EJECUTA el código de las preguntas de autoevaluación (numéricas y «¿qué devuelve este código?»)
con las librerías del libro y dice si la respuesta que da la pregunta es la que sale. Lo lanza autoevaluacion.jl en un
proceso aparte (con tiempo límite: un código que no termina no cuelga al generador).

    julia --project=. herramientas/asistente/comprobar_codigo.jl entrada.json salida.json

entrada.json = {"librerias": [rutas], "casos": [{id, codigo, esperado (número) | opciones (textos de Julia) + correcta (1-4),
tolerancia}]}. Cada caso se ejecuta en un módulo NUEVO con las librerías cargadas (nada pasa de un caso a otro). La
salida se escribe tras cada caso: [{id, ok, obtenido, coinciden (opciones), error}].
=#
using JSON
ENV["GKSwstype"] = "nul"

# ¿Son «el mismo valor»? Números con tolerancia; colecciones, elemento a elemento; lo demás, isequal.
iguales(a::Number, b::Number, tol) = isapprox(float(a), float(b); atol = tol)
iguales(a::AbstractString, b::AbstractString, tol) = strip(a) == strip(b)
iguales(a::Union{Tuple, AbstractArray}, b::Union{Tuple, AbstractArray}, tol) =
    length(a) == length(b) && all(iguales(x, y, tol) for (x, y) in zip(a, b))
iguales(a::AbstractDict, b::AbstractDict, tol) =
    Set(keys(a)) == Set(keys(b)) && all(iguales(a[k], b[k], tol) for k in keys(a))
iguales(a::Pair, b::Pair, tol) = iguales(a.first, b.first, tol) && iguales(a.second, b.second, tol)
iguales(a, b, tol) = isequal(a, b)

# Los módulos de las librerías, con `using`. Si uno exporta un nombre que también exportan los módulos de Julia que se
# cargan por comodidad (Random, Statistics, LinearAlgebra; p. ej. `var`), ese nombre se toma explícitamente de la
# librería: sin esto, quedaría ambiguo y no se podría usar
const DE_COMODIDAD = (:Random, :Statistics, :LinearAlgebra)
function usar_modulos(m)
    comodidad = Set{Symbol}()
    for c in DE_COMODIDAD
        isdefined(m, c) && union!(comodidad, names(getfield(m, c)))
    end
    for n in names(m; all = true)
        x = isdefined(m, n) ? getfield(m, n) : nothing
        x isa Module && x !== m && parentmodule(x) === m || continue
        Core.eval(m, Expr(:using, Expr(:., :., n)))
        for s in names(x)
            s in comodidad && s !== n && Core.eval(m, Expr(:using, Expr(:(:), Expr(:., :., n), Expr(:., s))))
        end
    end
end

function main(entrada, salida)
    e = JSON.parsefile(entrada)
    resultados = Any[]
    for c in e["casos"]
        r = Dict{String, Any}("id" => c["id"], "ok" => false)
        tol = Float64(get(c, "tolerancia", 1e-6))
        try
            m = Module(:Comprobacion)
            Core.eval(m, :(using Random, Statistics, LinearAlgebra))
            # Un Module() no trae include ni eval (los de `module … end` sí): las librerías que cargan otras
            # (Planificacion.jl → Search.jl, ML.jl → ML_Utils.jl…) los necesitan
            Core.eval(m, :(include(p) = Base.include($m, p)))
            Core.eval(m, :(eval(x) = Core.eval($m, x)))
            for lib in e["librerias"]
                Base.include(m, lib)
            end
            # Las librerías que son un módulo (PL.jl → PropositionalLogic, NN.jl → NN) se usan como en las páginas:
            # include("PL.jl") + using .PropositionalLogic. Con invokelatest: en Julia ≥ 1.12, desde esta función (que
            # empezó antes del include) los nombres recién definidos en m aún no se ven
            Base.invokelatest(usar_modulos, m)
            v = Base.invokelatest(Base.include_string, m, c["codigo"], "pregunta")
            r["obtenido"] = first(Base.invokelatest(repr, v), 300)
            if haskey(c, "esperado")
                r["ok"] = Base.invokelatest(iguales, v, c["esperado"], tol)
            else
                coinciden = Int[]
                for (i, o) in enumerate(c["opciones"])
                    w = try
                        Base.invokelatest(Base.include_string, m, o, "opcion")
                    catch
                        o                                   # (una opción que no es un valor de Julia: texto)
                    end
                    (try Base.invokelatest(iguales, v, w, tol) catch; false end) && push!(coinciden, i)
                end
                r["coinciden"] = coinciden
                r["ok"] = coinciden == [c["correcta"]]
            end
        catch err
            r["error"] = first(Base.invokelatest(sprint, showerror, err), 600)
        end
        push!(resultados, r)
        open(f -> JSON.print(f, resultados), salida, "w")     # (tras cada caso: si se mata por tiempo, queda lo hecho)
    end
end

main(ARGS[1], ARGS[2])
