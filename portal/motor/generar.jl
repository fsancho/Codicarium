#=
portal/motor/generar.jl — EL MOTOR DE LAS BIBLIOTECAS DE CÓDICES (PLAN.md §9; antes, «el portal», §3, fase 4): hace la
web estática de una biblioteca. Es de este repositorio, no del sistema: no viaja a los códices. Lo usa la biblioteca
de este repositorio (portal/, la de codicarium.eu) y cada biblioteca que se cree con nueva_biblioteca.jl: su acción de
GitHub se trae este repositorio y lo ejecuta sobre su carpeta, así que las mejoras del motor le llegan solas.

    julia --project=Julia/Servidor portal/motor/generar.jl                    (la biblioteca portal/)
    julia --project=Julia/Servidor portal/motor/generar.jl <carpeta>          (otra biblioteca)
    julia --project=Julia/Servidor portal/motor/generar.jl [<carpeta>] --lista=otra.toml   (otra lista, para probar)

Lee de la carpeta de la biblioteca: biblioteca.toml (título, descripción, web, repositorio, cabecera; sin título, web ni
repositorio, los del sistema: [portal] de sistema.toml), libros.toml (los códices), paginas.toml (las pestañas; si no
lo tiene, las del motor, portal/motor/paginas.toml), paginas/ (sus páginas; las que no estén, del motor), plantilla.html
(si no, la del motor), estilo.css (opcional) y conceptos_comunes.json. Escribe <carpeta>/web/ (no va a git: se rehace
entera), que es lo que se publica:
  · una página por PESTAÑA: el MARCO común (plantilla.html: cabecera, pestañas, estilo, pie) con el CONTENIDO de cada
    una. Los dos se editan a mano; aquí solo se rellenan sus huecos ({{…}}, explicados en la cabecera de plantilla.html);
  · y, si la biblioteca tiene VARIOS IDIOMAS (biblioteca.toml, idiomas = ["es", "en"]), las mismas pestañas en cada uno:
    el primero en web/, los demás en web/<código>/, cada página con un enlace a su versión en los otros. Los textos del
    motor ({{t:…}} en las páginas, T("…") aquí), con su catálogo, portal/motor/idiomas/<código>.toml; los de la
    biblioteca, en [biblioteca.<código>] y en las variantes paginas/<nombre>.<código>.html. Las tarjetas de los libros
    son las mismas en todos (cada códice, en su idioma; la Bibliotheca filtra por idioma si hay más de uno);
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

