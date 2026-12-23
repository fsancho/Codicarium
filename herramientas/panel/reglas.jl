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
accion_revisar(pagina, rotulo = ta("Revisar →")) = Dict{String, Any}("enlace" => "/" * pagina, "rotulo" => rotulo)
accion_confirmar(clave) = Dict{String, Any}("confirmar" => clave, "rotulo" => ta("✓ Sigue valiendo"))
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
    detalle = n === nothing ? Comun.Idioma.ta_dato(r["detalle"]) : replace(Comun.Idioma.ta_dato(r["detalle"]), "{n}" => string(n))
    n == 1 && (detalle = replace(detalle, r"(\d+) (\w+)s\b" => s"\1 \2"))     # («1 cursos» → «1 curso»)
    return Dict("base" => ["fuente", detalle])
end

# Un fichero derivado frente a sus fuentes, por FECHAS (fiables cuando las fuentes son ficheros de datos).
# comprobaciones: [{destino, fuentes: [patrones], pares (destino y fuente con el mismo *), tarea, parametros, rotulo,
# posible (aviso dudoso, no problema), mensaje}]. Un problema por comprobación (con las fuentes posteriores, las 3 primeras).
function regla_fechas(r, E)
    problemas, posibles = Any[], Any[]
    for c in r["comprobaciones"]
        accion = haskey(c, "tarea") ? accion_tarea(c["tarea"], get(c, "parametros", Dict{String, Any}()),
                                                       haskey(c, "rotulo") ? Comun.Idioma.ta_dato(c["rotulo"]) : nothing) : nothing
        lista = get(c, "posible", false) === true ? posibles : problemas
        if get(c, "pares", false) === true                 # destino y fuente emparejados por el comodín
            for f in expandir(c["fuentes"][1])
                destino = joinpath(dirname(f), basename(c["destino"]))
                (!isfile(destino) || mtime(f) > mtime(destino)) &&
                    push!(lista, problema(ta("{fuente} es posterior a {destino}"; fuente = rel(f), destino = rel(destino)), "desfasada", accion))
            end
            continue
        end
        destino = joinpath(RAIZ, split(c["destino"], '/')...)
        if !isfile(destino)
            push!(lista, problema(ta("no existe {ruta}"; ruta = c["destino"]), "desfasada", accion)); continue
        end
        post = [rel(f) for p in c["fuentes"] for f in expandir(p) if mtime(f) > mtime(destino)]
        isempty(post) && continue
        quien = length(post) > 3 ? ta("{lista} y {n} más"; lista = join(first(post, 3), ", "), n = length(post) - 3) : join(post, ", ")
        # (los huecos {fuentes} y {destino} se rellenan aquí abajo, como los del «mensaje» de piezas.json)
        texto = haskey(c, "mensaje") ? Comun.Idioma.ta_dato(c["mensaje"]) : (tna(length(post), "{fuentes} es posterior a {destino}", "{fuentes} son posteriores a {destino}"))
        push!(lista, problema(replace(texto, "{fuentes}" => quien, "{destino}" => c["destino"]),
                              get(c, "posible", false) === true ? "quiza" : "desfasada", accion))
    end
    return Dict("base" => ["aldia", haskey(r, "al_dia") ? Comun.Idioma.ta_dato(r["al_dia"]) : ta("al día con sus fuentes")], "problemas" => problemas, "posibles" => posibles)
end

# Un registro cuyas entradas revisa el autor (referencias, imágenes): cuántas faltan por revisar
function regla_revision(r, E)
    x = E[r["registro"]]
    total, rev = x["total"], x[get(r, "campo", "revisadas")]
    base = get(x, "discrepancias", 0) > 0 ? ta("{total} revisadas · {n} sin coincidencia automática"; total = total, n = x["discrepancias"]) :
                                            ta("{total} revisadas"; total = total)
    # (el nombre del registro, de piezas.json: con su traducción, como los demás textos de las piezas)
    probs = rev < total ? [problema(ta("{n} de {total} {nombre} sin revisar"; n = total - rev, total = total, nombre = Comun.Idioma.ta_dato(r["nombre"])),
                                    "revisar", accion_revisar("revisar?tipo=" * r["tipo_bandeja"]))] : []
    return Dict("base" => ["aldia", base], "problemas" => probs)
end

