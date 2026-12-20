#=
buscar.jl — «BUSCAR EN EL CÓDICE», la página «Buscar» del panel: lo que el autor necesita encontrar en su propio
códice mientras lo escribe, PRIMERO SIN MODELO (PLAN.md §10.13 e):

  - CONCEPTOS del mapa (Mapa/conceptos.json) por su nombre, sus alias o su descripción: dónde se explica cada uno, qué
    necesita, qué conceptos lo piden y dónde aparece;
  - FUNCIONES Y TIPOS de las librerías (el índice de la ayuda, md/ayuda_julia.js: Julia, Python y JavaScript) por su
    nombre: su firma, su docstring, dónde se definen y QUIÉN LOS USA (las secciones de los capítulos, las prácticas y las
    demás librerías);
  - el TEXTO de los capítulos, sección a sección (Mapa/secciones.json: «Actualizar el mapa» lo pone al día), con todas
    las palabras buscadas (sin distinguir mayúsculas ni acentos; «entre comillas», una frase exacta), con un fragmento
    alrededor y el enlace a la sección.

Y, solo para una PREGUNTA LIBRE («¿dónde explico…?», «¿uso siempre la misma notación para…?»), el modelo del autor
([modelos] generar de libro.toml, o el del llm.toml): recibe los fragmentos que da esta misma búsqueda, numerados, y
responde citándolos con [n]; la página enlaza cada [n] con su sección y avisa de lo que cita sin estar entre ellos. Sin
modelo por la API, la petición se copia para cualquier chat y la respuesta pegada se enlaza igual. Va en segundo plano
en el proceso del panel, como el asistente de «Escribir».

Desde el panel (panel.jl, /api/buscar): `buscar(raiz, texto)`, `disponible(raiz)`, `peticion(raiz, pregunta)`,
`preguntar!(raiz, pregunta)`, `estado(id)`, `cancelar!(id)` y `revisar_respuesta(raiz, pregunta, texto)`.
=#
isdefined(Main, :Comun) || Base.include(Main, joinpath(@__DIR__, "..", "comun", "Comun.jl"))
isdefined(Main, :SeccionesCapitulo) || Base.include(Main, joinpath(@__DIR__, "..", "comun", "secciones_capitulo.jl"))

module BuscarCodice

using Main.Comun
using Main.SeccionesCapitulo: rellenar, titulo_libro
using Unicode, Random

# (el cliente de modelos del sistema, en su propio módulo: sus nombres no se mezclan con los de Comun)
module ClienteLLM
include(joinpath(@__DIR__, "..", "..", "Julia", "Servidor", "llm", "LLM.jl"))
end

const MAX_CONCEPTOS = 25
const MAX_FUNCIONES = 25
const MAX_SECCIONES = 40
const MAX_USOS = 40                      # de una función
const ANCHO_FRAGMENTO = 260              # caracteres alrededor de lo encontrado
const FUENTES_PREGUNTA = 10              # secciones que se le pasan al modelo con una pregunta
const MAX_FUENTE = 1800                  # caracteres de cada una
const TIEMPO_LIMITE = 900.0

# ── Lo común: normalizar, los capítulos, los enlaces ──
"El texto sin mayúsculas ni acentos (para comparar), con la MISMA longitud en caracteres que el original."
function normalizar(s)
    return map(c -> (d = Unicode.normalize(string(c); stripmark = true, casefold = true); length(d) == 1 ? d[1] : lowercase(c)), String(s))
end

"Las palabras de una búsqueda (y las frases «entre comillas», enteras), normalizadas."
function terminos(q)
    q = String(q)
    frases = [normalizar(m.captures[1]) for m in eachmatch(r"[\"«“]([^\"»”]+)[\"»”]", q)]
    resto = replace(q, r"[\"«“][^\"»”]+[\"»”]" => " ")
    palabras = [normalizar(p) for p in split(resto, r"[\s,;:¿?¡!()\[\]{}]+") if length(p) >= 2]
    return unique(vcat(frases, palabras))
end

"Los datos del mapa: las secciones de cada página y los títulos de los capítulos (de sus unidades)."
function mapa(raiz)
    fs, fc = joinpath(raiz, "Mapa", "secciones.json"), joinpath(raiz, "Mapa", "conceptos.json")
    secciones = isfile(fs) ? leer_json(fs) : Dict{String, Any}()
    conceptos = isfile(fc) ? leer_json(fc) : Dict{String, Any}("unidades" => [], "conceptos" => [])
    unidades = Dict(u["id"] => u for u in get(conceptos, "unidades", []))
    titulos = Dict(string(u["pagina"]) => string(u["titulo"]) for u in values(unidades))
    numeros = Dict(string(u["pagina"]) => string(something(get(u, "numero", nothing), "")) for u in values(unidades))
    return (; secciones, conceptos, unidades, titulos, numeros)
