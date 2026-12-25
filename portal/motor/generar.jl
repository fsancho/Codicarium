#=
portal/motor/generar.jl — EL MOTOR DE LAS BIBLIOTECAS DE CÓDICES (PLAN.md §9; antes, «el portal», §3, fase 4): hace la
web estática de una biblioteca. Es de este repositorio, no del sistema: no viaja a los códices. Lo usa la biblioteca
de este repositorio (portal/, la de codicarium.eu) y cada biblioteca que se cree con nueva_biblioteca.jl: su acción de
GitHub se trae este repositorio y lo ejecuta sobre su carpeta, así que las mejoras del motor le llegan solas.

    julia --project=Julia/Servidor portal/motor/generar.jl                    (la biblioteca portal/)
    julia --project=Julia/Servidor portal/motor/generar.jl <carpeta>          (otra biblioteca)
    julia --project=Julia/Servidor portal/motor/generar.jl [<carpeta>] --lista=otra.toml   (otra lista, para probar)
    julia --project=Julia/Servidor portal/motor/generar.jl [<carpeta>] --itinerarios       (solo comprobar los itinerarios)

Lee de la carpeta de la biblioteca: biblioteca.toml (título, descripción, web, repositorio, cabecera; sin título, web ni
repositorio, los del sistema: [portal] de sistema.toml), libros.toml (los códices), paginas.toml (las pestañas; si no
lo tiene, las del motor, portal/motor/paginas.toml), portada.toml (los textos y los grupos de la portada; opcional),
pruebalo.toml (lo que se puede tocar en ella; si no, el del motor), paginas/ (sus páginas; las que no estén, del motor), plantilla.html
(si no, la del motor), estilo.css (opcional) y conceptos_comunes.json. Escribe <carpeta>/web/ (no va a git: se rehace
entera), que es lo que se publica:
  · una página por PESTAÑA: el MARCO común (plantilla.html: cabecera, pestañas, estilo, pie) con el CONTENIDO de cada
    una. Los dos se editan a mano; aquí solo se rellenan sus huecos ({{…}}, explicados en la cabecera de plantilla.html);
  · y, si la biblioteca tiene VARIOS IDIOMAS (biblioteca.toml, idiomas = ["es", "en"]), las mismas pestañas en cada uno:
    el primero en web/, los demás en web/<código>/, cada página con un enlace a su versión en los otros. Los textos del
    motor ({{t:…}} en las páginas, T("…") aquí y en portada.jl), con su catálogo, portal/motor/idiomas/<código>.toml; los de la
    biblioteca, en [biblioteca.<código>], en portada.toml y en las variantes paginas/<nombre>.<código>.html;
  · la PORTADA (portada.jl): portada.json y definiciones.json (el campo de conceptos y los capítulos de cada códice),
    portada.js, formulas.js (las fórmulas de los conceptos) y las figuras de la colección «Pruébalo» (pruebalo.jl), y las hojas de estilo de recursos/;
  · los ITINERARIOS entre códices (itinerarios.jl): la pestaña Itinera y una página por cada itinerarios/<id>.toml de la
    biblioteca, comprobados con los mapas; sin ninguno, la pestaña no sale;
  · libros.json (qué libros hay: el panel de cada libro lo mira para saber si ya está), biblioteca.json (su título, su
    web y su repositorio, donde se pide entrar: el panel de cada libro lo lee para rellenar la solicitud), la imagen
    de la cabecera y las carpetas que diga `copiar` de biblioteca.toml (las capturas de pantalla de la nuestra);
  · conceptos.json, el ÍNDICE DE CONCEPTOS de todos los libros de la biblioteca: los de sus mapas (nombre, alias,
    capítulo, dirección de su sección y el principio de su descripción) y los ENLACES entre libros que el bibliotecario
    ha decidido en conceptos_comunes.json («mismo» y «relacionado»; página «Conceptos comunes» del Scriptorium). Lo
    usan la pestaña Index rerum (buscar un concepto en todos los códices) y cada códice, que se trae los suyos con la
    tarea «Traer los enlaces a otros códices» (herramientas/mapa/otros_codices.jl) para enseñarlos en su mapa.

De dónde salen las fichas: cada libro publica su libro.json (lo escribe actualizar_cursos.jl: título, autor,
descripción, licencias, idioma, web, [portal] de su libro.toml, sus cifras y sus recursos) junto con su web; de ahí se
leen también sus cursos (el registro Cursos/cursos.json). La lista libros.toml dice dónde está cada ficha: `ficha` (su
dirección en internet) o `carpeta` (un libro en este ordenador, para probar). Así la biblioteca no recibe ni guarda
nada de nadie: entrar en ella es estar en la lista, y la ficha se pone al día sola cada vez que el libro se publica. Un
libro que no se puede leer se salta, y se dice. El nombre del sistema se lee de sistema.toml.
=#
import Pkg
const RAIZ = normpath(joinpath(@__DIR__, "..", ".."))
Pkg.activate(joinpath(RAIZ, "Julia", "Servidor"); io = devnull)
using HTTP, JSON, TOML, Dates

