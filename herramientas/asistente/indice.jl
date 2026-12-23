#=
indice.jl — el ÍNDICE del asistente del lector (fase 1 de PLAN_ASISTENTE.md): lo que el asistente puede encontrar y
enlazar, en un fichero estático que se publica con el libro y se usa en el navegador (sin servidor ni modelo). (En Julia
desde PLAN_SISTEMA_JULIA.md, F4: hace lo mismo que indice.py.)

    julia --project=Julia/Servidor herramientas/asistente/indice.jl

Lee:
  · Mapa/secciones.json   el texto de los capítulos, por secciones (con sus anclas)
  · Mapa/conceptos.json   los conceptos (nombre, alias, descripción, dónde se explican, requisitos)
  · Mapa/resumenes.json   los resúmenes de nivel 2 de los conceptos
  · md/ayuda_julia.js     las funciones y tipos de las librerías (firma y docstring)
  · herramientas/asistente/usos.json   los USOS de funciones y conceptos (problemas en que se usan): campo `us`
  · Compl/Ejercicios/index.html y <proyectos>/index.html: los ENUNCIADOS (sin las pistas de solución de los proyectos,
    que van en <details>: política del libro, PLAN_ASISTENTE.md §5)

Escribe md/asistente_indice.js (window.LIBRO_ASISTENTE = {generado, docs: [...]}), que md/asistente.js carga solo cuando
el lector abre el asistente. Cada documento: {t: tipo, ti: título, ru: ruta (capítulo › sección), tx: texto, u: enlace
desde la raíz del libro, ...}; los conceptos llevan además `rqi` = [[id, por qué], ...], sus requisitos necesarios (las
aristas del mapa, para el fragmento «Mapa de conceptos» que md/asistente.js manda al modelo). Lo llama solo secciones (si cambia el texto). Desde Julia: `IndiceAsistente.principal(raiz)`.
=#
isdefined(Main, :Comun) || Base.include(Main, joinpath(@__DIR__, "..", "comun", "Comun.jl"))

module IndiceAsistente

using Main.Comun
using Main.Comun.Idioma: t
const Idioma = Main.Comun.Idioma
using Dates, Printf, JSON

const PALABRAS_TROZO, SOLAPE = 120, 20                 # las secciones largas se parten en trozos de ~120 palabras
# Comandos de LaTeX que no son palabras: se cambian por su símbolo (los demás, como \gamma, quedan como palabra)
const SIMBOLOS = ["times" => "×", "cdot" => "·", "to" => "→", "rightarrow" => "→", "leftarrow" => "←", "leftrightarrow" => "↔",
                  "Rightarrow" => "⇒", "le" => "≤", "leq" => "≤", "ge" => "≥", "geq" => "≥", "neq" => "≠", "ne" => "≠", "approx" => "≈",
                  "in" => "∈", "notin" => "∉", "subseteq" => "⊆", "subset" => "⊂", "cup" => "∪", "cap" => "∩", "emptyset" => "∅",
                  "forall" => "∀", "exists" => "∃", "neg" => "¬", "wedge" => "∧", "vee" => "∨", "land" => "∧", "lor" => "∨",
                  "infty" => "∞", "sum" => "Σ", "prod" => "Π", "partial" => "∂", "nabla" => "∇", "sqrt" => "√", "pm" => "±",
                  "ldots" => "…", "dots" => "…", "cdots" => "…", "quad" => " ", "qquad" => " ", "left" => "", "right" => "",
                  "mathbf" => "", "mathcal" => "", "mathbb" => "", "mathrm" => "", "text" => "", "textbf" => "", "big" => "", "Big" => ""]
const RE_SIMBOLOS = [Regex("\\\\" * cmd * "(?![a-zA-Z])") => " " * s * " " for (cmd, s) in SIMBOLOS]

"""
Las notas al margen, `^[texto]`, como texto: sin su `^[` ni el `]` que las cierra. Los corchetes, equilibrados y sin contar
los del `código`, como en la página (md/markdeep-plus.js, cierreDeNota).
"""
function abrir_notas(t)
    salida = IOBuffer()
    pila = Bool[]                                  # los corchetes abiertos: ¿es el de una nota?
    i, n = firstindex(t), lastindex(t)
    while i <= n
        c = t[i]
        if c == '`'
            comillas = match(r"^`+", SubString(t, i)).match
            cierre = findnext(comillas, t, i + ncodeunits(comillas))
            hasta = cierre === nothing ? i + ncodeunits(comillas) - 1 : last(cierre)
            print(salida, SubString(t, i, hasta))
            i = nextind(t, hasta)
            continue
        elseif c == '^' && i < n && t[nextind(t, i)] == '['
            push!(pila, true)
            print(salida, ' ')
            i = nextind(t, i, 2)
            continue
        elseif c == '[' && !isempty(pila)
            push!(pila, false)
        elseif c == ']' && !isempty(pila) && pop!(pila)
            i = nextind(t, i)
            continue
        end
        print(salida, c)
        i = nextind(t, i)
    end
    return String(take!(salida))