"La TARJETA de un libro en la Bibliotheca: portada, datos, áreas, accesos a lo que el libro tiene y sus cursos (`T`: sus textos, en el idioma de la página)."
function tarjeta(f, portada, cursos, T = identity)
    c = get(f, "cifras", Dict())
    p = get(f, "portal", Dict())
    r = get(f, "recursos", Dict())
    web = string(get(f, "web", ""))
    !isempty(web) && !endswith(web, "/") && (web *= "/")
    enlace(href, texto; clase = "boton sec") = "<a class=\"$clase\" href=\"$(esc(href))\" target=\"_blank\" rel=\"noopener\">$texto</a>"
    datos = filter(!isempty, [
        haskey(c, "capitulos") ? cifra(c["capitulos"], "capítulo", "capítulos", T) : "",
        get(c, "bloques_ejecutables", 0) > 0 ? cifra(c["bloques_ejecutables"], "bloque ejecutable", "bloques ejecutables", T) : "",
        get(c, "conceptos", 0) > 0 ? cifra(c["conceptos"], "concepto", "conceptos", T) : "",
        get(c, "practicas", 0) > 0 ? cifra(c["practicas"], "práctica", "prácticas", T) : ""])
    # (los accesos: solo lo que el libro tiene, según su ficha)
    accesos = String[]
    if !isempty(web)
        push!(accesos, enlace(web, T("Leer ↗"); clase = "boton"))
        haskey(r, "empieza") && push!(accesos, enlace(web * r["empieza"], T("▶ Empieza aquí")))
        haskey(r, "mapa_conceptos") && push!(accesos, enlace(web * "Mapa/index.html", T("⌘ Mapa de conceptos")))
        haskey(r, "ejercicios") && push!(accesos, enlace(web * r["ejercicios"], T("✎ Ejercicios")))
    end
    lista_cursos = isempty(cursos) || isempty(web) ? "" :
        "<details class=\"cursos\"><summary>$(cifra(length(cursos), "curso lo usa", "cursos lo usan", T))</summary><ul>" *
        join(["<li><a href=\"$(esc(web * string(get(k, "pagina", ""))))\" target=\"_blank\" rel=\"noopener\">$(esc(get(k, "titulo", "")))</a>" *
              "<span class=\"nota\"> · $(esc(join(filter(!isempty, [string(get(k, "titulacion", "")), string(get(k, "periodo", "")), string(get(k, "institucion", ""))]), " · ")))</span></li>"
              for k in cursos], "") * "</ul></details>"
    palabras = [string(x) for x in get(p, "palabras", Any[])]
    lic = get(f, "licencia", Dict())
    buscar = lowercase(join([get(f, "titulo", ""), get(f, "autor", ""), get(f, "descripcion", ""), join(areas_de(f), " "),
                             join(palabras, " "), join([string(get(k, "titulo", "")) * " " * string(get(k, "corto", "")) for k in cursos], " ")], " "))
    titulo = esc(get(f, "titulo", ""))
    return """
    <article class="libro" data-buscar="$(esc(buscar))" data-areas="|$(esc(join(areas_de(f), "|")))|" data-idioma="$(esc(get(f, "idioma", "")))" lang="$(esc(get(f, "idioma", "")))">
      $(portada === nothing ? "<div class=\"portada vacia\">$(esc(first(string(get(f, "titulo", "?")), 1)))</div>" :
                              (isempty(web) ? "<img class=\"portada\" src=\"$(esc(portada))\" alt=\"\">" :
                              "<a href=\"$(esc(web))\" target=\"_blank\" rel=\"noopener\" tabindex=\"-1\" aria-hidden=\"true\"><img class=\"portada\" src=\"$(esc(portada))\" alt=\"\"></a>"))
      <div class="texto">
        <h3>$(isempty(web) ? titulo : "<a href=\"$(esc(web))\" target=\"_blank\" rel=\"noopener\">$titulo</a>")</h3>
        <div class="autor">$(esc(get(f, "autor", "")))</div>
        <div class="etiquetas">$(join(["<button type=\"button\" class=\"area-etq\" data-area=\"$(esc(a))\" title=\"$(esc(replace(T("Ver los códices de {area}"), "{area}" => a)))\">$(esc(a))</button>" for a in areas_de(f)], ""))</div>
        <p>$(esc(get(f, "descripcion", "")))</p>
        <div class="cifras">$(join(esc.(datos), " · "))</div>
        <div class="acciones">$(join(accesos, ""))</div>
        $lista_cursos
        $(isempty(palabras) ? "" : "<div class=\"palabras\">" * join(["<button type=\"button\" data-palabra=\"$(esc(w))\" title=\"$(esc(replace(T("Buscar «{palabra}»"), "{palabra}" => w)))\">$(esc(w))</button>" for w in palabras], "") * "</div>")
        <div class="pie">$(join(filter(!isempty, [esc(uppercase(string(get(f, "idioma", "")))), esc(get(lic, "textos", "")),
                                                isempty(web) ? "<i>" * T("aún sin web") * "</i>" : ""]), " · "))</div>
      </div>
    </article>"""
end