const MOTOR = @__DIR__
include(joinpath(@__DIR__, "pruebalo.jl"))                  # (la colección «Pruébalo» de la portada)
const NUESTRA = normpath(joinpath(@__DIR__, ".."))          # (portal/: la biblioteca de este repositorio)
esc(s) = replace(string(s), "&" => "&amp;", "<" => "&lt;", ">" => "&gt;", "\"" => "&quot;")
nombre_sistema() = get(get(TOML.parsefile(joinpath(RAIZ, "sistema.toml")), "sistema", Dict()), "nombre", "el sistema de códices")
portal_sistema() = get(TOML.parsefile(joinpath(RAIZ, "sistema.toml")), "portal", Dict())
# (el repositorio del sistema, donde se descarga la aplicación: [portal] de sistema.toml)
repositorio() = rstrip(string(get(portal_sistema(), "repositorio", "")), '/')

"""
    datos_biblioteca(carpeta) -> Dict

[biblioteca] de su biblioteca.toml, con lo que falte puesto: el título, la web y el repositorio de la biblioteca del
sistema ([portal] de sistema.toml) si no los dice, y `del_sistema` (si es la biblioteca del sistema: su repositorio es
el del sistema).
"""
function datos_biblioteca(carpeta)
    f = joinpath(carpeta, "biblioteca.toml")
    b = Dict{String, Any}(isfile(f) ? get(TOML.parsefile(f), "biblioteca", Dict()) : Dict())
    p = portal_sistema()
    get!(b, "titulo", nombre_sistema())
    get!(b, "web", string(get(p, "web", "")))
    get!(b, "repositorio", repositorio())
    b["repositorio"] = rstrip(string(b["repositorio"]), '/')
    w = string(b["web"]); b["web"] = isempty(w) || endswith(w, "/") ? w : w * "/"
    b["del_sistema"] = !isempty(b["repositorio"]) && lowercase(b["repositorio"]) == lowercase(repositorio())
    return b
end

"Un fichero de la biblioteca o, si no lo tiene, el del motor."
de_la_biblioteca(carpeta, partes...) = (f = joinpath(carpeta, partes...); isfile(f) ? f : joinpath(MOTOR, partes...))

# ── Los IDIOMAS de la biblioteca (diseno/PLAN_IDIOMAS.md, fase 4) ──────────────────────────────────────────────────
# Una biblioteca se publica en uno o varios idiomas: `idiomas = ["es", "en"]` en biblioteca.toml (o solo `idioma`). El
# primero va en la raíz de la web; cada uno de los demás, en su carpeta (web/en/), con las mismas pestañas y un enlace
# en cada página a su versión en los otros. Los textos del MOTOR (las pestañas comunes, las tarjetas, el pie) están en
# español, marcados en las páginas con {{t:…}} (o {{tjs:…}} dentro de JavaScript: el texto entre comillas, como JSON;
# un hueco dentro, con llaves sencillas: {n_conceptos}); su traducción, en portal/motor/idiomas/<código>.toml («texto
# en español» = "traducción"), y la biblioteca puede añadir o cambiar traducciones con su idiomas/<código>.toml. Una
# página PROPIA de la biblioteca en otro idioma es su variante, paginas/<nombre>.<código>.html (si no la tiene, la de
# siempre); sus datos de biblioteca.toml en otro idioma, en [biblioteca.<código>] (titulo, descripcion, cabecera_alt);
# y en paginas.toml, cada pestaña con `<código> = {pestana = "…", titulo = "…"}`. Lo que falte por traducir se dice.
const NOMBRES_IDIOMA = Dict("es" => "Español", "en" => "English", "fr" => "Français", "pt" => "Português",
                            "it" => "Italiano", "de" => "Deutsch", "ca" => "Català")
const CATALOGOS = Dict{Tuple{String, String}, Dict{String, String}}()
const FALTAN = Dict{String, Set{String}}()
normalizar(s) = strip(replace(string(s), r"\s+" => " "))

"Los idiomas de la biblioteca (el principal, el primero)."
idiomas_de(b) = (l = [string(x) for x in get(b, "idiomas", Any[])]; isempty(l) ? [string(get(b, "idioma", "es"))] : l)

function catalogo(carpeta, idioma)
    get!(CATALOGOS, (carpeta, idioma)) do
        c = Dict{String, String}()
        for f in (joinpath(MOTOR, "idiomas", "$idioma.toml"), joinpath(carpeta, "idiomas", "$idioma.toml"))
            isfile(f) && for (k, v) in TOML.parsefile(f); c[normalizar(k)] = string(v); end
        end
        c
    end
end