end

titulo_pagina(M, pagina) = get(M.titulos, pagina, replace(dirname(pagina), '_' => ' '))
enlace(pagina, ancla) = "/libro/Temas/" * pagina * (ancla === nothing || isempty(string(ancla)) ? "" : "#" * string(ancla))
escribir(pagina) = "/escribir?capitulo=" * dirname(pagina)

# ── Conceptos ──
function buscar_conceptos(M, ts)
    isempty(ts) && return Any[]
    nombres = Dict(c["id"] => c["nombre"] for c in get(M.conceptos, "conceptos", []))
    lo_piden = Dict{String, Vector{Any}}()
    for c in get(M.conceptos, "conceptos", []), r in get(c, "requisitos", [])
        push!(get!(lo_piden, r["id"], Any[]), objeto("id" => c["id"], "nombre" => c["nombre"], "fuerza" => get(r, "fuerza", "")))
    end
    hallados = Any[]
    for c in get(M.conceptos, "conceptos", [])
        nombre = normalizar(c["nombre"])
        alias = [normalizar(a) for a in get(c, "alias", [])]
        desc = normalizar(get(c, "descripcion", ""))
        puntos = 0.0
        for t in ts
            puntos += nombre == t ? 6 : occursin(t, nombre) ? 3 : any(a -> occursin(t, a), alias) ? 2 : occursin(t, desc) ? 0.5 : -100
        end
        puntos > 0 || continue
        d = get(c, "definido_en", Dict())
        u = get(M.unidades, get(d, "unidad", get(c, "unidad", "")), nothing)
        pagina = u === nothing ? "" : string(u["pagina"])
        apariciones = Any[]
        for a in get(c, "aparece_en", [])
            partes = split(string(a), '|')
            length(partes) >= 3 || continue
            ua = get(M.unidades, partes[1], nothing)
            ua === nothing && continue
            push!(apariciones, objeto("capitulo" => string(ua["titulo"]), "seccion" => String(partes[2]),
                                      "enlace" => enlace(string(ua["pagina"]), partes[3]), "nota" => length(partes) >= 4 ? String(partes[4]) : ""))
        end
        push!(hallados, (puntos, objeto("id" => c["id"], "nombre" => c["nombre"], "alias" => get(c, "alias", []),
            "descripcion" => get(c, "descripcion", ""), "capitulo" => u === nothing ? "" : string(u["titulo"]),
            "seccion" => get(d, "seccion", ""), "enlace" => isempty(pagina) ? "" : enlace(pagina, get(d, "ancla", nothing)),
            "escribir" => isempty(pagina) ? "" : escribir(pagina),
            "requisitos" => [objeto("id" => r["id"], "nombre" => get(nombres, r["id"], r["id"]), "fuerza" => get(r, "fuerza", ""))
                             for r in get(c, "requisitos", [])],
            "lo_piden" => get(lo_piden, c["id"], Any[]), "apariciones" => apariciones)))
    end
    sort!(hallados; by = x -> -x[1])
    return [x[2] for x in first(hallados, MAX_CONCEPTOS)]
end

# ── Funciones y tipos ──
"El índice de la ayuda (md/ayuda_julia.js), o nada si no está."
function indice_ayuda(raiz)
    f = joinpath(raiz, "md", "ayuda_julia.js")
    isfile(f) || return nothing
    s = read(f, String)
    i, j = findfirst('{', s), findlast('}', s)
    (i === nothing || j === nothing) && return nothing
    return try Comun.JSON.parse(s[i:j]) catch; nothing end
end

"Los ficheros de código del códice donde buscar usos: las librerías y las prácticas de cada lenguaje."
function ficheros_codigo(raiz)
    fs = String[]
    for clave in ("librerias", "practicas"), (l, dir) in Comun.carpetas_codigo(raiz, clave)
        isdir(dir) || continue
        ext = l == "julia" ? ".jl" : l == "python" ? ".py" : ".js"
        for (d, ds, ficheros) in walkdir(dir)
            filter!(x -> !(x in ("_antiguos", "__pycache__", "node_modules")), ds)
            append!(fs, [joinpath(d, f) for f in ficheros if endswith(f, ext)])
        end
    end
    return sort(unique(fs))
