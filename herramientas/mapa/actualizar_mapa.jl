#=
actualizar_mapa.jl — pone al día el mapa de conceptos (Mapa/conceptos.json) con el estado actual del libro y lo valida
(en Julia desde PLAN_SISTEMA_JULIA.md, F4: hace lo mismo que actualizar_mapa.py)

    julia --project=Julia/Servidor herramientas/mapa/actualizar_mapa.jl              # todo
    julia --project=Julia/Servidor herramientas/mapa/actualizar_mapa.jl --sin-anclas # no abre Chrome: usa las guardadas

Pasos:
  1. Unidades: número, orden y bloque se toman de las tarjetas de la sección «Contenido» de la portada (index.html). Una
     unidad se reconoce por su página; si hay una página nueva, se crea la unidad (sin conceptos: avisa).
  2. Anclas: abre cada capítulo en Chrome sin ventana (anclas.mjs, con Node) y anota el ancla de cada sección. Si una
     sección ya no existe con ese texto pero hay un encabezado muy parecido, se toma ese (encabezado renombrado) y se
     avisa; si no, se avisa y el enlace abre el capítulo por el principio.
  3. Validación: requisitos a conceptos inexistentes, repetidos o a sí mismos, ciclos, y dependencias hacia delante
     (requisito en una unidad posterior) que no estén en una sección con bloque !!!avanzado.
  4. Escribe Mapa/conceptos.json y su copia Mapa/conceptos.js (para abrir el mapa desde el disco), valida el catálogo de
     itinerarios (y escribe su .js) y pone al día el texto por secciones (secciones).

La fuente de verdad es Mapa/conceptos.json: los conceptos y sus relaciones se editan ahí (o los propone un LLM y los
acepta el autor). Esto solo sincroniza unidades y anclas, valida y regenera los .js. Desde Julia: `ActualizarMapa.actualizar(raiz)`.
=#
isdefined(Main, :Comun) || Base.include(Main, joinpath(@__DIR__, "..", "comun", "Comun.jl"))
isdefined(Main, :ComunBibliografia) || Base.include(Main, joinpath(@__DIR__, "..", "bibliografia", "comun.jl"))
isdefined(Main, :Secciones) || Base.include(Main, joinpath(@__DIR__, "secciones.jl"))
isdefined(Main, :ActualizarCursos) || Base.include(Main, joinpath(@__DIR__, "..", "cursos", "actualizar_cursos.jl"))

module ActualizarMapa

using Main.Comun
import Main.ComunBibliografia: ratio_secuencias
import Main.Secciones
import Main.ActualizarCursos: ancla_comparable
using Unicode, Printf

norm(s) = String(strip(replace(lowercase(String(filter(isascii, Unicode.normalize(s === nothing ? "" : String(s), :NFD)))), r"[^a-z0-9]+" => " ")))
slug(s) = replace(norm(s), ' ' => '_')

# (palabras sin contenido: no cuentan al decidir si un alias es demasiado común)
const VACIAS = Set(split("el la los las lo un una unos unas este esta estos estas ese esa esos esas aquel su sus mi mis tu tus " *
                        "al del de en por para con sin a y o e u que se the a an of in on to for and or this that its"))
"""
Los términos con que un concepto aparece en el texto, para el GLOSARIO EMERGENTE de las páginas (md/glosario.js): su
nombre y sus alias (los de una sola palabra con contenido, solo si son siglas), sin un paréntesis final («Inteligencia Artificial (definición del libro)»), sin símbolos delante
(«📓 Mi cuaderno») y sin los que no se pueden buscar tal cual en el texto (con fórmulas, entre comillas, de menos de 3
letras o de más de 6 palabras).
"""
function terminos_glosario(c)
    ts = String[]
    for (k, t) in enumerate(vcat([get(c, "nombre", "")], collect(get(c, "alias", []))))
        t = replace(String(t), r"\s*\([^()]*\)\s*$" => "")
        t = String(strip(replace(t, r"^[^\p{L}\p{N}]+" => "")))
        # (con símbolos que no son de texto —fórmulas, comillas, «!!!», «…»—, no se encontraría tal cual)
        occursin(r"[^\p{L}\p{N}\s'’=+./,-]", t) && continue
        (length(t) < 3 || length(split(t)) > 6) && continue
        # (un alias de UNA palabra con contenido suele ser demasiado común —«parte», «al día», «este capítulo»—: solo
        #  si es una sigla, en mayúsculas)
        llenas = [p for p in split(lowercase(t), r"[\s'’=+./,-]+") if !isempty(p) && !(p in VACIAS)]
        k > 1 && length(llenas) <= 1 && uppercase(t) != t && continue
        push!(ts, t)
    end
    return unique(ts)