"Un texto del motor (en español) en `idioma`; si no está en el catálogo, tal cual (y se apunta, para decirlo)."
function traducir(carpeta, idioma, s)
    idioma == "es" && return string(s)
    v = get(catalogo(carpeta, idioma), normalizar(s), nothing)
    v === nothing || return v
    push!(get!(FALTAN, idioma, Set{String}()), normalizar(s))
    return string(s)
end

"Los textos marcados de una página ({{t:…}}, {{tjs:…}}), en su idioma; en los {{t:…}}, sus huecos de llaves sencillas, ya dobles."
function con_textos(t, T)
    replace(t, r"\{\{(tjs|t):(.*?)\}\}(?!\})"s => function (m)
        k = match(r"\{\{(tjs|t):(.*?)\}\}(?!\})"s, m)
        # (en JavaScript, los huecos de llaves sencillas los rellena la página: fmt(texto, {n: …}))
        k[1] == "tjs" ? JSON.json(T(k[2])) : replace(T(k[2]), r"(?<![\$\{])\{(\w+)\}(?!\})" => s"{{\1}}")
    end)
end

"Un JSON de internet, o nothing."
function leer_url(url)
    try
        r = HTTP.get(url; readtimeout = 20, retry = false, status_exception = false)
        r.status == 200 ? JSON.parse(String(r.body)) : nothing
    catch
        nothing
    end
end

"La ficha de un libro de la lista: (ficha, base para sus rutas relativas, carpeta local o nothing), o un error."
function leer_ficha(e)
    if haskey(e, "carpeta")
        c = String(e["carpeta"])
        f = joinpath(c, "libro.json")
        isfile(f) || error("no hay libro.json en $c (se genera con «Actualizar los cursos y el manifiesto del libro»)")
        return JSON.parsefile(f), nothing, c
    elseif haskey(e, "ficha")
        url = String(e["ficha"])
        startswith(url, "https://") || error("la ficha tiene que ser una dirección https: $url")
        f = leer_url(url)
        f === nothing && error("no se puede leer $url")
        return f, url[1:findlast('/', url)], nothing
    end
    error("cada libro necesita `ficha` (dirección de su libro.json) o `carpeta`")
end

"Los cursos del libro (su registro, Cursos/cursos.json, según sus recursos): una lista, quizá vacía."
function cursos_de(f, base, carpeta)
    rel = string(get(get(f, "recursos", Dict()), "cursos", ""))
    (isempty(rel) || occursin("..", rel)) && return Any[]
    reg = carpeta !== nothing ? (isfile(joinpath(carpeta, rel)) ? JSON.parsefile(joinpath(carpeta, rel)) : nothing) :
          base !== nothing ? leer_url(base * rel) : nothing
    reg === nothing ? Any[] : collect(get(reg, "cursos", Any[]))
end

cifra(n, uno, varios, T = identity) = n == 1 ? "1 " * T(uno) : "$n " * T(varios)

"Las áreas de una ficha (una lista; las fichas de antes traen un texto solo, que vale por una)."
function areas_de(f)
    a = get(get(f, "portal", Dict()), "area", String[])
    lista = a isa AbstractVector ? [strip(string(x)) for x in a] : [strip(string(a))]
    return String.(filter(!isempty, lista))
end

# ── El índice de conceptos de todos los libros (conceptos.json) ─────────────────────────────────────────────────────
"El mapa de conceptos de un libro (de su carpeta o de su web, según su ficha), o nothing."
function mapa_de(f, base, carpeta)
    rel = string(get(get(f, "recursos", Dict()), "mapa_conceptos", ""))
    (isempty(rel) || occursin("..", rel)) && return nothing
    carpeta !== nothing && return isfile(joinpath(carpeta, rel)) ? JSON.parsefile(joinpath(carpeta, rel)) : nothing
    base === nothing ? nothing : leer_url(base * rel)
end

