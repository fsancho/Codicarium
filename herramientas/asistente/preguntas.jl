#=
preguntas.jl — el registro de las PREGUNTAS DE AUTOEVALUACIÓN (herramientas/asistente/preguntas/<carpeta>.json, de
autoevaluacion.jl) y lo que se escribe a partir de él (PLAN_ASISTENTE.md, fase 5; en Julia desde PLAN_SISTEMA_JULIA.md,
F3: hace lo mismo que preguntas.py)

    julia --project=Julia/Servidor herramientas/asistente/preguntas.jl js <carpeta>       (o «js» sin carpeta: todas)
        escribe el BORRADOR herramientas/asistente/preguntas/<carpeta>.js (todas menos las quitadas, con su estado: lo
        usa la página en modo autor) y la parte PUBLICABLE Temas/<carpeta>/index.preguntas.js (solo las REVISADAS y no
        quitadas de secciones no desfasadas; si no queda ninguna, el fichero se borra)
    julia --project=Julia/Servidor herramientas/asistente/preguntas.jl estado               resumen por capítulo (JSON)
    julia --project=Julia/Servidor herramientas/asistente/preguntas.jl pendientes           las sin revisar (la bandeja)
    julia --project=Julia/Servidor herramientas/asistente/preguntas.jl registro <carpeta>   el registro de un capítulo
    julia --project=Julia/Servidor herramientas/asistente/preguntas.jl editar '<orden JSON>'  {carpeta, ancla, id, cambios}

Lo usan autoevaluacion.jl (tras cada sección) y el panel (al revisar). Desde Julia: `Preguntas.estado(raiz)`, etc.
=#
isdefined(Main, :Comun) || Base.include(Main, joinpath(@__DIR__, "..", "comun", "Comun.jl"))

module Preguntas

using Main.Comun
using JSON

const PUBLICOS = ["id", "tipo", "nivel", "enunciado", "codigo", "opciones", "correcta", "respuesta", "tolerancia",
                  "explicacion", "errores", "conceptos"]
const EDITABLES = Set(["enunciado", "codigo", "opciones", "correcta", "respuesta", "tolerancia", "explicacion", "errores",
                       "nivel", "revisado", "quitada"])

struct ErrorPreguntas <: Exception
    mensaje::String
end
Base.showerror(io::IO, e::ErrorPreguntas) = print(io, e.mensaje)
falla(m) = throw(ErrorPreguntas(m))

carpeta_registros(raiz) = joinpath(raiz, "herramientas", "asistente", "preguntas")
leer(raiz, carpeta) = leer_json(joinpath(carpeta_registros(raiz), carpeta * ".json"))
# (como preguntas.py: los ficheros se escriben en modo texto, con CRLF en Windows; el registro, sin salto final)
function guardar(raiz, carpeta, reg)
    ruta = joinpath(carpeta_registros(raiz), carpeta * ".json")
    escribir_texto(ruta * ".tmp", json_texto(reg; sangria = 1); fin = FIN_TEXTO_PYTHON)
    reemplazar_fichero(ruta * ".tmp", ruta)
    escribir_js(raiz, carpeta)
end
secciones_de(raiz, pagina) = get(leer_json(joinpath(raiz, "Mapa", "secciones.json")), pagina, [])
# (si dos secciones tienen la misma ancla, «The references» y «References», vale la PRIMERA, como en el navegador)
huellas_actuales(raiz, pagina) = Dict(s["ancla"] => s["huella"] for s in reverse(secciones_de(raiz, pagina)) if verdadero(get(s, "ancla", nothing)))
carpetas(raiz) = isdir(carpeta_registros(raiz)) ? sort([f[1:end-5] for f in readdir(carpeta_registros(raiz)) if endswith(f, ".json")]) : String[]

