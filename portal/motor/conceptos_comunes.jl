#=
portal/motor/conceptos_comunes.jl — LOS CONCEPTOS QUE COMPARTEN LOS CÓDICES de una biblioteca: el primer paso del
mapa de conceptos entre libros (PLAN.md §3 y §9). Es el MOTOR de la página «Conceptos comunes» del Scriptorium
(biblioteca/conceptos.html), que es donde se usa; también se puede usar desde la terminal:

    julia --project=Julia/Servidor portal/motor/conceptos_comunes.jl [--biblioteca=<carpeta>]             (vuelve a buscar)
    julia --project=Julia/Servidor portal/motor/conceptos_comunes.jl [--biblioteca=<carpeta>] lista.toml  (añade y busca)

(en lista.toml, `[[libro]]` con `carpeta = "…"` o `ficha = "https://…/libro.json"`, como en libros.toml; sin
--biblioteca, la de este repositorio, portal/). Para enlazar conceptos que NO se llaman igual, `[[pareja]]` en la misma
lista, con `a` y `b` (`["<título del códice>", "<id del concepto>"]`), `decision` y `por_que`.

Cómo funciona. Cada biblioteca tiene su registro, <carpeta>/conceptos_comunes.json (en su repositorio, PÚBLICO: solo
nombres, descripciones y anclas de los conceptos, que ya están en la web de cada libro); `usar!(carpeta)` elige la
biblioteca con la que se trabaja. El registro guarda:
  · `libros`: los códices incluidos en el mapa común (título, web, cuántos conceptos y la HUELLA de su mapa, para saber
    si ha cambiado desde la última búsqueda);
  · `coincidencias`: las parejas de conceptos de libros distintos cuyo NOMBRE o algún ALIAS coinciden, sin tildes,
    mayúsculas ni signos («Unificación» = «unificacion»), con las formas por las que coinciden y, de cada concepto, su
    nombre, capítulo, descripción y dónde está (página y ancla). Cada pareja lleva su REVISIÓN:
      - `propuesta` (con `propuesta_de` y `por_que`): lo que propone Claude, un modelo de lenguaje o una regla;
      - `decision`: lo que decide el autor. «mismo» (el mismo concepto en los dos libros), «relacionado» (conceptos
        distintos que conviene enlazar) o «no» (coincidencia falsa).
    Una pareja puesta A MANO (`a_mano`: sus nombres no coinciden) se conserva al volver a buscar mientras existan sus dos
    conceptos, y sus datos se ponen al día. La revisión se conserva al volver a buscar. Una pareja revisada que ya no sale (cambió un nombre) se guarda, con
    `ya_no`, para que el autor la vea y la quite;
  · `genericos`: las formas (alias normalizados) que el autor ha marcado como GENÉRICAS («modelo», «red»…). Una pareja
    sin decidir que solo coincide por formas genéricas recibe la propuesta «no» por regla, salvo si la forma es el
    nombre de los dos conceptos (`nombres` de la pareja: «Grafo» y «Grafo»).

Una búsqueda solo LEE los mapas de los libros (Mapa/conceptos.json de su carpeta en este ordenador o, si no está, el
de su web): no cambia ningún mapa. Con la lista revisada se podrán unir los mapas e idear itinerarios que crucen libros.
=#
import Pkg
const RAIZ_PORTAL = normpath(joinpath(@__DIR__, "..", ".."))
Pkg.activate(joinpath(RAIZ_PORTAL, "Julia", "Servidor"); io = devnull)
@isdefined(Comun) || include(joinpath(RAIZ_PORTAL, "herramientas", "comun", "Comun.jl"))

module ConceptosComunes

using ..Comun
using HTTP, JSON, TOML, Unicode, Dates, SHA

# (el cliente de modelos del sistema, dentro de este módulo: sus nombres no salen de aquí)
include(joinpath(@__DIR__, "..", "..", "Julia", "Servidor", "llm", "LLM.jl"))

