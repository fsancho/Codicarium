#=
conceptos_propuestos.jl — las PROPUESTAS DE CONCEPTOS para el mapa y su revisión (PLAN_PANEL.md, «el mapa como pieza que
propone un LLM»; en Julia desde PLAN_SISTEMA_JULIA.md, F3: hace lo mismo que conceptos_propuestos.py)

Los conceptos del mapa (Mapa/conceptos.json) los propone, sección a sección, un modelo de lenguaje
(herramientas/mapa/proponer_conceptos.jl) y los ACEPTA el autor: hasta entonces están en un registro sin publicar,
herramientas/mapa/propuestas/<carpeta del capítulo>.json, con, por sección:
    {titulo, huella (la del texto de la sección cuando se propuso o se aceptó), estado: propuesta | aceptada, fecha, modelo,
     conceptos: [{id, nombre, tipo, descripcion, alias, codigo, requisitos, revisado, quitado, avisos}],
     apariciones: [{id, rol, revisado, quitado}], ya_no_estan: [ids definidos aquí que el modelo ya no ve en el texto]}

    julia --project=Julia/Servidor herramientas/mapa/conceptos_propuestos.jl estado            JSON para el panel
    julia --project=Julia/Servidor herramientas/mapa/conceptos_propuestos.jl pendientes        lo que espera revisión
    julia --project=Julia/Servidor herramientas/mapa/conceptos_propuestos.jl registro <carpeta>
    julia --project=Julia/Servidor herramientas/mapa/conceptos_propuestos.jl editar '<JSON>'   {accion: aceptar | quitar |
                                                deshacer | siguen, carpeta, ancla, tipo: concepto | aparicion, id}
    julia --project=Julia/Servidor herramientas/mapa/conceptos_propuestos.jl importar          marca como ACEPTADAS todas las
                                                secciones que aún no están en el registro (un libro cuyo mapa ya existe)

Aceptar un concepto lo añade a Mapa/conceptos.json (tras los de su capítulo) con sus requisitos (solo los que existen);
aceptar una aparición la añade al «aparece_en» del concepto. Después hay que validar el mapa (tarea «Validar el mapa»):
el panel lo propone solo.
=#
isdefined(Main, :Comun) || Base.include(Main, joinpath(@__DIR__, "..", "comun", "Comun.jl"))

module ConceptosPropuestos

using Main.Comun
using JSON, Dates

const SIN_CONCEPTOS = r"^(Referencias|Resumen|Ejercicios|Para saber más|Lecturas|References|Summary|Exercises|Further reading)( del capítulo| of the chapter)?\s*$"i   # (el título entero)
const MIN_PALABRAS = 25          # secciones con menos texto propio: no definen conceptos (sus subsecciones, sí)
const INTRO = "_introduccion"    # (la clave de la introducción del capítulo, que no tiene ancla)

struct ErrorPropuestas <: Exception
    mensaje::String
end
Base.showerror(io::IO, e::ErrorPropuestas) = print(io, e.mensaje)
falla(m) = throw(ErrorPropuestas(m))

mapa(raiz) = joinpath(raiz, "Mapa", "conceptos.json")
leer(ruta, defecto) = isfile(ruta) ? leer_json(ruta) : defecto
secciones(raiz) = leer(joinpath(raiz, "Mapa", "secciones.json"), Objeto())
carpeta_propuestas(raiz) = joinpath(raiz, "herramientas", "mapa", "propuestas")

"La clave de una sección en el registro: su ancla (la introducción del capítulo no tiene: INTRO)."
clave(s) = verdadero(get(s, "ancla", nothing)) ? s["ancla"] : INTRO
nivel(s) = (n = get(s, "nivel", 2); n isa AbstractString ? parse(Int, n) : Int(n))

"Las secciones de un capítulo que pueden definir conceptos (las que mira proponer_conceptos.jl)."
secciones_con_conceptos(secs, pagina) =
    [s for s in get(secs, pagina, []) if (nivel(s) == 1 || (verdadero(get(s, "ancla", nothing)) && 2 <= nivel(s) <= 4)) &&
                                         !occursin(SIN_CONCEPTOS, s["titulo"]) && length(split(get(s, "cuerpo", ""))) >= MIN_PALABRAS]