function escribir_js(raiz, carpeta)
    reg = leer(raiz, carpeta)
    huellas = huellas_actuales(raiz, reg["pagina"])
    borrador, publico = Objeto(), Objeto()
    for (ancla, s) in reg["secciones"]
        desfasada = get(huellas, ancla, nothing) != get(s, "huella", nothing)
        ps = [p for p in s["preguntas"] if !verdadero(get(p, "quitada", nothing))]
        isempty(ps) || (borrador[ancla] = objeto("titulo" => s["titulo"], "desfasada" => desfasada, "preguntas" => ps))
        pub = [objeto([k => p[k] for k in PUBLICOS if haskey(p, k)]...) for p in ps if verdadero(get(p, "revisado", nothing))]
        !isempty(pub) && !desfasada && (publico[ancla] = pub)
    end
    escribir_texto(joinpath(carpeta_registros(raiz), carpeta * ".js"),
        "// BORRADOR de las preguntas de autoevaluación (todas, revisadas o no): lo carga md/autoevaluacion.js\n" *
        "// en modo autor. Generado por herramientas/asistente/preguntas.jl desde " * carpeta * ".json. No se publica.\n" *
        "window.LIBRO_PREGUNTAS_BORRADOR = " * json_texto(objeto("pagina" => reg["pagina"], "secciones" => borrador)) * ";\n";
        fin = FIN_TEXTO_PYTHON)
    destino = joinpath(raiz, "Temas", carpeta, "index.preguntas.js")
    if !isempty(publico)
        escribir_texto(destino,
            "// Preguntas de autoevaluación REVISADAS de esta página (las pone md/autoevaluacion.js al final de\n" *
            "// cada sección). Generado por herramientas/asistente/preguntas.jl: no editar a mano.\n" *
            "window.LIBRO_PREGUNTAS = " * json_texto(objeto("secciones" => publico)) * ";\n"; fin = FIN_TEXTO_PYTHON)
    elseif isfile(destino)
        rm(destino)
    end
    return length(borrador), sum(length, values(publico); init = 0)
end

function estado(raiz = RAIZ_SISTEMA)
    res = Objeto()
    for c in carpetas(raiz)
        reg = leer(raiz, c)
        huellas = huellas_actuales(raiz, reg["pagina"])
        ps = [p for s in values(reg["secciones"]) for p in s["preguntas"]]
        vivas = [p for p in ps if !verdadero(get(p, "quitada", nothing))]
        desf = [(a, s) for (a, s) in reg["secciones"] if get(huellas, a, nothing) != get(s, "huella", nothing)]
        cuenta(e) = count(p -> get(p, "comprobacion_estado", nothing) == e, vivas)
        res[c] = objeto("secciones" => length(reg["secciones"]), "desfasadas" => length(desf),
                        # (cuáles: para enseñarlas una a una en el panel)
                        "secciones_desfasadas" => [objeto("ancla" => a, "titulo" => s["titulo"]) for (a, s) in desf],
                        "preguntas" => length(vivas), "quitadas" => length(ps) - length(vivas),
                        "revisadas" => count(p -> verdadero(get(p, "revisado", nothing)), vivas),
                        "ok" => cuenta("ok"), "dudosas" => cuenta("dudosa"), "fallos" => cuenta("fallo"))
    end
    return res
end

"El registro de un capítulo para el panel, con «desfasada» en cada sección y en el orden de la página."
function registro(raiz, carpeta)
    reg = leer(raiz, carpeta)
    lista = secciones_de(raiz, reg["pagina"])
    # (con anclas repetidas, la primera: por eso al revés)
    orden = Dict(s["ancla"] => k - 1 for (k, s) in reverse(collect(enumerate(lista))) if verdadero(get(s, "ancla", nothing)))
    huellas = Dict(s["ancla"] => s["huella"] for s in reverse(lista) if verdadero(get(s, "ancla", nothing)))
    secs = Any[]
    for (ancla, s) in sort(collect(reg["secciones"]); by = x -> get(orden, x[1], 999))   # (estable, como sorted)
        d = objeto([k => v for (k, v) in s]...)
        d["ancla"] = ancla
        d["desfasada"] = get(huellas, ancla, nothing) != get(s, "huella", nothing)
        push!(secs, d)
    end
    return objeto("carpeta" => carpeta, "pagina" => reg["pagina"], "secciones" => secs)
end

numero(v) = parse(Float64, replace(texto_python(v), ',' => '.'))
function entero(v)
    v isa Integer && return Int(v)
    v isa AbstractFloat && return trunc(Int, v)                     # (int(3.7) = 3, como Python)
    return parse(Int, strip(texto_python(v)))
end

