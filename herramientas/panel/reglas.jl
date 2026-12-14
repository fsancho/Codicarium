#=
reglas.jl — el ESTADO de cada pieza del códice, calculado en el servidor a partir de las reglas DECLARADAS en
herramientas/panel/piezas.json (PLAN_PANEL.md, fase 3). Antes lo calculaba la página de la maqueta (estado.html).

Cada pieza dice en piezas.json qué TIPO de regla usa y con qué datos («regla»: {"tipo": …, …}). Los tipos son un
catálogo: unos genéricos, que sirven a cualquier códice con esta metodología («fuente», «fechas»), y otros propios de
lo que tiene este códice (salidas de los bloques, modelos entrenados, registros con revisión…). Cada regla devuelve:

    estado     el del problema más grave, o el de base si no hay problemas
    detalle    una línea para la tarjeta
    problemas  uno por elemento afectado: {texto, estado, accion}
    posibles   avisos dudosos, que no cuentan como problemas

y cada problema lleva lo que lo arregla (accion): {tarea, parametros, rotulo} | {enlace, rotulo} | {confirmar, rotulo}
| una lista de varias.
=#

const ESTADOS_VALIDOS = ("aldia", "desfasada", "revisar", "error", "fuente", "sincomprobar", "quiza")
const GRAVEDAD = Dict("error" => 3, "desfasada" => 2, "revisar" => 1)

accion_tarea(id, parametros = Dict{String, Any}(), rotulo = nothing) =
    Dict{String, Any}("tarea" => id, "parametros" => parametros, "rotulo" => rotulo)
accion_revisar(pagina, rotulo = "Revisar →") = Dict{String, Any}("enlace" => "/" * pagina, "rotulo" => rotulo)
accion_confirmar(clave) = Dict{String, Any}("confirmar" => clave, "rotulo" => "✓ Sigue valiendo")
problema(texto, estado, accion = nothing) = Dict{String, Any}("texto" => texto, "estado" => estado, "accion" => accion)

# ── Comodines en rutas: «Julia/Librerias/*.jl», «Temas/*/index.html» (un * por tramo; sin ..) ──
function expandir(patron)
    tramos = split(patron, '/')
    rutas = [RAIZ]
    for t in tramos
        nuevas = String[]
        for r in rutas
            if occursin('*', t)
                isdir(r) || continue
                re = Regex("^" * replace(t, "." => "\\.", "*" => "[^/]*") * "\$")
                append!(nuevas, [joinpath(r, x) for x in readdir(r) if occursin(re, x) && !(x in EXCLUIR)])
            else
                push!(nuevas, joinpath(r, t))
            end
        end
        rutas = nuevas
    end
    return sort(filter(ispath, rutas))
end

# ── Los tipos de regla ──

# Lo que escribe el autor: sin estado propio; un detalle con un recuento opcional ({n})
function regla_fuente(r, E)
    n = get(r, "cuenta", "") == "paginas_live" ? length(E["paginas"]) :
        get(r, "cuenta", "") == "itinerarios" ? E["itinerarios"]["total"] :
        get(r, "cuenta", "") == "cursos" ? length(E["cursos"]) : nothing
    detalle = n === nothing ? r["detalle"] : replace(r["detalle"], "{n}" => string(n))
    n == 1 && (detalle = replace(detalle, r"(\d+) (\w+)s\b" => s"\1 \2"))     # («1 cursos» → «1 curso»)
    return Dict("base" => ["fuente", detalle])
end