# (el registro de la biblioteca con la que se trabaja: el de portal/ si no se elige otra con usar!)
const REGISTRO = Ref(normpath(joinpath(@__DIR__, "..", "conceptos_comunes.json")))
"Trabajar con la biblioteca de `carpeta` (su conceptos_comunes.json, que se crea al guardar la primera vez)."
usar!(carpeta) = lock(() -> (REGISTRO[] = joinpath(normpath(abspath(carpeta)), "conceptos_comunes.json")), CERROJO)
const CERROJO = ReentrantLock()            # (la página y la propuesta del modelo escriben el registro a la vez)
const DECISIONES = ("mismo", "relacionado", "no")

normalizar(s) = String(strip(replace(lowercase(Unicode.normalize(string(s); stripmark = true)), r"[^a-z0-9]+" => " ")))

# ── El registro ─────────────────────────────────────────────────────────────────────────────────────────────────────
function leer(registro = REGISTRO[])
    isfile(registro) || return objeto("libros" => Any[], "genericos" => Any[], "coincidencias" => Any[])
    r = leer_json(registro)
    # (la primera versión, del 30-11-2026, guardaba solo los títulos de los libros)
    r["libros"] = [l isa AbstractString ? objeto("titulo" => l, "web" => "") : l for l in get(r, "libros", Any[])]
    haskey(r, "genericos") || (r["genericos"] = Any[])
    return r
end
function guardar(r, registro = REGISTRO[])
    orden = objeto("libros" => r["libros"], "genericos" => sort(unique(String.(r["genericos"]))),
                   "coincidencias" => r["coincidencias"])
    write(registro * ".tmp", json_texto(orden; sangria = 1) * "\n")
    reemplazar_fichero(registro * ".tmp", registro)
end
"Lee el registro, le aplica `f` y lo guarda, sin que otra tarea lo escriba en medio."
function cambiar(f; registro = REGISTRO[])
    lock(CERROJO) do
        r = leer(registro)
        x = f(r)
        guardar(r, registro)
        return x
    end
end

"La clave de una pareja, la misma sea cual sea el orden de sus dos conceptos."
function clave(p)
    a, b = (p["a"]["libro"], p["a"]["id"]), (p["b"]["libro"], p["b"]["id"])
    a > b && ((a, b) = (b, a))
    return join((a..., b...), "|")
end

# ── Los mapas de los libros ─────────────────────────────────────────────────────────────────────────────────────────
"(título, web, mapa) del códice de una carpeta."
function mapa_de_carpeta(carpeta)
    c = configuracion_libro(carpeta)
    f = joinpath(carpeta, "Mapa", "conceptos.json")
    isfile(f) || error("el códice de $carpeta no tiene mapa de conceptos (Mapa/conceptos.json)")
    titulo = strip(replace(string(dato(c, "libro", "titulo", basename(carpeta))), r"<[^>]*>" => " "))
    return String(titulo), String(strip(string(dato(c, "web", "url", "")))), leer_json(f)
end
"(título, web, mapa) de un libro publicado, desde su ficha (https://…/libro.json)."
function mapa_de_ficha(url)
    startswith(url, "https://") || error("la ficha tiene que ser una dirección https: $url")
    pedir(u) = (r = HTTP.get(u; readtimeout = 30, retry = false, status_exception = false);
                r.status == 200 ? JSON.parse(String(r.body)) : error("$u respondió $(r.status)"))
    ficha = pedir(url)
    base = url[1:findlast('/', url)]
    rel = get(get(ficha, "recursos", Dict()), "mapa_conceptos", "Mapa/conceptos.json")
    return String(string(get(ficha, "titulo", url))), String(string(get(ficha, "url", base))), pedir(base * rel)
end

"La huella de lo que cuenta de un mapa para buscar coincidencias (si cambia, hay que volver a buscar)."
huella(mapa) = bytes2hex(sha1(json_texto([[c["id"], c["nombre"], get(c, "alias", Any[]), get(c, "descripcion", ""),
                                           get(c, "definido_en", nothing)] for c in get(mapa, "conceptos", Any[])])))[1:12]