end

"""
El glosario emergente de las páginas (md/glosario.js), en dos ficheros: Mapa/glosario_terminos.js (los términos de
cada concepto —con los capítulos en que se marca, si es de una sola palabra—, su capítulo y la sección que lo define:
lo que se carga en cada página para marcarlos) y
Mapa/glosario.js (el nombre y la descripción de cada uno: solo se carga al pasar por un término). Un término de dos
conceptos no se marca (no se sabría cuál es).
"""
function escribir_glosario(raiz, datos)
    paginas = Dict(u["id"] => get(u, "pagina", "") for u in get(datos, "unidades", []))
    conceptos = [c for c in get(datos, "conceptos", []) if haskey(paginas, get(get(c, "definido_en", Dict()), "unidad", get(c, "unidad", "")))]
    de = Dict{String, Set{Int}}()
    for (i, c) in enumerate(conceptos), t in terminos_glosario(c)
        push!(get!(de, lowercase(t), Set{Int}()), i - 1)
    end
    unidad(c) = get(get(c, "definido_en", Dict()), "unidad", get(c, "unidad", ""))
    lugar(c) = Any["Temas/" * paginas[unidad(c)], get(get(c, "definido_en", Dict()), "ancla", "")]
    # Un término de UNA palabra («estado», «estructura») también es una palabra corriente: solo se marca en los
    # capítulos que el mapa relaciona con su concepto (el suyo, en los que aparece y los de los conceptos que lo piden)
    indice = Dict(c["id"] => i for (i, c) in enumerate(conceptos))
    relacionadas = [Set([unidad(c)]) for c in conceptos]
    for (i, c) in enumerate(conceptos)
        for a in get(c, "aparece_en", [])
            haskey(paginas, get(a, "unidad", "")) && push!(relacionadas[i], a["unidad"])
        end
        for r in get(c, "requisitos", [])
            j = get(indice, get(r, "id", ""), 0)
            j > 0 && push!(relacionadas[j], unidad(c))
        end
    end
    lista_paginas = sort!(collect(values(paginas)))
    num_pagina = Dict(p => k - 1 for (k, p) in enumerate(lista_paginas))
    terminos = Any[]
    for (i, c) in enumerate(conceptos), t in terminos_glosario(c)
        length(de[lowercase(t)]) == 1 || continue
        llenas = [p for p in split(lowercase(t), r"[\s'’=+./,-]+") if !isempty(p) && !(p in VACIAS)]
        push!(terminos, length(llenas) <= 1 && uppercase(t) != t ?
              Any[t, i - 1, sort!([num_pagina[paginas[u]] for u in relacionadas[i]])] : Any[t, i - 1])
    end
    unique!(t -> lowercase(t[1]), terminos)
    cabecera = "// Generado a partir de conceptos.json por herramientas/mapa/actualizar_mapa.jl: no editar a mano. (md/glosario.js)\n"
    escribir_texto(joinpath(raiz, "Mapa", "glosario_terminos.js"),
                   cabecera * "window.LIBRO_GLOSARIO_TERMINOS = " *
                   json_texto(objeto("terminos" => terminos, "lugares" => [lugar(c) for c in conceptos],
                                                     "paginas" => ["Temas/" * p for p in lista_paginas])) * ";\n"; fin = FIN_TEXTO_PYTHON)
    escribir_texto(joinpath(raiz, "Mapa", "glosario.js"),
                   cabecera * "window.LIBRO_GLOSARIO = " *
                   json_texto([Any[c["id"], get(c, "nombre", ""), get(c, "descripcion", "")] for c in conceptos]) * ";\n"; fin = FIN_TEXTO_PYTHON)
end