# Los resultados guardados de los bloques ejecutables, página a página (situacion_salidas: código de los bloques y
# huella de las librerías que carga cada página)
function regla_salidas(r, E)
    ps = E["paginas"]
    mal = [p for p in ps if p["estado"] != "al día" && !startswith(p["estado"], "quizá")]
    quiza = [p for p in ps if startswith(p["estado"], "quizá")]
    Dict("base" => ["aldia", tna(length(ps), "{n} páginas", "{n} páginas")],
         "problemas" => [problema("$(p["pagina"]): $(p["texto"])", "desfasada",
                                  accion_tarea("salidas_pagina", Dict("pagina" => p["pagina"]), ta("Regenerar esta página"))) for p in mal],
         "posibles" => [problema("$(p["pagina"]): $(p["texto"])", "quiza",
                                 [accion_tarea("salidas_pagina", Dict("pagina" => p["pagina"]), ta("Regenerar")), accion_confirmar(p["clave"])]) for p in quiza])
end

# Los modelos entrenados (situacion_modelo: por huella del código)
function regla_modelos(r, E)
    ms = E["modelos"]
    Dict("base" => ["aldia", tna(length(ms), "{n} modelos", "{n} modelos")],
         "problemas" => [problema("$(m["modelo"]): $(m["texto"])", "desfasada", accion_tarea(m["tarea"], Dict{String, Any}(), ta("Entrenar")))
                         for m in ms if !isempty(m["aviso"]) && !startswith(m["estado"], "quizá")],
         "posibles" => [problema("$(m["modelo"]): $(m["texto"])", "quiza",
                                 [accion_tarea(m["tarea"], Dict{String, Any}(), ta("Reentrenar")),accion_confirmar(m["clave"])])
                        for m in ms if startswith(m["estado"], "quizá")])
end

function regla_paquete(r, E)
    p = E["paquete"]
    get(p, "no_hace_falta", false) === true &&
        return Dict("base" => ["aldia", ta("no hace falta: el código del códice se ejecuta en el navegador, sin instalar nada")])
    # (sin la web del códice no se puede hacer: empaquetar.jl la necesita; eso no lo arregla una tarea, sino el autor)
    accion = get(p, "sin_web", false) === true ?
             Dict{String, Any}("enlace" => "/configuracion", "rotulo" => ta("Pon la web del códice en Configuración →")) : accion_tarea("paquete")
    texto = get(p, "sin_web", false) === true ? ta("{aviso} (y falta la web del códice, [web] url, que el paquete necesita)"; aviso = p["aviso"]) : p["aviso"]
    Dict("base" => ["aldia", ta("generado {fecha}"; fecha = p["fecha"])],
         "problemas" => isempty(p["aviso"]) ? [] : [problema(texto, "desfasada", accion)])
end

# El PDF y el EPUB del códice entero (herramientas/edicion/edicion.jl): solo si libro.toml los pide ([web] edicion)
function regla_edicion(r, E)
    x = E["edicion"]
    isempty(x["pedidos"]) && return Dict("base" => ["aldia", ta("no se hacen (se piden en Configuración, «PDF y EPUB del códice»)")])
    base = isempty(x["fecha"]) ? join(uppercase.(x["pedidos"]), " · ") :
           ta("{formatos}, del {fecha}"; formatos = join(uppercase.(x["pedidos"]), " · "), fecha = x["fecha"])
    Dict("base" => ["aldia", base],
         "problemas" => [problema(a, "desfasada", accion_tarea("edicion")) for a in x["avisos"]])
end

function regla_resumenes(r, E)
    x = E["resumenes"]
    probs = Any[]
    x["desfasados"] > 0 && push!(probs, problema(tna(x["desfasados"], "{n} resúmenes con la sección cambiada", "{n} resúmenes con la sección cambiada"), "desfasada",
                                                 accion_tarea("resumenes", Dict("desfasados" => true), ta("Rehacer los desfasados"))))
    x["revisados"] < x["total"] && push!(probs, problema(ta("{n} de {total} resúmenes sin revisar"; n = x["total"] - x["revisados"], total = x["total"]),
                                                         "revisar", accion_revisar("revisar?tipo=resumen")))
    Dict("base" => ["aldia", ta("{n} revisados"; n = x["total"])], "problemas" => probs)
end