function ficha_concepto(titulo, mapa, c)
    unidades = Dict(u["id"] => u for u in get(mapa, "unidades", Any[]))
    u = get(unidades, get(c, "unidad", ""), Dict())
    d = something(get(c, "definido_en", nothing), Dict())
    return objeto("libro" => titulo, "id" => c["id"], "nombre" => c["nombre"],
                  "capitulo" => get(u, "titulo", ""), "descripcion" => get(c, "descripcion", ""),
                  "pagina" => get(u, "pagina", ""), "ancla" => get(d, "ancla", ""))
end

"La ficha del concepto `id` del códice `titulo` en `fuentes` (`nothing`, si no está)."
function ficha_de(fuentes, titulo, id)
    haskey(fuentes, titulo) || return nothing
    mapa = fuentes[titulo][2]
    i = findfirst(c -> c["id"] == id, get(mapa, "conceptos", Any[]))
    return i === nothing ? nothing : ficha_concepto(titulo, mapa, mapa["conceptos"][i])
end

"""
    emparejar!(r, fuentes, a, b; decision, por_que = "") -> Bool

Pone A MANO la pareja de los conceptos `a` y `b` (cada uno, `(título del códice, id)`), que no hace falta que se llamen
igual. Si la pareja ya estaba, solo se le pone la decisión. Devuelve si es nueva.
"""
function emparejar!(r, fuentes, a, b; decision, por_que = "")
    decision in DECISIONES || error("decisión desconocida: $decision")
    titulos = [l["titulo"] for l in r["libros"]]
    a[1] == b[1] && error("los dos conceptos son del mismo códice: $(a[1])")
    for (t, id) in (a, b)
        t in titulos || error("«$t» no está en el mapa común")
        ficha_de(fuentes, t, id) === nothing && error("«$t» no tiene el concepto $id")
    end
    findfirst(==(a[1]), titulos) > findfirst(==(b[1]), titulos) && ((a, b) = (b, a))
    p = objeto("a" => ficha_de(fuentes, a...), "b" => ficha_de(fuentes, b...), "formas" => String[], "a_mano" => true)
    i = findfirst(q -> clave(q) == clave(p), r["coincidencias"])
    i === nothing ? push!(r["coincidencias"], p) : (p = r["coincidencias"][i])
    isempty(por_que) || (p["por_que"] = por_que)
    p["decision"] = decision
    return i === nothing
end