end

"El markdeep de una sección, como texto plano para buscar y para mostrar un fragmento."
function limpiar(texto)
    t = replace(texto, r"(?ms)^\s*(~{3,}|`{3,}).*?^\s*\1\s*$" => " ")          # bloques de código
    t = replace(t, r"(?s)<details.*?</details>" => " ")                       # desplegables (código, pistas)
    t = abrir_notas(t)                                                         # notas al margen: su texto
    t = replace(t, r"<[^>]+>" => " ")                                          # etiquetas HTML
    t = replace(t, r"!\[(?:[^\[\]]|\[[^\[\]]*\])*\]\([^)]*\)" => " ")          # imágenes (también «![Figura [x]: …](…)»)
    t = replace(t, r"\[([^\]]*)\]\([^)]*\)" => s"\1")                          # enlaces: el texto
    t = replace(t, r"\{@[^}]*\}|\[@[^\]]*\]" => " ")                           # citas
    t = replace(t, r"\[\[#{1,2}[\w-]+\]\]" => " ")                             # referencias a bloques
    t = replace(t, r"\$\^\{?#[\w-]*\}?\$" => " ")                              # llamadas a notas
    t = replace(t, r"(?m)^\s*!!!\s*[\w-]+\s*:?\s*#?[\w-]*\s*" => " ")          # cabeceras de bloques !!!
    for (re, s) in RE_SIMBOLOS                                                 # \times -> ×, \to -> →...
        t = replace(t, re => s)
    end
    t = replace(t, r"\\([a-zA-Z]+)" => s" \1 ")                                # \gamma -> gamma
    t = replace(t, r"[\\{}$^_*`|#>]+" => " ")
    t = replace(t, r"\{,\}" => ",")
    return String(strip(replace(t, r"\s+" => " ")))
end

function trozos(texto)
    p = split(texto)
    length(p) <= PALABRAS_TROZO + SOLAPE && return isempty(texto) ? String[] : [texto]
    paso = PALABRAS_TROZO - SOLAPE
    return [join(p[i+1:min(i + PALABRAS_TROZO, length(p))], " ") for i in 0:paso:max(1, length(p) - SOLAPE)-1]
end

capitulo(u) = (verdadero(get(u, "numero", nothing)) ? u["numero"] * " · " : "") * u["titulo"]

"Un documento por trozo de cada sección, con la ruta capítulo › sección padre › sección."
function docs_secciones(datos, secc)
    por_pagina = Dict(u["pagina"] => u for u in datos["unidades"])
    docs = Any[]
    for (pagina, lista) in secc
        u = get(por_pagina, pagina, nothing)
        u === nothing && continue
        pila = Tuple{Int, String}[]                     # (nivel, título) de las secciones abiertas
        for s in lista
            while !isempty(pila) && pila[end][1] >= s["nivel"]
                pop!(pila)
            end
            s["nivel"] > 1 && push!(pila, (s["nivel"], s["titulo"]))
            ruta = join(vcat([capitulo(u)], [x[2] for x in pila[1:end-1]]), " › ")
            enlace = "Temas/" * pagina * (verdadero(get(s, "ancla", nothing)) ? "#" * s["ancla"] : "")
            for tr in trozos(limpiar(s["cuerpo"]))
                push!(docs, objeto("t" => "s", "ti" => s["nivel"] > 1 ? s["titulo"] : capitulo(u), "ru" => ruta, "tx" => tr,
                                   "u" => enlace, "p" => "Temas/" * pagina))
            end
        end
    end
    return docs
end

function leer_usos(raiz)
    ruta = joinpath(raiz, "herramientas", "asistente", "usos.json")
    isfile(ruta) || return Dict{String, Any}()
    return Dict(k => v["texto"] for (k, v) in leer_json(ruta))
end

"Los conceptos de un itinerario: los objetivos y sus requisitos necesarios → (conceptos, capítulos)."
function cierre(datos, objetivos)
    por_id = Dict(c["id"] => c for c in datos["conceptos"])
    todos, pila = Set{String}(), [o for o in objetivos if haskey(por_id, o)]
    while !isempty(pila)
        i = pop!(pila)
        i in todos && continue
        push!(todos, i)
        append!(pila, [r["id"] for r in get(por_id[i], "requisitos", []) if get(r, "fuerza", nothing) != "recomendable" && haskey(por_id, r["id"])])
    end
    return [length(todos), length(Set(por_id[i]["unidad"] for i in todos))]
