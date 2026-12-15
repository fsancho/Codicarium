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

cifra(n, uno, varios) = n == 1 ? "1 $uno" : "$n $varios"

"Las áreas de una ficha (una lista; las fichas de antes traen un texto solo, que vale por una)."
function areas_de(f)
    a = get(get(f, "portal", Dict()), "area", String[])
    lista = a isa AbstractVector ? [strip(string(x)) for x in a] : [strip(string(a))]
    return String.(filter(!isempty, lista))
end

"La TARJETA de un libro en la Bibliotheca: portada, datos, áreas, accesos a lo que el libro tiene y sus cursos."
function tarjeta(f, portada, cursos)
    c = get(f, "cifras", Dict())
    p = get(f, "portal", Dict())
    r = get(f, "recursos", Dict())
    web = string(get(f, "web", ""))
    !isempty(web) && !endswith(web, "/") && (web *= "/")
    enlace(href, texto; clase = "boton sec") = "<a class=\"$clase\" href=\"$(esc(href))\" target=\"_blank\" rel=\"noopener\">$texto</a>"
    datos = filter(!isempty, [
        haskey(c, "capitulos") ? cifra(c["capitulos"], "capítulo", "capítulos") : "",
        get(c, "bloques_ejecutables", 0) > 0 ? cifra(c["bloques_ejecutables"], "bloque ejecutable", "bloques ejecutables") : "",
        get(c, "conceptos", 0) > 0 ? cifra(c["conceptos"], "concepto", "conceptos") : "",
        get(c, "practicas", 0) > 0 ? cifra(c["practicas"], "práctica", "prácticas") : ""])
    # (los accesos: solo lo que el libro tiene, según su ficha)
    accesos = String[]
    if !isempty(web)
        push!(accesos, enlace(web, "Leer ↗"; clase = "boton"))
        haskey(r, "empieza") && push!(accesos, enlace(web * r["empieza"], "▶ Empieza aquí"))
        haskey(r, "mapa_conceptos") && push!(accesos, enlace(web * "Mapa/index.html", "⌘ Mapa de conceptos"))
        haskey(r, "ejercicios") && push!(accesos, enlace(web * r["ejercicios"], "✎ Ejercicios"))
    end
    lista_cursos = isempty(cursos) || isempty(web) ? "" :
        "<details class=\"cursos\"><summary>$(cifra(length(cursos), "curso lo usa", "cursos lo usan"))</summary><ul>" *
        join(["<li><a href=\"$(esc(web * string(get(k, "pagina", ""))))\" target=\"_blank\" rel=\"noopener\">$(esc(get(k, "titulo", "")))</a>" *
              "<span class=\"nota\"> · $(esc(join(filter(!isempty, [string(get(k, "titulacion", "")), string(get(k, "periodo", "")), string(get(k, "institucion", ""))]), " · ")))</span></li>"
              for k in cursos], "") * "</ul></details>"
    palabras = [string(x) for x in get(p, "palabras", Any[])]
    lic = get(f, "licencia", Dict())
    buscar = lowercase(join([get(f, "titulo", ""), get(f, "autor", ""), get(f, "descripcion", ""), join(areas_de(f), " "),
                             join(palabras, " "), join([string(get(k, "titulo", "")) * " " * string(get(k, "corto", "")) for k in cursos], " ")], " "))
    titulo = esc(get(f, "titulo", ""))
    return """
    <article class="libro" data-buscar="$(esc(buscar))" data-areas="|$(esc(join(areas_de(f), "|")))|">
      $(portada === nothing ? "<div class=\"portada vacia\">$(esc(first(string(get(f, "titulo", "?")), 1)))</div>" :
                              (isempty(web) ? "<img class=\"portada\" src=\"$(esc(portada))\" alt=\"\">" :
                              "<a href=\"$(esc(web))\" target=\"_blank\" rel=\"noopener\" tabindex=\"-1\" aria-hidden=\"true\"><img class=\"portada\" src=\"$(esc(portada))\" alt=\"\"></a>"))
      <div class="texto">
        <h3>$(isempty(web) ? titulo : "<a href=\"$(esc(web))\" target=\"_blank\" rel=\"noopener\">$titulo</a>")</h3>
        <div class="autor">$(esc(get(f, "autor", "")))</div>
        <div class="etiquetas">$(join(["<button type=\"button\" class=\"area-etq\" data-area=\"$(esc(a))\" title=\"Ver los códices de $(esc(a))\">$(esc(a))</button>" for a in areas_de(f)], ""))</div>
        <p>$(esc(get(f, "descripcion", "")))</p>
        <div class="cifras">$(join(esc.(datos), " · "))</div>
        <div class="acciones">$(join(accesos, ""))</div>
        $lista_cursos
        $(isempty(palabras) ? "" : "<div class=\"palabras\">" * join(["<button type=\"button\" data-palabra=\"$(esc(w))\" title=\"Buscar «$(esc(w))»\">$(esc(w))</button>" for w in palabras], "") * "</div>")
        <div class="pie">$(join(filter(!isempty, [esc(uppercase(string(get(f, "idioma", "")))), esc(get(lic, "textos", "")),
                                                isempty(web) ? "<i>aún sin web</i>" : ""]), " · "))</div>
      </div>
    </article>"""