"""
    buscar!(r, fuentes) -> (nuevas, ya_no)

Vuelve a buscar las coincidencias entre los libros de `fuentes` (título → (web, mapa)): las de todos los libros
incluidos. Conserva la revisión de las que ya estaban y aplica la regla de las formas genéricas.
"""
function buscar!(r, fuentes)
    titulos = [l["titulo"] for l in r["libros"]]
    # índice: forma normalizada → [(libro, concepto)]
    indice = Dict{String, Vector{Tuple{Int, Any, Bool}}}()       # (libro, concepto, ¿es su nombre?)
    for (k, t) in enumerate(titulos)
        haskey(fuentes, t) || continue
        for c in get(fuentes[t][2], "conceptos", Any[])
            vistas = Set{String}()
            for (i, f) in enumerate([c["nombre"]; get(c, "alias", Any[])])
                n = normalizar(f)
                (length(n) < 3 || n in vistas) && continue
                push!(vistas, n)
                push!(get!(indice, n, Tuple{Int, Any, Bool}[]), (k, c, i == 1))
            end
        end
    end
    parejas = Dict{String, Any}()
    for forma in sort(collect(keys(indice))), i in eachindex(indice[forma]), j in i+1:length(indice[forma])
        (k1, c1, n1), (k2, c2, n2) = indice[forma][i], indice[forma][j]
        k1 == k2 && continue
        (k1, c1, k2, c2) = k1 < k2 ? (k1, c1, k2, c2) : (k2, c2, k1, c1)
        p = objeto("a" => ficha_concepto(titulos[k1], fuentes[titulos[k1]][2], c1),
                   "b" => ficha_concepto(titulos[k2], fuentes[titulos[k2]][2], c2), "formas" => String[])
        p = get!(parejas, clave(p), p)
        forma in p["formas"] || push!(p["formas"], forma)
        # (la forma es el NOMBRE de los dos conceptos: la regla de las genéricas no vale para ella)
        n1 && n2 && (haskey(p, "nombres") || (p["nombres"] = String[]); forma in p["nombres"] || push!(p["nombres"], forma))
    end
    antes = Dict(clave(p) => p for p in r["coincidencias"])
    buscados = Set(keys(fuentes))
    nuevas = 0
    for (k, p) in parejas
        viejo = get(antes, k, nothing)
        if viejo === nothing
            nuevas += 1
        else
            for campo in ("propuesta", "propuesta_de", "por_que", "propuesta_previa", "decision", "a_mano")
                haskey(viejo, campo) && (p[campo] = viejo[campo])
            end
        end
    end
    # las revisadas que ya no salen se guardan (con `ya_no` si sus dos libros se han mirado esta vez)
    ya_no = 0
    for (k, p) in antes
        haskey(parejas, k) && continue
        (haskey(p, "decision") || haskey(p, "propuesta")) || continue
        p["a"]["libro"] in titulos && p["b"]["libro"] in titulos || continue
        if get(p, "a_mano", false)          # (sus nombres no coinciden: vale mientras existan los dos conceptos)
            fichas = [ficha_de(fuentes, p[x]["libro"], p[x]["id"]) for x in ("a", "b")]
            for (x, ficha) in zip(("a", "b"), fichas)
                ficha === nothing || (p[x] = ficha)
            end
            delete!(p, "ya_no")
            if any(((x, ficha),) -> ficha === nothing && p[x]["libro"] in buscados, zip(("a", "b"), fichas))
                p["ya_no"] = true; ya_no += 1
            end
        elseif p["a"]["libro"] in buscados && p["b"]["libro"] in buscados
            p["ya_no"] = true; ya_no += 1
        end
        parejas[k] = p
    end
    r["coincidencias"] = sort(collect(values(parejas));
        by = p -> (something(findfirst(==(p["a"]["libro"]), titulos), 0), something(findfirst(==(p["b"]["libro"]), titulos), 0),
                   normalizar(p["a"]["nombre"]), normalizar(p["b"]["nombre"])))
    for l in r["libros"]
        haskey(fuentes, l["titulo"]) || continue
        web, mapa = fuentes[l["titulo"]]
        l["web"] = web
        l["conceptos"] = length(get(mapa, "conceptos", Any[]))
        l["huella"] = huella(mapa)
        l["buscado"] = Dates.format(now(), "yyyy-mm-dd")
    end
    aplicar_genericos!(r)
    return (; nuevas, ya_no)
end

"""
Las parejas sin decidir que solo coinciden por formas genéricas: propuesta «no», por regla. No vale cuando la forma es
el NOMBRE de los dos conceptos (`nombres`): «Grafo» y «Grafo» se proponen como cualquier otra pareja aunque «grafo»
sea genérica, porque lo genérico es encontrarla como alias.
"""
function aplicar_genericos!(r)
    gen = Set(String.(r["genericos"]))
    for p in r["coincidencias"]
        haskey(p, "decision") && continue
        formas = get(p, "formas", Any[])
        if !isempty(formas) && all(in(gen), formas) && isempty(get(p, "nombres", Any[]))
            # (la propuesta que hubiera, de Claude o de un modelo, se guarda aparte: vuelve si se desmarca la forma)
            if haskey(p, "propuesta") && get(p, "propuesta_de", "") != "regla"
                p["propuesta_previa"] = objeto((c => p[c] for c in ("propuesta", "propuesta_de", "por_que") if haskey(p, c))...)
            end
            p["propuesta"] = "no"; p["propuesta_de"] = "regla"
            p["por_que"] = "solo coinciden por " * join(("«$f»" for f in formas), ", ") * ", marcado como genérico"
        elseif get(p, "propuesta_de", "") == "regla"          # (se desmarcó la forma: la propuesta ya no vale)
            for campo in ("propuesta", "propuesta_de", "por_que"); delete!(p, campo); end
            previa = get(p, "propuesta_previa", nothing)
            previa === nothing || (merge!(p, previa); delete!(p, "propuesta_previa"))
        end
    end
