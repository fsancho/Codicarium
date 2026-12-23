#=
editar_curso.jl — los CURSOS desde el panel (zona «Cursos»; PLAN_PANEL.md, fase 6; en Julia desde
PLAN_SISTEMA_JULIA.md, F1: hace lo mismo que editar_curso.py)

    julia --project=Julia/Servidor herramientas/cursos/editar_curso.jl leer             JSON: los cursos (su curso.json),
                                        las unidades del libro (libro.json), sus partes y el catálogo de itinerarios
    julia --project=Julia/Servidor herramientas/cursos/editar_curso.jl guardar '<JSON>' un curso.json entero (validado
                                        como en actualizar_cursos); después hay que actualizar los cursos (el panel lo hace)

Solo escribe Cursos/<id>/curso.json, y solo si la carpeta existe (un curso nuevo se crea con nuevo_curso, que pone
también su página). Conserva el orden de los campos y los que no conoce. Desde el panel: `EditarCurso.leer(raiz)` y
`EditarCurso.guardar(raiz, curso)`.
=#
isdefined(Main, :Comun) || Base.include(Main, joinpath(@__DIR__, "..", "comun", "Comun.jl"))
isdefined(Main, :ActualizarCursos) || Base.include(Main, joinpath(@__DIR__, "actualizar_cursos.jl"))

module EditarCurso

using Main.Comun
import Main.ActualizarCursos
using JSON

const ORDEN = ["id", "titulo", "corto", "titulacion", "institucion", "periodo", "estado", "profesores", "anterior",
               "descripcion", "hypothesis_grupo", "itinerario", "sin", "itinerarios"]
const ESTADOS = ["en preparación", "en curso", "terminado"]

struct ErrorCurso <: Exception
    mensaje::String
end
Base.showerror(io::IO, e::ErrorCurso) = print(io, e.mensaje)

leer_o(raiz, ruta, defecto) = (p = joinpath(raiz, ruta); isfile(p) ? leer_json(p) : defecto)

"Los cursos, las unidades y partes del libro y el catálogo de itinerarios (para la página)."
function leer(raiz = RAIZ_SISTEMA)
    cursos = Any[]
    carpeta = joinpath(raiz, "Cursos")
    for c in (isdir(carpeta) ? sort(readdir(carpeta)) : String[])
        f = joinpath(carpeta, c, "curso.json")
        isfile(f) || continue
        try
            push!(cursos, leer_json(f))
        catch e
            push!(cursos, objeto("id" => c, "error" => ta("curso.json no es un JSON válido: {error}"; error = sprint(showerror, e))))
        end
    end
    libro = leer_o(raiz, "libro.json", Objeto())
    catalogo = get(leer_o(raiz, joinpath("Mapa", "itinerarios.json"), Objeto()), "itinerarios", [])
    return objeto("cursos" => cursos, "estados" => ESTADOS, "secciones" => secciones_por_unidad(raiz),
                  "ejercicios" => ejercicios_por_unidad(raiz),
                  "unidades" => [objeto([k => get(u, k, "") for k in ("id", "titulo", "numero", "bloque")]...) for u in get(libro, "unidades", [])],
                  "bloques" => get(libro, "bloques", []),
                  "catalogo" => [objeto("id" => i["id"], "titulo" => get(i, "titulo", i["id"]), "grupo" => get(i, "grupo", "")) for i in catalogo])
end

"""
    secciones_por_unidad(raiz) -> Objeto

Las secciones y subsecciones (`##` y `###`) de cada unidad, {unidad: [{ancla, titulo, nivel, avanzada}]}, de
`Mapa/secciones.json` (para elegir en el panel qué quita un curso de cada capítulo: campo `sin`; PLAN.md §4, fase 3).
"""
function secciones_por_unidad(raiz)
    secciones = leer_o(raiz, joinpath("Mapa", "secciones.json"), Objeto())
    sale = Objeto()
    for u in get(leer_o(raiz, joinpath("Mapa", "conceptos.json"), Objeto()), "unidades", [])
        sale[u["id"]] = [objeto("ancla" => s["ancla"], "titulo" => s["titulo"], "nivel" => s["nivel"],
                                "avanzada" => get(s, "avanzada", false))
                         for s in get(secciones, u["pagina"], []) if s["ancla"] !== nothing && get(s, "nivel", 0) in (2, 3)]
    end
    return sale
