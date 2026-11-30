#=
portal/conceptos_comunes.jl — LOS CONCEPTOS QUE COMPARTEN LOS LIBROS DEL PORTAL: el primer paso del mapa de conceptos
entre libros (PLAN.md §3, fase 4). Solo PROPONE, para revisar: no cambia ningún mapa.

    julia --project=Julia/Servidor portal/conceptos_comunes.jl                  (los libros de portal/libros.toml)
    julia --project=Julia/Servidor portal/conceptos_comunes.jl otra_lista.toml

Lee el mapa de conceptos de cada libro (Mapa/conceptos.json; el de una ficha en internet, en su recursos.mapa_conceptos)
y empareja los conceptos de libros distintos cuyo NOMBRE o algún ALIAS coinciden, sin tildes, mayúsculas ni signos
(«Unificación» = «unificacion»). Escribe portal/conceptos_comunes.json: cada coincidencia con los dos conceptos (libro,
id, nombre, capítulo) y por qué coinciden; y un resumen en pantalla. Con esa lista revisada se podrán unir los mapas e
idear itinerarios que crucen libros.
=#
import Pkg
const RAIZ = normpath(joinpath(@__DIR__, ".."))
Pkg.activate(joinpath(RAIZ, "Julia", "Servidor"); io = devnull)
using HTTP, JSON, TOML, Unicode

normalizar(s) = strip(replace(lowercase(Unicode.normalize(string(s); stripmark = true)), r"[^a-z0-9]+" => " "))

"(título del libro, mapa de conceptos) de una entrada de la lista, o un error."
function leer_libro(e)
    if haskey(e, "carpeta")
        c = String(e["carpeta"])
        ficha = isfile(joinpath(c, "libro.json")) ? JSON.parsefile(joinpath(c, "libro.json")) : Dict()
        mapa = joinpath(c, "Mapa", "conceptos.json")
        isfile(mapa) || error("no hay mapa de conceptos en $c")
        return string(get(ficha, "titulo", basename(c))), JSON.parsefile(mapa)
    elseif haskey(e, "ficha")
        url = String(e["ficha"])
        startswith(url, "https://") || error("la ficha tiene que ser una dirección https: $url")
        leer(u) =(r = HTTP.get(u; readtimeout = 30, retry = false, status_exception = false);
                   r.status == 200 ? JSON.parse(String(r.body)) : error("$u respondió $(r.status)"))
        ficha = leer(url)
        rel = get(get(ficha, "recursos", Dict()), "mapa_conceptos", "Mapa/conceptos.json")
        return string(get(ficha, "titulo", url)), leer(url[1:findlast('/', url)] * rel)
    end
    error("cada libro necesita `ficha` o `carpeta`")
end

function comunes(lista = joinpath(@__DIR__, "libros.toml"); io = stdout)
    libros = Tuple{String, Any}[]
    for (i, e) in enumerate(get(TOML.parsefile(lista), "libro", Any[]))
        try
            push!(libros, leer_libro(e))
        catch err
            println(io, "  ✗ libro $i: ", sprint(showerror, err), " (se salta)")
        end
    end
    # índice: forma normalizada → [(libro, concepto, por qué)]
    indice = Dict{String, Vector{Tuple{Int, Any, String}}}()
    unidades = [Dict(u["id"] => u["titulo"] for u in get(m, "unidades", Any[])) for (_, m) in libros]
    for (k, (_, m)) in enumerate(libros), c in get(m, "conceptos", Any[])
        formas = [("nombre", c["nombre"]); [("alias", a) for a in get(c, "alias", Any[])]]
        vistas = Set{String}()
        for (que, f) in formas
            n = normalizar(f)
            (length(n) < 3 || n in vistas) && continue
            push!(vistas, n)
            push!(get!(indice, n, Tuple{Int, Any, String}[]), (k, c, que))
        end
    end
    ficha(k, c) = Dict("libro" => libros[k][1], "id" => c["id"], "nombre" => c["nombre"],
                       "capitulo" => get(unidades[k], get(c, "unidad", ""), ""))
    parejas = Dict{Tuple{String, String}, Any}()
    for (forma, ocurrencias) in indice, i in eachindex(ocurrencias), j in i+1:length(ocurrencias)
        (k1, c1, q1), (k2, c2, q2) = ocurrencias[i], ocurrencias[j]
        k1 == k2 && continue
        clave = k1 < k2 ? (c1["id"] * "@$k1", c2["id"] * "@$k2") : (c2["id"] * "@$k2", c1["id"] * "@$k1")
        haskey(parejas, clave) && continue
        a, b = k1 < k2 ? ((k1, c1), (k2, c2)) : ((k2, c2), (k1, c1))
        parejas[clave] = Dict("a" => ficha(a...), "b" => ficha(b...), "por" => "«$forma» ($q1 / $q2)")
    end
    lista_parejas = sort(collect(values(parejas)); by = p -> (p["a"]["libro"], p["b"]["libro"], p["a"]["nombre"]))
    open(joinpath(@__DIR__, "conceptos_comunes.json"), "w") do f
        JSON.print(f, Dict("libros" => first.(libros), "coincidencias" => lista_parejas), 1)
    end
    println(io, "\n$(length(lista_parejas)) conceptos coinciden entre $(length(libros)) libros → portal/conceptos_comunes.json")
    for p in first(lista_parejas, 15)
        println(io, "  · $(p["a"]["nombre"]) ($(p["a"]["libro"]), $(p["a"]["capitulo"]))  ↔  $(p["b"]["nombre"]) ($(p["b"]["libro"]), $(p["b"]["capitulo"]))")
    end
    length(lista_parejas) > 15 && println(io, "  · … (el resto, en el fichero)")
    return lista_parejas
end

abspath(PROGRAM_FILE) == (@__FILE__) && comunes(isempty(ARGS) ? joinpath(@__DIR__, "libros.toml") : ARGS[1])