ruta_registro(raiz, carpeta) = joinpath(carpeta_propuestas(raiz), carpeta * ".json")
leer_registro(raiz, carpeta, pagina = nothing, unidad = nothing) =
    leer(ruta_registro(raiz, carpeta), objeto("pagina" => pagina, "unidad" => unidad, "secciones" => Objeto()))
function guardar_registro(raiz, carpeta, reg)
    f = ruta_registro(raiz, carpeta)
    escribir_texto(f * ".tmp", json_texto(reg; sangria = 1) * "\n")
    reemplazar_fichero(f * ".tmp", f)
end
pendiente(x) = !verdadero(get(x, "revisado", nothing)) && !verdadero(get(x, "quitado", nothing))

function estado(raiz = RAIZ_SISTEMA)
    datos, secs = leer(mapa(raiz), objeto("unidades" => [])), secciones(raiz)
    caps = Any[]
    for u in datos["unidades"]
        pagina = u["pagina"]
        carpeta = split(pagina, '/')[1]
        reg = leer_registro(raiz, carpeta, pagina, u["id"])
        sin, reescritas, pend = String[], Any[], Any[]
        for s in secciones_con_conceptos(secs, pagina)
            r = get(reg["secciones"], clave(s), nothing)
            r === nothing && (push!(sin, s["titulo"]); continue)
            get(r, "huella", nothing) != s["huella"] && push!(reescritas, objeto("ancla" => clave(s), "titulo" => s["titulo"]))
            for c in get(r, "conceptos", [])
                pendiente(c) && push!(pend, objeto("tipo" => "concepto", "ancla" => get(s, "ancla", nothing), "seccion" => s["titulo"],
                                                   "id" => c["id"], "nombre" => c["nombre"]))
            end
            for a in get(r, "apariciones", [])
                pendiente(a) && push!(pend, objeto("tipo" => "aparicion", "ancla" => get(s, "ancla", nothing), "seccion" => s["titulo"],
                                                   "id" => a["id"], "rol" => get(a, "rol", "")))
            end
        end
        push!(caps, objeto("unidad" => u["id"], "titulo" => u["titulo"], "carpeta" => carpeta, "sin_revisar" => sin,
                           "reescritas" => reescritas, "pendientes" => pend,
                           "conceptos" => count(c -> c["unidad"] == u["id"], get(datos, "conceptos", []))))
    end
    return objeto("capitulos" => caps)
end

"Lo que espera revisión, con lo que enseña la bandeja (y los nombres de los requisitos, para leerlos)."
function pendientes(raiz = RAIZ_SISTEMA)
    datos = leer(mapa(raiz), objeto("unidades" => [], "conceptos" => []))
    nombres = Dict(c["id"] => c["nombre"] for c in datos["conceptos"])
    res = Any[]
    for u in datos["unidades"]
        pagina = u["pagina"]
        carpeta = split(pagina, '/')[1]
        reg = leer_registro(raiz, carpeta, pagina, u["id"])
        propuestos = Dict(c["id"] => c["nombre"] for s in values(reg["secciones"]) for c in get(s, "conceptos", []))
        for (ancla, s) in reg["secciones"]
            for (tipo, lista) in (("concepto", get(s, "conceptos", [])), ("aparicion", get(s, "apariciones", [])))
                for x in lista
                    pendiente(x) || continue
                    item = objeto([k => v for (k, v) in x]...)
                    if tipo == "concepto"
                        item["requisitos"] = [begin
                                                  r2 = objeto([k => v for (k, v) in r]...)
                                                  n = get(nombres, r["id"], nothing)
                                                  r2["nombre"] = verdadero(n) ? n : (verdadero(get(propuestos, r["id"], nothing)) ? propuestos[r["id"]] : "?")
                                                  r2["propuesto"] = !haskey(nombres, r["id"])
                                                  r2
                                              end for r in get(x, "requisitos", [])]
                    else
                        item["nombre"] = get(nombres, x["id"], x["id"])
                    end
                    push!(res, objeto("carpeta" => carpeta, "unidad" => u["id"], "capitulo" => u["titulo"], "pagina" => pagina,
                                      "ancla" => ancla, "enlace_ancla" => ancla == INTRO ? "" : ancla,
                                      "seccion" => s["titulo"], "tipo" => tipo, "item" => item,
                                      "ya_no_estan" => get(s, "ya_no_estan", [])))
                end
            end
        end
    end
    # (primero los conceptos nuevos: una aparición solo se puede aceptar si su concepto ya está en el mapa)
    return sort(res; by = x -> x["tipo"] != "concepto")       # (sort es estable, como sorted de Python)