end

# ── Lo que hace la página ───────────────────────────────────────────────────────────────────────────────────────────
"Incluye un libro (por su título) y vuelve a buscar con `fuentes`."
function incluir!(r, titulo, fuentes)
    any(l -> l["titulo"] == titulo, r["libros"]) && error("«$titulo» ya está en el mapa común")
    push!(r["libros"], objeto("titulo" => titulo, "web" => fuentes[titulo][1], "anadido" => Dates.format(now(), "yyyy-mm-dd")))
    return buscar!(r, fuentes)
end
"Saca un libro del mapa común, con sus parejas (y su revisión)."
function sacar!(r, titulo)
    filter!(l -> l["titulo"] != titulo, r["libros"])
    filter!(p -> p["a"]["libro"] != titulo && p["b"]["libro"] != titulo, r["coincidencias"])
    return nothing
end
"La decisión del autor sobre unas parejas (`\"\"`: sin decidir; `\"propuesta\"`: la que tienen propuesta)."
function decidir!(r, claves, decision)
    porclave = Dict(clave(p) => p for p in r["coincidencias"])
    n = 0
    for k in claves
        p = get(porclave, k, nothing)
        p === nothing && continue
        d = decision == "propuesta" ? get(p, "propuesta", "") : decision
        if d == ""
            delete!(p, "decision")
        else
            d in DECISIONES || error("decisión desconocida: $d")
            p["decision"] = d
        end
        n += 1
    end
    aplicar_genericos!(r)
    return n
end
"Marca (o desmarca) una forma como genérica."
function generica!(r, forma, si)
    forma = normalizar(forma)
    filter!(!=(forma), r["genericos"])
    si && push!(r["genericos"], forma)
    aplicar_genericos!(r)
    return nothing
end
"Quita las parejas que ya no salen."
quitar_ya_no!(r) = (n = count(p -> get(p, "ya_no", false), r["coincidencias"]);
                    filter!(p -> !get(p, "ya_no", false), r["coincidencias"]); n)

# ── La propuesta de un modelo de lenguaje ───────────────────────────────────────────────────────────────────────────
const INSTRUCCIONES = raw"""
Comparas conceptos de libros universitarios distintos (en español) para construir un mapa de conceptos COMÚN a todos
ellos. Cada pareja que te doy son dos conceptos, de dos libros, que se llaman igual o comparten algún alias. Para cada
una decides:
- «mismo»: es el MISMO concepto en los dos libros (aunque uno lo trate con más detalle o con otro enfoque). Un lector
  que lo ha aprendido en un libro lo reconocería en el otro.
- «relacionado»: son conceptos DISTINTOS, pero uno es parte, caso particular, generalización o aplicación del otro, o
  están tan cerca que conviene enlazarlos (p. ej. «distribución estacionaria» de una cadena de Markov y «medida
  invariante» de un sistema de funciones iteradas).
- «no»: la coincidencia es FALSA: solo comparten una palabra genérica («modelo», «red», «frontera») o un homónimo
  (la misma palabra con otro significado en cada libro).
Fíjate en las DESCRIPCIONES y en el capítulo de cada concepto, no solo en el nombre.

Responde SOLO con una línea por pareja, en el mismo orden, con este formato exacto:
<número> | <mismo, relacionado o no> | <por qué, en una frase breve>
"""

