#=
editar_itinerarios.jl — escribe el catálogo de itinerarios (Mapa/itinerarios.json), el pegamento (Mapa/pegamentos.json)
y los resúmenes de nivel 2 (Mapa/resumenes.json), con sus copias .js. Lo usa el panel (página «Itinerarios»). En Julia
desde PLAN_SISTEMA_JULIA.md, F3: hace lo mismo que editar_itinerarios.py.

    julia --project=Julia/Servidor herramientas/mapa/editar_itinerarios.jl '<orden en JSON>'

Órdenes (una por llamada; escribe en la salida el resultado en JSON):
  {"objeto": "catalogo", "accion": "guardar", "entrada": {id, titulo, descripcion, enlace[, curso]}, "id_original": "..."}
  {"objeto": "catalogo", "accion": "borrar", "id": "..."}
  {"objeto": "catalogo", "accion": "mover", "id": "...", "sentido": -1 | 1}
  {"objeto": "pegamento", "accion": "elegir", "clave": "o=…", "modelo": "..."}
  {"objeto": "pegamento", "accion": "revisado", "clave": "o=…", "valor": true | false}
  {"objeto": "pegamento", "accion": "editar", "clave": "o=…", "base": "modelo", "texto": {introduccion, transiciones, cierre}}
      → guarda una versión «editado» (basada en la que se ha retocado), la elige y la marca como revisada.
  {"objeto": "resumen", "accion": "guardar", "id": "concepto", "texto": "...", "revisado": true | false}
      → el resumen de nivel 2 de un concepto: si el texto cambia, se apunta «editado»; si se marca revisado, se apunta
        la huella de HOY de su sección (deja de estar «desfasado»: «✓ Sigue valiendo»).

Conserva el orden de las claves y el formato de los ficheros: así los cambios se ven limpios en git. Desde el panel:
`EditarItinerarios.editar(raiz, orden)`.
=#
isdefined(Main, :Comun) || Base.include(Main, joinpath(@__DIR__, "..", "comun", "Comun.jl"))

module EditarItinerarios

using Main.Comun
using JSON, Dates

const ID_VALIDO = r"^[a-z0-9][a-z0-9-]*$"
const ENLACE_VALIDO = r"^o=[A-Za-z0-9_.,&=-]+$"

struct ErrorItinerario <: Exception
    mensaje::String
end
Base.showerror(io::IO, e::ErrorItinerario) = print(io, e.mensaje)
falla(m) = throw(ErrorItinerario(m))
# (lo que Python daba como KeyError o StopIteration: una orden a la que le falta algo)
campo(d, k) = haskey(d, k) ? d[k] : falla(ta("orden no válida (falta «{campo}»)"; campo = k))
ahora() = Dates.format(now(), "yyyy-mm-dd HH:MM")

function escribir(ruta, datos, variable, comentario)
    escribir_texto(ruta * ".tmp", json_texto(datos; sangria = 1) * "\n")
    reemplazar_fichero(ruta * ".tmp", ruta)
    js = ruta[1:end-5] * ".js"
    contenido = variable == "MAPA_ITINERARIOS" ? datos["itinerarios"] : datos
    escribir_texto(js * ".tmp", comentario * "\nwindow." * variable * " = " * json_texto(contenido) * ";\n")
    reemplazar_fichero(js * ".tmp", js)
end

function validar_enlace(raiz, enlace)
    occursin(ENLACE_VALIDO, enlace) ||
        falla(ta("el enlace debe empezar por o= y no llevar espacios (p. ej. o=mdp.q_learning,reduccion.tsne)"))
    ids = Set(c["id"] for c in leer_json(joinpath(raiz, "Mapa", "conceptos.json"))["conceptos"])
    for parte in split(enlace, '&')
        clave, valor = occursin('=', parte) ? split(parte, '='; limit = 2) : (parte, "")
        if clave in ("o", "c", "s")
            for cid in filter(!isempty, split(valor, ','))
                cid in ids || falla(ta("el concepto «{id}» no existe en el mapa"; id = cid))
            end
        elseif !(clave in ("r",))
            falla(ta("parámetro desconocido en el enlace: {parametro}"; parametro = clave))
        end
    end
    isempty(split(enlace, '&')[1][3:end]) && falla(ta("el itinerario no tiene objetivos"))
