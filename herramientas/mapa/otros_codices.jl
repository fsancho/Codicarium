#=
otros_codices.jl — LOS ENLACES DE ESTE CÓDICE CON OTROS CÓDICES, para su mapa de conceptos («En otros códices», en la
ficha de cada concepto: Mapa/mapa.js)

    julia --project=Julia/Servidor herramientas/mapa/otros_codices.jl [--desde=<dirección o fichero>] [--como=<web>]

Cada biblioteca de códices (PLAN.md §9; las del códice, `[portal] bibliotecas` de libro.toml, y sin ella, el portal del
sistema, `[portal] web` de sistema.toml) publica conceptos.json: los conceptos de todos sus códices y los ENLACES entre
ellos que ha decidido su bibliotecario («mismo»: el mismo concepto explicado en dos códices; «relacionado»: conceptos
distintos que conviene enlazar). Esta herramienta los descarga, se queda con los enlaces de este códice (se reconoce
por su web, `[web] url` de libro.toml, o por su título), los junta (sin repetir los que estén en varias) y escribe:
  · Mapa/otros_codices.json: por concepto de este códice, los de otros códices (tipo, códice, nombre, capítulo y
    dirección de su sección). Solo se reescribe si los enlaces cambian (así no deja cambios en git cada vez);
  · Mapa/otros_codices.js (window.MAPA_OTROS_CODICES), que lee el mapa.
Un códice que no está en ninguna (o sin web) se queda sin enlaces: el fichero dice por qué. Si no se puede leer alguna
(sin conexión), falla sin tocar lo que hubiera. --desde: otro índice (p. ej. portal/web/conceptos.json, generado en este ordenador, para probar);
--como: hacer como si este códice tuviera esa web (para probar con el códice de ejemplo).
=#
isdefined(Main, :Comun) || Base.include(Main, joinpath(@__DIR__, "..", "comun", "Comun.jl"))

module OtrosCodices

using Main.Comun
using HTTP, JSON, TOML

const RAIZ = normpath(joinpath(@__DIR__, "..", ".."))
const DESTINO = joinpath(RAIZ, "Mapa", "otros_codices.json")
const DESTINO_JS = joinpath(RAIZ, "Mapa", "otros_codices.js")

sin_barra(u) = lowercase(rstrip(strip(string(u)), '/'))

"""
    indices_de_bibliotecas(raiz) -> Vector{String}

Las direcciones de los índices de conceptos de las bibliotecas del códice (`[portal] bibliotecas` de libro.toml o, si
no las dice, `[portal] web` de sistema.toml; + conceptos.json).
"""
function indices_de_bibliotecas(raiz = RAIZ)
    lista = dato(configuracion_libro(raiz), "portal", "bibliotecas", Any[])
    webs = String[strip(string(x)) for x in (lista isa AbstractVector ? lista : Any[lista]) if !isempty(strip(string(x)))]
    if isempty(webs)
        f = joinpath(raiz, "sistema.toml")
        web = isfile(f) ? string(get(get(TOML.parsefile(f), "portal", Dict()), "web", "")) : ""
        isempty(web) && error(ta("sistema.toml no dice la web del portal ([portal] web)"))
        push!(webs, web)
    end
    return [rstrip(w, '/') * "/conceptos.json" for w in unique(sin_barra, webs)]
end

function leer_indice(desde)
    if startswith(desde, "https://") || startswith(desde, "http://")
        r = HTTP.get(desde; readtimeout = 60, retry = false, status_exception = false)
        r.status == 200 || error(ta("{direccion} respondió {estado}"; direccion = desde, estado = r.status))
        return JSON.parse(String(r.body))
    end
    isfile(desde) || error(ta("no existe {ruta}"; ruta = desde))
    return leer_json(desde)
end

"""
    enlaces(indice, web, titulo) -> (en_portal, conceptos)

Los enlaces del códice de esa web (o, si no hay web que coincida, de ese título): un diccionario id → lista de
conceptos de otros códices, ordenado por id; y si el códice está en el portal.
"""
function enlaces(indice, web, titulo)
    libros = indice["libros"]
    yo = findfirst(l -> !isempty(web) && sin_barra(l["web"]) == sin_barra(web), libros)
    yo === nothing && (yo = findfirst(l -> l["titulo"] == titulo, libros))
    yo === nothing && return false, Objeto()
    yo -= 1                                                   # (en el índice, los libros se cuentan desde 0)
    por = Dict((c["l"], c["id"]) => c for c in indice["conceptos"])
    lista = Dict{String, Vector{Any}}()
    for e in indice["enlaces"]
        a, b = (e["a"][1], e["a"][2]), (e["b"][1], e["b"][2])
        for (mio, otro) in ((a, b), (b, a))
            (mio[1] == yo && otro[1] != yo) || continue
            o = get(por, otro, nothing)
            o === nothing && continue
            push!(get!(lista, mio[2], Any[]), objeto("tipo" => e["tipo"], "libro" => libros[otro[1] + 1]["titulo"],
                                                     "nombre" => o["n"], "capitulo" => o["c"], "url" => o["u"]))
        end
    end
    orden = Objeto()
    for id in sort(collect(keys(lista)))
        orden[id] = sort(lista[id]; by = x -> (x["tipo"] != "mismo", x["libro"], x["nombre"]))
    end
    return true, orden
