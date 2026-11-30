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
nombre_sistema() = get(get(TOML.parsefile(joinpath(RAIZ, "sistema.toml")), "sistema", Dict()), "nombre", "el sistema de libros vivos")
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
    sistema = esc(nombre_sistema())
    repo = repositorio()
    descarga = isempty(repo) ? "" : " (<a href=\"$(esc(repo))\">la aplicación</a>: <a href=\"$(esc(repo))/archive/refs/heads/main.zip\">descárgala en un zip</a> y descomprímela)"
    pedir = isempty(repo) ? "pide que se añada al portal" :
            "<a href=\"$(esc(repo))/issues/new?template=anadir-libro.yml\">pide que se añada al portal</a> (o desde la página «Publicar» de su panel, que la deja rellena)"
    catalogo = isempty(areas) ? "<p class=\"nota\">Todavía no hay libros en el portal.</p>" :
               join(["<section class=\"area\"><h2>$(esc(a))</h2><div class=\"libros\">$(join(porarea[a], ""))</div></section>" for a in areas], "\n")
    html = """
    <!doctype html>
    <html lang="es">
    <head>
    <meta charset="utf-8">
    <meta name="viewport" content="width=device-width, initial-scale=1">
    <title>Libros vivos · $sistema</title>
    <link rel="stylesheet" href="https://fonts.googleapis.com/css?family=Playfair+Display&display=swap">
    <style>
      :root { --acento: #1d3a5f; --gris: #6b7280; --borde: #e1e3e8; --suave: #f6f8fb; }
      * { box-sizing: border-box; }
      body { margin: 0; font-family: Palatino, Georgia, 'Times New Roman', serif; color: #2b2b2b; background: #fff; line-height: 1.5; }
      header.portada-sitio { background: var(--acento); color: #fff; padding: 2.2em 1.2em 1.8em; text-align: center; }
      header.portada-sitio h1 { font-family: 'Playfair Display', Georgia, serif; font-weight: normal; font-size: 2.3em; margin: 0; }
      header.portada-sitio p { max-width: 46em; margin: .6em auto 0; opacity: .9; }
      nav.secciones { display: flex; justify-content: center; gap: 1.5em; padding: .6em; border-bottom: 1px solid var(--borde); }
      nav.secciones a { color: var(--acento); text-decoration: none; }
      main { max-width: 1100px; margin: 0 auto; padding: 1em 16px 3em; }
      h2 { font-family: 'Playfair Display', Georgia, serif; font-weight: normal; color: var(--acento); margin: 1.6em 0 .5em; }
      .nota { color: var(--gris); font-size: .92em; }
      #buscar { width: 100%; max-width: 30em; font: inherit; padding: .45em .7em; border: 1px solid #ccd; border-radius: 6px; }
      .libros { display: grid; grid-template-columns: repeat(auto-fill, minmax(min(100%, 30em), 1fr)); gap: 1em; }
      .libro { display: grid; grid-template-columns: 6.5rem 1fr; gap: 1em; border: 1px solid var(--borde); border-radius: 10px; padding: 1em; background: #fff; }
      .portada { width: 6.5rem; height: 8.5rem; object-fit: cover; border-radius: 6px; border: 1px solid var(--borde); }
      .portada.vacia { display: flex; align-items: center; justify-content: center; background: var(--suave); color: var(--acento);
                       font-family: 'Playfair Display', Georgia, serif; font-size: 2.6em; }
      .libro h3 { margin: 0; font-family: 'Playfair Display', Georgia, serif; font-weight: normal; font-size: 1.25em; }
      .libro h3 a { color: var(--acento); text-decoration: none; }
      .libro h3 a:hover { text-decoration: underline; }
      .libro .autor { color: var(--gris); font-size: .92em; }
      .libro p { margin: .4em 0; font-size: .95em; }
      .libro .cifras { font-size: .85em; color: #374151; }
      .libro .pie { font-size: .8em; color: var(--gris); margin-top: .3em; }
      .pasos { counter-reset: paso; list-style: none; padding: 0; display: grid; grid-template-columns: repeat(auto-fit, minmax(min(100%, 15em), 1fr)); gap: .8em; }
      .pasos li { border: 1px solid var(--borde); border-radius: 10px; padding: .8em 1em; background: var(--suave); }
      .pasos li::before { counter-increment: paso; content: counter(paso); display: inline-block; width: 1.6em; height: 1.6em; line-height: 1.6em;
                          text-align: center; border-radius: 50%; background: var(--acento); color: #fff; margin-right: .4em; font-size: .85em; }
      footer { text-align: center; color: var(--gris); font-size: .85em; padding: 2em 1em; border-top: 1px solid var(--borde); }
      @media (max-width: 520px) { .libro { grid-template-columns: 1fr; } .portada { width: 100%; height: 10em; } }
    </style>
    </head>
    <body>
    <header class="portada-sitio">
      <h1>Libros vivos</h1>
      <p>Libros abiertos que se leen en el navegador y llevan dentro código que se ejecuta, un mapa de los conceptos que
      explican y cursos que los recorren. Hechos con $sistema.</p>
    </header>
    <nav class="secciones"><a href="#libros">Los libros</a><a href="#autores">Para autores</a></nav>
    <main>
      <h2 id="libros">Los libros</h2>
      <p><input type="search" id="buscar" placeholder="Buscar por título, autor, tema…" aria-label="Buscar libros"></p>
      $catalogo

      <h2 id="autores">Para autores: hacer un libro vivo</h2>
      <p>No hace falta saber programar ni usar la terminal: se escribe en el navegador, en tu ordenador, y se publica con un botón.</p>
      <ol class="pasos">
        <li><b>Instala la aplicación</b>$descarga y abre «Mis libros» (doble clic en <code>biblioteca.bat</code>, o <code>biblioteca.sh</code> en Mac y Linux): si faltan Julia o git, te ofrece instalarlos.</li>
        <li><b>Crea tu libro</b> con un formulario (título, autor). Puedes empezar con el libro de ejemplo, para ver cómo se hace cada cosa.</li>
        <li><b>Escribe</b> en su panel: el texto a un lado y, al otro, la página tal como la verá el lector. Bloques numerados, fórmulas, código ejecutable, imágenes con sus créditos, citas.</li>
        <li><b>Publícalo</b> en GitHub Pages (gratis) o en tu propio servidor, y $pedir: su ficha se pone al día sola cada vez que lo publicas.</li>
      </ol>
    </main>
    <footer>Portal generado el $(Dates.format(today(), "dd-mm-yyyy")) · $(n == 1 ? "1 libro" : "$n libros")</footer>
    <script>
      // el buscador: oculta los libros que no tienen todas las palabras (y las áreas que se quedan vacías)
      document.getElementById('buscar').addEventListener('input', e => {
        const palabras = e.target.value.toLowerCase().split(/\\s+/).filter(Boolean);
        document.querySelectorAll('.libro').forEach(l => { l.hidden = !palabras.every(p => l.dataset.buscar.includes(p)); });
        document.querySelectorAll('.area').forEach(a => { a.hidden = !a.querySelector('.libro:not([hidden])'); });
      });
    </script>
    </body>
    </html>
    """
    write(joinpath(SALIDA, "index.html"), html)
    write(joinpath(SALIDA, "libros.json"), JSON.json(Dict("generado" => string(today()), "libros" => en_portal), 1))
    touch(joinpath(SALIDA, ".nojekyll"))       # (GitHub Pages: servir tal cual, sin Jekyll)
    println(io, "\nPortal: $n libro(s) en $(relpath(SALIDA, RAIZ))/index.html")
    return n
end

abspath(PROGRAM_FILE) == (@__FILE__) && generar(isempty(ARGS) ? joinpath(@__DIR__, "libros.toml") : ARGS[1])