end

function catalogo(raiz, orden)
    ruta = joinpath(raiz, "Mapa", "itinerarios.json")
    datos = leer_json(ruta)
    lista = datos["itinerarios"]
    accion = campo(orden, "accion")
    if accion == "guardar"
        e = campo(orden, "entrada")
        entrada = objeto("id" => strip(texto_python(get(e, "id", ""))), "titulo" => strip(texto_python(get(e, "titulo", ""))),
                         "descripcion" => strip(texto_python(get(e, "descripcion", ""))), "enlace" => strip(texto_python(get(e, "enlace", ""))))
        verdadero(get(e, "curso", nothing)) && (entrada["curso"] = strip(texto_python(e["curso"])))
        verdadero(get(e, "grupo", nothing)) && (entrada["grupo"] = strip(texto_python(e["grupo"])))
        occursin(ID_VALIDO, entrada["id"]) || falla(ta("id no válido: minúsculas, cifras y guiones (p. ej. busqueda-refuerzo)"))
        isempty(entrada["titulo"]) && falla(ta("falta el título"))
        validar_enlace(raiz, entrada["enlace"])
        original = verdadero(get(orden, "id_original", nothing)) ? orden["id_original"] : entrada["id"]
        k = findfirst(x -> x["id"] == original, lista)
        any(i -> i != k && lista[i]["id"] == entrada["id"], eachindex(lista)) &&
            falla(ta("ya hay otro itinerario con el id «{id}»"; id = entrada["id"]))
        if k !== nothing                     # el formulario del panel no envía curso ni grupo: se conservan los de antes
            for c in ("curso", "grupo")
                !haskey(entrada, c) && haskey(lista[k], c) && (entrada[c] = lista[k][c])
            end
        end
        k === nothing ? push!(lista, entrada) : (lista[k] = entrada)
    elseif accion == "borrar"
        id = campo(orden, "id")
        datos["itinerarios"] = [x for x in lista if x["id"] != id]
    elseif accion == "mover"
        k = findfirst(x -> x["id"] == campo(orden, "id"), lista)
        k === nothing && falla(ta("orden no válida"))
        j = k + (get(orden, "sentido", 1) > 0 ? 1 : -1)
        1 <= j <= length(lista) && ((lista[k], lista[j]) = (lista[j], lista[k]))
    else
        falla(ta("acción desconocida: {accion}"; accion = accion))
    end
    escribir(ruta, datos, "MAPA_ITINERARIOS",
             "// Generado a partir de itinerarios.json por herramientas/mapa/actualizar_mapa.jl: no editar a mano.")
    return objeto("ok" => true, "itinerarios" => datos["itinerarios"])
end

function pegamento(raiz, orden)
    ruta = joinpath(raiz, "Mapa", "pegamentos.json")
    datos = isfile(ruta) ? leer_json(ruta) : Objeto()
    clave = campo(orden, "clave")
    haskey(datos, clave) || falla(ta("ese itinerario no tiene pegamento todavía: genéralo primero"))
    e = datos[clave]
    accion = campo(orden, "accion")
    if accion == "elegir"
        modelo = campo(orden, "modelo")
        haskey(e["versiones"], modelo) || falla(ta("versión desconocida: {version}"; version = modelo))
        if get(e, "elegido", nothing) != modelo
            e["elegido"] = modelo
            e["revisado"] = false          # (otra versión: hay que volver a revisarla)
        end
    elseif accion == "revisado"
        e["revisado"] = verdadero(campo(orden, "valor"))
    elseif accion == "editar"
        b = get(orden, "base", nothing)
        base = (b !== nothing && haskey(e["versiones"], b)) ? e["versiones"][b] : Objeto()
        base = verdadero(base) ? base : Objeto()
        t = campo(orden, "texto")
        trans = verdadero(get(t, "transiciones", nothing)) ? t["transiciones"] : Objeto()
        version = objeto("fecha" => ahora(), "basado_en" => get(orden, "base", ""),
                         "introduccion" => strip(texto_python(get(t, "introduccion", ""))),
                         "transiciones" => objeto([texto_python(k) => strip(texto_python(v)) for (k, v) in trans]...),
                         "cierre" => strip(texto_python(get(t, "cierre", ""))))
        (isempty(version["introduccion"]) || isempty(version["cierre"])) && falla(ta("la introducción y el cierre no pueden quedar vacíos"))
        base_trans = verdadero(get(base, "transiciones", nothing)) ? base["transiciones"] : Objeto()
        Set(keys(version["transiciones"])) != Set(keys(base_trans)) && verdadero(base) &&
            falla(ta("las transiciones no coinciden con las de la versión de partida"))
        e["versiones"]["editado"] = version
        e["elegido"] = "editado"
        e["revisado"] = true
    else
        falla(ta("acción desconocida: {accion}"; accion = accion))
    end
    escribir(ruta, datos, "MAPA_PEGAMENTOS",
             "// Generado por herramientas/mapa/pegamento.jl (copia de pegamentos.json): el «pegamento» de los itinerarios")
    return objeto("ok" => true, "pegamento" => e)