function regla_pegamento(r, E)
    x = E["itinerarios"]
    probs = Any[]
    x["con_texto"] < x["total"] && push!(probs, problema(tna(x["total"] - x["con_texto"], "{n} itinerarios del catálogo sin texto de enlace",
                                                             "{n} itinerarios del catálogo sin texto de enlace"), "desfasada",
                                                         accion_tarea("pegamento", Dict("enlace" => ""), ta("Generar los que faltan"))))
    x["revisados"] < x["con_texto"] && push!(probs, problema(tna(x["con_texto"] - x["revisados"], "{n} textos de enlace sin revisar", "{n} textos de enlace sin revisar"),
                                                             "revisar", accion_revisar("revisar?tipo=pegamento")))
    Dict("base" => ["aldia", ta("{n} revisados"; n = x["total"])], "problemas" => probs)
end

# Las preguntas de autoevaluación: una por SECCIÓN desfasada (verla o regenerar sus preguntas) y las sin revisar
function regla_preguntas(r, E)
    x = E["preguntas"]
    probs = Any[]
    for (c, secciones) in sort(collect(get(x, "desfasadas_por_capitulo", Dict())); by = first), s in secciones
        push!(probs, problema(ta("{capitulo} › «{seccion}»: su texto cambió después de generar sus preguntas"; capitulo = replace(c, '_' => ' '), seccion = s["titulo"]), "desfasada",
            [accion_revisar("autoevaluacion?capitulo=$(HTTP.escapeuri(c))&filtro=desfasadas#$(s["ancla"])", ta("Ver →")),
             accion_tarea("autoevaluacion", Dict("capitulo" => c, "desfasados" => true), ta("Regenerar sus preguntas"))]))
    end
    x["revisadas"] < x["preguntas"] && push!(probs, problema(tna(x["preguntas"] - x["revisadas"], "{n} preguntas sin revisar", "{n} preguntas sin revisar"),
                                                             "revisar", accion_revisar("revisar?tipo=pregunta")))
    Dict("base" => ["aldia", ta("{n} revisadas en {capitulos} capítulos"; n = x["preguntas"], capitulos = x["capitulos"])], "problemas" => probs)
end

regla_grabaciones(r, E) = Dict("base" => ["aldia", ta("{ficheros} ficheros · {respuestas} respuestas"; ficheros = length(E["grabaciones"]),
                                                     respuestas = sum(g -> g["respuestas"], E["grabaciones"]; init = 0))])

# La web: lo PREPARADO en publicar/ frente al último commit (si se ha subido al servidor, el panel no lo sabe)
function regla_web(r, E)
    w = E["derivadas"]["web"]
    Dict("base" => ["aldia", ta("preparada el {fecha}"; fecha = w["preparada"])],
         "problemas" => isempty(w["aviso"]) ? [] : [problema(w["aviso"], "desfasada", [accion_tarea("publicar", Dict{String, Any}(), ta("Preparar la publicación")),
                                                                                         accion_revisar("publicar", ta("Publicar →"))])])
end

function regla_git(r, E)
    g = E["git"]
    haskey(g, "error") && return Dict("base" => ["error", g["error"]])
    probs = Any[]
    guardar = accion_revisar("publicar#repositorio", ta("Guardar →"))       # (la página «Publicar»: commit + push con su lista)
    g["cambios"] > 0 && push!(probs, problema(tna(g["cambios"], "{n} ficheros con cambios sin commit", "{n} ficheros con cambios sin commit"), "desfasada", guardar))
    g["por_subir"] > 0 && push!(probs, problema(tna(g["por_subir"], "{n} commits sin subir (git push)", "{n} commits sin subir (git push)"), "desfasada", guardar))
    g["por_bajar"] > 0 && push!(probs, problema(tna(g["por_bajar"], "{n} commits por bajar (del otro ordenador)", "{n} commits por bajar (del otro ordenador)"),
                                               "desfasada", accion_revisar("publicar#repositorio", ta("Traer →"))))
    Dict("base" => ["aldia", get(g, "remoto", true) === false ? ta("sin repositorio remoto (solo en este ordenador)") : ta("todo subido")], "problemas" => probs)
end