end

# El mapa se escribe como actualizar_mapa.py: en modo texto (en Windows, con CRLF) y sin salto final
escribir_mapa(raiz, datos) = escribir_texto(mapa(raiz), json_texto(datos; sangria = 1); fin = FIN_TEXTO_PYTHON)

function editar(raiz, orden)
    accion, carpeta, ancla = get(orden, "accion", nothing), get(orden, "carpeta", ""), get(orden, "ancla", "")
    occursin(r"^[A-Za-z0-9_-]+$", carpeta) || falla(ta("capítulo no válido"))
    reg = leer_registro(raiz, carpeta)
    sec = get(reg["secciones"], ancla, nothing)
    sec === nothing && falla(ta("esa sección no está en el registro: {ancla}"; ancla = ancla))
    if accion == "siguen"                                   # el texto cambió, pero sus conceptos siguen valiendo
        i = findfirst(s -> clave(s) == ancla, get(secciones(raiz), reg["pagina"], []))
        i === nothing && falla(ta("la sección ya no existe en el texto"))
        sec["huella"] = get(secciones(raiz), reg["pagina"], [])[i]["huella"]
        !any(pendiente, vcat(get(sec, "conceptos", []), get(sec, "apariciones", []))) && (sec["estado"] = "aceptada")
        guardar_registro(raiz, carpeta, reg)
        return objeto("ok" => true)
    end
    tipo, id = get(orden, "tipo", nothing), get(orden, "id", nothing)
    lista = get(sec, tipo == "concepto" ? "conceptos" : "apariciones", [])
    i = findfirst(x -> x["id"] == id, lista)
    i === nothing && falla(ta("no hay ese {tipo} en la sección: {id}"; tipo = texto_python(tipo), id = texto_python(id)))
    x = lista[i]
    datos = leer_json(mapa(raiz))
    ids = Dict(c["id"] => c for c in datos["conceptos"])
    a_ancla = ancla == INTRO ? nothing : ancla
    if accion == "aceptar"
        if tipo == "concepto"
            haskey(ids, id) && falla(ta("ya hay un concepto {id} en el mapa"; id = id))
            nuevo = objeto("id" => id, "nombre" => x["nombre"], "tipo" => x["tipo"], "unidad" => reg["unidad"],
                           "descripcion" => get(x, "descripcion", ""), "alias" => get(x, "alias", []), "codigo" => get(x, "codigo", []),
                           "definido_en" => objeto("unidad" => reg["unidad"], "seccion" => sec["titulo"], "ancla" => a_ancla),
                           "aparece_en" => [], "requisitos" => [r for r in get(x, "requisitos", []) if haskey(ids, r["id"])])
            ultimo = something(findlast(c -> c["unidad"] == reg["unidad"], datos["conceptos"]), length(datos["conceptos"]))
            insert!(datos["conceptos"], ultimo + 1, nuevo)
        else
            haskey(ids, id) || falla(ta("el concepto {id} no está en el mapa (¿aún sin aceptar?)"; id = id))
            ap = objeto("unidad" => reg["unidad"], "seccion" => sec["titulo"], "ancla" => a_ancla, "rol" => get(x, "rol", "usa"))
            any(a -> a["unidad"] == ap["unidad"] && a["ancla"] == ap["ancla"], ids[id]["aparece_en"]) || push!(ids[id]["aparece_en"], ap)
        end
        escribir_mapa(raiz, datos)
        x["revisado"] = true
        haskey(x, "quitado") && delete!(x, "quitado")
    elseif accion == "quitar"
        x["quitado"] = true
    elseif accion == "deshacer"                             # (deshace aceptar —lo saca del mapa— o quitar)
        if verdadero(get(x, "revisado", nothing))
            if tipo == "concepto"
                any(r -> r["id"] == id, (r for c in datos["conceptos"] for r in c["requisitos"])) &&
                    falla(ta("otros conceptos ya dependen de {id}: no se puede sacar del mapa sin más"; id = id))
                datos["conceptos"] = [c for c in datos["conceptos"] if c["id"] != id]
            elseif haskey(ids, id)
                ids[id]["aparece_en"] = [a for a in ids[id]["aparece_en"] if !(a["unidad"] == reg["unidad"] && a["ancla"] == a_ancla)]
            end
            escribir_mapa(raiz, datos)
        end
        haskey(x, "revisado") && delete!(x, "revisado")
        haskey(x, "quitado") && delete!(x, "quitado")
    else
        falla(ta("acción desconocida: {accion}"; accion = texto_python(accion)))
    end
    any(pendiente, vcat(get(sec, "conceptos", []), get(sec, "apariciones", []))) || (sec["estado"] = "aceptada")
    guardar_registro(raiz, carpeta, reg)
    return objeto("ok" => true)