"""
    indice_conceptos(mapas, registro) -> Dict

Todos los conceptos de los libros (`l`: el libro, por su posición en `libros`; `n` nombre, `a` alias, `c` capítulo, `u`
dirección de la sección donde se explica, `d` el principio de su descripción, `t` los que llevan fórmulas (`n`, `a`, `c`, `d`),
en texto corriente, `r` sus requisitos en su mapa —«~id», los
recomendables—, `g` su grupo: los conceptos unidos por «mismo» comparten grupo) y los enlaces decididos entre libros (`tipo`, y sus dos extremos `[libro, id]`).
"""
function indice_conceptos(mapas, reg)
    libros = [Dict("titulo" => t, "web" => w) for (t, w, _) in mapas]
    posicion = Dict(t => i - 1 for (i, (t, _, _)) in enumerate(mapas))
    conceptos = Any[]
    donde = Dict{Tuple{Int, String}, Int}()            # (libro, id) → posición en conceptos
    for (i, (t, w, m)) in enumerate(mapas)
        web = isempty(w) || endswith(w, "/") ? w : w * "/"
        base = string(get(get(m, "curso", Dict()), "base", "../Temas/"))
        # (la base es relativa a Mapa/: «../Temas/» → <web>Temas/)
        raiz = startswith(base, "../") ? web * base[4:end] : web * "Mapa/" * base
        unidades = Dict(u["id"] => u for u in get(m, "unidades", Any[]))
        for c in get(m, "conceptos", Any[])
            u = get(unidades, get(c, "unidad", ""), Dict())
            d = something(get(c, "definido_en", nothing), Dict())
            pagina = string(get(u, "pagina", ""))
            ancla = string(something(get(d, "ancla", nothing), ""))
            url = isempty(web) || isempty(pagina) ? "" : raiz * pagina * (isempty(ancla) ? "" : "#" * ancla)
            push!(conceptos, Dict{String, Any}("l" => i - 1, "id" => c["id"], "n" => c["nombre"], "a" => something(get(c, "alias", nothing), Any[]),
                                               "c" => string(get(u, "titulo", "")), "u" => url, "d" => hasta_palabra(something(get(c, "descripcion", nothing), ""), 150),
                                               # (sus requisitos en su mapa: «id» si es necesario, «~id» si es recomendable)
                                               "r" => [(get(q, "fuerza", "necesario") == "recomendable" ? "~" : "") * string(q["id"])
                                                       for q in something(get(c, "requisitos", nothing), Any[])]))
            llanos = en_llano(conceptos[end]); isempty(llanos) || (conceptos[end]["t"] = llanos)
            donde[(i - 1, c["id"])] = length(conceptos)
        end
    end
    # los enlaces decididos, entre conceptos que siguen en los mapas publicados
    enlaces = Any[]
    padre = collect(1:length(conceptos))                # (los grupos de «mismo»: unión y búsqueda)
    raiz_de(x) = padre[x] == x ? x : (padre[x] = raiz_de(padre[x]))
    for p in (isfile(reg) ? get(JSON.parsefile(reg), "coincidencias", Any[]) : Any[])
        tipo = string(get(p, "decision", ""))
        tipo in ("mismo", "relacionado") || continue
        la, lb = get(posicion, p["a"]["libro"], nothing), get(posicion, p["b"]["libro"], nothing)
        (la === nothing || lb === nothing) && continue
        ia, ib = get(donde, (la, p["a"]["id"]), nothing), get(donde, (lb, p["b"]["id"]), nothing)
        (ia === nothing || ib === nothing) && continue
        push!(enlaces, Dict("tipo" => tipo, "a" => [la, p["a"]["id"]], "b" => [lb, p["b"]["id"]]))
        tipo == "mismo" && (padre[raiz_de(ia)] = raiz_de(ib))
    end
    tamano = Dict{Int, Int}()
    for k in eachindex(conceptos); tamano[raiz_de(k)] = get(tamano, raiz_de(k), 0) + 1; end
    for (k, c) in enumerate(conceptos)
        tamano[raiz_de(k)] > 1 && (c["g"] = raiz_de(k) - 1)
    end
    return Dict("generado" => string(today()), "libros" => libros, "conceptos" => conceptos, "enlaces" => enlaces)
end

"La tabla de cuántos conceptos comparten los libros (los «mismo» y, entre paréntesis, los «relacionados»)."
function matriz_conceptos(indice, T = identity)
    libros = indice["libros"]
    length(libros) < 2 && return ""
    n = length(libros)
    mismo, rel = zeros(Int, n, n), zeros(Int, n, n)
    for e in indice["enlaces"]
        a, b = e["a"][1] + 1, e["b"][1] + 1
        m = e["tipo"] == "mismo" ? mismo : rel
        m[a, b] += 1; a != b && (m[b, a] += 1)
    end
    celda(i, j) = i == j ? "<td class=\"diag\"></td>" :
        mismo[i, j] + rel[i, j] == 0 ? "<td class=\"cero\">·</td>" :
        "<td data-par=\"$(i - 1),$(j - 1)\" title=\"$(esc(T("Ver sus puentes en el mapa")))\"><b>$(mismo[i, j])</b>$(rel[i, j] > 0 ? " <span class=\"nota\">(+$(rel[i, j]))</span>" : "")</td>"
    corto(t) = esc(first(split(string(t), r"[.:]"), 1)[1])
    return "<table class=\"matriz\"><tr><th></th>" * join(["<th>$(corto(l["titulo"]))</th>" for l in libros], "") * "</tr>" *
           join(["<tr><th>$(corto(libros[i]["titulo"]))</th>" * join([celda(i, j) for j in 1:n], "") * "</tr>" for i in 1:n], "") *
           "</table>"
end

include(joinpath(@__DIR__, "portada.jl"))                   # (el campo de conceptos, el estante y los textos de la portada)
include(joinpath(@__DIR__, "itinerarios.jl"))               # (los itinerarios entre códices: la pestaña Itinera)