# La configuración del códice (libro.toml): ¿coinciden con ella los ficheros estáticos (título, autor…)?
# (herramientas/configuracion/aplicar.jl, en este proceso: una línea por diferencia; la arregla la tarea)
function regla_configuracion(r, E)
    lineas = try Aplicar.revisar(RAIZ; escribir = false) catch err; [ta("no se ha podido comprobar: {error}"; error = sprint(showerror, err))] end
    titulo = try dato(configuracion_libro(RAIZ), "libro", "titulo") catch err; ta("libro.toml no es válido") end
    isempty(lineas) && return Dict("base" => ["fuente", titulo])
    Dict("base" => ["fuente", titulo],
         "problemas" => [problema(l, "desfasada", accion_tarea("aplicar_configuracion", Dict{String, Any}(), ta("Aplicar"))) for l in lineas])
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
            isdir(b) || (push!(distintas, ta("no existe la copia {copia}"; copia = copia)); continue)
            fa, fb = Set(ficheros_de(a)), Set(ficheros_de(b))
            dif = [f for f in union(fa, fb) if !(f in fa && f in fb) || read(joinpath(a, f)) != read(joinpath(b, f))]
            isempty(dif) || push!(distintas, ta("{copia} no es igual que {original} ({n} ficheros: {lista})"; copia = copia, original = original,
                                                n = length(dif), lista = join(first(sort(dif), 3), ", ") * (length(dif) > 3 ? "…" : "")))
            continue
        end
        isfile(a) || (push!(distintas, ta("no existe {ruta}"; ruta = original)); continue)
        (!isfile(b) || read(a) != read(b)) && push!(distintas, ta("{copia} no es igual que {original}"; copia = copia, original = original))
    end
    accion = haskey(r, "tarea") ? accion_tarea(r["tarea"], Dict{String, Any}(), ta("Copiar")) : nothing
    Dict("base" => ["aldia", tna(length(r["pares"]), "{n} copias iguales", "{n} copias iguales")],
         "problemas" => [problema(d, "desfasada", accion) for d in distintas])
end

# El índice del códice (Temas/indice.json): ¿coincide con él la portada?, ¿hay capítulos (carpetas de Temas/) fuera del
# índice o entradas del índice sin carpeta? (herramientas/indice/indice.py leer)
function regla_indice(r, E)
    isfile(joinpath(RAIZ, "Temas", "indice.json")) ||
        return Dict("base" => ["error", ta("falta Temas/indice.json (créalo con: julia --project=Julia/Servidor herramientas/indice/indice.jl --desde-portada)")])
    d = indice_del_libro()
    partes = d["indice"]["partes"]
    n = sum(length(p["capitulos"]) for p in partes; init = 0)
    probs = Any[]
    for x in d["problemas"]
        push!(probs, x == get(d, "portada", nothing) ? problema(x, "desfasada", accion_tarea("escribir_indice", Dict{String, Any}(), ta("Escribir la portada"))) :
                                             problema(x, "error", accion_revisar("indice", ta("Corregir el índice →"))))
    end
    for c in d["sueltas"]
        push!(probs, problema(ta("Temas/{carpeta} no está en el índice (ni en la portada)"; carpeta = c), "revisar", accion_revisar("indice", ta("Ponerlo en el índice →"))))
    end
    Dict("base" => ["fuente", ta("{partes} partes · {n} capítulos"; partes = length(partes), n = n)], "problemas" => probs)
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
        push!(probs, problema(ta("El mapa tiene {conceptos} conceptos, pero no el registro de propuestas: sus {secciones} secciones salen sin conceptos propuestos ni aceptados";
                                 conceptos = total_mapa, secciones = secciones_sin),
                              "desfasada", accion_tarea("importar_conceptos", Dict{String, Any}(), ta("Importar el registro"))))
    end
    for c in d["capitulos"]
        total += c["conceptos"]
        if !isempty(c["sin_revisar"]) && !(sin_registro && total_mapa > 0)
            push!(probs, problema(ta("{capitulo}: {n} secciones sin conceptos propuestos ni aceptados"; capitulo = c["titulo"], n = length(c["sin_revisar"])), "desfasada",
                                  accion_tarea("proponer_conceptos", Dict("capitulo" => c["unidad"]), ta("Proponerlos"))))
        end
        # (una sección reescrita: sus conceptos quizá siguen valiendo —«✓ Siguen valiendo», sin modelo— o hay que volver a
        # proponerlos; es un aviso dudoso, como el de un código que solo cambió en comentarios)
        for s in c["reescritas"]
            push!(posibles, problema(ta("{capitulo} › «{seccion}»: reescrita desde que se aceptaron sus conceptos"; capitulo = c["titulo"], seccion = s["titulo"]), "quiza",
                                     [accion_tarea("proponer_conceptos", Dict("capitulo" => c["unidad"], "seccion" => s["titulo"], "desfasados" => true), ta("Volver a proponer")),
                                      accion_confirmar("conceptos:" * c["carpeta"] * "|" * s["ancla"])]))
        end
    end
    pend = sum(length(c["pendientes"]) for c in d["capitulos"]; init = 0)
    pend > 0 && push!(probs, problema(ta("{n} conceptos o apariciones propuestos sin revisar"; n = pend), "revisar", accion_revisar("revisar?tipo=concepto")))
    Dict("base" => ["aldia", ta("{n} conceptos aceptados"; n = total)], "problemas" => probs, "posibles" => posibles)