"""
Los botones para filtrar por área (con cuántos libros tiene cada una) y, si los libros están en más de un idioma, por
idioma (`por_idioma`: código => cuántos).
"""
function filtros(cuenta, por_idioma = Dict{String, Int}(), T = identity)
    h = ""
    if length(por_idioma) > 1
        h *= "<div class=\"filtros\" role=\"group\" aria-label=\"$(esc(T("Filtrar por idioma")))\">" *
             "<button type=\"button\" data-idioma=\"\" aria-pressed=\"true\">$(esc(T("Todos los idiomas")))</button>" *
             join(["<button type=\"button\" data-idioma=\"$(esc(i))\" aria-pressed=\"false\" lang=\"$(esc(i))\">$(esc(get(NOMBRES_IDIOMA, i, uppercase(i)))) <span>$(por_idioma[i])</span></button>"
                   for i in sort(collect(keys(por_idioma)))], "") * "</div>"
    end
    isempty(cuenta) && return h
    areas = sort(collect(keys(cuenta)))
    return h * "<div class=\"filtros\" role=\"group\" aria-label=\"$(esc(T("Filtrar por área")))\">" *
           "<button type=\"button\" data-area=\"\" aria-pressed=\"true\">$(esc(T("Todas")))</button>" *
           join(["<button type=\"button\" data-area=\"$(esc(a))\" aria-pressed=\"false\">$(esc(a)) <span>$(cuenta[a])</span></button>" for a in areas], "") *
           "</div>"
end

# ── El índice de conceptos de todos los libros (conceptos.json) ─────────────────────────────────────────────────────
"El mapa de conceptos de un libro (de su carpeta o de su web, según su ficha), o nothing."
function mapa_de(f, base, carpeta)
    rel = string(get(get(f, "recursos", Dict()), "mapa_conceptos", ""))
    (isempty(rel) || occursin("..", rel)) && return nothing
    carpeta !== nothing && return isfile(joinpath(carpeta, rel)) ? JSON.parsefile(joinpath(carpeta, rel)) : nothing
    base === nothing ? nothing : leer_url(base * rel)
end

recortar(s, n) = (s = replace(string(s), r"\s+" => " "); length(s) <= n ? s : first(s, n - 1) * "…")

"""
    indice_conceptos(mapas, registro) -> Dict

Todos los conceptos de los libros (`l`: el libro, por su posición en `libros`; `n` nombre, `a` alias, `c` capítulo, `u`
dirección de la sección donde se explica, `d` el principio de su descripción, `r` sus requisitos en su mapa —«~id», los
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
                                               "c" => string(get(u, "titulo", "")), "u" => url, "d" => recortar(get(c, "descripcion", ""), 150),
                                               # (sus requisitos en su mapa: «id» si es necesario, «~id» si es recomendable)
                                               "r" => [(get(q, "fuerza", "necesario") == "recomendable" ? "~" : "") * string(q["id"])
                                                       for q in something(get(c, "requisitos", nothing), Any[])]))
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

# (sin los comentarios de instrucciones —los que empiezan por «portal/», «paginas/» o «plantilla»—: no son para la web)
sin_instrucciones(t) = replace(t, r"<!--\s*(?:portal/|paginas/|plantilla).*?-->\s*"s => "")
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
        return "  <h1 class=\"titulo-sitio\">$(esc(titulo))</h1>"
    end
    destino = "cabecera" * lowercase(splitext(f)[2])
    cp(f, joinpath(salida, destino); force = true)
    t = get(b, "cabecera_tamano", Any[])
    tam = length(t) == 2 ? " width=\"$(Int(t[1]))\" height=\"$(Int(t[2]))\"" : ""
    alt = string(get(textos, "cabecera_alt", get(b, "cabecera_alt", titulo)))
    return "  <img class=\"cabecera\" src=\"$raiz$destino\"$tam\n       alt=\"$(esc(alt))\">\n  <h1 class=\"sr\">$(esc(titulo))</h1>"
end

"El pie: la biblioteca y su repositorio, el sistema con el que está hecha, la fecha y cuántos libros tiene."
function pie(b, T = identity)
    b["del_sistema"] && return "{{sistema}} · <a href=\"{{repositorio}}\">$(T("código abierto en GitHub"))</a> · $(T("portal generado el")) {{fecha}} · {{n_libros}}"
    repo = isempty(b["repositorio"]) ? "" : " · <a href=\"{{repositorio_biblioteca}}\">$(T("su repositorio"))</a>"
    return "{{biblioteca}}$repo · $(T("hecha con")) <a href=\"{{repositorio}}\">{{sistema}}</a> · $(T("generada el")) {{fecha}} · {{n_libros}}"
end

"""
    generar(carpeta = portal/; lista = <carpeta>/libros.toml, io = stdout) -> Int