end

function docs_conceptos(datos, res, usos)
    unidad = Dict(u["id"] => u for u in datos["unidades"])
    nombre = Dict(c["id"] => c["nombre"] for c in datos["conceptos"])
    docs = Any[]
    for c in datos["conceptos"]
        d = verdadero(get(c, "definido_en", nothing)) ? c["definido_en"] : objeto("unidad" => c["unidad"])
        u = get(unidad, get(d, "unidad", nothing), get(unidad, c["unidad"], nothing))
        u === nothing && continue
        enlace = "Temas/" * u["pagina"] * (verdadero(get(d, "ancla", nothing)) ? "#" * d["ancla"] : "")
        r = get(res, c["id"], nothing)
        resumen = verdadero(r) ? get(r, "texto", "") : ""
        alias = verdadero(get(c, "alias", nothing)) ? c["alias"] : []
        doc = objeto("t" => "c", "ti" => c["nombre"], "al" => join(alias, ", "),
                     "ru" => capitulo(u) * (verdadero(get(d, "seccion", nothing)) ? " › " * d["seccion"] : ""),
                     "tx" => limpiar(get(c, "descripcion", "")), "re" => limpiar(resumen), "u" => enlace,
                     "rq" => [nombre[r2["id"]] for r2 in get(c, "requisitos", []) if get(r2, "fuerza", nothing) == "necesario" && haskey(nombre, r2["id"])],
                     "p" => "Temas/" * u["pagina"], "id" => c["id"], "it" => cierre(datos, [c["id"]]))
        # (las ARISTAS del mapa: cada requisito necesario con su «por qué», para darle al modelo la estructura del mapa
        # de los conceptos que nombra la pregunta; PLAN_ASISTENTE.md, fase 6)
        rqi = [Any[r2["id"], limpiar(get(r2, "por_que", ""))] for r2 in get(c, "requisitos", [])
               if get(r2, "fuerza", nothing) == "necesario" && haskey(nombre, r2["id"])]
        isempty(rqi) || (doc["rqi"] = rqi)
        verdadero(get(usos, "c|" * c["id"], nothing)) && (doc["us"] = usos["c|"*c["id"]])
        push!(docs, doc)
    end
    return docs
end

"Los itinerarios del catálogo (Mapa/itinerarios.json): enlazan al curso que monta Mapa/curso.html."
function docs_itinerarios(raiz, datos)
    cat = leer_json(joinpath(raiz, "Mapa", "itinerarios.json"))["itinerarios"]
    nombre = Dict(c["id"] => c["nombre"] for c in datos["conceptos"])
    docs = Any[]
    for i in cat
        obj = [String(x) for x in split(match(r"^o=([^&]*)", i["enlace"])[1], ',') if !isempty(x)]
        # (sin fórmulas en el título: «Aprender heurísticas para $A^*$» → «… para A*»)
        titulo = sustituir_con(m -> replace(m[1], "^" => "", "\\" => ""), r"\$([^$]*)\$", i["titulo"])
        push!(docs, objeto("t" => "i", "ti" => titulo,
                           "ru" => get(i, "grupo", nothing) == "proyectos" ? "Itinerario para un proyecto" : "Itinerario del catálogo",
                           "tx" => limpiar(get(i, "descripcion", "")) * " Objetivos: " * join([get(nombre, o, o) for o in obj], ", ") * ".",
                           "u" => "Mapa/curso.html#" * i["enlace"], "it" => cierre(datos, obj)))
    end
    return docs
end

function docs_ayuda(raiz, usos)
    f = joinpath(raiz, "md", "ayuda_julia.js")
    isfile(f) || return Any[]                    # (un libro nuevo, antes de generar la ayuda)
    texto = read(f, String)
    ay = JSON.parse(String(rstrip(rstrip(texto[findfirst('{', texto):end]), ';')))
    # (qué es cada nombre, como lo ve el lector: en el idioma del códice)
    clases = Dict("función" => t("función"), "tipo" => t("tipo"), "constante" => t("constante"))
    docs = Any[]
    librerias = carpeta_relativa(raiz, "librerias")
    for (nombre, entradas) in ay["nombres"], e in entradas
        doc = verdadero(get(e, "doc", nothing)) ? e["doc"] : ""
        partes = split(doc, "\n\n"; limit = 2)
        firma = isempty(doc) ? nombre : String(strip(partes[1]))
        resto = (isempty(doc) || length(partes) < 2) ? "" : String(strip(partes[2]))
        d = objeto("t" => "f", "ti" => nombre, "ru" => e["lib"] * (verdadero(get(e, "tipo", nothing)) ? " · " * get(clases, e["tipo"], e["tipo"]) : ""),
                   "fi" => first(firma, 300), "tx" => first(replace(resto, r"\s+" => " "), 700), "u" => librerias * "/" * e["lib"])
        verdadero(get(usos, "f|" * e["lib"] * "|" * nombre, nothing)) && (d["us"] = usos["f|"*e["lib"]*"|"*nombre])
        push!(docs, d)
    end
    return docs