"orden = {carpeta, ancla, id, cambios: {campo: valor}} (solo los campos EDITABLES, validados)."
function editar(raiz, orden)
    carpeta = orden["carpeta"]
    (!isempty(replace(carpeta, '_' => "")) && all(c -> isletter(c) || isnumeric(c), replace(carpeta, '_' => ""))) ||
        falla(ta("carpeta no válida"))
    reg = leer(raiz, carpeta)
    if get(orden, "accion", nothing) == "aceptar_seccion"
        # La sección cambió, pero el autor ha comprobado que sus preguntas siguen valiendo: se apunta la huella actual
        s = get(reg["secciones"], orden["ancla"], nothing)
        actual = get(huellas_actuales(raiz, reg["pagina"]), orden["ancla"], nothing)
        (s === nothing || actual === nothing) && falla(ta("no encuentro esa sección"))
        s["huella"] = actual
        guardar(raiz, carpeta, reg)
        return objeto("ok" => true, "ancla" => orden["ancla"])
    end
    s = get(reg["secciones"], orden["ancla"], nothing)
    ps = s === nothing ? [] : get(s, "preguntas", [])
    i = findfirst(q -> q["id"] == orden["id"], ps)
    i === nothing && falla(ta("no encuentro la pregunta"))
    p = ps[i]
    cambios = get(orden, "cambios", Objeto())
    malos = sort([k for k in keys(cambios) if !(k in EDITABLES)])
    isempty(malos) || falla(ta("campos no editables: {campos}"; campos = join(malos, ", ")))
    for (k, v) in cambios
        if k in ("revisado", "quitada")
            v = verdadero(v)
        elseif k == "correcta"
            v = entero(v)
            1 <= v <= 4 || falla(ta("correcta: de 1 a 4"))
        elseif k in ("respuesta", "tolerancia")
            v = numero(v)
        elseif k in ("opciones", "errores")
            (v isa AbstractVector && length(v) == 4 && all(x -> x isa AbstractString, v)) || falla(ta("{campo}: cuatro textos"; campo = k))
        elseif !(v isa AbstractString)
            falla(ta("{campo}: texto"; campo = k))
        end
        if get(p, k, nothing) != v && !(k in ("revisado", "quitada"))
            p["editada"] = true
            if k in ("codigo", "opciones", "correcta", "respuesta", "tolerancia") && get(p, "tipo", nothing) != "opcion"
                p["comprobacion_estado"] = "sin_comprobar"      # (vuelve a comprobarse con --comprobar)
                p["comprobacion_nota"] = "editada: falta volver a ejecutar su código"
            end
        end
        p[k] = v
    end
    guardar(raiz, carpeta, reg)
    return p
end

"Todas las preguntas sin revisar (ni quitar) de todos los capítulos: para la bandeja de revisión del panel."
function pendientes(raiz = RAIZ_SISTEMA)
    lista = Any[]
    for c in carpetas(raiz)
        r = registro(raiz, c)
        for s in r["secciones"], p in s["preguntas"]
            !verdadero(get(p, "revisado", nothing)) && !verdadero(get(p, "quitada", nothing)) &&
                push!(lista, objeto("carpeta" => c, "ancla" => s["ancla"], "seccion" => s["titulo"], "desfasada" => s["desfasada"], "pregunta" => p))
        end
    end
    return lista
end

function main(args)
    orden = isempty(args) ? "" : args[1]
    if orden == "pendientes"
        println(json_texto(pendientes()))
    elseif orden == "registro"
        println(json_texto(registro(RAIZ_SISTEMA, args[2])))
    elseif orden == "editar"
        try
            println(json_texto(editar(RAIZ_SISTEMA, JSON.parse(args[2]))))
        catch e
            e isa ErrorPreguntas || rethrow()
            println(stderr, e.mensaje)
            return 1
        end
    elseif orden == "js"
        for c in (length(args) > 1 ? args[2:end] : carpetas(RAIZ_SISTEMA))
            b, p = escribir_js(RAIZ_SISTEMA, c)
            println(ta("{carpeta}: {secciones} secciones en el borrador, {preguntas} preguntas publicadas"; carpeta = c, secciones = b, preguntas = p))
        end
    elseif orden == "estado"
        println(json_texto(estado(); sangria = 1))
    else
        println("uso: preguntas.jl js [<carpeta>…] | estado | pendientes | registro <carpeta> | editar '<orden JSON>'")
        return 2
    end
    return 0
end

end # module Preguntas

abspath(PROGRAM_FILE) == (@__FILE__) && exit(Preguntas.main(ARGS))