end

"Un libro cuyo mapa ya existe: todas sus secciones, ACEPTADAS tal como están hoy."
function importar(raiz = RAIZ_SISTEMA)
    datos, secs = leer_json(mapa(raiz)), secciones(raiz)
    hoy = Dates.format(now(), "yyyy-mm-dd HH:MM")
    n = 0
    for u in datos["unidades"]
        pagina = u["pagina"]
        carpeta = split(pagina, '/')[1]
        reg = leer_registro(raiz, carpeta, pagina, u["id"])
        reg["pagina"], reg["unidad"] = pagina, u["id"]
        nuevas = 0
        for s in secciones_con_conceptos(secs, pagina)
            haskey(reg["secciones"], clave(s)) && continue
            definidos = [c["id"] for c in datos["conceptos"]
                         if get(c["definido_en"], "unidad", nothing) == u["id"] && get(c["definido_en"], "ancla", nothing) == get(s, "ancla", nothing)]
            reg["secciones"][clave(s)] = objeto("titulo" => s["titulo"], "huella" => s["huella"], "estado" => "aceptada", "fecha" => hoy,
                                               "modelo" => "importado (mapa ya existente)", "definidos" => definidos,
                                               "conceptos" => [], "apariciones" => [])
            nuevas += 1
        end
        if nuevas > 0
            guardar_registro(raiz, carpeta, reg)
            n += nuevas
        end
    end
    return objeto("ok" => true, "secciones" => n)
end

function main(args)
    orden = isempty(args) ? "" : args[1]
    try
        if orden == "estado"
            println(json_texto(estado()))
        elseif orden == "pendientes"
            println(json_texto(pendientes()))
        elseif orden == "registro"
            occursin(r"^[A-Za-z0-9_-]+$", args[2]) || falla(ta("capítulo no válido"))
            println(json_texto(leer_registro(RAIZ_SISTEMA, args[2])))
        elseif orden == "editar"
            println(json_texto(editar(RAIZ_SISTEMA, JSON.parse(args[2]))))
        elseif orden == "importar"
            println(json_texto(importar()))
        else
            println("uso: conceptos_propuestos.jl estado | pendientes | registro <carpeta> | editar '<JSON>' | importar")
            return 2
        end
    catch e
        e isa ErrorPropuestas || rethrow()
        println(stderr, e.mensaje)
        return 1
    end
    return 0
end

end # module ConceptosPropuestos

abspath(PROGRAM_FILE) == (@__FILE__) && exit(ConceptosPropuestos.main(ARGS))