"Como difflib.get_close_matches(palabra, posibles, n=1, cutoff): el más parecido (si llega), o nothing."
function el_mas_parecido(palabra, posibles, corte)
    mejores = [(ratio_secuencias(x, palabra), x) for x in posibles]
    filter!(p -> p[1] >= corte, mejores)
    isempty(mejores) && return nothing
    return maximum(mejores)[2]                  # (como heapq.nlargest: a igual puntuación, la mayor cadena)
end

function actualizar(raiz = RAIZ_SISTEMA; anclas_chrome::Bool = true, io = stdout)
    errores, avisos = String[], String[]
    temas = joinpath(raiz, "Temas")
    mapa = joinpath(raiz, "Mapa", "conceptos.json")
    datos = leer_json(mapa)

    # ── 1. Unidades desde la portada ──
    f_portada = joinpath(raiz, "index.html")
    portada = replace(read(f_portada, String), "\r\n" => "\n", "\r" => "\n")
    # (la sección del índice: «## Contenido», o su nombre en el idioma del códice, «## Contents»; antes, «## Temario»)
    cabeceras = ["## Contenido", "## Contents", "## Temario"]
    seccion = cabeceras[something(findfirst(s -> occursin(s, portada), cabeceras), 1)]
    temario = split(split(portada, seccion; limit = 2)[2], "\n## "; limit = 2)[1]
    # Numeración CORRELATIVA en todo el libro, en el orden de las tarjetas (una tarjeta sin número no se numera)
    contador = 0
    numerado = sustituir_con(r"(<a class=\"tarjeta\" href=\"\./Temas/[^\"]+\"><span class=\"num\">)([^<]*)(</span>)", temario) do m
        (isempty(strip(m[2])) || !all(isdigit, strip(m[2]))) && return m.match   # sin número, o la letra de un apéndice
        contador += 1
        return m[1] * string(contador) * m[3]
    end
    if numerado != temario
        portada = replace(portada, temario => numerado; count = 1)
        write(f_portada, portada)                            # (como Python: newline='' con el texto ya sin \r)
        println(io, ta("Portada: capítulos renumerados (1 a {n})"; n = contador))
        temario = numerado
    end
    bloques_portada, unidades_portada = String[], Any[]
    for trozo in split(temario, "<div class=\"bloque-tit\"")[2:end]
        titulo_bloque = String(strip(desescapar_html(match(r">([^<]*)<", trozo)[1])))
        tarjetas = collect(eachmatch(r"<a class=\"tarjeta\" href=\"\./Temas/([^\"]+)\"><span class=\"num\">([^<]*)</span><span class=\"tit\">([^<]*)</span>", trozo))
        isempty(tarjetas) && continue                        # p. ej. «Recursos»: no son capítulos
        push!(bloques_portada, titulo_bloque)
        for t in tarjetas
            pagina = endswith(t[1], "/") ? t[1] * "index.html" : String(t[1])
            push!(unidades_portada, (pagina, String(strip(t[2])), String(strip(desescapar_html(t[3]))), titulo_bloque))
        end
    end
    bloque_id = Dict(b["titulo"] => b["id"] for b in datos["bloques"])
    nuevos_bloques = Any[]
    for (i, t) in enumerate(bloques_portada)
        s = first(slug(t), 12)
        push!(nuevos_bloques, objeto("id" => get(bloque_id, t, isempty(s) ? "b$(i-1)" : s), "titulo" => t))
    end
    id_de_bloque = Dict(b["titulo"] => b["id"] for b in nuevos_bloques)
    por_pagina = Dict(u["pagina"] => u for u in datos["unidades"])
    nuevas_unidades = Any[]
    for (orden, (pagina, num, tit, bloque)) in enumerate(unidades_portada)
        if !ispath(joinpath(temas, pagina))
            push!(errores, ta("la portada enlaza una página que no existe: Temas/{pagina}"; pagina = pagina))
            continue
        end
        u = get(por_pagina, pagina, nothing)
        if u === nothing
            nuevo_id = slug(split(splitext(replace(pagina, "/index.html" => ""))[1], '/')[end])
            u = objeto("id" => nuevo_id, "titulo" => tit, "pagina" => pagina)
            push!(avisos, ta("unidad NUEVA «{titulo}» (id {id}): todavía no tiene conceptos"; titulo = tit, id = nuevo_id))
        elseif u["numero"] != num || u["bloque"] != id_de_bloque[bloque]
            push!(avisos, ta("unidad renumerada: {titulo} {antes} → {ahora}"; titulo = u["titulo"], antes = u["numero"], ahora = num))
        end
        # (el título, el del índice: si el capítulo se ha retitulado, la unidad lo sigue)
        u["titulo"] == tit || push!(avisos, ta("unidad retitulada: «{antes}» → «{ahora}»"; antes = u["titulo"], ahora = tit))
        push!(nuevas_unidades, objeto("id" => u["id"], "titulo" => tit, "bloque" => id_de_bloque[bloque], "numero" => num,
                                      "orden" => orden - 1, "pagina" => pagina))
    end
    paginas_nuevas = Set(u["pagina"] for u in nuevas_unidades)
    for p in setdiff(Set(keys(por_pagina)), paginas_nuevas)
        push!(errores, ta("la unidad {id} ({pagina}) ya no está en la portada: quita o mueve sus conceptos"; id = por_pagina[p]["id"], pagina = p))
    end
    datos["bloques"], datos["unidades"] = nuevos_bloques, nuevas_unidades
    unidad = Dict(u["id"] => u for u in nuevas_unidades)
    orden_unidad = Dict(u["id"] => u["orden"] for u in nuevas_unidades)

    # ── 2. Anclas ──
    cache = joinpath(raiz, "herramientas", "mapa", "anclas.json")
    if anclas_chrome && isempty(nuevas_unidades)
        # (un códice sin capítulos todavía, p. ej. recién creado con --sin-ejemplos: no hay páginas que abrir en Chrome;
        # anclas.mjs sin páginas no arranca, así que se deja el registro de anclas vacío y comprobado AHORA: su fecha es la
        # de la comprobación, y si no se renueva el panel lo vería siempre desfasado ante la portada)
        println(io, ta("Sin capítulos: no hay anclas que leer."))
        isfile(cache) ? touch(cache) : escribir_texto(cache, json_texto(Objeto(); sangria = 1) * "\n")
    elseif anclas_chrome
        println(io, ta("Leyendo las anclas de los temas en Chrome..."))
        p = run(Cmd(`node $(joinpath(raiz, "herramientas", "mapa", "anclas.mjs")) $temas $cache $([u["pagina"] for u in nuevas_unidades])`; ignorestatus = true))
        p.exitcode == 0 || (println(stderr, ta("No se han podido leer las anclas (¿falta Node o Chrome?). Prueba con --sin-anclas.")); return nothing)
    end
    anclas = isfile(cache) ? leer_json(cache) : Objeto()
    function resolver(lugar, quien)
        seccion = get(lugar, "seccion", nothing)
        if !verdadero(seccion) || !haskey(unidad, get(lugar, "unidad", nothing))
            lugar["ancla"] = nothing
            return
        end
        pagina = unidad[lugar["unidad"]]["pagina"]
        lista = get(anclas, pagina, nothing)
        lista === nothing && (push!(avisos, ta("sin anclas de {pagina} (ejecuta sin --sin-anclas)"; pagina = pagina)); return)
        for h in lista
            if h["texto"] == seccion || norm(h["texto"]) == norm(seccion)
                lugar["ancla"] = h["ancla"]
                return
            end
        end
        parecido = el_mas_parecido(norm(seccion), [norm(h["texto"]) for h in lista], 0.8)
        if parecido !== nothing
            h = lista[findfirst(h -> norm(h["texto"]) == parecido, lista)]
            push!(avisos, ta("sección renombrada ({concepto}): «{antes}» → «{ahora}»"; concepto = quien, antes = seccion, ahora = h["texto"]))
            lugar["seccion"], lugar["ancla"] = h["texto"], h["ancla"]
            return
        end
        push!(avisos, ta("sección no encontrada ({concepto}): «{seccion}» en {pagina}"; concepto = quien, seccion = seccion, pagina = pagina))
        lugar["ancla"] = nothing
    end
    conceptos = datos["conceptos"]
    por_id = Dict{String, Any}()
    for c in conceptos
        haskey(por_id, c["id"]) && push!(errores, ta("id repetido: {id}"; id = c["id"]))
        por_id[c["id"]] = c
        haskey(unidad, c["unidad"]) || push!(errores, ta("{id}: unidad desconocida «{unidad}»"; id = c["id"], unidad = c["unidad"]))
    end
    for c in conceptos
        c["definido_en"]["unidad"] = c["unidad"]
        resolver(c["definido_en"], c["id"])
        for l in get(c, "aparece_en", [])
            haskey(unidad, l["unidad"]) || push!(errores, ta("{id}: aparece en una unidad desconocida «{unidad}»"; id = c["id"], unidad = l["unidad"]))
            resolver(l, c["id"])
        end
        c["aparece_en"] = sort(collect(get(c, "aparece_en", [])); by = l -> get(orden_unidad, l["unidad"], 999))
    end

    # ── 3. Validación ──
    for c in conceptos
        vistos = Set{String}()
        for r in get(c, "requisitos", [])
            if !haskey(por_id, r["id"])
                push!(errores, ta("{id}: requisito inexistente {requisito}"; id = c["id"], requisito = r["id"]))
            elseif r["id"] == c["id"] || r["id"] in vistos
                push!(errores, ta("{id}: requisito repetido o a sí mismo: {requisito}"; id = c["id"], requisito = r["id"]))
            end
            get(r, "fuerza", nothing) in ("necesario", "recomendable") ||
                push!(errores, ta("{id} ← {requisito}: fuerza «{fuerza}» (necesario | recomendable)"; id = c["id"], requisito = r["id"],
                                   fuerza = texto_python(get(r, "fuerza", nothing))))
            push!(vistos, r["id"])
        end
    end
    # Ciclos (búsqueda en profundidad con colores)
    req = Pair{String, Vector{String}}[c["id"] => [r["id"] for r in get(c, "requisitos", []) if haskey(por_id, r["id"])] for c in conceptos]
    req_de = Dict(req)          # (si un id se repite, como en Python, cuenta el último)
    color, ciclos = Dict{String, Int}(), Vector{String}[]
    function dfs(v, pila)
        color[v] = 1; push!(pila, v)
        for w in req_de[v]
            if get(color, w, 0) == 1
                push!(ciclos, vcat(pila[findfirst(==(w), pila):end], [w]))
            elseif !haskey(color, w)
                dfs(w, pila)
            end
        end
        pop!(pila); color[v] = 2
    end
    for v in unique(first.(req))
        haskey(color, v) || dfs(v, String[])
    end
    foreach(ciclo -> push!(errores, ta("ciclo: {ciclo}"; ciclo = join(ciclo, " ← "))), ciclos)
    # Dependencias hacia delante: solo en una sección que avise con !!!avanzado
    fuentes = Dict{String, Vector{String}}()
    function seccion_avisa(c)
        pagina = unidad[c["unidad"]]["pagina"]
        haskey(fuentes, pagina) || (fuentes[pagina] = lineas_python(read(joinpath(temas, pagina), String)))
        objetivo, dentro = norm(get(c["definido_en"], "seccion", nothing)), false
        for linea in fuentes[pagina]
            m = match(r"^#+\s+(.*)$", linea)
            if m !== nothing
                dentro && return false
                dentro = norm(titulo_sin_nivel(m[1])) == objetivo
            elseif dentro && es_bloque(linea, "avanzado") && startswith(linea, "!!!")
                return true
            end
        end
        return false
    end
    adelante = Any[]
    for c in conceptos, r in get(c, "requisitos", [])
        if haskey(por_id, r["id"]) && haskey(unidad, c["unidad"]) && orden_unidad[por_id[r["id"]]["unidad"]] > orden_unidad[c["unidad"]]
            push!(adelante, (c["id"], r["id"]))
            seccion_avisa(c) || push!(avisos, ta("hacia delante SIN !!!avanzado en su sección: {id} ← {requisito} (¿es un anticipo? entonces no es requisito: pásalo a aparece_en con rol \"se anticipa\")";
                                                 id = c["id"], requisito = r["id"]))
        end
    end
    for u in nuevas_unidades
        any(c -> c["unidad"] == u["id"], conceptos) || push!(avisos, ta("unidad sin conceptos: {titulo}"; titulo = u["titulo"]))
    end

    # ── 4. Escritura (como actualizar_mapa.py: en modo texto, con CRLF en Windows; el .json sin salto final) ──
    datos["conceptos"] = sort(collect(conceptos); by = c -> get(orden_unidad, c["unidad"], 999))   # (estable)
    conceptos = datos["conceptos"]
    escribir_texto(mapa, json_texto(datos; sangria = 1); fin = FIN_TEXTO_PYTHON)
    escribir_texto(replace(mapa, ".json" => ".js"),
                   "// Generado a partir de conceptos.json por herramientas/mapa/actualizar_mapa.jl: no editar a mano.\n" *
                   "window.MAPA_DATOS = " * json_texto(datos) * ";\n"; fin = FIN_TEXTO_PYTHON)
    escribir_glosario(raiz, datos)
    n_req = sum(length(get(c, "requisitos", [])) for c in conceptos; init = 0)
    n_apa = sum(length(get(c, "aparece_en", [])) for c in conceptos; init = 0)
    println(io, "\n", ta("{n} conceptos en {unidades} unidades, {requisitos} requisitos, {apariciones} apariciones, {adelante} hacia delante";
                         n = length(conceptos), unidades = length(nuevas_unidades), requisitos = n_req, apariciones = n_apa,
                         adelante = length(adelante)))
    for u in nuevas_unidades
        println(io, "  ", lpad(u["numero"], 4), " ", rpad(u["titulo"], 38), " ", lpad(string(count(c -> c["unidad"] == u["id"], conceptos)), 3))
    end
    # El catálogo de itinerarios propuestos (Mapa/itinerarios.json → .js): se valida que sus conceptos existan
    f_cat = joinpath(raiz, "Mapa", "itinerarios.json")
    if isfile(f_cat)
        catalogo = leer_json(f_cat)
        ids_conceptos = Set(c["id"] for c in conceptos)
        vistos_it = Set{Any}()
        for it in get(catalogo, "itinerarios", [])
            nombre = get(it, "id", "?")
            nombre in vistos_it && push!(errores, ta("itinerario repetido en el catálogo: {id}"; id = nombre))
            push!(vistos_it, nombre)
            if !verdadero(get(it, "titulo", nothing)) || !startswith(get(it, "enlace", ""), "o=")
                push!(errores, ta("itinerario {id}: le falta el título o el enlace (o=…)"; id = nombre))
                continue
            end
            for parte in split(it["enlace"], '&')
                clave_parte, valor = occursin('=', parte) ? split(parte, '='; limit = 2) : (parte, "")
                clave_parte in ("o", "c", "s") || continue
                for cid in filter(!isempty, split(valor, ','))
                    cid in ids_conceptos || push!(errores, ta("itinerario {id}: el concepto «{concepto}» no existe en el mapa"; id = nombre, concepto = cid))
                end
            end
        end
        escribir_texto(replace(f_cat, ".json" => ".js"),
                       "// Generado a partir de itinerarios.json por herramientas/mapa/actualizar_mapa.jl: no editar a mano.\n" *
                       "window.MAPA_ITINERARIOS = " * json_texto(get(catalogo, "itinerarios", [])) * ";\n")
        println(io, ta("Catálogo: {n} itinerarios propuestos"; n = length(get(catalogo, "itinerarios", []))))
    end
    # El texto de los capítulos por secciones (para montar cursos a partir de itinerarios: Mapa/curso.html)
    println(io)
    f_secciones = joinpath(raiz, "Mapa", "secciones.json")
    secciones_antes = isfile(f_secciones) ? leer_json(f_secciones) : Objeto()
    try
        Secciones.principal(raiz; io)
        # (y las secciones que quitan los cursos —campo «sin»—, al día si alguna cambió de título y, con él, de ancla)
        corregir_cursos(raiz, secciones_antes, leer_json(f_secciones), nuevas_unidades, avisos; io)
    catch err
        println(io, sprint(showerror, err))
        push!(errores, ta("secciones.jl ha fallado (arriba, el motivo)"))
    end
    println(io, "\n", ta("AVISOS ({n})"; n = length(avisos))); foreach(a -> println(io, "  - ", a), avisos)
    println(io, "\n", ta("ERRORES ({n})"; n = length(errores))); foreach(e -> println(io, "  - ", e), errores)
    return errores