end

"Dónde se usa `nombre`: las secciones de los capítulos y las líneas de las librerías y las prácticas (sin su definición)."
function usos(raiz, M, nombre, codigo)
    p = Regex("(?<![\\w!.])\\Q" * nombre * "\\E\\s*[({]|(?<![\\w!.])\\Q" * nombre * "\\E\\s*\\.\\s*\\w")
    def = Regex("^\\s*(?:function|def|class|struct|mutable\\s+struct|abstract\\s+type|const|let|var|async\\s+function)\\s+\\Q" * nombre * "\\E\\b|^\\s*\\Q" * nombre * "\\E\\s*\\([^)]*\\)\\s*=(?!=)")
    lista = Any[]
    for (pagina, secs) in M.secciones, s in secs
        occursin(p, string(get(s, "cuerpo", ""))) || continue
        push!(lista, objeto("donde" => "capitulo", "capitulo" => titulo_pagina(M, pagina), "seccion" => string(s["titulo"]),
                            "enlace" => enlace(pagina, get(s, "ancla", nothing)), "escribir" => escribir(pagina)))
        length(lista) >= MAX_USOS && return lista
    end
    # (ni las definiciones, ni la firma de un docstring —una línea sangrada que empieza por el nombre—, ni los comentarios)
    firma = Regex("^\\s+\\Q" * nombre * "\\E\\s*\\(")
    comentario = r"^\s*(#|//|/?\*)"
    for (f, ls) in codigo
        rel = replace(relpath(f, raiz), '\\' => '/')
        for (k, l) in enumerate(ls)
            (occursin(p, l) && !occursin(def, l) && !occursin(firma, l) && !occursin(comentario, l)) || continue
            push!(lista, objeto("donde" => occursin(r"[Pp]ractic", rel) ? "practica" : "libreria", "fichero" => rel, "linea" => k,
                                "texto" => first(strip(l), 160)))
            length(lista) >= MAX_USOS && return lista
        end
    end
    return lista
end

function buscar_funciones(raiz, M, ts)
    ind = indice_ayuda(raiz)
    (ind === nothing || isempty(ts)) && return Any[]
    codigo = nothing
    hallados = Any[]
    for (nombre, es) in get(ind, "nombres", Dict()), e in es
        n = normalizar(nombre)
        puntos = sum(t -> n == t ? 6 : occursin(t, n) ? 3 : -100, ts)
        puntos > 0 || continue
        push!(hallados, (puntos, nombre, e))
    end
    sort!(hallados; by = x -> (-x[1], x[2]))
    salida = Any[]
    for (_, nombre, e) in first(hallados, MAX_FUNCIONES)
        codigo === nothing && (codigo = [(f, readlines(f)) for f in ficheros_codigo(raiz)])
        lib = get(get(ind, "librerias", Dict()), e["lib"], Dict())
        doc = strip(string(get(e, "doc", "")))
        push!(salida, objeto("nombre" => nombre, "libreria" => e["lib"], "tipo" => get(e, "tipo", ""),
            "lenguaje" => get(lib, "lenguaje", "julia"), "firmas" => get(e, "firmas", []),
            "doc" => length(doc) > 500 ? first(doc, 500) * "…" : doc,
            "fichero" => get(lib, "ruta", ""), "linea" => get(e, "linea", 0),
            "usos" => usos(raiz, M, nombre, codigo)))
    end
    return salida
end

# ── El texto, sección a sección ──
"El markdeep de una sección como texto para mostrar un fragmento (sin las vallas, las etiquetas HTML ni los !!!)."
function texto_plano(s)
    s = replace(String(s), r"<!--.*?-->"s => " ", r"<[^>]+>" => " ", r"^\s*(~{3,}|`{3,}).*$"m => " ",
                r"^!!!\s*\w+\s*:?\s*#?[\w:\-]*"m => " ", r"\[([^\]]*)\]\([^)]*\)" => s"\1", r"\*\*|__" => "")
    return strip(replace(s, r"\s+" => " "))
end