end

function traer(raiz = RAIZ; desde = nothing, como = nothing, io = stdout)
    c = configuracion_libro(raiz)
    web = something(como, string(dato(c, "web", "url", "")))
    titulo = string(dato(c, "libro", "titulo", ""))
    origenes = desde === nothing ? indices_de_bibliotecas(raiz) : [desde]
    # (todas antes de escribir nada: si una no se puede leer, se falla sin tocar lo que hubiera)
    indices = [leer_indice(o) for o in origenes]
    en_portal, conceptos, portal = false, Objeto(), ""
    for (o, indice) in zip(origenes, indices)
        esta, suyos = enlaces(indice, web, titulo)
        esta || continue
        en_portal || (portal = replace(desde === nothing ? o : try first(indices_de_bibliotecas(raiz)) catch; "" end,
                                       r"conceptos\.json$" => ""))
        en_portal = true
        for (id, lista) in suyos
            ya = get!(conceptos, id, Any[])
            for x in lista
                any(y -> y["libro"] == x["libro"] && y["nombre"] == x["nombre"] && y["url"] == x["url"], ya) || push!(ya, x)
            end
        end
    end
    orden = Objeto()
    for id in sort(collect(keys(conceptos)))
        orden[id] = sort(conceptos[id]; by = x -> (x["tipo"] != "mismo", x["libro"], x["nombre"]))
    end
    conceptos = orden
    # (la nota se guarda en Mapa/otros_codices.json, un fichero del códice: en español; la consola, en el idioma del autor)
    datos = objeto("en_portal" => en_portal, "portal" => en_portal ? portal : "",
                   "nota" => en_portal ? "" : isempty(web) ? "este códice no tiene web: no puede estar en el portal" :
                                                            "este códice no está en el portal",
                   "conceptos" => conceptos)
    n = length(conceptos)
    enl = sum(length, values(conceptos); init = 0)
    anterior = isfile(DESTINO) ? leer_json(DESTINO) : nothing
    if anterior == JSON.parse(json_texto(datos))
        touch(DESTINO)                     # (la fecha del fichero dice cuándo se comprobó por última vez: la mira el panel)
        println(io, ta("Sin cambios: {n} conceptos con {enlaces} enlaces a otros códices."; n = n, enlaces = enl))
    else
        for (f, texto) in ((DESTINO, json_texto(datos; sangria = 1) * "\n"),
                           (DESTINO_JS, "// Generado por herramientas/mapa/otros_codices.jl: los conceptos de otros códices enlazados con los de este\n" *
                                        "window.MAPA_OTROS_CODICES = " * json_texto(datos; compacto = true) * ";\n"))
            write(f * ".tmp", texto)
            reemplazar_fichero(f * ".tmp", f)
        end
        println(io, en_portal ? ta("{n} conceptos de este códice enlazados con otros códices ({enlaces} enlaces) → Mapa/otros_codices.json y .js"; n = n, enlaces = enl) :
                    isempty(web) ? ta("este códice no tiene web: no puede estar en el portal: sin enlaces a otros códices → Mapa/otros_codices.json y .js") :
                                   ta("este códice no está en el portal: sin enlaces a otros códices → Mapa/otros_codices.json y .js"))
    end
    return datos
end

function main(args)
    opcion(n) = (a = findfirst(x -> startswith(x, "--$n="), args); a === nothing ? nothing : String(split(args[a], '='; limit = 2)[2]))
    try
        traer(; desde = opcion("desde"), como = opcion("como"))
    catch e
        println(stderr, ta("No se han podido traer los enlaces a otros códices: {error}"; error = sprint(showerror, e)))
        exit(1)
    end
end

end # module

abspath(PROGRAM_FILE) == (@__FILE__) && OtrosCodices.main(ARGS)
