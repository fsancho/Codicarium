#=
portal/generar.jl — EL PORTAL DE LIBROS, como web estática (PLAN.md §3, fase 4). Es de este repositorio, no del sistema:
no viaja a los libros.

    julia --project=Julia/Servidor portal/generar.jl                       (lee portal/libros.toml)
    julia --project=Julia/Servidor portal/generar.jl otra_lista.toml       (otra lista, p. ej. para probar)

Escribe portal/web/ (no va a git: se rehace entera): index.html con qué es el sistema, el CATÁLOGO de libros (una
ficha por libro, agrupadas por área, con un buscador) y una sección para autores (cómo empezar un libro). Lo que se
sube a la web del portal es el contenido de esa carpeta.

De dónde salen las fichas: cada libro publica su libro.json (lo escribe actualizar_cursos.jl: título, autor,
descripción, licencias, idioma, web, [portal] de su libro.toml y sus cifras) junto con su web. La lista
portal/libros.toml dice dónde está cada una: `ficha` (su dirección en internet) o `carpeta` (un libro en este
ordenador, para probar). Así el portal no recibe ni guarda nada de nadie: «publicar en el portal» es estar en la lista,
y la ficha se pone al día sola cada vez que el libro se publica. Un libro que no se puede leer se salta, y se dice.
El nombre del sistema se lee de sistema.toml (no se escribe en ningún otro sitio).
=#
import Pkg
const RAIZ = normpath(joinpath(@__DIR__, ".."))
Pkg.activate(joinpath(RAIZ, "Julia", "Servidor"); io = devnull)
using HTTP, JSON, TOML, Dates

const SALIDA = joinpath(@__DIR__, "web")
esc(s) = replace(string(s), "&" => "&amp;", "<" => "&lt;", ">" => "&gt;", "\"" => "&quot;")
nombre_sistema() = get(get(TOML.parsefile(joinpath(RAIZ, "sistema.toml")), "sistema", Dict()), "nombre", "el sistema de códices")
# (el repositorio del sistema, donde se descarga la aplicación y se pide entrar en el portal: [portal] de sistema.toml)
repositorio() = rstrip(string(get(get(TOML.parsefile(joinpath(RAIZ, "sistema.toml")), "portal", Dict()), "repositorio", "")), '/')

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
        r = HTTP.get(url; readtimeout = 20, retry = false, status_exception = false)
        r.status == 200 || error("$url respondió $(r.status)")
        return JSON.parse(String(r.body)), url[1:findlast('/', url)], nothing
    end
    error("cada libro necesita `ficha` (dirección de su libro.json) o `carpeta`")
end

cifra(n, uno, varios) = n == 1 ? "1 $uno" : "$n $varios"

"Las áreas de una ficha (una lista; las fichas de antes traen un texto solo, que vale por una)."
function areas_de(f)
    a = get(get(f, "portal", Dict()), "area", String[])
    lista = a isa AbstractVector ? [strip(string(x)) for x in a] : [strip(string(a))]
    return String.(filter(!isempty, lista))
end

function tarjeta(f, portada)
    c = get(f, "cifras", Dict())
    p = get(f, "portal", Dict())
    web = string(get(f, "web", ""))
    datos = filter(!isempty, [
        haskey(c, "capitulos") ? cifra(c["capitulos"], "capítulo", "capítulos") : "",
        get(c, "bloques_ejecutables", 0) > 0 ? cifra(c["bloques_ejecutables"], "bloque ejecutable", "bloques ejecutables") : "",
        get(c, "conceptos", 0) > 0 ? cifra(c["conceptos"], "concepto", "conceptos") : "",
        get(c, "practicas", 0) > 0 ? cifra(c["practicas"], "práctica", "prácticas") : ""])
    lic = get(f, "licencia", Dict())
    buscar = lowercase(join([get(f, "titulo", ""), get(f, "autor", ""), get(f, "descripcion", ""), join(areas_de(f), " "),
                             join(get(p, "palabras", String[]), " ")], " "))
    return """
    <article class="libro" data-buscar="$(esc(buscar))">
      $(portada === nothing ? "<div class=\"portada vacia\">$(esc(first(string(get(f, "titulo", "?")), 1)))</div>" :
                              (isempty(web) ? "<img class=\"portada\" src=\"$(esc(portada))\" alt=\"\">" :
                              "<a href=\"$(esc(web))\" target=\"_blank\" rel=\"noopener\" tabindex=\"-1\" aria-hidden=\"true\"><img class=\"portada\" src=\"$(esc(portada))\" alt=\"\"></a>"))
      <div class="texto">
        <h3>$(isempty(web) ? esc(get(f, "titulo", "")) : "<a href=\"$(esc(web))\" target=\"_blank\" rel=\"noopener\">$(esc(get(f, "titulo", "")))</a>")</h3>
        <div class="autor">$(esc(get(f, "autor", "")))</div>
        <p>$(esc(get(f, "descripcion", "")))</p>
        <div class="cifras">$(join(esc.(datos), " · "))</div>
        <div class="pie">$(join(filter(!isempty, [esc(uppercase(string(get(f, "idioma", "")))), esc(get(lic, "textos", "")),
                                                isempty(web) ? "<i>aún sin web</i>" : ""]), " · "))</div>
      </div>
    </article>"""