"Un fragmento de `texto` alrededor de lo primero encontrado de `ts` (los trozos encontrados, entre ⟦ y ⟧)."
function fragmento(texto, ts)
    norm = normalizar(texto)
    cs = collect(texto)
    pos = nothing
    for t in ts
        r = findfirst(t, norm)
        r === nothing || (pos = pos === nothing ? first(r) : min(pos, first(r)))
    end
    pos === nothing && return first(texto, ANCHO_FRAGMENTO)
    # (en caracteres: normalizar conserva la longitud)
    k = length(norm, 1, pos)
    a, b = max(1, k - ANCHO_FRAGMENTO ÷ 3), min(length(cs), k + 2 * ANCHO_FRAGMENTO ÷ 3)
    trozo = String(cs[a:b])
    # (lo encontrado, marcado)
    nt = normalizar(trozo)
    marcas = Tuple{Int, Int}[]
    for t in ts
        for r in findall(t, nt)
            push!(marcas, (length(nt, 1, first(r)), length(nt, 1, last(r))))
        end
    end
    sort!(marcas)
    tc = collect(trozo)
    salida, i = IOBuffer(), 1
    for (x, y) in marcas
        x < i && continue
        print(salida, String(tc[i:x-1]), "⟦", String(tc[x:y]), "⟧")
        i = y + 1
    end
    print(salida, String(tc[i:end]))
    return (a > 1 ? "…" : "") * String(take!(salida)) * (b < length(cs) ? "…" : "")
end

"Las secciones que tienen todos los términos (con su número de apariciones, y más si están en el título)."
function buscar_texto(M, ts; maximo = MAX_SECCIONES, todos = true)
    isempty(ts) && return Any[], 0
    hallados = Any[]
    for (pagina, secs) in M.secciones, (k, s) in enumerate(secs)
        plano = texto_plano(get(s, "cuerpo", ""))
        norm = normalizar(plano)
        titulo = normalizar(string(s["titulo"]))
        cuentas = [length(findall(t, norm)) + (occursin(t, titulo) ? 3 : 0) for t in ts]
        (todos ? all(>(0), cuentas) : any(>(0), cuentas)) || continue
        push!(hallados, (sum(cuentas), pagina, k, s, plano))
    end
    total = length(hallados)
    sort!(hallados; by = x -> -x[1])
    return [objeto("capitulo" => titulo_pagina(M, p), "seccion" => string(s["titulo"]), "nivel" => get(s, "nivel", 2),
                   "veces" => n, "fragmento" => fragmento(plano, ts), "enlace" => enlace(p, get(s, "ancla", nothing)),
                   "escribir" => escribir(p), "pagina" => p, "indice" => k)
            for (n, p, k, s, plano) in first(hallados, maximo)], total
end

"""
    buscar(raiz, q) -> {terminos, conceptos, funciones, texto, total_texto}

Todo lo que encuentra `q` en el códice, sin modelo.
"""
function buscar(raiz, q)
    q = strip(String(q))
    isempty(q) && error(ta("Escribe qué buscar."))
    length(q) > 200 && error(ta("La búsqueda es demasiado larga: para una pregunta, «Preguntar al modelo»."))
    ts = terminos(q)
    M = mapa(raiz)
    texto, total = buscar_texto(M, ts)
    return objeto("terminos" => ts, "conceptos" => buscar_conceptos(M, ts),
                  "funciones" => buscar_funciones(raiz, M, filter(t -> !occursin(' ', t), ts)),
                  "texto" => texto, "total_texto" => total, "mapa" => !isempty(M.secciones))
end

# ── La pregunta libre, con el modelo del autor ──
const INSTRUCCIONES = instrucciones_modelo("buscar_pregunta", raw"""
El AUTOR de un libro universitario (un «códice») te hace una pregunta sobre SU PROPIO libro mientras lo escribe: dónde
explica algo, si lo explica antes de usarlo, si usa siempre la misma notación o los mismos nombres, qué capítulos tocan
un tema… Te doy los fragmentos del libro que ha encontrado una búsqueda, numerados [1], [2]…, con el número de su
capítulo (el orden de lectura), y algunos conceptos de su mapa.

Responde en pocas líneas y en el idioma de la pregunta, SOLO con lo que dicen esos fragmentos:
- Cita cada afirmación con el número de su fragmento entre corchetes, [n]: el autor irá a esa sección con un clic.
- Si los fragmentos no bastan para responder, dilo y sugiere qué buscar o dónde mirar; no inventes lo que no está.
- Si ves algo que el autor querría arreglar (una incoherencia, algo que se usa antes de explicarse), dilo, con su [n].
- Sin saludos ni repetir la pregunta.
""")

const ROTULOS = instrucciones_modelo("buscar_pregunta.rotulos", raw"""
LIBRO: «{libro}».

CONCEPTOS DEL MAPA RELACIONADOS:
{conceptos}

FRAGMENTOS:
{fragmentos}

PREGUNTA DEL AUTOR: {pregunta}""")