Hace la web de la biblioteca de `carpeta` en `<carpeta>/web/`. Devuelve cuántos libros tiene.
"""
function generar(carpeta = NUESTRA; lista = joinpath(carpeta, "libros.toml"), io = stdout)
    carpeta = normpath(abspath(carpeta))
    b = datos_biblioteca(carpeta)
    SALIDA = joinpath(carpeta, "web")
    entradas = isfile(lista) ? get(TOML.parsefile(lista), "libro", Any[]) : Any[]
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
    cuenta = Dict{String, Int}()
    por_idioma = Dict{String, Int}()
    en_portal = Any[]        # (libros.json: qué libros hay, para que el panel de cada libro sepa si ya está)
    mapas = Any[]            # (título, web, mapa de conceptos) de cada libro: el índice de conceptos
    for (i, e) in enumerate(entradas)
        f, base, en_carpeta = try
            leer_ficha(e)
        catch err
            println(io, "  ✗ libro $i: ", sprint(showerror, err), " (se salta)")
            continue
        end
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
        push!(leidos, (f, portada, cursos_de(f, base, en_carpeta)))
        for a in areas_de(f)
            cuenta[a] = get(cuenta, a, 0) + 1
        end
        li = string(get(f, "idioma", ""))
        isempty(li) || (por_idioma[li] = get(por_idioma, li, 0) + 1)
        haskey(e, "ficha") && push!(en_portal, Dict("ficha" => String(e["ficha"]), "titulo" => string(get(f, "titulo", "")),
                                                    "autor" => string(get(f, "autor", "")), "web" => string(get(f, "web", ""))))
        # (`conceptos = false` en su [[libro]]: sus conceptos no van al índice, p. ej. los de un tutorial, que son del
        #  sistema y no del saber de su autor)
        m = get(e, "conceptos", true) === false ? nothing : mapa_de(f, base, en_carpeta)
        m === nothing || push!(mapas, (string(get(f, "titulo", "")), string(get(f, "web", "")), m))
        println(io, "  ✓ ", get(f, "titulo", "?"))
    end
    n = length(leidos)
    indice = indice_conceptos(mapas, joinpath(carpeta, "conceptos_comunes.json"))
    texto_indice = JSON.json(indice)
    write(joinpath(SALIDA, "conceptos.json"), texto_indice)
    marco = sin_instrucciones(read(de_la_biblioteca(carpeta, "plantilla.html"), String))
    paginas = TOML.parsefile(de_la_biblioteca(carpeta, "paginas.toml"))["pagina"]
    idiomas = idiomas_de(b)
    # Cada IDIOMA, su web: el primero en la raíz, los demás en su carpeta (web/en/…), con las mismas pestañas
    for (k, idioma) in enumerate(idiomas)
        T = s -> traducir(carpeta, idioma, s)
        salida = k == 1 ? SALIDA : joinpath(SALIDA, idioma)
        raiz = k == 1 ? "" : "../"
        mkpath(salida)
        textos = merge(b, Dict{String, Any}(string(x) => v for (x, v) in get(b, idioma, Dict()) if !(v isa AbstractDict)))
        con_raiz(p) = p === nothing || occursin("://", p) ? p : raiz * p
        tarjetas = [tarjeta(f, con_raiz(portada), cursos, T) for (f, portada, cursos) in leidos]
        catalogo = n == 0 ? "<p class=\"nota\">$(T("Todavía no hay libros en el portal."))</p>" :
                   "<div class=\"libros\">" * join(tarjetas, "\n") * "</div><p class=\"nota\" id=\"ninguno\" hidden>$(T("Ningún libro con eso."))</p>"
        # (la página pide conceptos.json con su versión, conceptos.json?v=…: si el navegador guarda la copia anterior
        #  —GitHub Pages deja guardarla 10 minutos—, una página nueva no se mezcla con un índice viejo)
        comunes = Dict("matriz_conceptos" => matriz_conceptos(indice, T), "n_conceptos" => string(length(indice["conceptos"])),
                       "version_conceptos" => string(hash(texto_indice); base = 16),
                       "sistema" => esc(nombre_sistema()), "repositorio" => esc(repositorio()), "catalogo" => catalogo,
                       "biblioteca" => esc(string(get(textos, "titulo", b["titulo"]))), "web_biblioteca" => esc(b["web"]),
                       "repositorio_biblioteca" => esc(b["repositorio"]), "estilos" => hay_estilo ? "\n<link rel=\"stylesheet\" href=\"$(raiz)estilo.css\">" : "",
                       "filtros" => filtros(cuenta, por_idioma, T), "raiz" => raiz, "lang" => idioma,
                       "fecha" => Dates.format(today(), idioma == "es" ? "dd-mm-yyyy" : "yyyy-mm-dd"),
                       "n_libros" => cifra(n, "libro", "libros", T))
        # (la descripción, la cabecera y el pie llevan huecos: se rellenan antes)
        comunes["descripcion"] = rellenar(con_textos(string(get(textos, "descripcion", "{{t:Los códices de {biblioteca}: libros abiertos que se leen en el navegador, de principio a fin o saltando por su mapa de conceptos, con código que se ejecuta en la propia página.}}")), T), comunes)
        comunes["pie"] = rellenar(pie(b, T), comunes)
        comunes["cabecera"] = rellenar(cabecera(b, carpeta, SALIDA; raiz, textos), comunes)
        # (el nombre de una pestaña y su título, en el idioma: los de paginas.toml para él, o los de siempre traducidos)
        del_idioma(q, clave, defecto) = (v = get(get(q, idioma, Dict()), clave, nothing); v !== nothing ? string(v) : k == 1 ? defecto : T(defecto))
        nombre_pestana(q) = del_idioma(q, "pestana", q["pestana"])
        # Las PÁGINAS: el marco (plantilla.html) con el contenido de cada pestaña (paginas/), según paginas.toml
        for p in paginas
            pestanas = join(["<a href=\"$(esc(q["salida"]))\"$(q === p ? " aria-current=\"page\"" : "")>$(esc(nombre_pestana(q)))</a>" for q in paginas], "\n   ")
            # (el enlace a esta misma página en los otros idiomas)
            otros = join(["<a class=\"idioma\" href=\"$(raiz)$(j == 1 ? "" : o * "/")$(esc(p["salida"]))\" hreflang=\"$o\" lang=\"$o\">$(esc(get(NOMBRES_IDIOMA, o, uppercase(o))))</a>"
                          for (j, o) in enumerate(idiomas) if o != idioma], "")
            base_p, ext = splitext(p["fichero"])
            variante = joinpath(carpeta, "paginas", "$base_p.$idioma$ext")
            fuente = k > 1 && isfile(variante) ? variante : de_la_biblioteca(carpeta, "paginas", p["fichero"])
            k > 1 && fuente != variante && !occursin(r"\{\{tj?s?:", read(fuente, String)) &&
                println(io, "  ! $(p["fichero"]): sin versión en «$idioma» ($(basename(variante))): sale la de siempre")
            contenido = rellenar(con_textos(sin_instrucciones(read(fuente, String)), T), comunes)
            titulo_p = del_idioma(p, "titulo", string(get(p, "titulo", p["pestana"])))
            huecos = merge(comunes, Dict("contenido" => contenido, "pestanas" => pestanas, "idiomas" => otros, "titulo_pagina" => esc(titulo_p)))
            html = rellenar(con_textos(marco, T), huecos)
            sobran = unique(m.match for m in eachmatch(r"\{\{\w+\}\}", html))
            isempty(sobran) || println(io, "  ! $(p["fichero"]): huecos que no conoce generar.jl (se quedan tal cual): ", join(sobran, ", "))
            write(joinpath(salida, p["salida"]), html)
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
    carpetas = filter(a -> !startswith(a, "--"), ARGS)
    # (antes se le daba solo la lista, «generar.jl otra.toml»: se sigue entendiendo)
    if length(carpetas) == 1 && endswith(carpetas[1], ".toml")
        generar(; lista = carpetas[1])
    else
        c = isempty(carpetas) ? NUESTRA : carpetas[1]
        isempty(otra) ? generar(c) : generar(c; lista = otra[1][9:end])
    end
end