# Un fichero derivado frente a sus fuentes, por FECHAS (fiables cuando las fuentes son ficheros de datos).
# comprobaciones: [{destino, fuentes: [patrones], pares (destino y fuente con el mismo *), tarea, parametros, rotulo,
# posible (aviso dudoso, no problema), mensaje}]. Un problema por comprobación (con las fuentes posteriores, las 3 primeras).
function regla_fechas(r, E)
    problemas, posibles = Any[], Any[]
    for c in r["comprobaciones"]
        accion = haskey(c, "tarea") ? accion_tarea(c["tarea"], get(c, "parametros", Dict{String, Any}()), get(c, "rotulo", nothing)) : nothing
        lista = get(c, "posible", false) === true ? posibles : problemas
        if get(c, "pares", false) === true                 # destino y fuente emparejados por el comodín
            for f in expandir(c["fuentes"][1])
                destino = joinpath(dirname(f), basename(c["destino"]))
                (!isfile(destino) || mtime(f) > mtime(destino)) &&
                    push!(lista, problema("$(rel(f)) es posterior a $(rel(destino))", "desfasada", accion))
            end
            continue
        end
        destino = joinpath(RAIZ, split(c["destino"], '/')...)
        if !isfile(destino)
            push!(lista, problema("no existe $(c["destino"])", "desfasada", accion)); continue
        end
        post = [rel(f) for p in c["fuentes"] for f in expandir(p) if mtime(f) > mtime(destino)]
        isempty(post) && continue
        quien = join(first(post, 3), ", ") * (length(post) > 3 ? " y $(length(post) - 3) más" : "")
        texto = get(c, "mensaje", "{fuentes} " * (length(post) == 1 ? "es posterior" : "son posteriores") * " a {destino}")
        push!(lista, problema(replace(texto, "{fuentes}" => quien, "{destino}" => c["destino"]),
                              get(c, "posible", false) === true ? "quiza" : "desfasada", accion))
    end
    return Dict("base" => ["aldia", get(r, "al_dia", "al día con sus fuentes")], "problemas" => problemas, "posibles" => posibles)
end

# Un registro cuyas entradas revisa el autor (referencias, imágenes): cuántas faltan por revisar
function regla_revision(r, E)
    x = E[r["registro"]]
    total, rev = x["total"], x[get(r, "campo", "revisadas")]
    base = "$total revisadas" * (get(x, "discrepancias", 0) > 0 ? " · $(x["discrepancias"]) sin coincidencia automática" : "")
    probs = rev < total ? [problema("$(total - rev) de $total $(r["nombre"]) sin revisar", "revisar", accion_revisar("revisar?tipo=" * r["tipo_bandeja"]))] : []
    return Dict("base" => ["aldia", base], "problemas" => probs)
end

# Los resultados guardados de los bloques ejecutables, página a página (situacion_salidas: código de los bloques y
# huella de las librerías que carga cada página)
function regla_salidas(r, E)
    ps = E["paginas"]
    mal = [p for p in ps if p["estado"] != "al día" && !startswith(p["estado"], "quizá")]
    quiza = [p for p in ps if startswith(p["estado"], "quizá")]
    Dict("base" => ["aldia", "$(length(ps)) páginas"],
         "problemas" => [problema("$(p["pagina"]): $(p["estado"])", "desfasada",
                                  accion_tarea("salidas_pagina", Dict("pagina" => p["pagina"]), "Regenerar esta página")) for p in mal],
         "posibles" => [problema("$(p["pagina"]): $(replace(p["estado"], r"^quizá: " => ""))", "quiza",
                                 [accion_tarea("salidas_pagina", Dict("pagina" => p["pagina"]), "Regenerar"), accion_confirmar(p["clave"])]) for p in quiza])
end

# Los modelos entrenados (situacion_modelo: por huella del código)
function regla_modelos(r, E)
    ms = E["modelos"]
    Dict("base" => ["aldia", "$(length(ms)) modelos"],
         "problemas" => [problema("$(m["modelo"]): $(m["estado"])", "desfasada", accion_tarea(m["tarea"], Dict{String, Any}(), "Entrenar"))
                         for m in ms if !isempty(m["aviso"]) && !startswith(m["estado"], "quizá")],
         "posibles" => [problema("$(m["modelo"]): $(replace(m["estado"], r"^quizá: " => ""))", "quiza",
                                 [accion_tarea(m["tarea"], Dict{String, Any}(), "Reentrenar"), accion_confirmar(m["clave"])])
                        for m in ms if startswith(m["estado"], "quizá")])
end