end

"Los botones para filtrar por área (con cuántos libros tiene cada una)."
function filtros(cuenta)
    isempty(cuenta) && return ""
    areas = sort(collect(keys(cuenta)))
    return "<div class=\"filtros\" role=\"group\" aria-label=\"Filtrar por área\">" *
           "<button type=\"button\" data-area=\"\" aria-pressed=\"true\">Todas</button>" *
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
function matriz_conceptos(indice)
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
        "<td data-par=\"$(i - 1),$(j - 1)\" title=\"Ver sus puentes en el mapa\"><b>$(mismo[i, j])</b>$(rel[i, j] > 0 ? " <span class=\"nota\">(+$(rel[i, j]))</span>" : "")</td>"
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
function cabecera(b, carpeta, salida)
    img = string(get(b, "cabecera", ""))
    f = isempty(img) || occursin("..", img) ? "" : joinpath(carpeta, img)
    if isempty(f) || !isfile(f)
        return "  <h1 class=\"titulo-sitio\">$(esc(b["titulo"]))</h1>"
    end
    destino = "cabecera" * lowercase(splitext(f)[2])
    cp(f, joinpath(salida, destino); force = true)
    t = get(b, "cabecera_tamano", Any[])
    tam = length(t) == 2 ? " width=\"$(Int(t[1]))\" height=\"$(Int(t[2]))\"" : ""
    alt = string(get(b, "cabecera_alt", b["titulo"]))
    return "  <img class=\"cabecera\" src=\"$destino\"$tam\n       alt=\"$(esc(alt))\">\n  <h1 class=\"sr\">$(esc(b["titulo"]))</h1>"
end