end

"""
    ejercicios_por_unidad(raiz) -> Objeto

Los EJERCICIOS de cada unidad, para el recuento por curso del profesor (PLAN.md §10.7): {unidad: [{seccion, titulo,
corrige, lenguaje, solucion}]}. Son los recuadros `!!!ejercicio` y los bloques que se corrigen solos (`live ejercicio`):
uno de estos DENTRO del recuadro de su enunciado, o justo después, es el mismo ejercicio. `seccion`: el ancla de su sección o
subsección (como en `secciones_por_unidad`), o nothing si va antes de la primera.
"""
function ejercicios_por_unidad(raiz)
    secciones = leer_o(raiz, joinpath("Mapa", "secciones.json"), Objeto())
    sale = Objeto()
    for u in get(leer_o(raiz, joinpath("Mapa", "conceptos.json"), Objeto()), "unidades", [])
        f = joinpath(raiz, "Temas", u["pagina"])
        isfile(f) || continue
        lista = ejercicios_de_pagina(read(f, String), get(secciones, u["pagina"], []))
        isempty(lista) || (sale[u["id"]] = lista)
    end
    return sale
end
"El título de una sección, para compararlo: sin marcas ({avanzado}…), notas ni signos."
titulo_comparable(s) = replace(lowercase(replace(string(s), r"\{[a-záéíóú]+\}\s*$" => "", r"\^\[[^\]]*\]" => "")), r"[^\p{L}\p{N}]" => "")
function ejercicios_de_pagina(texto, secciones)
    lineas = split(replace(texto, "\r\n" => "\n"), '\n')
    corrigen = Dict(b.linea => b for b in bloques_de_pagina(texto) if b.ejercicio && !isempty(b.pruebas))
    sale = Any[]
    ancla, desde = nothing, 1               # (la sección en que se está, y por dónde va la búsqueda en `secciones`)
    recuadro, vacio = 0, false              # (el último !!!ejercicio, por su sitio en `sale`, y si aún espera su bloque)
    valla = nothing
    for (i, l) in enumerate(lineas)
        m = match(r"^([ \t]*)(~{3,}|`{3,})(.*)$", l)
        if m !== nothing
            if valla === nothing
                valla = m[2]
                b = get(corrigen, i, nothing)
                if b !== nothing
                    dato = objeto("corrige" => true, "lenguaje" => b.lenguaje, "solucion" => !isempty(b.solucion))
                    if recuadro > 0 && vacio
                        merge!(sale[recuadro], dato); vacio = false
                    else
                        push!(sale, merge!(objeto("seccion" => ancla, "titulo" => ""), dato))
                    end
                end
            elseif m[2][1] == valla[1] && length(m[2]) >= length(valla) && isempty(strip(m[3]))
                valla = nothing
            end
            continue
        end
        valla === nothing || continue
        s = match(r"^(#{2,3})\s+(.*?)\s*#*\s*$", l)
        if s !== nothing
            recuadro = 0
            buscado = titulo_comparable(s[2])
            k = findnext(x -> get(x, "nivel", 0) == length(s[1]) && titulo_comparable(x["titulo"]) == buscado, secciones, desde)
            k === nothing || (ancla = secciones[k]["ancla"]; desde = k + 1)
            continue
        end
        e = match(r"^\s*!!!\s*(\w+)\s*(?::(#\S*)?\s*(.*))?$", l)
        if e !== nothing
            recuadro = 0
            if lowercase(e[1]) in ("ejercicio", "exercise")
                push!(sale, objeto("seccion" => ancla, "titulo" => strip(something(e[3], "")), "corrige" => false, "lenguaje" => "", "solucion" => false))
                recuadro, vacio = length(sale), true
            end
        elseif recuadro > 0 && !isempty(strip(l)) && !startswith(l, r"[ \t]")
            recuadro = 0                    # (texto tras el recuadro: lo que venga después es otro)
        end
    end
    return sale
end