function regla_paquete(r, E)
    p = E["paquete"]
    # (sin la web del códice no se puede hacer: empaquetar.jl la necesita; eso no lo arregla una tarea, sino el autor)
    accion = get(p, "sin_web", false) === true ?
             Dict{String, Any}("enlace" => "/configuracion", "rotulo" => "Pon la web del códice en Configuración →") : accion_tarea("paquete")
    texto = get(p, "sin_web", false) === true ? p["aviso"] * " (y falta la web del códice, [web] url, que el paquete necesita)" : p["aviso"]
    Dict("base" => ["aldia", "generado " * p["fecha"]],
         "problemas" => isempty(p["aviso"]) ? [] : [problema(texto, "desfasada", accion)])
end

function regla_resumenes(r, E)
    x = E["resumenes"]
    probs = Any[]
    x["desfasados"] > 0 && push!(probs, problema("$(x["desfasados"]) resúmenes con la sección cambiada", "desfasada",
                                                 accion_tarea("resumenes", Dict("desfasados" => true), "Rehacer los desfasados")))
    x["revisados"] < x["total"] && push!(probs, problema("$(x["total"] - x["revisados"]) de $(x["total"]) resúmenes sin revisar", "revisar", accion_revisar("revisar?tipo=resumen")))
    Dict("base" => ["aldia", "$(x["total"]) revisados"], "problemas" => probs)
end

function regla_pegamento(r, E)
    x = E["itinerarios"]
    probs = Any[]
    x["con_texto"] < x["total"] && push!(probs, problema("$(x["total"] - x["con_texto"]) itinerarios del catálogo sin texto de enlace", "desfasada",
                                                         accion_tarea("pegamento", Dict("enlace" => ""), "Generar los que faltan")))
    x["revisados"] < x["con_texto"] && push!(probs, problema("$(x["con_texto"] - x["revisados"]) textos de enlace sin revisar", "revisar", accion_revisar("revisar?tipo=pegamento")))
    Dict("base" => ["aldia", "$(x["total"]) revisados"], "problemas" => probs)
end

# Las preguntas de autoevaluación: una por SECCIÓN desfasada (verla o regenerar sus preguntas) y las sin revisar
function regla_preguntas(r, E)
    x = E["preguntas"]
    probs = Any[]
    for (c, secciones) in sort(collect(get(x, "desfasadas_por_capitulo", Dict())); by = first), s in secciones
        push!(probs, problema("$(replace(c, '_' => ' ')) › «$(s["titulo"])»: su texto cambió después de generar sus preguntas", "desfasada",
            [accion_revisar("autoevaluacion?capitulo=$(HTTP.escapeuri(c))&filtro=desfasadas#$(s["ancla"])", "Ver →"),
             accion_tarea("autoevaluacion", Dict("capitulo" => c, "desfasados" => true), "Regenerar sus preguntas")]))
    end
    x["revisadas"] < x["preguntas"] && push!(probs, problema("$(x["preguntas"] - x["revisadas"]) preguntas sin revisar", "revisar", accion_revisar("revisar?tipo=pregunta")))
    Dict("base" => ["aldia", "$(x["preguntas"]) revisadas en $(x["capitulos"]) capítulos"], "problemas" => probs)
end

regla_grabaciones(r, E) = Dict("base" => ["aldia", "$(length(E["grabaciones"])) ficheros · $(sum(g -> g["respuestas"], E["grabaciones"]; init = 0)) respuestas"])

# La web: lo PREPARADO en publicar/ frente al último commit (si se ha subido al servidor, el panel no lo sabe)
function regla_web(r, E)
    w = E["derivadas"]["web"]
    Dict("base" => ["aldia", "preparada el " * w["preparada"]],
         "problemas" => isempty(w["aviso"]) ? [] : [problema(w["aviso"], "desfasada", [accion_tarea("publicar", Dict{String, Any}(), "Preparar la publicación"),
                                                                                         accion_revisar("publicar", "Publicar →")])])
end

function regla_git(r, E)
    g = E["git"]
    haskey(g, "error") && return Dict("base" => ["error", g["error"]])
    probs = Any[]
    guardar = accion_revisar("publicar#repositorio", "Guardar →")       # (la página «Publicar»: commit + push con su lista)
    g["cambios"] > 0 && push!(probs, problema("$(g["cambios"]) ficheros con cambios sin commit", "desfasada", guardar))
    g["por_subir"] > 0 && push!(probs, problema("$(g["por_subir"]) commits sin subir (git push)", "desfasada", guardar))
    g["por_bajar"] > 0 && push!(probs, problema("$(g["por_bajar"]) commits por bajar (del otro ordenador)", "desfasada",
                                               accion_revisar("publicar#repositorio", "Traer →")))
    Dict("base" => ["aldia", get(g, "remoto", true) === false ? "sin repositorio remoto (solo en este ordenador)" : "todo subido"], "problemas" => probs)