const CAPITULO_N = instrucciones_modelo("buscar_pregunta.capitulo", "(capítulo {n})")
const SIN_CONCEPTOS = instrucciones_modelo("buscar_pregunta.sin_conceptos", "(ninguno)")

"Las fuentes de una pregunta: las secciones con más términos suyos (alguno basta) y los conceptos que nombra."
function fuentes(raiz, pregunta)
    M = mapa(raiz)
    ts = filter(t -> length(t) >= 3, terminos(pregunta))
    isempty(ts) && (ts = terminos(pregunta))
    # (cada término pesa menos cuantas más secciones lo tienen: las palabras corrientes apenas cuentan)
    n = sum(length, values(M.secciones); init = 0)
    df = Dict(t => count(s -> occursin(t, normalizar(texto_plano(get(s, "cuerpo", "")))), Iterators.flatten(values(M.secciones))) for t in ts)
    peso = Dict(t => log((n + 1) / (df[t] + 0.5)) for t in ts)
    hallados = Any[]
    for (pagina, secs) in M.secciones, s in secs
        plano = texto_plano(get(s, "cuerpo", ""))
        isempty(plano) && continue
        norm = normalizar(plano)
        titulo = normalizar(string(s["titulo"]))
        puntos = sum(t -> peso[t] * (min(length(findall(t, norm)), 5) + (occursin(t, titulo) ? 3 : 0)), ts; init = 0.0)
        puntos > 0 && push!(hallados, (puntos, pagina, s, plano))
    end
    sort!(hallados; by = x -> -x[1])
    lista = [objeto("n" => k, "numero" => get(M.numeros, p, ""), "capitulo" => titulo_pagina(M, p), "seccion" => string(s["titulo"]),
                    "enlace" => enlace(p, get(s, "ancla", nothing)), "escribir" => escribir(p),
                    "texto" => length(plano) > MAX_FUENTE ? first(plano, MAX_FUENTE) * "…" : plano)
             for (k, (_, p, s, plano)) in enumerate(first(hallados, FUENTES_PREGUNTA))]
    conceptos = buscar_conceptos(M, filter(t -> peso[t] > 1, ts))
    return lista, first(conceptos, 12)
end

"Los mensajes para el modelo: (sistema, usuario, fuentes)."
function mensajes(raiz, pregunta)
    pregunta = strip(String(pregunta))
    isempty(pregunta) && error(ta("Escribe la pregunta."))
    length(pregunta) > 600 && error(ta("La pregunta es demasiado larga (como mucho, 600 caracteres)."))
    lista, conceptos = fuentes(raiz, pregunta)
    isempty(lista) && error(ta("No encuentro nada en el códice con las palabras de la pregunta: prueba con otras (o «Actualizar el mapa», si el texto ha cambiado)."))
    frag = join(["[" * string(f["n"]) * "] " * (isempty(f["numero"]) ? "" : rellenar(CAPITULO_N; n = f["numero"]) * " ") * f["capitulo"] * " › " * f["seccion"] * "\n" * f["texto"] for f in lista], "\n\n")
    con = isempty(conceptos) ? SIN_CONCEPTOS :
          join(["- " * c["nombre"] * (isempty(c["capitulo"]) ? "" : " (" * c["capitulo"] * " › " * c["seccion"] * ")") * ": " * c["descripcion"]
                for c in conceptos], "\n")
    usuario = rellenar(ROTULOS; libro = titulo_libro(raiz), conceptos = con, fragmentos = frag, pregunta = pregunta)
    return INSTRUCCIONES, usuario, lista
end

"Sin modelo por la API: el texto para pegar en cualquier chat, y las fuentes (para enlazar la respuesta pegada)."
function peticion(raiz, pregunta)
    sistema, usuario, lista = mensajes(raiz, pregunta)
    return objeto("texto" => sistema * "\n\n" * usuario, "fuentes" => lista)
end

"Lo que cita una respuesta: los [n] que no están entre las fuentes, y si no cita ninguna."
function revisar_respuesta(texto, lista)
    citados = unique([parse(Int, m.captures[1]) for m in eachmatch(r"\[(\d{1,3})\]", texto)])
    avisos = String[]
    fuera = filter(n -> !(1 <= n <= length(lista)), citados)
    isempty(fuera) || push!(avisos, ta("Cita fragmentos que no se le dieron: {n}. Esas citas no valen."; n = join(["[$k]" for k in fuera], ", ")))
    isempty(citados) && !isempty(strip(texto)) && push!(avisos, ta("No cita ningún fragmento: compruébalo en el códice antes de fiarte."))
    return avisos