"""
    comprobar(raiz, curso) -> Objeto

Lo que diría `actualizar_cursos` del campo `sin` del curso tal como está en el panel, SIN guardarlo: {errores, avisos}
(los avisos, del mapa de conceptos: lo que una sección que entra necesita y solo se explica en una quitada).
"""
function comprobar(raiz, c)
    mapa = leer_o(raiz, joinpath("Mapa", "conceptos.json"), Objeto("unidades" => [], "conceptos" => []))
    secciones = leer_o(raiz, joinpath("Mapa", "secciones.json"), Objeto())
    vistas = String[u for g in get(c, "itinerario", []) for u in get(g, "unidades", [])]
    errores, avisos = String[], String[]
    ActualizarCursos.comprobar_sin(c, "curso", vistas, mapa, secciones, errores, avisos)
    quitar(m) = replace(m, r"^curso: " => "")
    return objeto("errores" => quitar.(errores), "avisos" => quitar.(avisos))
end

function texto(v, campo; obligatorio = true)
    v = String(strip(texto_python(v === nothing ? "" : v)))
    obligatorio && isempty(v) && throw(ErrorCurso(ta("falta «{campo}»"; campo = campo)))
    occursin('\n', v) && campo != "descripcion" && throw(ErrorCurso(ta("«{campo}»: sin saltos de línea"; campo = campo)))
    return v
end

"El curso limpio y validado (o un ErrorCurso que dice qué falla)."
function validar(raiz, c)
    d = leer(raiz)
    ids_unidades = Set(u["id"] for u in d["unidades"])
    ids_catalogo = Set(i["id"] for i in d["catalogo"])
    id = texto(get(c, "id", nothing), "id")
    occursin(r"^[a-z0-9][a-z0-9-]*$", id) || throw(ErrorCurso(ta("id no válido (minúsculas, cifras y guiones)")))
    isfile(joinpath(raiz, "Cursos", id, "curso.json")) ||
        throw(ErrorCurso(ta("no existe Cursos/{id}/curso.json: un curso nuevo se crea con «Crear un curso nuevo»"; id = id)))
    limpio = objeto("id" => id)
    for campo in ("titulo", "corto", "titulacion", "institucion", "periodo")
        limpio[campo] = texto(get(c, campo, nothing), campo)
    end
    limpio["estado"] = texto(get(c, "estado", nothing), "estado")
    profesores = get(c, "profesores", [])
    profesores isa AbstractString && (profesores = split(profesores, ','))
    limpio["profesores"] = [texto(p, "profesores") for p in profesores if !isempty(strip(texto_python(p)))]
    anterior = verdadero(get(c, "anterior", nothing)) ? c["anterior"] : Objeto()
    if verdadero(get(anterior, "url", nothing)) || verdadero(get(anterior, "texto", nothing))
        url = texto(get(anterior, "url", nothing), ta("anterior (dirección)"))
        occursin(r"^https?://\S+$", url) || throw(ErrorCurso(ta("«anterior»: la dirección debe empezar por http:// o https://")))
        limpio["anterior"] = objeto("texto" => texto(get(anterior, "texto", nothing), ta("anterior (texto)")), "url" => url)
    end
    limpio["descripcion"] = texto(get(c, "descripcion", nothing), "descripcion"; obligatorio = false)
    # el grupo de Hypothesis del curso (md/anotaciones.js): su identificador, o el enlace de invitación, del que se saca
    grupo = strip(texto(get(c, "hypothesis_grupo", nothing), "hypothesis_grupo"; obligatorio = false))
    m = match(r"^https?://hypothes\.is/groups/([A-Za-z0-9]+)(/.*)?$", grupo)
    m === nothing || (grupo = m.captures[1])
    if !isempty(grupo)
        occursin(r"^[A-Za-z0-9]{4,20}$", grupo) ||
            throw(ErrorCurso(ta("el grupo de Hypothesis no es válido: pon su enlace de invitación (https://hypothes.is/groups/…) o su identificador")))
        limpio["hypothesis_grupo"] = String(grupo)
    end
    grupos, vistas = Any[], Set{String}()
    for g in get(c, "itinerario", [])
        tit = texto(get(g, "titulo", nothing), ta("título de un grupo del itinerario"))
        unidades = String[]
        for u in get(g, "unidades", [])
            u in ids_unidades || throw(ErrorCurso(ta("la unidad «{unidad}» no existe en el libro"; unidad = u)))
            u in vistas && throw(ErrorCurso(ta("la unidad «{unidad}» está dos veces en el itinerario"; unidad = u)))
            push!(vistas, u)
            push!(unidades, u)
        end
        grupo = objeto("titulo" => tit, "unidades" => unidades)
        nota = texto(get(g, "nota", nothing), "nota"; obligatorio = false)
        isempty(nota) || (grupo["nota"] = nota)
        push!(grupos, grupo)
    end
    any(g -> !isempty(g["unidades"]), grupos) || throw(ErrorCurso(ta("el itinerario no tiene ningún capítulo")))
    limpio["itinerario"] = grupos
    # Las secciones que quita (opcional): solo de unidades del itinerario y con anclas que existen; sin listas vacías
    sin = get(c, "sin", nothing)
    if sin !== nothing
        sin isa AbstractDict || throw(ErrorCurso(ta("«sin» tiene que ser un objeto {unidad: [anclas]}")))
        limpio_sin = Objeto()
        for (u, anclas) in sin
            anclas isa AbstractVector || throw(ErrorCurso(ta("«sin» de «{unidad}» tiene que ser una lista de anclas"; unidad = u)))
            isempty(anclas) && continue
            u in vistas || throw(ErrorCurso(ta("«sin» quita secciones de «{unidad}», que no está en el itinerario"; unidad = u)))
            limpio_sin[u] = unique(String[texto(a, "sin") for a in anclas])
        end
        if !isempty(limpio_sin)
            r = comprobar(raiz, objeto("itinerario" => grupos, "sin" => limpio_sin))
            isempty(r["errores"]) || throw(ErrorCurso(join(r["errores"], "\n")))
            limpio["sin"] = limpio_sin
        end
    end
    its = collect(get(c, "itinerarios", []))
    for i in its
        i in ids_catalogo || throw(ErrorCurso(ta("el itinerario «{itinerario}» no está en el catálogo del mapa"; itinerario = i)))
    end
    limpio["itinerarios"] = its
    return limpio