end

"""
    corregir_cursos(raiz, antes, ahora, unidades, avisos; io)

Las ANCLAS QUE CAMBIAN (PLAN.md §4, fase 3): un curso quita secciones por su ancla (`sin` de `curso.json`), y el ancla
sale del título. Si una que quita ya no existe, se busca su título de ANTES (en el `Mapa/secciones.json` anterior) entre
las secciones de AHORA del mismo nivel (igual, o muy parecido): si está, se corrige el `curso.json` y se avisa; si no, se
avisa de que el curso quita algo que ya no existe (se arregla en la página «Cursos» del panel).
"""
function corregir_cursos(raiz, antes, ahora, unidades, avisos; io = stdout)
    carpeta = joinpath(raiz, "Cursos")
    isdir(carpeta) || return
    pagina = Dict(u["id"] => u["pagina"] for u in unidades)
    for c in sort(readdir(carpeta))
        f = joinpath(carpeta, c, "curso.json")
        isfile(f) || continue
        texto = read(f, String)
        curso = try leer_json(f) catch; continue end
        sin = get(curso, "sin", nothing)
        sin isa AbstractDict || continue
        cambiado = false
        for (u, anclas) in sin
            anclas isa AbstractVector || continue
            secs(d) = [s for s in get(d, get(pagina, u, ""), []) if s["ancla"] !== nothing && get(s, "nivel", 0) in (2, 3)]
            nuevas, viejas = secs(ahora), secs(antes)
            existen = Set(ancla_comparable(s["ancla"]) for s in nuevas)
            habia = Set(ancla_comparable(s["ancla"]) for s in viejas)
            for (i, a) in enumerate(anclas)
                ancla_comparable(a) in existen && continue
                vieja = findfirst(s -> ancla_comparable(s["ancla"]) == ancla_comparable(a), viejas)
                titulo = vieja === nothing ? nothing : viejas[vieja]["titulo"]
                # (candidatas: las secciones NUEVAS del mismo nivel; primero, el mismo título; si no, el más parecido)
                candidatas = [s for s in nuevas if !(ancla_comparable(s["ancla"]) in habia) &&
                                                   (vieja === nothing || s["nivel"] == viejas[vieja]["nivel"])]
                nueva = nothing
                if titulo !== nothing && !isempty(candidatas)
                    k = findfirst(s -> norm(s["titulo"]) == norm(titulo), candidatas)
                    if k === nothing
                        p = el_mas_parecido(norm(titulo), [norm(s["titulo"]) for s in candidatas], 0.8)
                        p === nothing || (k = findfirst(s -> norm(s["titulo"]) == p, candidatas))
                    end
                    k === nothing || (nueva = candidatas[k])
                end
                if nueva !== nothing
                    anclas[i] = nueva["ancla"]; cambiado = true
                    push!(avisos, ta("curso {curso}: quitaba «{antes}» ({unidad}), que ahora es «{ahora}»: su «sin» se ha corregido (actualiza los cursos)";
                                     curso = c, antes = titulo, unidad = u, ahora = nueva["titulo"]))
                else
                    push!(avisos, ta("curso {curso}: quita «{seccion}» ({unidad}), que ya no existe: revisa lo que quita en la página «Cursos» del panel";
                                     curso = c, seccion = something(titulo, replace(ancla_comparable(a), '_' => ' ')), unidad = u))
                end
            end
        end
        cambiado || continue
        nl = occursin("\r\n", texto) ? "\r\n" : "\n"
        tmp = f * ".tmp"
        write(tmp, replace(json_texto(curso; sangria = 1) * "\n", "\n" => nl))
        reemplazar_fichero(tmp, f)
        println(io, ta("Cursos/{curso}/curso.json: corregidas las anclas de las secciones que quita"; curso = c))
    end
end

function main(args)
    e = actualizar(RAIZ_SISTEMA; anclas_chrome = !("--sin-anclas" in args))
    e === nothing && return 1
    return isempty(e) ? 0 : 1
end

end # module ActualizarMapa

abspath(PROGRAM_FILE) == (@__FILE__) && exit(ActualizarMapa.main(ARGS))