function texto_pareja(i, p)
    f(c) = "«$(c["nombre"])» (libro: $(c["libro"]); capítulo: $(c["capitulo"])): $(c["descripcion"])"
    return "$i. Coinciden por: $(join(get(p, "formas", Any[]), ", "))\n   A: $(f(p["a"]))\n   B: $(f(p["b"]))"
end

function leer_respuesta(texto, n)
    r = Dict{Int, Tuple{String, String}}()
    for l in split(replace(last(separar_pensamiento(texto)), "\r" => ""), '\n')
        m = match(r"^\W*(\d+)\W*\|\s*\**\s*(mismo|relacionado|no)\s*\**\s*\|\s*(.*)$"i, strip(l))
        m === nothing && continue
        i = parse(Int, m.captures[1])
        1 <= i <= n && (r[i] = (lowercase(m.captures[2]), String(strip(m.captures[3]))))
    end
    return r
end

"""
    modelo_de(carpeta; modelo = "") -> (ModeloAPI, nombre)

El modelo de lenguaje configurado en el llm.toml del códice de `carpeta` (o, si no tiene, el personal,
~/.codice/llm.toml), con el modelo `modelo` si se da (si no, el de `[modelos] generar` del códice o el del llm.toml).
"""
function modelo_de(carpeta; modelo = "")
    f = joinpath(carpeta, "llm.toml")
    antes = get(ENV, "CODICE_LLM_CONFIG", nothing)
    try
        isfile(f) ? (ENV["CODICE_LLM_CONFIG"] = f) : delete!(ENV, "CODICE_LLM_CONFIG")
        isempty(modelo) && (modelo = String(string(dato(configuracion_libro(carpeta), "modelos", "generar", ""))))
        m = ModeloAPI(; modelo = isempty(modelo) ? nothing : modelo)
        m = ModeloAPI(m.url, m.clave, m.modelo, m.modelo_embeddings, max(m.tiempo_limite, 600.0))
        return m, m.modelo
    finally
        antes === nothing ? delete!(ENV, "CODICE_LLM_CONFIG") : (ENV["CODICE_LLM_CONFIG"] = antes)
    end
end

"""
    proponer(modelo, nombre; lote = 8, parar = Ref(false), avisar = println) -> Int

Pide al modelo la propuesta de las parejas sin decidir y sin propuesta, de `lote` en `lote`. A prueba de cortes: cada
lote se guarda al terminar; al relanzarlo sigue con las que faltan. Devuelve cuántas ha propuesto.
"""
function proponer(modelo, nombre; lote = 8, parar = Ref(false), avisar = println)
    pendiente(p) = !haskey(p, "decision") && !haskey(p, "propuesta") && !get(p, "ya_no", false)
    reg = REGISTRO[]            # (la biblioteca de ahora: si se elige otra mientras propone, esta sigue con la suya)
    total = lock(() -> count(pendiente, leer(reg)["coincidencias"]), CERROJO)
    hechas = 0
    avisar("$total parejas por proponer, con $nombre")
    while !parar[]
        grupo = lock(() -> [p for p in leer(reg)["coincidencias"] if pendiente(p)], CERROJO)
        isempty(grupo) && break
        grupo = first(grupo, lote)
        texto = join((texto_pareja(i, p) for (i, p) in enumerate(grupo)), "\n\n")
        respuesta = pedir(modelo, texto; sistema = INSTRUCCIONES, temperatura = 0.1)
        r = leer_respuesta(respuesta, length(grupo))
        isempty(r) && error("el modelo no ha respondido con el formato pedido:\n" * first(respuesta, 500))
        claves = Dict(clave(p) => i for (i, p) in enumerate(grupo))
        n = cambiar(; registro = reg) do r_
            n = 0
            for p in r_["coincidencias"]
                i = get(claves, clave(p), 0)
                (i > 0 && haskey(r, i) && pendiente(p)) || continue
                p["propuesta"], p["por_que"] = r[i]
                p["propuesta_de"] = nombre
                n += 1
            end
            n
        end
        n == 0 && error("el modelo no ha propuesto nada para este lote: se para para no repetirlo sin fin")
        hechas += n
        avisar("$hechas de $total propuestas")
    end
    return hechas