end

# La configuración del códice (libro.toml): ¿coinciden con ella los ficheros estáticos (título, autor…)?
# (herramientas/configuracion/aplicar.jl, en este proceso: una línea por diferencia; la arregla la tarea)
function regla_configuracion(r, E)
    lineas = try Aplicar.revisar(RAIZ; escribir = false) catch err; ["no se ha podido comprobar: " * sprint(showerror, err)] end
    titulo = try dato(configuracion_libro(RAIZ), "libro", "titulo") catch err; "libro.toml no es válido" end
    isempty(lineas) && return Dict("base" => ["fuente", titulo])
    Dict("base" => ["fuente", titulo],
         "problemas" => [problema(l, "desfasada", accion_tarea("aplicar_configuracion", Dict{String, Any}(), "Aplicar")) for l in lineas])
end

# Copias que tienen que ser IGUALES (regla genérica): «pares» = [[original, copia], …] desde la raíz (p. ej. la copia
# de LLM.jl que usan el servidor y las herramientas, frente a la del códice). Un par puede ser de CARPETAS: se comparan
# fichero a fichero (los mismos ficheros, con el mismo contenido). La «tarea» las vuelve a copiar.
function ficheros_de(carpeta)
    [relpath(joinpath(d, f), carpeta) for (d, _, fs) in walkdir(carpeta) for f in fs]
end
function regla_copias(r, E)
    distintas = String[]
    for (original, copia) in r["pares"]
        a, b = joinpath(RAIZ, original), joinpath(RAIZ, copia)
        if isdir(a)
            isdir(b) || (push!(distintas, "no existe la copia $copia"); continue)
            fa, fb = Set(ficheros_de(a)), Set(ficheros_de(b))
            dif = [f for f in union(fa, fb) if !(f in fa && f in fb) || read(joinpath(a, f)) != read(joinpath(b, f))]
            isempty(dif) || push!(distintas, "$copia no es igual que $original ($(length(dif)) ficheros: " *
                                             join(first(sort(dif), 3), ", ") * (length(dif) > 3 ? "…" : "") * ")")
            continue
        end
        isfile(a) || (push!(distintas, "no existe $original"); continue)
        (!isfile(b) || read(a) != read(b)) && push!(distintas, "$copia no es igual que $original")
    end
    accion = haskey(r, "tarea") ? accion_tarea(r["tarea"], Dict{String, Any}(), "Copiar") : nothing
    Dict("base" => ["aldia", "$(length(r["pares"])) copias iguales"],
         "problemas" => [problema(d, "desfasada", accion) for d in distintas])
end

# El índice del códice (Temas/indice.json): ¿coincide con él la portada?, ¿hay capítulos (carpetas de Temas/) fuera del
# índice o entradas del índice sin carpeta? (herramientas/indice/indice.py leer)
function regla_indice(r, E)
    isfile(joinpath(RAIZ, "Temas", "indice.json")) ||
        return Dict("base" => ["error", "falta Temas/indice.json (créalo con: julia --project=Julia/Servidor herramientas/indice/indice.jl --desde-portada)"])
    d = indice_del_libro()
    partes = d["indice"]["partes"]
    n = sum(length(p["capitulos"]) for p in partes; init = 0)
    probs = Any[]
    for x in d["problemas"]
        push!(probs, occursin("portada", x) ? problema(x, "desfasada", accion_tarea("escribir_indice", Dict{String, Any}(), "Escribir la portada")) :
                                             problema(x, "error", accion_revisar("indice", "Corregir el índice →")))
    end
    for c in d["sueltas"]
        push!(probs, problema("Temas/$c no está en el índice (ni en la portada)", "revisar", accion_revisar("indice", "Ponerlo en el índice →")))
    end
    Dict("base" => ["fuente", "$(length(partes)) partes · $n capítulos"], "problemas" => probs)