"El pie: la biblioteca y su repositorio, el sistema con el que está hecha, la fecha y cuántos libros tiene."
function pie(b)
    b["del_sistema"] && return "{{sistema}} · <a href=\"{{repositorio}}\">código abierto en GitHub</a> · portal generado el {{fecha}} · {{n_libros}}"
    repo = isempty(b["repositorio"]) ? "" : " · <a href=\"{{repositorio_biblioteca}}\">su repositorio</a>"
    return "{{biblioteca}}$repo · hecha con <a href=\"{{repositorio}}\">{{sistema}}</a> · generada el {{fecha}} · {{n_libros}}"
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
    # (la imagen de la cabecera, el grafo de Index rerum y las carpetas que la biblioteca quiere tal cual)
    html_cabecera = cabecera(b, carpeta, SALIDA)
    cp(joinpath(RAIZ, "md", "cytoscape.min.js"), joinpath(SALIDA, "cytoscape.min.js"))
    for c in get(b, "copiar", Any[])
        c = string(c)
        (occursin("..", c) || !isdir(joinpath(carpeta, c))) && continue
        cp(joinpath(carpeta, c), joinpath(SALIDA, c))
    end
    estilos = isfile(joinpath(carpeta, "estilo.css")) ?
        (cp(joinpath(carpeta, "estilo.css"), joinpath(SALIDA, "estilo.css")); "\n<link rel=\"stylesheet\" href=\"estilo.css\">") : ""
    tarjetas = String[]
    cuenta = Dict{String, Int}()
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
        push!(tarjetas, tarjeta(f, portada, cursos_de(f, base, en_carpeta)))
        for a in areas_de(f)
            cuenta[a] = get(cuenta, a, 0) + 1
        end
        haskey(e, "ficha") && push!(en_portal, Dict("ficha" => String(e["ficha"]), "titulo" => string(get(f, "titulo", "")),
                                                    "autor" => string(get(f, "autor", "")), "web" => string(get(f, "web", ""))))
        m = mapa_de(f, base, en_carpeta)
        m === nothing || push!(mapas, (string(get(f, "titulo", "")), string(get(f, "web", "")), m))
        println(io, "  ✓ ", get(f, "titulo", "?"))
    end
    n = length(tarjetas)
    catalogo = n == 0 ? "<p class=\"nota\">Todavía no hay libros en el portal.</p>" :
               "<div class=\"libros\">" * join(tarjetas, "\n") * "</div><p class=\"nota\" id=\"ninguno\" hidden>Ningún libro con eso.</p>"
    indice = indice_conceptos(mapas, joinpath(carpeta, "conceptos_comunes.json"))
    texto_indice = JSON.json(indice)
    write(joinpath(SALIDA, "conceptos.json"), texto_indice)
    # (la página lo pide con su versión, conceptos.json?v=…: si el navegador guarda la copia anterior —GitHub Pages deja
    #  guardarla 10 minutos—, una página nueva no se mezcla con un índice viejo)
    comunes = Dict("matriz_conceptos" => matriz_conceptos(indice), "n_conceptos" => string(length(indice["conceptos"])),
                   "version_conceptos" => string(hash(texto_indice); base = 16),
                   "sistema" => esc(nombre_sistema()), "repositorio" => esc(repositorio()), "catalogo" => catalogo,
                   "biblioteca" => esc(b["titulo"]), "web_biblioteca" => esc(b["web"]),
                   "repositorio_biblioteca" => esc(b["repositorio"]), "cabecera" => html_cabecera, "estilos" => estilos,
                   "filtros" => filtros(cuenta), "fecha" => Dates.format(today(), "dd-mm-yyyy"),
                   "n_libros" => n == 1 ? "1 libro" : "$n libros")
    # (la descripción y el pie llevan huecos: se rellenan antes)
    comunes["descripcion"] = rellenar(string(get(b, "descripcion", "Los códices de {{biblioteca}}: libros abiertos que se leen en el navegador, de principio a fin o saltando por su mapa de conceptos, con código que se ejecuta en la propia página.")), comunes)
    comunes["pie"] = rellenar(pie(b), comunes)
    comunes["cabecera"] = rellenar(html_cabecera, comunes)
    # Las PÁGINAS: el marco (plantilla.html) con el contenido de cada pestaña (paginas/), según paginas.toml
    marco = sin_instrucciones(read(de_la_biblioteca(carpeta, "plantilla.html"), String))
    paginas = TOML.parsefile(de_la_biblioteca(carpeta, "paginas.toml"))["pagina"]
    for p in paginas
        pestanas = join(["<a href=\"$(esc(q["salida"]))\"$(q === p ? " aria-current=\"page\"" : "")>$(esc(q["pestana"]))</a>" for q in paginas], "\n   ")
        contenido = rellenar(sin_instrucciones(read(de_la_biblioteca(carpeta, "paginas", p["fichero"]), String)), comunes)
        huecos = merge(comunes, Dict("contenido" => contenido, "pestanas" => pestanas, "titulo_pagina" => esc(get(p, "titulo", p["pestana"]))))
        html = rellenar(marco, huecos)
        sobran = unique(m.match for m in eachmatch(r"\{\{\w+\}\}", html))
        isempty(sobran) || println(io, "  ! $(p["fichero"]): huecos que no conoce generar.jl (se quedan tal cual): ", join(sobran, ", "))
        write(joinpath(SALIDA, p["salida"]), html)
    end
    write(joinpath(SALIDA, "libros.json"), JSON.json(Dict("generado" => string(today()), "libros" => en_portal), 1))
    # (biblioteca.json: quién es, para el panel de cada códice —dónde pedir entrar— y para quien la enlace)
    write(joinpath(SALIDA, "biblioteca.json"), JSON.json(Dict(
        "titulo" => string(b["titulo"]), "web" => b["web"], "repositorio" => b["repositorio"],
        "solicitud" => isempty(b["repositorio"]) ? "" : b["repositorio"] * "/issues/new?template=anadir-libro.yml",
        "idioma" => string(get(b, "idioma", "es")), "libros" => n, "generado" => string(today()),
        "sistema" => Dict("nombre" => nombre_sistema(), "repositorio" => repositorio())), 1))
    touch(joinpath(SALIDA, ".nojekyll"))       # (GitHub Pages: servir tal cual, sin Jekyll)
    println(io, "\n$(b["titulo"]): $n libro(s), $(length(paginas)) páginas en $SALIDA")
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