end

# ── Desde la terminal ───────────────────────────────────────────────────────────────────────────────────────────────
"Las carpetas de los códices de este ordenador (las del Scriptorium: ~/.libros-vivos/biblioteca.json)."
function carpetas_registradas()
    f = joinpath(homedir(), ".libros-vivos", "biblioteca.json")
    isfile(f) || return String[]
    return [String(l["ruta"]) for l in get(leer_json(f), "libros", Any[]) if isfile(joinpath(String(l["ruta"]), "libro.toml"))]
end

"""
    fuentes_de(r, carpetas) -> (fuentes, errores)

Los mapas de los libros incluidos: de su carpeta en este ordenador (una de `carpetas` con el mismo título) o, si no
está, de su web.
"""
function fuentes_de(r, carpetas)
    locales = Dict{String, Any}()
    for c in carpetas
        try
            t, w, m = mapa_de_carpeta(c)
            locales[t] = (w, m)
        catch
        end
    end
    fuentes, errores = Dict{String, Any}(), String[]
    for l in r["libros"]
        t = l["titulo"]
        if haskey(locales, t)
            fuentes[t] = locales[t]
        elseif !isempty(get(l, "web", ""))
            try
                _, w, m = mapa_de_ficha(rstrip(l["web"], '/') * "/libro.json")
                fuentes[t] = (w, m)
            catch e
                push!(errores, "«$t»: " * sprint(showerror, e))
            end
        else
            push!(errores, "«$t» no está en este ordenador ni tiene web")
        end
    end
    return fuentes, errores
end

function main(args)
    b = filter(a -> startswith(a, "--biblioteca="), args)
    isempty(b) || usar!(b[1][14:end])
    args = filter(a -> !startswith(a, "--"), args)
    lock(CERROJO) do
        r = leer()
        fuentes, errores = fuentes_de(r, carpetas_registradas())
        lista = isempty(args) ? Dict{String, Any}() : TOML.parsefile(args[1])
        if !isempty(lista)
            for e in get(lista, "libro", Any[])
                try
                    t, w, m = haskey(e, "carpeta") ? mapa_de_carpeta(String(e["carpeta"])) : mapa_de_ficha(String(e["ficha"]))
                    fuentes[t] = (w, m)
                    any(l -> l["titulo"] == t, r["libros"]) ||
                        push!(r["libros"], objeto("titulo" => t, "web" => w, "anadido" => Dates.format(now(), "yyyy-mm-dd")))
                catch err
                    push!(errores, sprint(showerror, err))
                end
            end
        end
        # (un libro que no se encontró al principio puede venir en la lista)
        foreach(e -> println("  ✗ ", e, " (se salta)"), filter(e -> !any(t -> startswith(e, "«$t»"), keys(fuentes)), errores))
        for p in get(lista, "pareja", Any[])         # (un error aquí para antes de guardar nada)
            emparejar!(r, fuentes, Tuple(String.(p["a"])), Tuple(String.(p["b"]));
                       decision = String(p["decision"]), por_que = String(get(p, "por_que", "")))
        end
        res = buscar!(r, fuentes)
        guardar(r)
        n = length(r["coincidencias"])
        sin = count(p -> !haskey(p, "decision"), r["coincidencias"])
        println("$n coincidencias entre $(length(r["libros"])) libros ($(res.nuevas) nuevas, $sin sin decidir, ",
                "$(res.ya_no) que ya no salen) → ", REGISTRO[])
    end
end

end # module

abspath(PROGRAM_FILE) == (@__FILE__) && ConceptosComunes.main(ARGS)