end

# Los conceptos que propone un LLM para el mapa (herramientas/mapa/conceptos_propuestos.py estado): secciones sin
# propuesta (un capítulo nuevo), secciones reescritas desde que se aceptaron sus conceptos y propuestas por revisar
function regla_conceptos(r, E)
    d = estado_conceptos()
    probs, posibles, total = Any[], Any[], 0
    # (un mapa hecho sin las propuestas —a mano, o traído de otro sitio— no tiene registro: todas sus secciones saldrían
    # «sin conceptos»; lo que toca es importarlo, no proponerlos de nuevo)
    sin_registro = !isdir(joinpath(RAIZ, "herramientas", "mapa", "propuestas"))
    total_mapa = sum(c["conceptos"] for c in d["capitulos"]; init = 0)
    secciones_sin = sum(length(c["sin_revisar"]) for c in d["capitulos"]; init = 0)
    if sin_registro && total_mapa > 0 && secciones_sin > 0
        push!(probs, problema("El mapa tiene $total_mapa conceptos, pero no el registro de propuestas: sus $secciones_sin secciones salen sin conceptos propuestos ni aceptados",
                              "desfasada", accion_tarea("importar_conceptos", Dict{String, Any}(), "Importar el registro")))
    end
    for c in d["capitulos"]
        total += c["conceptos"]
        if !isempty(c["sin_revisar"]) && !(sin_registro && total_mapa > 0)
            push!(probs, problema("$(c["titulo"]): $(length(c["sin_revisar"])) secciones sin conceptos propuestos ni aceptados", "desfasada",
                                  accion_tarea("proponer_conceptos", Dict("capitulo" => c["unidad"]), "Proponerlos")))
        end
        # (una sección reescrita: sus conceptos quizá siguen valiendo —«✓ Siguen valiendo», sin modelo— o hay que volver a
        # proponerlos; es un aviso dudoso, como el de un código que solo cambió en comentarios)
        for s in c["reescritas"]
            push!(posibles, problema("$(c["titulo"]) › «$(s["titulo"])»: reescrita desde que se aceptaron sus conceptos", "quiza",
                                     [accion_tarea("proponer_conceptos", Dict("capitulo" => c["unidad"], "seccion" => s["titulo"], "desfasados" => true), "Volver a proponer"),
                                      accion_confirmar("conceptos:" * c["carpeta"] * "|" * s["ancla"])]))
        end
    end
    pend = sum(length(c["pendientes"]) for c in d["capitulos"]; init = 0)
    pend > 0 && push!(probs, problema("$pend conceptos o apariciones propuestos sin revisar", "revisar", accion_revisar("revisar?tipo=concepto")))
    Dict("base" => ["aldia", "$total conceptos aceptados"], "problemas" => probs, "posibles" => posibles)
end

# Los enlaces a otros códices (herramientas/mapa/otros_codices.jl): se traen del portal, así que no se sabe sin conexión
# si han cambiado; la fecha del fichero dice cuándo se comprobó por última vez (se toca aunque no cambie). A las dos
# semanas, un aviso dudoso para volver a traerlos.
function regla_otros_codices(r, E)
    f = joinpath(RAIZ, "Mapa", "otros_codices.json")
    traer = accion_tarea("otros_codices", Dict{String, Any}(), "Traerlos")
    isfile(f) || return Dict("base" => ["aldia", ""],
                             "problemas" => [problema("Todavía no se han traído los enlaces a otros códices del portal", "desfasada", traer)])
    d = try JSON.parsefile(f) catch err; return Dict("base" => ["error", "Mapa/otros_codices.json no es válido"]) end
    dias = floor(Int, (time() - mtime(f)) / 86400)
    cuando = dias == 0 ? "hoy" : dias == 1 ? "ayer" : "hace $dias días"
    n = length(get(d, "conceptos", Dict()))
    detalle = get(d, "en_portal", false) ? "$n conceptos enlazados con otros códices" : string(get(d, "nota", "sin enlaces"))
    posibles = dias > 14 ? [problema("Comprobados $cuando: quizá el portal tiene enlaces nuevos", "quiza", traer)] : Any[]
    Dict("base" => ["aldia", detalle * " (comprobado $cuando)"], "posibles" => posibles)