end

# La huella del texto de la sección en que se explica un concepto (con sus subsecciones), como la calcula resumenes.jl
# al generar su resumen; nothing si no se encuentra la sección
function huella_seccion(raiz, cid)
    mapa = leer_json(joinpath(raiz, "Mapa", "conceptos.json"))
    secciones = leer_json(joinpath(raiz, "Mapa", "secciones.json"))
    k = findfirst(c -> c["id"] == cid, mapa["conceptos"])
    k === nothing && return nothing
    d = get(mapa["conceptos"][k], "definido_en", nothing)
    d === nothing && return nothing
    u = findfirst(x -> x["id"] == get(d, "unidad", ""), mapa["unidades"])
    u === nothing && return nothing
    lista = get(secciones, mapa["unidades"][u]["pagina"], nothing)
    lista === nothing && return nothing
    i = findfirst(s -> s["ancla"] !== nothing && s["ancla"] == get(d, "ancla", nothing), lista)
    i === nothing && (i = findfirst(s -> s["titulo"] == get(d, "seccion", ""), lista))
    i === nothing && return nothing
    h = [lista[i]["huella"]]
    j = i + 1
    while j <= length(lista) && lista[j]["nivel"] > lista[i]["nivel"]
        push!(h, lista[j]["huella"]); j += 1
    end
    return join(h, "")
end

function resumen(raiz, orden)
    ruta = joinpath(raiz, "Mapa", "resumenes.json")
    datos = isfile(ruta) ? leer_json(ruta) : Objeto()
    cid = campo(orden, "id")
    haskey(datos, cid) || falla(ta("ese concepto no tiene resumen todavía: genéralo primero"))
    e = datos[cid]
    get(orden, "accion", nothing) == "guardar" || falla(ta("acción desconocida"))
    texto = strip(texto_python(get(orden, "texto", "")))
    isempty(texto) && falla(ta("el resumen no puede quedar vacío"))
    if texto != strip(get(e, "texto", ""))
        e["texto"] = texto
        e["editado"] = ahora()
    end
    e["revisado"] = verdadero(get(orden, "revisado", true))
    # Revisado = comprobado con el texto de HOY de su sección: si esta había cambiado («desfasado»), deja de estarlo
    # (el «✓ Sigue valiendo» de los resúmenes; sin esto, la única salida era rehacerlo con el LLM y perder lo revisado)
    if e["revisado"]
        h = huella_seccion(raiz, cid)
        h === nothing || get(e, "huella", "") == h || (e["huella"] = h)
    end
    escribir(ruta, datos, "MAPA_RESUMENES",
             "// Generado por herramientas/mapa/resumenes.jl (copia de resumenes.json): resúmenes de nivel 2 de los conceptos")
    return objeto("ok" => true, "resumen" => e)
end

function editar(raiz, orden)
    objeto_ = get(orden, "objeto", nothing)
    return objeto_ == "catalogo" ? catalogo(raiz, orden) : objeto_ == "resumen" ? resumen(raiz, orden) : pegamento(raiz, orden)
end

function main(args)
    orden = JSON.parse(args[1])
    try
        println(json_texto(editar(RAIZ_SISTEMA, orden)))
    catch e
        e isa ErrorItinerario || rethrow()
        println(stderr, e.mensaje)
        return 1
    end
    return 0
end

end # module EditarItinerarios

abspath(PROGRAM_FILE) == (@__FILE__) && exit(EditarItinerarios.main(ARGS))