end

"Guarda un curso.json (validado; el orden de siempre, y lo que no se conoce se conserva)."
function guardar(raiz, c)
    nuevo = validar(raiz, c)
    ruta = joinpath(raiz, "Cursos", nuevo["id"], "curso.json")
    viejo_texto = read(ruta, String)
    viejo = JSON.parse(viejo_texto)
    # el orden de siempre, y lo que no conocemos se conserva; los opcionales vacíos, fuera
    final = Objeto()
    for k in vcat(ORDEN, [k for k in keys(viejo) if !(k in ORDEN)])
        v = haskey(nuevo, k) ? nuevo[k] : get(viejo, k, nothing)
        (v === nothing || (k in ("profesores", "itinerarios", "descripcion") && !verdadero(v) && !haskey(viejo, k))) && continue
        k in ("anterior", "sin") && !haskey(nuevo, k) && continue
        final[k] = v
    end
    nl = occursin("\r\n", viejo_texto) ? "\r\n" : "\n"
    texto_nuevo = replace(json_texto(final; sangria = 1) * "\n", "\n" => nl)
    cambiado = texto_nuevo != viejo_texto
    cambiado && write(ruta, texto_nuevo)
    return objeto("ok" => true, "cambiado" => cambiado)
end

function main(args)
    orden = isempty(args) ? "" : args[1]
    try
        if orden == "leer"
            println(json_texto(leer()))
        elseif orden == "guardar"
            println(json_texto(guardar(RAIZ_SISTEMA, JSON.parse(args[2]))))
        else
            println("uso: editar_curso.jl leer | guardar '<JSON>'")
            return 2
        end
    catch e
        e isa ErrorCurso || rethrow()
        println(stderr, e.mensaje)
        return 1
    end
    return 0
end

end # module EditarCurso

abspath(PROGRAM_FILE) == (@__FILE__) && exit(EditarCurso.main(ARGS))