end

# Los enlaces a otros códices (herramientas/mapa/otros_codices.jl): se traen del portal, así que no se sabe sin conexión
# si han cambiado; la fecha del fichero dice cuándo se comprobó por última vez (se toca aunque no cambie). A las dos
# semanas, un aviso dudoso para volver a traerlos. La nota de Mapa/otros_codices.json la escribe otros_codices.jl en
# español (es un fichero del códice): se traduce al mostrarla (sus textos posibles, con ta_luego, para la comprobación).
function regla_otros_codices(r, E)
    ta_luego("este códice no tiene web: no puede estar en el portal"); ta_luego("este códice no está en el portal")
    f = joinpath(RAIZ, "Mapa", "otros_codices.json")
    traer = accion_tarea("otros_codices", Dict{String, Any}(), ta("Traerlos"))
    isfile(f) || return Dict("base" => ["aldia", ""],
                             "problemas" => [problema(ta("Todavía no se han traído los enlaces a otros códices del portal"), "desfasada", traer)])
    d = try JSON.parsefile(f) catch err; return Dict("base" => ["error", ta("Mapa/otros_codices.json no es válido")]) end
    dias = floor(Int, (time() - mtime(f)) / 86400)
    cuando = dias == 0 ? ta("hoy") : dias == 1 ? ta("ayer") : ta("hace {n} días"; n = dias)
    n = length(get(d, "conceptos", Dict()))
    detalle = get(d, "en_portal", false) ? ta("{n} conceptos enlazados con otros códices"; n = n) : Comun.Idioma.ta_dato(string(get(d, "nota", ta_luego("sin enlaces"))))
    posibles = dias > 14 ? [problema(ta("Comprobados {cuando}: quizá el portal tiene enlaces nuevos"; cuando = cuando), "quiza", traer)] : Any[]
    Dict("base" => ["aldia", ta("{detalle} (comprobado {cuando})"; detalle = detalle, cuando = cuando)], "posibles" => posibles)
end

