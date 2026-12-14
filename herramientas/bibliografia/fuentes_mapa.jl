#=
fuentes_mapa.jl — las FUENTES de cada concepto del mapa: las referencias que se citan en la sección donde se explica (con
sus subsecciones, salvo si es la introducción del capítulo), para la ficha del concepto en Mapa/index.html. (En Julia
desde PLAN_SISTEMA_JULIA.md, F4: hace lo mismo que fuentes_mapa.py.)

    julia --project=Julia/Servidor herramientas/bibliografia/fuentes_mapa.jl

Lee Mapa/conceptos.json (dónde se explica cada concepto), Mapa/secciones.json (el texto de cada sección) y el registro
Bibliografia/referencias.json, y escribe Mapa/fuentes.js:
    window.MAPA_FUENTES = { referencias: { id: {corto, titulo, url} }, conceptos: { id_concepto: [id, ...] } }
Lo llaman solos actualizar_bibliografia (si cambia el registro o las citas) y secciones (si cambia el texto).
=#
isdefined(Main, :Comun) || Base.include(Main, joinpath(@__DIR__, "..", "comun", "Comun.jl"))
isdefined(Main, :ComunBibliografia) || Base.include(Main, joinpath(@__DIR__, "comun.jl"))
isdefined(Main, :ActualizarBibliografia) || Base.include(Main, joinpath(@__DIR__, "actualizar_bibliografia.jl"))

module FuentesMapa

using Main.Comun
using Main.ComunBibliografia
using Main.Comun.Idioma: t
import Main.Comun.Idioma
import Main.ActualizarBibliografia: citas_de      # (el mismo criterio que para las páginas: fuera del código)

"(página, índice) de la sección en que se explica el concepto: por su ancla o, si no, por su título."
function seccion_de(c, unidad, secc)
    d = get(c, "definido_en", nothing)
    (verdadero(d) && haskey(unidad, get(d, "unidad", nothing))) || return nothing
    pagina = unidad[d["unidad"]]["pagina"]
    lista = verdadero(get(secc, pagina, nothing)) ? secc[pagina] : []
    for (k, s) in enumerate(lista)
        get(s, "ancla", nothing) !== nothing && s["ancla"] == get(d, "ancla", nothing) && return pagina, k
    end
    for (k, s) in enumerate(lista)
        s["titulo"] == get(d, "seccion", "") && return pagina, k
    end
    return nothing
end

"El texto de la sección k con el de sus subsecciones (las que la siguen con más nivel)."
function texto_completo(lista, k)
    n0, partes, j = lista[k]["nivel"], [lista[k]["cuerpo"]], k + 1
    while j <= length(lista) && lista[j]["nivel"] > n0
        push!(partes, lista[j]["cuerpo"])
        j += 1
    end
    return join(partes, "\n")
end

enlace(r) = verdadero(get(r, "DOI", nothing)) ? "https://doi.org/" * r["DOI"] :
            verdadero(get(r, "url_abierta", nothing)) ? r["url_abierta"] : verdadero(get(r, "URL", nothing)) ? r["URL"] : ""

function principal(raiz = RAIZ_SISTEMA; io = stdout)
    Idioma.cargar!(raiz)        # (las citas cortas, «Sutton y Barto (s. f.)», las ve el lector: en el idioma del códice)
    conceptos, secciones = joinpath(raiz, "Mapa", "conceptos.json"), joinpath(raiz, "Mapa", "secciones.json")
    (isfile(conceptos) && isfile(secciones)) || return
    datos, secc = leer_json(conceptos), leer_json(secciones)
    refs = Dict(r["id"] => r for r in get(leer_registro(raiz), "referencias", []))
    unidad = Dict(u["id"] => u for u in datos["unidades"])
    por_concepto, usadas = Objeto(), Set{String}()
    for c in datos["conceptos"]
        s = seccion_de(c, unidad, secc)
        s === nothing && continue
        # (si se explica en la introducción del capítulo, nivel 1, solo ese texto)
        lista = secc[s[1]]
        citadas, _ = citas_de(lista[s[2]]["nivel"] == 1 ? lista[s[2]]["cuerpo"] : texto_completo(lista, s[2]))
        ids = String[]
        for i in citadas
            haskey(refs, i) && !(i in ids) && push!(ids, i)
        end
        isempty(ids) && continue
        sort!(ids; by = i -> (autor_corto(refs[i]), something(anio(refs[i]), 0)))
        por_concepto[c["id"]] = ids
        union!(usadas, ids)
    end
    publico = Objeto()
    for i in sort(collect(usadas))
        a = anio(refs[i])
        publico[i] = objeto("corto" => autor_corto(refs[i]) * " (" * (verdadero(a) ? string(a) : t("s. f.")) * ")",
                            "titulo" => get(refs[i], "title", ""), "url" => enlace(refs[i]))
    end
    escribir_texto(joinpath(raiz, "Mapa", "fuentes.js"),
        "// Generado por herramientas/bibliografia/fuentes_mapa.jl: las referencias citadas en la sección de cada concepto\n" *
        "window.MAPA_FUENTES = " * json_texto(objeto("referencias" => publico, "conceptos" => por_concepto); compacto = true) * ";\n")
    println(io, ta("Fuentes del mapa: {n} conceptos con referencias ({referencias} referencias) en Mapa/fuentes.js";
                   n = length(por_concepto), referencias = length(usadas)))
end

main(args) = (principal(); 0)

end # module FuentesMapa

abspath(PROGRAM_FILE) == (@__FILE__) && exit(FuentesMapa.main(ARGS))