end

# Las TRADUCCIONES de los textos del sistema (herramientas/idiomas/traducciones.jl; diseno/PLAN_IDIOMAS.md, §3,
# punto 6): por idioma con catálogo, los textos que el código del sistema pone en las páginas (t('…')) y aún no tienen
# traducción, y las traducciones huérfanas (de un texto en español que ya no existe: se retocó). Y un error si el
# idioma del códice no tiene catálogo. (Más adelante, un modelo propondrá las que faltan, para revisarlas.)
function regla_traducciones(r, E)
    e = try Traducciones.estado(RAIZ) catch err
        return Dict("base" => ["error", "No se han podido leer los catálogos: " * sprint(showerror, err)])
    end
    lista = accion_tarea("traducciones", Dict{String, Any}(), "Ver la lista")
    probs = Any[]
    for i in e.idiomas
        nf, ns = length(i.faltan), length(i.sobran)
        nf > 0 && push!(probs, problema("[$(i.codigo)] $(nf == 1 ? "1 texto" : "$nf textos") sin traducir (p. ej. «$(first(i.faltan[1].clave, 60))», " *
                                        "en $(i.faltan[1].fichero))", "desfasada", lista))
        ns > 0 && push!(probs, problema("[$(i.codigo)] $(ns == 1 ? "1 traducción huérfana" : "$ns traducciones huérfanas") (su texto en español " *
                                        "ya no está en el código: ¿se retocó?)", "desfasada", lista))
        isempty(i.instrucciones) || push!(probs, problema("[$(i.codigo)] Las instrucciones del asistente (md/idiomas/asistente_$(i.codigo).js): " *
                                                          i.instrucciones, "desfasada", lista))
    end
    codigos = [i.codigo for i in e.idiomas]
    if e.idioma_libro != "es" && !(e.idioma_libro in codigos)
        push!(probs, problema("El idioma del códice, «$(e.idioma_libro)», no tiene catálogo (md/idiomas/$(e.idioma_libro).js): " *
                              "lo que el sistema pone en sus páginas sale en español", "error"))
    end
    detalle = "$(e.textos) textos del sistema" * (isempty(codigos) ? "; sin catálogos" :
              "; " * join(["$(i.codigo): $(isempty(i.faltan) ? "todos traducidos" : "faltan $(length(i.faltan))")" for i in e.idiomas], ", "))
    Dict("base" => ["aldia", detalle], "problemas" => probs)
end

const REGLAS = Dict(
    "configuracion" => regla_configuracion, "conceptos" => regla_conceptos, "copias" => regla_copias, "indice" => regla_indice,
    "fuente" => regla_fuente, "fechas" => regla_fechas, "revision" => regla_revision,
    "salidas" => regla_salidas, "modelos" => regla_modelos, "paquete" => regla_paquete,
    "resumenes" => regla_resumenes, "pegamento" => regla_pegamento, "preguntas" => regla_preguntas,
    "grabaciones" => regla_grabaciones, "web" => regla_web, "git" => regla_git,
    "otros_codices" => regla_otros_codices, "traducciones" => regla_traducciones)

# ── «Poner al día» (PLAN_PANEL.md, fase 4) ──
# El PLAN: las tareas que arreglan los problemas de las piezas, en orden de dependencias (como make: primero lo que
# necesitan las demás), sin repetir ninguna. De cada problema se toma la primera acción que es una tarea; no entran los
# avisos dudosos, lo que solo puede hacer el autor (revisar) ni las tareas marcadas «poner_al_dia: false» en tareas.json
# (publicar, git…). Las que usan un LLM se marcan («llm») para que la página las proponga desmarcadas. Varias páginas
# con las salidas desfasadas se juntan en un solo paso.
function orden_piezas(P)
    pendientes = Dict(p["id"] => Set(p["depende_de"]) for p in P["piezas"])
    orden = String[]
    while !isempty(pendientes)
        libres = sort([id for (id, d) in pendientes if isempty(d)]; by = id -> findfirst(p -> p["id"] == id, P["piezas"]))
        isempty(libres) && (append!(orden, sort(collect(keys(pendientes)))); break)      # (un ciclo: el resto, tal cual)
        for id in libres
            push!(orden, id); delete!(pendientes, id)
            foreach(d -> delete!(d, id), values(pendientes))
        end
    end
    return orden