# (sin los comentarios de instrucciones —los que empiezan por «portal/», «paginas/» o «plantilla»—: no son para la web)
sin_instrucciones(t) = replace(t, r"<!--\s*(?:portal/|paginas/|plantilla).*?-->\s*"s => "")
# (los guiones, sin su comentario inicial)
sin_cabecera(t) = replace(t, r"^(?://[^\n]*\n)+" => "")
rellenar(t, huecos) = replace(t, r"\{\{(\w+)\}\}" => m -> get(huecos, m[3:end-2], m))

"""
    cabecera(b, carpeta, salida) -> String

La cabecera de las páginas: la imagen de biblioteca.toml (`cabecera`, con `cabecera_alt` y `cabecera_tamano`),
copiada a la web, o, si no tiene, el título de la biblioteca.
"""
function cabecera(b, carpeta, salida; raiz = "", textos = b)
    titulo = string(get(textos, "titulo", b["titulo"]))
    img = string(get(b, "cabecera", ""))
    f = isempty(img) || occursin("..", img) ? "" : joinpath(carpeta, img)
    if isempty(f) || !isfile(f)
        return "  <p class=\"titulo-sitio\">$(esc(titulo))</p>"
    end
    destino = "cabecera" * lowercase(splitext(f)[2])
    cp(f, joinpath(salida, destino); force = true)
    t = get(b, "cabecera_tamano", Any[])
    tam = length(t) == 2 ? " width=\"$(Int(t[1]))\" height=\"$(Int(t[2]))\"" : ""
    alt = string(get(textos, "cabecera_alt", get(b, "cabecera_alt", titulo)))
    return "  <img class=\"cabecera\" src=\"$raiz$destino\"$tam\n       alt=\"$(esc(alt))\">"
end

"El pie: la biblioteca y su repositorio, el sistema con el que está hecha, la fecha y cuántos libros tiene."
function pie(b, T = identity)
    b["del_sistema"] && return "{{sistema}} · <a href=\"{{repositorio}}\">$(T("código abierto en GitHub"))</a> · $(T("portal generado el")) {{fecha}} · {{n_libros}}"
    repo = isempty(b["repositorio"]) ? "" : " · <a href=\"{{repositorio_biblioteca}}\">$(T("su repositorio"))</a>"
    return "{{biblioteca}}$repo · $(T("hecha con")) <a href=\"{{repositorio}}\">{{sistema}}</a> · $(T("generada el")) {{fecha}} · {{n_libros}}"
end