# Las TRADUCCIONES de los textos del sistema (herramientas/idiomas/traducciones.jl; diseno/PLAN_IDIOMAS.md, §3,
# punto 6): por idioma con catálogo, los textos que el código del sistema pone en las páginas (t('…')) y aún no tienen
# traducción, y las traducciones huérfanas (de un texto en español que ya no existe: se retocó). Y un error si el
# idioma del códice no tiene catálogo. (Más adelante, un modelo propondrá las que faltan, para revisarlas.)
function regla_traducciones(r, E)
    e = try Traducciones.estado(RAIZ) catch err
        return Dict("base" => ["error", ta("No se han podido leer los catálogos: {error}"; error = sprint(showerror, err))])
    end
    lista = accion_tarea("traducciones", Dict{String, Any}(), ta("Ver la lista"))
    probs = Any[]
    # (por conjunto de textos —lo que ve el lector, el panel y las herramientas, el Scriptorium—, cada uno con su catálogo)
    # (el nombre de cada conjunto, en el idioma del autor)
    nombre(c) = c.id == "lector" ? ta("lo que ve el lector") : c.id == "autor" ? ta("el panel y las herramientas") : ta("el Scriptorium")
    for c in e.conjuntos, i in c.idiomas
        donde = c.id == "lector" ? "[$(i.codigo)]" : "[$(i.codigo), $(nombre(c))]"
        nf, ns = length(i.faltan), length(i.sobran)
        nf > 0 && push!(probs, problema(tna(nf, "{donde} 1 texto sin traducir (p. ej. «{clave}», en {fichero})",
                                                "{donde} {n} textos sin traducir (p. ej. «{clave}», en {fichero})";
                                            donde = donde, clave = first(i.faltan[1].clave, 60), fichero = i.faltan[1].fichero), "desfasada",
                                        [lista, accion_tarea("proponer_traducciones", Dict{String, Any}("conjunto" => c.id, "idioma" => i.codigo),
                                                             ta("Proponerlas (LLM)"))]))
        ns > 0 && push!(probs, problema(tna(ns, "{donde} 1 traducción huérfana (su texto en español ya no está en el código: ¿se retocó?)",
                                                "{donde} {n} traducciones huérfanas (su texto en español ya no está en el código: ¿se retocó?)";
                                            donde = donde), "desfasada", lista))
        isempty(i.instrucciones) || push!(probs, problema(ta("{donde} Instrucciones de los modelos: {problema}";
                                                             donde = donde, problema = i.instrucciones), "desfasada", lista))
    end
    # (las que ha propuesto un modelo y esperan al autor en la bandeja)
    propuestas = try length(ProponerTraducciones.pendientes(RAIZ)) catch; 0 end
    propuestas > 0 && push!(probs, problema(tna(propuestas, "1 traducción propuesta espera tu revisión", "{n} traducciones propuestas esperan tu revisión"),
                                            "revisar", accion_revisar("revisar?tipo=traduccion")))
    codigos = [i.codigo for i in e.idiomas]
    if e.idioma_libro != "es" && !(e.idioma_libro in codigos)
        push!(probs, problema(ta("El idioma del códice, «{idioma}», no tiene catálogo (md/idiomas/{idioma}.js): lo que el sistema pone en sus páginas sale en español";
                                 idioma = e.idioma_libro), "error"))
    end
    traducido(i) = isempty(i.faltan) ? ta("{codigo}: todos traducidos"; codigo = i.codigo) : ta("{codigo}: faltan {n}"; codigo = i.codigo, n = length(i.faltan))
    resumen(c) = isempty(c.idiomas) ? ta("{conjunto}: {n} textos (sin catálogos)"; n = c.textos, conjunto = nombre(c)) :
                 ta("{conjunto}: {n} textos ({idiomas})"; n = c.textos, conjunto = nombre(c), idiomas = join(traducido.(c.idiomas), ", "))
    Dict("base" => ["aldia", join(resumen.(e.conjuntos), "; ")], "problemas" => probs)
end

const REGLAS = Dict(
    "configuracion" => regla_configuracion, "conceptos" => regla_conceptos, "copias" => regla_copias, "indice" => regla_indice,
    "fuente" => regla_fuente, "fechas" => regla_fechas, "revision" => regla_revision,
    "salidas" => regla_salidas, "modelos" => regla_modelos, "paquete" => regla_paquete, "edicion" => regla_edicion,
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
    # (el nombre de la pieza, de piezas.json, con su traducción: /api/plan_al_dia traduce los campos de las definiciones,
    #  pero «nombre_pieza» no es uno de ellos)
    nombre = Dict(p["id"] => Comun.Idioma.ta_dato(p["nombre"]) for p in P["piezas"])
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
    # (y {librerias_python}, {practicas_javascript}…: las de los otros lenguajes, de [codigo.python] y [codigo.javascript]
    #  o, si no se declaran, las de siempre, Python/Librerias…; si no existen, sus comodines no encuentran nada)
    for k in ("librerias", "practicas", "proyectos"), (l, carpeta) in carpetas_codigo(RAIZ, k)
        l == "julia" && continue
        push!(huecos, "{$(k)_$l}" => replace(relpath(carpeta, RAIZ), '\\' => '/'))
    end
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
            Dict("base" => ["error", ta("la regla ha fallado: {error}"; error = first(sprint(showerror, err), 200))])
        end
        probs, posibles = get(r, "problemas", []), get(r, "posibles", [])
        base = r["base"]
        if isempty(probs)
            estado_p, detalle = base[1], isempty(posibles) ? base[2] :
                                         ta("{detalle} · {n} con aviso dudoso (ver ficha)"; detalle = base[2], n = length(posibles))
        else
            estado_p = reduce((a, x) -> get(GRAVEDAD, x["estado"], 0) > get(GRAVEDAD, a, 0) ? x["estado"] : a, probs; init = "revisar")
            detalle = length(probs) == 1 ? probs[1]["texto"] : ta("{n} problemas · {texto}…"; n = length(probs), texto = probs[1]["texto"])
        end
        res[p["id"]] = Dict("estado" => estado_p, "detalle" => detalle, "problemas" => probs, "posibles" => posibles)
    end
    return Dict("piezas" => P, "estados" => res, "ahora" => E["ahora"])
end