end

function plan_al_dia()
    r = estado_piezas()
    P, estados = r["piezas"], r["estados"]
    defs = Dict(t["id"] => t for t in leer_tareas_json())
    nombre = Dict(p["id"] => p["nombre"] for p in P["piezas"])
    pasos, vistos, paginas = Any[], Set{Any}(), Any[]
    a_mano = Any[]          # (lo desfasado que NO se rehace solo —guardar en el repositorio, publicar…—: se dice, con su enlace)
    for id in orden_piezas(P), x in estados[id]["problemas"]
        acciones = x["accion"] === nothing ? [] : (x["accion"] isa AbstractVector ? x["accion"] : [x["accion"]])
        i = findfirst(a -> haskey(a, "tarea"), acciones)
        d = i === nothing ? nothing : get(defs, acciones[i]["tarea"], nothing)
        if d === nothing || get(d, "poner_al_dia", true) === false
            if x["estado"] in ("desfasada", "error")
                j = findfirst(a -> haskey(a, "enlace"), acciones)
                push!(a_mano, Dict("pieza" => id, "nombre_pieza" => nombre[id], "problema" => x["texto"],
                                   "enlace" => j === nothing ? nothing : acciones[j]["enlace"],
                                   "rotulo" => j === nothing ? nothing : acciones[j]["rotulo"]))
            end
            continue
        end
        a = acciones[i]
        if a["tarea"] == "salidas_pagina"                  # (se juntan: un paso con todas las páginas)
            push!(paginas, (id, x["texto"], a["parametros"]["pagina"])); continue
        end
        clave = (a["tarea"], JSON.json(a["parametros"]))
        clave in vistos && continue
        push!(vistos, clave)
        push!(pasos, Dict("pieza" => id, "nombre_pieza" => nombre[id], "problema" => x["texto"], "tarea" => a["tarea"],
                          "parametros" => a["parametros"], "titulo" => d["titulo"], "duracion" => d["duracion"],
                          "llm" => get(d, "llm", false) === true))
    end
    if !isempty(paginas)
        d = defs[length(paginas) == 1 ? "salidas_pagina" : "salidas_desactualizadas"]
        paso = Dict("pieza" => "salidas", "nombre_pieza" => nombre["salidas"],
                    "problema" => join([t for (_, t, _) in paginas], " · "), "tarea" => d["id"],
                    "parametros" => length(paginas) == 1 ? Dict("pagina" => paginas[1][3]) : Dict{String, Any}(),
                    "titulo" => d["titulo"], "duracion" => d["duracion"], "llm" => false)
        # (en su sitio del orden: delante del primer paso de una pieza que dependa de las salidas)
        k = findfirst(p -> p["pieza"] in ("web", "paquete"), pasos)
        k === nothing ? push!(pasos, paso) : insert!(pasos, k, paso)
    end
    # lo que queda para el autor (revisar): no se ejecuta, pero se cuenta
    revisar = sum(count(x -> x["estado"] == "revisar", e["problemas"]) for e in values(estados))
    return Dict("pasos" => pasos, "para_el_autor" => revisar, "a_mano" => a_mano, "ahora" => r["ahora"])
end