end

"Los enunciados de !!!ejercicio (con las pistas en <details> fuera)."
function docs_ejercicios(raiz, ruta_pagina, tipo, nombre_pagina)
    isfile(joinpath(raiz, ruta_pagina)) || return Any[]
    lineas = split(replace(read(joinpath(raiz, ruta_pagina), String), "\r\n" => "\n", "\r" => "\n"), '\n')
    docs, seccion, sub, actual = Any[], "", "", nothing
    function cerrar()
        (actual === nothing || isempty(actual["cuerpo"])) && return
        cuerpo = limpiar(join(actual["cuerpo"], "\n"))
        isempty(cuerpo) && return
        titulo = !isempty(actual["titulo"]) ? actual["titulo"] : first(split(cuerpo, ". ")[1], 90) * "…"
        push!(docs, objeto("t" => tipo, "ti" => titulo, "ru" => nombre_pagina * " › " * join([x for x in (seccion, sub) if !isempty(x)], " › "),
                           "tx" => join(first(split(cuerpo), 160), " "),
                           "u" => ruta_pagina * (isempty(actual["etiq"]) ? "" : "#mdp-" * actual["etiq"])))
    end
    for l in lineas
        m = match(r"^!!!(?:ejercicio|exercise):#([\w-]*)\s*(.*)$"i, l)    # (exercise: el alias en inglés, Comun.ALIAS_BLOQUES)
        h = match(r"^(#{2,3})\s+(.*?)\s*$", l)
        if m !== nothing
            cerrar()
            actual = Dict{String, Any}("etiq" => String(m[1]), "titulo" => limpiar(m[2]), "cuerpo" => String[])
        elseif h !== nothing && !startswith(l, "    ")
            cerrar(); actual = nothing
            if length(h[1]) == 2
                seccion, sub = limpiar(titulo_sin_nivel(h[2])), ""
            else
                sub = limpiar(titulo_sin_nivel(h[2]))
            end
        elseif actual !== nothing
            if !isempty(strip(l)) && !(startswith(l, " ") || startswith(l, "\t"))
                cerrar(); actual = nothing
            else
                push!(actual["cuerpo"], l)
            end
        end
    end
    cerrar()
    return docs
end

function principal(raiz = RAIZ_SISTEMA; io = stdout)
    Idioma.cargar!(raiz)
    datos = leer_json(joinpath(raiz, "Mapa", "conceptos.json"))
    secc = leer_json(joinpath(raiz, "Mapa", "secciones.json"))
    res = leer_json(joinpath(raiz, "Mapa", "resumenes.json"))
    usos = leer_usos(raiz)
    docs = vcat(docs_conceptos(datos, res, usos), docs_secciones(datos, secc), docs_ayuda(raiz, usos),
                docs_ejercicios(raiz, "Compl/Ejercicios/index.html", "e", "Ejercicios"),
                docs_ejercicios(raiz, carpeta_relativa(raiz, "proyectos") * "/index.html", "p", "Proyectos"),
                docs_itinerarios(raiz, datos))
    salida = joinpath(raiz, "md", "asistente_indice.js")
    escribir_texto(salida, "// Índice del asistente del lector (md/asistente.js). GENERADO por herramientas/asistente/indice.jl: no editar a mano.\n" *
                           "window.LIBRO_ASISTENTE = " * json_texto(objeto("generado" => string(today()), "docs" => docs); compacto = true) * ";\n")
    n(t) = count(d -> d["t"] == t, docs)
    println(io, ta("Índice del asistente: {n} documentos (conceptos {c}, trozos de secciones {s}, funciones {f}, ejercicios {e}, proyectos {p}, itinerarios {i}; con usos {u}) → {fichero} ({kb} KB)";
                   n = length(docs), c = n("c"), s = n("s"), f = n("f"), e = n("e"), p = n("p"), i = n("i"),
                   u = count(d -> haskey(d, "us"), docs), fichero = "md/asistente_indice.js", kb = @sprintf("%.0f", filesize(salida) / 1024)))
end

main(args) = (principal(); 0)

end # module IndiceAsistente

abspath(PROGRAM_FILE) == (@__FILE__) && exit(IndiceAsistente.main(ARGS))