"""
    generar(carpeta = portal/; lista = <carpeta>/libros.toml, io = stdout) -> Int

Hace la web de la biblioteca de `carpeta` en `<carpeta>/web/`. Devuelve cuántos libros tiene. Con `solo_itinerarios`, no
hace nada más que comprobarlos y decir sus paradas (para escribirlos).
"""
function generar(carpeta = NUESTRA; lista = joinpath(carpeta, "libros.toml"), io = stdout, solo_itinerarios = false)
    carpeta = normpath(abspath(carpeta))
    b = datos_biblioteca(carpeta)
    SALIDA = joinpath(carpeta, "web")
    entradas = isfile(lista) ? get(TOML.parsefile(lista), "libro", Any[]) : Any[]
    # (lo de cada códice, de internet, todos a la vez)
    de_cada_uno = asyncmap(entradas) do e
        try
            f, base, en_carpeta = leer_ficha(e)
            # (`conceptos = false` en su [[libro]]: sus conceptos no van al índice, p. ej. los de un tutorial, que son del
            #  sistema y no del saber de su autor)
            (f, base, en_carpeta, cursos_de(f, base, en_carpeta), get(e, "conceptos", true) === false ? nothing : mapa_de(f, base, en_carpeta))
        catch err
            err
        end
    end
    solo_itinerarios && return decir_itinerarios(io, carpeta, de_cada_uno)
    isdir(SALIDA) && rm(SALIDA; recursive = true)
    mkpath(joinpath(SALIDA, "portadas"))
    # (el grafo de Index rerum y las carpetas que la biblioteca quiere tal cual: en la raíz, para todos los idiomas)
    cp(joinpath(RAIZ, "md", "cytoscape.min.js"), joinpath(SALIDA, "cytoscape.min.js"))
    for c in get(b, "copiar", Any[])
        c = string(c)
        (occursin("..", c) || !isdir(joinpath(carpeta, c))) && continue
        cp(joinpath(carpeta, c), joinpath(SALIDA, c))
    end
    hay_estilo = isfile(joinpath(carpeta, "estilo.css"))
    hay_estilo && cp(joinpath(carpeta, "estilo.css"), joinpath(SALIDA, "estilo.css"))
    leidos = Any[]           # (ficha, portada, cursos) de cada libro: sus tarjetas, en cada idioma
    en_portal = Any[]        # (libros.json: qué libros hay, para que el panel de cada libro sepa si ya está)
    mapas = Any[]            # (título, web, mapa de conceptos) de cada libro: el índice de conceptos
    fuentes = Dict{String, Any}()   # (título → de dónde leer sus secciones: solo las piden los itinerarios)
    for (i, e) in enumerate(entradas)
        if de_cada_uno[i] isa Exception
            println(io, "  ✗ libro $i: ", sprint(showerror, de_cada_uno[i]), " (se salta)")
            continue
        end
        f, base, en_carpeta, cursos, m = de_cada_uno[i]
        # la portada: copiada (libro local) o enlazada (ficha en internet)
        portada = nothing
        pr = string(get(get(f, "portal", Dict()), "portada", ""))
        if !isempty(pr) && !occursin("..", pr)
            if en_carpeta !== nothing && isfile(joinpath(en_carpeta, pr))
                destino = "portadas/libro$i" * lowercase(splitext(pr)[2])
                cp(joinpath(en_carpeta, pr), joinpath(SALIDA, destino))
                portada = destino
            elseif base !== nothing
                portada = base * pr
            end
        end
        push!(leidos, (f, portada, cursos))
        haskey(e, "ficha") && push!(en_portal, Dict("ficha" => String(e["ficha"]), "titulo" => string(get(f, "titulo", "")),
                                                    "autor" => string(get(f, "autor", "")), "web" => string(get(f, "web", ""))))
        m === nothing || push!(mapas, (string(get(f, "titulo", "")), string(get(f, "web", "")), m))
        fuentes[string(get(f, "titulo", ""))] = (f, base, en_carpeta)
        println(io, "  ✓ ", get(f, "titulo", "?"))
    end
    n = length(leidos)
    indice = indice_conceptos(mapas, joinpath(carpeta, "conceptos_comunes.json"))
    texto_indice = JSON.json(indice)
    write(joinpath(SALIDA, "conceptos.json"), texto_indice)
    # (lo del campo de la portada: lo que hace falta para dibujarlo y buscar y, aparte, las definiciones)
    del_campo = campo(indice, mapas)
    texto_campo = JSON.json(merge(del_campo.puntos, Dict("partes" => [partes_de(f) for (f, _, _) in leidos])))
    texto_definiciones = JSON.json(del_campo.definiciones)
    write(joinpath(SALIDA, "portada.json"), texto_campo)
    write(joinpath(SALIDA, "definiciones.json"), texto_definiciones)
    recursos = joinpath(MOTOR, "recursos")
    for x in filter(endswith(".css"), readdir(recursos)); cp(joinpath(recursos, x), joinpath(SALIDA, x)); end
    # (la versión de lo que piden las páginas, como la del índice: que una página nueva no use un fichero viejo)
    figuras = unique(string(get(p, "figura", p["id"])) for p in Pruebalo.piezas(carpeta) if get(p, "tipo", "") == "figura")
    figuras = [(x, Pruebalo.figura(carpeta, x)) for x in figuras if Pruebalo.figura(carpeta, x) !== nothing]
    version = string(hash((texto_campo, texto_definiciones, [read(joinpath(recursos, x), String) for x in readdir(recursos)],
                           [read(x, String) for (_, x) in figuras])); base = 16)
    dichos = Set{String}()
    avisar(x) = x in dichos || (push!(dichos, x); println(io, "  ! ", x))
    # (los itinerarios entre códices, comprobados con los mapas)
    rutas = itinerarios(carpeta, indice, fuentes, avisar)
    marco = sin_instrucciones(read(de_la_biblioteca(carpeta, "plantilla.html"), String))
    paginas = TOML.parsefile(de_la_biblioteca(carpeta, "paginas.toml"))["pagina"]
    isempty(rutas) && filter!(p -> p["fichero"] != "itinera.html", paginas)      # (sin itinerarios, sin pestaña)
    idiomas = idiomas_de(b)
    # Cada IDIOMA, su web: el primero en la raíz, los demás en su carpeta (web/en/…), con las mismas pestañas
    for (k, idioma) in enumerate(idiomas)
        T = s -> traducir(carpeta, idioma, s)
        salida = k == 1 ? SALIDA : joinpath(SALIDA, idioma)
        raiz = k == 1 ? "" : "../"
        mkpath(salida)
        textos = merge(b, Dict{String, Any}(string(x) => v for (x, v) in get(b, idioma, Dict()) if !(v isa AbstractDict)))
        con_raiz(p) = p === nothing || occursin("://", p) ? p : raiz * p
        # (la página pide conceptos.json con su versión, conceptos.json?v=…: si el navegador guarda la copia anterior
        #  —GitHub Pages deja guardarla 10 minutos—, una página nueva no se mezcla con un índice viejo)
        comunes = Dict("matriz_conceptos" => matriz_conceptos(indice, T), "n_conceptos" => string(length(indice["conceptos"])),
                       "version_conceptos" => string(hash(texto_indice); base = 16),
                       "sistema" => esc(nombre_sistema()), "repositorio" => esc(repositorio()), "version" => version,
                       "biblioteca" => esc(string(get(textos, "titulo", b["titulo"]))), "web_biblioteca" => esc(b["web"]),
                       "repositorio_biblioteca" => esc(b["repositorio"]), "estilos" => hay_estilo ? "\n<link rel=\"stylesheet\" href=\"$(raiz)estilo.css\">" : "",
                       "raiz" => raiz, "lang" => idioma,
                       "fecha" => Dates.format(today(), idioma == "es" ? "dd-mm-yyyy" : "yyyy-mm-dd"),
                       "n_libros" => cifra(n, "libro", "libros", T))
        # (la descripción, la cabecera y el pie llevan huecos: se rellenan antes)
        merge!(comunes, portada(carpeta, leidos, del_campo, indice, idioma, T, raiz, avisar, version, !isempty(rutas),
                                  something(findfirst(p -> p["fichero"] == "index-rerum.html", paginas), 0) |> k -> k == 0 ? "" : string(paginas[k]["salida"])))
        for h in ("lema", "ademas", "entradilla_codices", "tuyo")
            comunes[h] = rellenar(con_textos(comunes[h], T), comunes)
        end
        comunes["descripcion"] = rellenar(con_textos(string(get(textos, "descripcion", comunes["lema"])), T), comunes)
        comunes["descripcion_llana"] = replace(strip(replace(comunes["descripcion"], r"<a .*?</a>"s => "", r"<[^>]*>" => "", r"\s+" => " ")), "\"" => "&quot;")
        # (los guiones de la portada, con sus textos en el idioma)
        for x in filter(endswith(".js"), readdir(recursos)); write(joinpath(salida, x), con_textos(sin_cabecera(read(joinpath(recursos, x), String)), T)); end
        isempty(figuras) || mkpath(joinpath(salida, "pruebalo"))
        for (x, de) in figuras; write(joinpath(salida, "pruebalo", x * ".js"), con_textos(sin_cabecera(read(de, String)), T)); end
        comunes["pie"] = rellenar(pie(b, T), comunes)
        comunes["cabecera"] = rellenar(cabecera(b, carpeta, SALIDA; raiz, textos), comunes)
        # (el nombre de una pestaña y su título, en el idioma: los de paginas.toml para él, o los de siempre traducidos)
        del_idioma(q, clave, defecto) = (v = get(get(q, idioma, Dict()), clave, nothing); v !== nothing ? string(v) : k == 1 ? defecto : T(defecto))
        nombre_pestana(q) = del_idioma(q, "pestana", q["pestana"])
        que_es(q) = haskey(q, "que") ? del_idioma(q, "que", q["que"]) : ""
        # Las PÁGINAS: el marco (plantilla.html) con el contenido de cada pestaña (paginas/), según paginas.toml
        cortos = Dict(string(get(f, "titulo", "")) => (string(get(f, "titulo", "")), string(get(f, "idioma", ""))) for (f, _, _) in leidos)
        for c in get(isfile(joinpath(carpeta, "portada.toml")) ? TOML.parsefile(joinpath(carpeta, "portada.toml")) : Dict(), "codice", Any[])
            t = string(get(c, "titulo", ""))
            haskey(cortos, t) && (cortos[t] = (string(get(en_idioma(c, idioma), "corto", t)), cortos[t][2]))
        end
        comunes["itinerarios"], de_itinerarios = paginas_itinerarios(rutas, indice, cortos, idioma, T;
            web = isempty(b["web"]) ? "" : b["web"] * (k == 1 ? "" : idioma * "/"), biblioteca = string(get(textos, "titulo", b["titulo"])))
        # (al pie de la lista, dónde proponer uno: el formulario proponer-itinerario.yml del repositorio de la biblioteca)
        comunes["proponer_itinerario"] = isempty(b["repositorio"]) ? "" :
            "<p class=\"proponer\">" * T("¿Se te ocurre otro? Los escribe quien lleva la biblioteca, y cualquiera puede proponerlos:") *
            " <a href=\"$(esc(b["repositorio"]))/issues/new?template=proponer-itinerario.yml\">$(T("proponer un itinerario"))</a> " *
            T("(en GitHub, con una cuenta).") * "</p>"
        # (los datos de cada uno, para la barra que lo acompaña en los códices)
        for p in de_itinerarios; write(joinpath(salida, replace(p["salida"], r"html$" => "json")), JSON.json(p["datos"])); end
        # (y la de cada itinerario, dentro de la pestaña `de`, con su contenido ya hecho)
        for p in vcat(paginas, any(p -> p["fichero"] == "itinera.html", paginas) ? de_itinerarios : Any[])
            pestanas = join(["<a href=\"$(esc(q["salida"]))\"$(q["salida"] == get(p, "de", p["salida"]) ? " aria-current=\"page\"" : "")><b>$(esc(nombre_pestana(q)))</b>$(isempty(que_es(q)) ? "" : "<span>$(esc(que_es(q)))</span>")</a>" for q in paginas], "\n   ")
            # (el enlace a esta misma página en los otros idiomas)
            otros = join(["<a class=\"idioma\" href=\"$(raiz)$(j == 1 ? "" : o * "/")$(esc(p["salida"]))\" hreflang=\"$o\" lang=\"$o\">$(esc(get(NOMBRES_IDIOMA, o, uppercase(o))))</a>"
                          for (j, o) in enumerate(idiomas) if o != idioma], "")
            if haskey(p, "contenido")
                contenido, titulo_p = rellenar(p["contenido"], comunes), p["titulo"]
            else
                base_p, ext = splitext(p["fichero"])
                variante = joinpath(carpeta, "paginas", "$base_p.$idioma$ext")
                fuente = k > 1 && isfile(variante) ? variante : de_la_biblioteca(carpeta, "paginas", p["fichero"])
                k > 1 && fuente != variante && !occursin(r"\{\{tj?s?:", read(fuente, String)) &&
                    println(io, "  ! $(p["fichero"]): sin versión en «$idioma» ($(basename(variante))): sale la de siempre")
                contenido = rellenar(con_textos(sin_instrucciones(read(fuente, String)), T), comunes)
                titulo_p = del_idioma(p, "titulo", string(get(p, "titulo", p["pestana"])))
            end
            huecos = merge(comunes, Dict("contenido" => contenido, "pestanas" => pestanas, "idiomas" => otros, "titulo_pagina" => esc(titulo_p),
                                         "descripcion_llana" => haskey(p, "descripcion") ? esc(p["descripcion"]) : comunes["descripcion_llana"],
                                         "clase" => occursin("id=\"entrada\"", contenido) ? "completa" : "ancho"))
            html = rellenar(con_textos(marco, T), huecos)
            sobran = unique(m.match for m in eachmatch(r"\{\{\w+\}\}", html))
            isempty(sobran) || println(io, "  ! $(get(p, "fichero", p["salida"])): huecos que no conoce generar.jl (se quedan tal cual): ", join(sobran, ", "))
            write(joinpath(salida, p["salida"]), html)
            # (las direcciones que tuvo antes llevan a ella, con su ancla)
            for x in get(p, "antes", Any[])
                occursin(r"^[\w-]+\.html$", x) || continue
                write(joinpath(salida, x), """<!doctype html><html lang="$idioma"><meta charset="utf-8"><title>$(esc(titulo_p))</title><link rel="canonical" href="$(esc(p["salida"]))">
                <script>location.replace('$(esc(p["salida"]))' + location.search + location.hash)</script><meta http-equiv="refresh" content="0; url=$(esc(p["salida"]))"><a href="$(esc(p["salida"]))">$(esc(nombre_pestana(p)))</a></html>""")
            end
        end
    end
    write(joinpath(SALIDA, "libros.json"), JSON.json(Dict("generado" => string(today()), "libros" => en_portal), 1))
    # (biblioteca.json: quién es, para el panel de cada códice —dónde pedir entrar— y para quien la enlace)
    write(joinpath(SALIDA, "biblioteca.json"), JSON.json(Dict(
        "titulo" => string(b["titulo"]), "web" => b["web"], "repositorio" => b["repositorio"],
        "solicitud" => isempty(b["repositorio"]) ? "" : b["repositorio"] * "/issues/new?template=anadir-libro.yml",
        "idioma" => idiomas[1], "idiomas" => idiomas, "libros" => n, "generado" => string(today()),
        "sistema" => Dict("nombre" => nombre_sistema(), "repositorio" => repositorio())), 1))
    touch(joinpath(SALIDA, ".nojekyll"))       # (GitHub Pages: servir tal cual, sin Jekyll)
    for (idioma, faltan) in FALTAN
        isempty(faltan) && continue
        println(io, "  ! textos del motor sin traducir al «$idioma» (portal/motor/idiomas/$idioma.toml): ", length(faltan))
        foreach(x -> println(io, "      ", x), sort(collect(faltan)))
    end
    println(io, "\n$(b["titulo"]): $n libro(s), $(length(paginas)) páginas en $(join(idiomas, ", ")), en $SALIDA")
    return n
end

if abspath(PROGRAM_FILE) == (@__FILE__)
    otra = filter(a -> startswith(a, "--lista="), ARGS)
    solo_itinerarios = "--itinerarios" in ARGS
    carpetas = filter(a -> !startswith(a, "--"), ARGS)
    # (antes se le daba solo la lista, «generar.jl otra.toml»: se sigue entendiendo)
    if length(carpetas) == 1 && endswith(carpetas[1], ".toml")
        generar(; lista = carpetas[1])
    else
        c = isempty(carpetas) ? NUESTRA : carpetas[1]
        isempty(otra) ? generar(c; solo_itinerarios) : generar(c; lista = otra[1][9:end], solo_itinerarios)
    end
end