end

"La respuesta pegada de un chat (sin modelo por la API), con sus avisos."
function responder_a(raiz, pregunta, texto)
    _, _, lista = mensajes(raiz, pregunta)
    texto = strip(String(texto))
    return objeto("respuesta" => texto, "fuentes" => lista, "avisos" => revisar_respuesta(texto, lista))
end

nombre_modelo(raiz) = string(something(dato(configuracion_libro(raiz), "modelos", "generar", ""), ""))

"¿Hay un modelo por la API? Su nombre y el servidor al que van las peticiones (nunca la clave)."
function disponible(raiz)
    c = try ClienteLLM.configuracion_llm() catch; nothing end
    url = c === nothing ? "" : strip(string(c.url))
    m = match(r"^[a-zA-Z][a-zA-Z0-9+.-]*://(?:[^@/]*@)?([^/:?#]+)", url)
    nombre = nombre_modelo(raiz)
    return objeto("modelo" => !isempty(url), "nombre" => isempty(nombre) && c !== nothing ? string(c.modelo) : nombre,
                  "destino" => m === nothing ? "" : String(m[1]))
end

# Las preguntas en marcha: identificador → {estado («pensando», «hecho», «error»), inicio, y su resultado o su error}
const TRABAJOS = Dict{String, Dict{String, Any}}()
const CERROJO = ReentrantLock()
const MAX_TRABAJOS = 20

"Pregunta al modelo en segundo plano; se sabe cómo va con `estado(id)`."
function preguntar!(raiz, pregunta)
    sistema, usuario, lista = mensajes(raiz, pregunta)
    nombre = nombre_modelo(raiz)
    m = ClienteLLM.ModeloAPI(; modelo = isempty(nombre) ? nothing : nombre)
    modelo = ClienteLLM.ModeloAPI(m.url, m.clave, m.modelo, m.modelo_embeddings, max(m.tiempo_limite, TIEMPO_LIMITE))
    id = randstring(12)
    lock(CERROJO) do
        if length(TRABAJOS) >= MAX_TRABAJOS
            for k in first(sort(collect(keys(TRABAJOS)); by = k -> TRABAJOS[k]["inicio"]), length(TRABAJOS) - MAX_TRABAJOS + 1)
                delete!(TRABAJOS, k)
            end
        end
        TRABAJOS[id] = Dict{String, Any}("estado" => "pensando", "inicio" => time(), "modelo" => modelo.modelo, "fuentes" => lista)
    end
    @async begin
        r = try
            respuesta = ClienteLLM.responder(modelo, [ClienteLLM.sistema(sistema), ClienteLLM.usuario(usuario)]; temperatura = 0.2)
            texto = strip(respuesta.texto)
            Dict{String, Any}("estado" => "hecho", "respuesta" => texto, "avisos" => revisar_respuesta(texto, lista),
                              "segundos" => round(respuesta.segundos; digits = 1))
        catch e
            msg = first(sprint(showerror, e), 800)
            occursin(r"timed out|Timeout"i, msg) &&
                (msg = ta("El modelo ha tardado más de {n} minutos, el tiempo límite: vuelve a pedirlo, con un trozo más corto, o aumenta tiempo_limite en el llm.toml."; n = round(Int, modelo.tiempo_limite / 60)) * " (" * first(msg, 200) * ")")
            Dict{String, Any}("estado" => "error", "error" => msg)
        end
        lock(CERROJO) do
            haskey(TRABAJOS, id) && merge!(TRABAJOS[id], r)
        end
    end
    return objeto("id" => id, "modelo" => modelo.modelo)
end

"Cómo va una pregunta: {estado, segundos, fuentes, y respuesta y avisos, o error}."
function estado(id)
    e = lock(CERROJO) do
        get(TRABAJOS, id, nothing)
    end
    e === nothing && error(ta("Esa pregunta ya no existe (¿se ha reiniciado el panel?)."))
    r = Dict{String, Any}(k => v for (k, v) in e if k != "inicio")
    e["estado"] == "pensando" && (r["segundos"] = round(Int, time() - e["inicio"]))
    return r
end

"Olvida una pregunta (la respuesta, si llega, ya no se usa)."
cancelar!(id) = (lock(CERROJO) do; delete!(TRABAJOS, id); end; objeto("ok" => true))

end # module