end

function generar(lista = joinpath(@__DIR__, "libros.toml"); io = stdout)
    entradas = get(TOML.parsefile(lista), "libro", Any[])
    isdir(SALIDA) && rm(SALIDA; recursive = true)
    mkpath(joinpath(SALIDA, "portadas"))
    # (la imagen de la cabecera, que usa la plantilla)
    cab = joinpath(@__DIR__, "cabecera", "cabecera.jpg")
    isfile(cab) && cp(cab, joinpath(SALIDA, "cabecera.jpg"))
    porarea = Dict{String, Vector{String}}()
    n = 0
    en_portal = Any[]        # (libros.json: qué libros hay, para que el panel de cada libro sepa si ya está)
    for (i, e) in enumerate(entradas)
        f, base, carpeta = try
            leer_ficha(e)
        catch err
            println(io, "  ✗ libro $i: ", sprint(showerror, err), " (se salta)")
            continue
        end
        # la portada: copiada (libro local) o enlazada (ficha en internet)
        portada = nothing
        pr = string(get(get(f, "portal", Dict()), "portada", ""))
        if !isempty(pr) && !occursin("..", pr)
            if carpeta !== nothing && isfile(joinpath(carpeta, pr))
                destino = "portadas/libro$i" * lowercase(splitext(pr)[2])
                cp(joinpath(carpeta, pr), joinpath(SALIDA, destino))
                portada = destino
            elseif base !== nothing
                portada = base * pr
            end
        end
        # (en el grupo de CADA una de sus áreas; sin área, en «Otros»)
        t = tarjeta(f, portada)
        for area in (isempty(areas_de(f)) ? ["Otros"] : areas_de(f))
            push!(get!(porarea, area, String[]), t)
        end
        haskey(e, "ficha") && push!(en_portal, Dict("ficha" => String(e["ficha"]), "titulo" => string(get(f, "titulo", "")),
                                                    "autor" => string(get(f, "autor", "")), "web" => string(get(f, "web", ""))))
        n += 1
        println(io, "  ✓ ", get(f, "titulo", "?"))
    end
    areas = sort(collect(keys(porarea)); by = a -> (a == "Otros", a))
    catalogo = isempty(areas) ? "<p class=\"nota\">Todavía no hay libros en el portal.</p>" :
               join(["<section class=\"area\"><h2>$(esc(a))</h2><div class=\"libros\">$(join(porarea[a], ""))</div></section>" for a in areas], "\n")
    # La PÁGINA es portal/plantilla.html (se edita a mano: textos, secciones, estilo); aquí solo se rellenan sus huecos
    huecos = Dict("sistema" => esc(nombre_sistema()), "repositorio" => esc(repositorio()), "catalogo" => catalogo,
                  "fecha" => Dates.format(today(), "dd-mm-yyyy"), "n_libros" => n == 1 ? "1 libro" : "$n libros")
    # (sin el comentario de instrucciones del principio, que nombra los huecos: no es para la web)
    plantilla = replace(read(joinpath(@__DIR__, "plantilla.html"), String), r"<!--\s*portal/plantilla\.html.*?-->\s*"s => "")
    html = replace(plantilla, r"\{\{(\w+)\}\}" => m -> get(huecos, m[3:end-2], m))
    sobran = unique(m.match for m in eachmatch(r"\{\{\w+\}\}", html))
    isempty(sobran) || println(io, "  ! huecos que no conoce generar.jl (se quedan tal cual): ", join(sobran, ", "))
    write(joinpath(SALIDA, "index.html"), html)
    write(joinpath(SALIDA, "libros.json"), JSON.json(Dict("generado" => string(today()), "libros" => en_portal), 1))
    touch(joinpath(SALIDA, ".nojekyll"))       # (GitHub Pages: servir tal cual, sin Jekyll)
    println(io, "\nPortal: $n libro(s) en $(relpath(SALIDA, RAIZ))/index.html")
    return n
end

abspath(PROGRAM_FILE) == (@__FILE__) && generar(isempty(ARGS) ? joinpath(@__DIR__, "libros.toml") : ARGS[1])