# ── Las piezas y su estado ──
# Las del SISTEMA (piezas.json) y lo propio de ESTE códice (piezas_libro.json, si existe): una pieza con el id de una
# del sistema le cambia los campos que diga (p. ej. la lista de modelos entrenados de «modelos»); una nueva se añade al
# final, o tras la pieza que diga «despues_de» (PLAN_PANEL.md, 6 bis, punto 4)
function leer_piezas(carpeta = @__DIR__)
    # (en las rutas, {librerias}, {practicas} y {proyectos} son las carpetas del código de libro.toml)
    c = configuracion_libro(RAIZ)
    huecos = ["{$k}" => replace(strip(dato(c, "codigo", k, CONFIGURACION_POR_DEFECTO["codigo"][k]), '/'), '\\' => '/')
              for k in ("librerias", "practicas", "proyectos")]
    leer(f) = JSON.parse(replace(read(f, String), huecos...))
    P = leer(joinpath(carpeta, "piezas.json"))
    propio = joinpath(carpeta, "piezas_libro.json")
    isfile(propio) || return P
    for q in leer(propio)["piezas"]
        i = findfirst(p -> p["id"] == q["id"], P["piezas"])
        if i !== nothing
            merge!(P["piezas"][i], q)
        else
            j = haskey(q, "despues_de") ? findfirst(p -> p["id"] == q["despues_de"], P["piezas"]) : nothing
            j === nothing ? push!(P["piezas"], q) : insert!(P["piezas"], j + 1, q)
        end
    end
    return P
end

# Los modelos entrenados que declara la pieza «modelos» (cada uno: id, nombre, pesos desde la raíz, las librerías de
# las que depende y la tarea que lo entrena); se leen al arrancar
function modelos_declarados()
    i = findfirst(p -> get(p["regla"], "tipo", "") == "modelos", leer_piezas()["piezas"])
    i === nothing && return Dict{String, Any}()
    ms = get(leer_piezas()["piezas"][i]["regla"], "modelos", [])
    return Dict(m["id"] => (nombre = m["nombre"], pesos = m["pesos"], codigo = String.(m["codigo"]), tarea = m["tarea"]) for m in ms)
end
const MODELOS = modelos_declarados()

# Al arrancar: cada pieza con una regla de un tipo conocido (si no, el panel no arranca)
function validar_piezas()
    P = leer_piezas()
    ids = Set(p["id"] for p in P["piezas"])
    length(ids) == length(P["piezas"]) || error("piezas.json + piezas_libro.json: hay ids de pieza repetidos")
    for p in P["piezas"]
        r = get(p, "regla", nothing)
        r === nothing && error("piezas.json: la pieza «$(p["id"])» no tiene regla")
        haskey(REGLAS, get(r, "tipo", "")) || error("piezas.json: la pieza «$(p["id"])» tiene una regla de tipo desconocido: $(get(r, "tipo", ""))")
        all(in(ids), p["depende_de"]) || error("piezas.json: la pieza «$(p["id"])» depende de una pieza que no existe")
        for t in vcat(get(p, "tareas", []), [get(p, "tarea", nothing)])
            t === nothing || any(x -> x.id == t, TAREAS) || error("piezas.json: la pieza «$(p["id"])» usa una tarea que no existe: $t")
        end
    end
    for (id, m) in MODELOS
        any(x -> x.id == m.tarea, TAREAS) || error("piezas_libro.json: el modelo «$id» se entrena con una tarea que no existe: $(m.tarea)")
    end
    return length(P["piezas"])
end

# El estado de todas las piezas: {id: {estado, detalle, problemas, posibles}}
function estado_piezas(E = estado())
    P = leer_piezas()
    res = Dict{String, Any}()
    for p in P["piezas"]
        r = try
            REGLAS[p["regla"]["tipo"]](p["regla"], E)
        catch err
            Dict("base" => ["error", "la regla ha fallado: " * first(sprint(showerror, err), 200)])
        end
        probs, posibles = get(r, "problemas", []), get(r, "posibles", [])
        base = r["base"]
        if isempty(probs)
            estado_p, detalle = base[1], base[2] * (isempty(posibles) ? "" : " · $(length(posibles)) con aviso dudoso (ver ficha)")
        else
            estado_p = reduce((a, x) -> get(GRAVEDAD, x["estado"], 0) > get(GRAVEDAD, a, 0) ? x["estado"] : a, probs; init = "revisar")
            detalle = length(probs) == 1 ? probs[1]["texto"] : "$(length(probs)) problemas · $(probs[1]["texto"])…"
        end
        res[p["id"]] = Dict("estado" => estado_p, "detalle" => detalle, "problemas" => probs, "posibles" => posibles)
    end
    return Dict("piezas" => P, "estados" => res, "ahora" => E["ahora"])
end
