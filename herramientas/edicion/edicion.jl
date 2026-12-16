#=
edicion.jl — el códice ENTERO en PDF y en EPUB (PLAN.md §10.11), para imprimirlo o leerlo en un lector de libros
electrónicos, sin conexión. Los deja en descargas/ (fuera de git, como el paquete de prácticas: se publican con la web),
y la portada los ofrece si libro.toml lo pide ([web] edicion = ["pdf", "epub"]).

    julia --project=Julia/Servidor herramientas/edicion/edicion.jl [--pdf] [--epub] [--capitulos=A,B]

Sin --pdf ni --epub, los que pida libro.toml (o los dos, si no pide ninguno); --capitulos, solo esos (para probar).

Cómo: Chrome sin ventana (navegador.mjs, con Node) abre cada capítulo del índice como lo ve el lector y se queda con lo
que IMPRIMIRÍA (su estilo de impresión: sin botones ni barras, con las pestañas desplegadas y los resultados guardados
de los bloques), con las fórmulas en SVG y los enlaces entre capítulos como enlaces internos. Con eso:
  - el PDF: una sola página con la portada, el contenido y los capítulos, con el estilo de las páginas y el de
    edicion.css, que Chrome imprime en A4 (con el número de página; los marcadores, poner_marcadores!);
  - el EPUB 3: un fichero XHTML por capítulo, con sus imágenes dentro, el estilo de epub.css y el índice navegable
    (partes, capítulos y secciones). Sus fórmulas, en SVG: se ven en cualquier lector.
Lo que solo vive en la página (ejecutar un bloque, el asistente, el mapa, las piezas con deslizadores) no está: el PDF
y el EPUB lo dicen en su portada y llevan a la web.

Necesita Node y Chrome (los mismos que las anclas del mapa) y conexión (markdeep y MathJax vienen de su CDN).
Desde el panel: tarea «Preparar el PDF y el EPUB del códice»; publicar.jl los rehace si faltan o están desfasados.
=#
isdefined(Main, :Comun) || Base.include(Main, joinpath(@__DIR__, "..", "comun", "Comun.jl"))

module Edicion

using Main.Comun
using Main.Comun.Idioma: t
import Main.Comun.Idioma
using Dates, Base64
import HTTP
import Zlib_jll          # (la zlib que trae Julia, de su biblioteca estándar: para comprimir el EPUB)

const FORMATOS = ("pdf", "epub")

"Los formatos que pide libro.toml ([web] edicion), en minúsculas; vacío si no pide ninguno."
function formatos_pedidos(raiz)
    v = dato(configuracion_libro(raiz), "web", "edicion", String[])
    v isa AbstractString && (v = split(v, ','))
    return [f for f in (lowercase(strip(string(x))) for x in v) if f in FORMATOS]
end

"Dónde queda cada formato: descargas/<nombre en clave>.<formato>."
fichero_edicion(raiz, formato) = joinpath(raiz, "descargas", string(dato(configuracion_libro(raiz), "libro", "nombre_clave", "codice")) * "." * formato)

"Lo que hace falta mirar para saber si están al día: las páginas de los capítulos, sus resultados guardados, las
referencias, los créditos, el índice, libro.toml y las imágenes de los capítulos."
function fuentes_edicion(raiz)
    fs = String[]
    for (dir, _, ficheros) in walkdir(joinpath(raiz, "Temas"))
        occursin(r"[\\/]_antiguos", dir) && continue
        for f in ficheros
            (f == "index.html" || f == "index.salidas.js" || occursin(r"\.(png|jpe?g|svg|gif|webp)$"i, f)) && push!(fs, joinpath(dir, f))
        end
    end
    for r in ("libro.toml", "Temas/indice.json", "Bibliografia/referencias.js", "img/creditos.json")
        f = joinpath(raiz, r); isfile(f) && push!(fs, f)
    end
    return fs
end

"""
    situacion(raiz) -> Dict

Para el panel: qué formatos pide el códice y, de cada uno, si falta o qué es más reciente que él.
"""
function situacion(raiz)
    pedidos = formatos_pedidos(raiz)
    isempty(pedidos) && return Dict{String, Any}("pedidos" => String[], "avisos" => String[])
    fuentes = fuentes_edicion(raiz)
    avisos, fecha = String[], ""
    for f in pedidos
        x = fichero_edicion(raiz, f)
        if !isfile(x)
            push!(avisos, ta("no hay {formato}"; formato = uppercase(f)))
        else
            fecha = Dates.format(unix2datetime(mtime(x)), "dd-mm-yyyy")
            post = [relpath(s, raiz) for s in fuentes if mtime(s) > mtime(x)]
            isempty(post) && continue
            cuales = replace(join(first(post, 2), ", "), '\\' => '/') * (length(post) > 2 ? " (+$(length(post) - 2))" : "")
            texto = tna(length(post), "{formato}: {fuentes} es posterior", "{formato}: {fuentes} son posteriores"; formato = uppercase(f), fuentes = cuales)
            push!(avisos, texto)
        end
    end
    return Dict{String, Any}("pedidos" => pedidos, "avisos" => avisos, "fecha" => fecha)
end

# ── Escapar ──
esc_html(s) = replace(string(s), '&' => "&amp;", '<' => "&lt;", '>' => "&gt;", '"' => "&quot;")
"Un texto de libro.toml que puede llevar HTML sencillo (el subtítulo: <br>), como XHTML bien formado (sin más etiquetas)."
function html_sencillo(s)
    partes = split(string(s), r"<br\s*/?>"i)
    return join([esc_html(replace(p, r"<[^>]*>" => "")) for p in partes], "<br/>")
end

# ── El índice: partes y capítulos, con su número («4», «A» o nada) ──
function capitulos_del_indice(raiz; solo = nothing)
    indice = leer_json(joinpath(raiz, "Temas", "indice.json"))
    partes, n = Any[], 0
    for p in indice["partes"]
        caps = Any[]
        for c in p["capitulos"]
            num = verdadero(get(c, "letra", nothing)) ? string(c["letra"]) :
                  verdadero(get(c, "numerado", true)) ? string(n += 1) : ""
            (solo === nothing || c["carpeta"] in solo) || continue
            isfile(joinpath(raiz, "Temas", c["carpeta"], "index.html")) || continue
            push!(caps, (carpeta = string(c["carpeta"]), titulo = string(c["titulo"]), num = num,
                         apendice = verdadero(get(c, "letra", nothing))))
        end
        isempty(caps) || push!(partes, (titulo = string(get(p, "titulo", "")), capitulos = caps))
    end
    return partes
end

# ── Chrome (navegador.mjs) ──
function node()
    n = Sys.which("node")
    n === nothing && error(ta("Hace falta Node (https://nodejs.org) para preparar el PDF y el EPUB: abre las páginas en Chrome."))
    return n
end

function extraer(raiz, carpetas, web; io = stdout)
    salida = tempname() * "-edicion.json"
    cmd = `$(node()) $(joinpath(@__DIR__, "navegador.mjs")) extraer $raiz $salida $web $carpetas`
    println(io, ta("Abriendo {n} capítulos en Chrome…"; n = length(carpetas)))
    run(pipeline(cmd; stdout = io, stderr = io))
    datos = leer_json(salida)
    rm(salida; force = true)
    return datos
end

# ── Los textos de la portada (en el idioma del códice) ──
function datos_libro(raiz)
    c = configuracion_libro(raiz)
    d(s, k) = strip(string(dato(c, s, k, "")))
    lic = filter(!isempty, [isempty(d("libro", "licencia_textos")) ? "" : t("Textos: {licencia}"; licencia = d("libro", "licencia_textos")),
                            isempty(d("libro", "licencia_codigo")) ? "" : t("Código: {licencia}"; licencia = d("libro", "licencia_codigo"))])
    return (titulo = d("libro", "titulo"), subtitulo = d("libro", "subtitulo"), autor = d("libro", "autor"),
            afiliacion = d("libro", "afiliacion"), anio = d("libro", "anio"), edicion = d("libro", "edicion"),
            idioma = isempty(d("libro", "idioma")) ? "es" : d("libro", "idioma"), web = d("web", "url"),
            doi = d("cita", "doi"), licencias = join(lic, " · "), clave = d("libro", "nombre_clave"),
            acento = isempty(d("estilo", "acento")) ? "#1d3a5f" : d("estilo", "acento"))
end

function portada_html(L)
    hoy = Dates.format(today(), "dd-mm-yyyy")
    lineas = ["<section class=\"portada-impresa\" id=\"portada\">",
              "<h1 class=\"portada-titulo\">$(esc_html(L.titulo))</h1>"]
    isempty(L.subtitulo) || push!(lineas, "<p class=\"portada-subtitulo\">$(html_sencillo(L.subtitulo))</p>")
    isempty(L.autor) || push!(lineas, "<p class=\"portada-autor\">$(esc_html(L.autor))</p>")
    isempty(L.afiliacion) || push!(lineas, "<p class=\"portada-afiliacion\">$(html_sencillo(L.afiliacion))</p>")
    ed = join(filter(!isempty, [L.edicion == L.anio ? "" : L.edicion, L.anio]), " · ")
    isempty(ed) || push!(lineas, "<p class=\"portada-edicion\">$(esc_html(ed))</p>")
    push!(lineas, "<div class=\"portada-pie\">")
    if !isempty(L.web)
        push!(lineas, "<p>" * t("Esta es una copia del códice, hecha el {fecha}. El códice vive en su web, donde además se ejecuta el código, se pregunta al asistente y se recorre por su mapa:"; fecha = hoy) *
                      " <a href=\"$(esc_html(L.web))\">$(esc_html(L.web))</a></p>")
    else
        push!(lineas, "<p>" * t("Esta es una copia del códice, hecha el {fecha}."; fecha = hoy) * "</p>")
    end
    isempty(L.doi) || push!(lineas, "<p>DOI: <a href=\"https://doi.org/$(esc_html(L.doi))\">$(esc_html(L.doi))</a></p>")
    isempty(L.licencias) || push!(lineas, "<p>$(esc_html(L.licencias))</p>")
    push!(lineas, "</div>", "</section>")
    return join(lineas, "\n")
end

etiqueta_capitulo(c) = isempty(c.num) ? "" : c.apendice ? t("Apéndice {letra}"; letra = c.num) : c.num

"El contenido: partes y capítulos, enlazados (`enlace(carpeta)` da su dirección)."
function contenido_html(partes, enlace; epub = false)
    lineas = epub ? ["<nav epub:type=\"toc\" id=\"toc\" class=\"contenido-impreso\">", "<h1>" * t("Contenido") * "</h1>", "<ol>"] :
                    ["<section class=\"contenido-impreso\" id=\"contenido\">", "<h1>" * t("Contenido") * "</h1>", "<ol>"]
    for p in partes
        dentro = String[]
        for c in p.capitulos
            num = etiqueta_capitulo(c)
            tit = (isempty(num) ? "" : "<span class=\"num\">$(esc_html(num))</span> ") * esc_html(c.titulo)
            secciones = get(c, :secciones, [])
            sub = isempty(secciones) ? "" :
                  "<ol>" * join(["<li><a href=\"$(epub ? enlace(c.carpeta) : "")#$(esc_html(id))\">$(esc_html(txt))</a></li>" for (id, txt) in secciones]) * "</ol>"
            push!(dentro, "<li><a href=\"$(enlace(c.carpeta))\">$tit</a>$sub</li>")
        end
        if isempty(p.titulo)
            append!(lineas, dentro)
        else
            push!(lineas, "<li class=\"parte\">" * (epub ? "<span>$(esc_html(p.titulo))</span>" : "<span class=\"parte-titulo\">$(esc_html(p.titulo))</span>") *
                          "<ol>" * join(dentro) * "</ol></li>")
        end
    end
    push!(lineas, "</ol>", epub ? "</nav>" : "</section>")
    return join(lineas, "\n")
end

"Las secciones (##) de un capítulo ya extraído: [(id, texto)]."
function secciones_de(html)
    res = Tuple{String, String}[]
    for m in eachmatch(r"<h2\b[^>]*>(.*?)</h2>"s, html)
        id = match(r"\bid=\"([^\"]+)\"", m.match)
        id === nothing && continue
        texto = strip(replace(replace(m.captures[1], r"<sup\b.*?</sup>"s => "", r"<span class=\"nivel-avanzado\".*?</span>"s => ""),
                              r"<[^>]+>" => "", "&nbsp;" => " ", " " => " "))
        texto = replace(texto, "&amp;" => "&", "&lt;" => "<", "&gt;" => ">", "&quot;" => "\"")
        isempty(texto) || push!(res, (id.captures[1], texto))
    end
    return res
end

"Las partes con las secciones de cada capítulo (las de su texto ya extraído)."
con_secciones(partes, caps) = map(partes) do p
    (titulo = p.titulo, capitulos = [merge(c, (secciones = haskey(caps[c.carpeta], "html") ? secciones_de(caps[c.carpeta]["html"]) : [],))
                                     for c in p.capitulos])
end

# ── El PDF ──

"Un texto para un PDF: en UTF-16 con su marca, en hexadecimal (vale para cualquier letra)."
texto_pdf(x) = "<FEFF" * join(string(u, base = 16, pad = 4) for u in transcode(UInt16, String(x))) * ">"

"""
    poner_marcadores!(pdf, partes)

Los MARCADORES del PDF (el índice que muestran los visores al lado): partes, capítulos y sus secciones, cada uno al
sitio de su título. Chrome solo los hace con el PDF «etiquetado», que en un códice grande pesa decenas de megas; así
que los escribe esto, como una actualización al final del fichero (lo que permite el formato: no se toca lo que hay),
con los destinos que Chrome ya ha puesto (los de los enlaces del contenido). Si algo no cuadra, lanza un error y el
PDF queda como estaba.
"""
function poner_marcadores!(pdf, partes)
    d = read(pdf)
    cola = String(d[max(1, end - 4096):end])
    m = match(r"startxref\s+(\d+)\s+%%EOF\s*$", cola)
    m === nothing && error("no encuentro startxref")
    xref_anterior = m.captures[1]
    tr = match(r"trailer\s*<<(.*?)>>\s*startxref"s, cola)
    tr === nothing && error("no encuentro el trailer")
    tamano = parse(Int, match(r"/Size (\d+)", tr.captures[1]).captures[1])
    raiz = parse(Int, match(r"/Root (\d+) 0 R", tr.captures[1]).captures[1])
    info = match(r"/Info (\d+) 0 R", tr.captures[1])
    objeto(n) = (i = findlast(Vector{UInt8}("\n$n 0 obj"), d); i === nothing && error("no encuentro el objeto $n");
                 f = findnext(Vector{UInt8}("endobj"), d, last(i)); String(d[last(i)+1:first(f)-1]))
    catalogo = strip(objeto(raiz))
    occursin("/Outlines", catalogo) && return pdf
    md = match(r"/Dests (\d+) 0 R", catalogo)
    md === nothing && error("el PDF no tiene destinos")
    destinos = Dict{String, String}()
    for x in eachmatch(r"/([^\s\[\]/<>()]+)\s*(\[[^\]]*\])", objeto(parse(Int, md.captures[1])))
        nombre = String(UInt8[c for c in replace(x.captures[1], r"#([0-9A-Fa-f]{2})" => y -> String([parse(UInt8, y[2:3]; base = 16)])) |> codeunits])
        destinos[nombre] = x.captures[2]
    end
    # el árbol: (título, destino, hijos)
    arbol = Any[]
    for p in partes
        caps = Any[]
        for c in p.capitulos
            haskey(destinos, c.carpeta) || continue
            num = etiqueta_capitulo(c)
            secs = Any[(txt, destinos[id], Any[]) for (id, txt) in get(c, :secciones, []) if haskey(destinos, id)]
            push!(caps, ((isempty(num) ? "" : num * " ") * c.titulo, destinos[c.carpeta], secs))
        end
        isempty(caps) && continue
        isempty(p.titulo) ? append!(arbol, caps) : push!(arbol, (p.titulo, caps[1][2], caps))
    end
    isempty(arbol) && error("ningún capítulo con destino")
    # los objetos nuevos, numerados desde /Size
    objetos = Dict{Int, String}(); siguiente = Ref(tamano)
    nuevo() = (siguiente[] += 1; siguiente[] - 1)
    total(hijos) = length(hijos) + sum((total(h[3]) for h in hijos); init = 0)
    function colgar(hijos, padre, abiertos)
        nums = [nuevo() for _ in hijos]
        for (k, (tit, dest, sub)) in enumerate(hijos)
            dentro = colgar(sub, nums[k], false)
            partes_obj = ["/Title $(texto_pdf(tit))", "/Parent $padre 0 R", "/Dest $dest"]
            k > 1 && push!(partes_obj, "/Prev $(nums[k-1]) 0 R")
            k < length(nums) && push!(partes_obj, "/Next $(nums[k+1]) 0 R")
            if !isempty(dentro)
                push!(partes_obj, "/First $(dentro[1]) 0 R", "/Last $(dentro[end]) 0 R",
                      "/Count $((abiertos ? 1 : -1) * total(sub))")      # (las partes, abiertas; los capítulos, cerrados)
            end
            objetos[nums[k]] = "<<" * join(partes_obj, "\n") * ">>"
        end
        return nums
    end
    raiz_marcadores = nuevo()
    primeros = colgar(arbol, raiz_marcadores, true)
    objetos[raiz_marcadores] = "<</Type /Outlines /First $(primeros[1]) 0 R /Last $(primeros[end]) 0 R /Count $(length(primeros))>>"
    objetos[raiz] = replace(catalogo, r">>$" => "\n/Outlines $raiz_marcadores 0 R\n/PageMode /UseOutlines>>")
    # la actualización: los objetos, su tabla y el trailer que apunta a la anterior
    io = IOBuffer(); write(io, d); write(io, "\n")
    posiciones = Dict{Int, Int}()
    for n in sort!(collect(keys(objetos)))
        posiciones[n] = position(io)
        write(io, "$n 0 obj\n", objetos[n], "\nendobj\n")
    end
    inicio = position(io)
    write(io, "xref\n0 1\n0000000000 65535 f \n")
    quedan = sort!(collect(keys(posiciones)))
    while !isempty(quedan)                                        # (en tramos de números seguidos)
        largo = findfirst(i -> i == length(quedan) || quedan[i+1] != quedan[i] + 1, eachindex(quedan))
        write(io, "$(quedan[1]) $largo\n")
        for n in quedan[1:largo]
            write(io, lpad(posiciones[n], 10, '0'), " 00000 n \n")
        end
        quedan = quedan[largo+1:end]
    end
    write(io, "trailer\n<</Size $(siguiente[])\n/Root $raiz 0 R", info === nothing ? "" : "\n/Info $(info.captures[1]) 0 R",
          "\n/Prev $xref_anterior>>\nstartxref\n$inicio\n%%EOF\n")
    write(pdf, take!(io))
    return pdf
end
function hacer_pdf(raiz, L, partes, datos, destino; io = stdout)
    est = datos["estilos"]
    cabeza = String["<!DOCTYPE html>", "<html lang=\"$(L.idioma)\"><head><meta charset=\"utf-8\"/>",
                    "<title>$(esc_html(L.titulo))</title>"]
    for e in est["enlaces"]
        push!(cabeza, "<link rel=\"stylesheet\" href=\"$(esc_html(e))\"/>")
    end
    for x in est["textos"]
        push!(cabeza, "<style>\n$x\n</style>")
    end
    push!(cabeza, "<style>\n$(read(joinpath(@__DIR__, "edicion.css"), String))\n</style>", "</head>")
    cuerpo = ["<body class=\"md edicion-impresa\" id=\"md\"><main id=\"main\"><div id=\"content\"><article id=\"article\">",
              portada_html(L)]
    caps = Dict(c["carpeta"] => c for c in datos["capitulos"])
    # (el contenido, con las secciones de cada capítulo: sus enlaces son también los destinos de los marcadores)
    partes = con_secciones(partes, caps)
    push!(cuerpo, contenido_html(partes, c -> "#" * c))
    for p in partes, c in p.capitulos
        x = caps[c.carpeta]
        haskey(x, "html") || continue
        push!(cuerpo, "<section class=\"capitulo-impreso\" id=\"$(c.carpeta)\">", x["html"], "</section>")
    end
    push!(cuerpo, "</article></div></main></body></html>")
    html = tempname() * "-libro.html"
    write(html, join(cabeza, "\n") * "\n" * join(cuerpo, "\n"))
    pie = join(filter(!isempty, [L.titulo, L.autor]), " · ")
    tmp = destino * ".tmp"
    run(pipeline(`$(node()) $(joinpath(@__DIR__, "navegador.mjs")) pdf $html $tmp $pie`; stdout = io, stderr = io))
    try
        poner_marcadores!(tmp, partes)
    catch e
        println(io, ta("  (sin marcadores: {error})"; error = sprint(showerror, e)))
    end
    reemplazar_fichero(tmp, destino)
    rm(html; force = true)
    return destino
end

# ── El EPUB ──
const TIPOS = Dict("png" => "image/png", "jpg" => "image/jpeg", "jpeg" => "image/jpeg", "gif" => "image/gif",
                   "svg" => "image/svg+xml", "webp" => "image/webp")
const EXTENSION = Dict("image/png" => "png", "image/jpeg" => "jpg", "image/gif" => "gif", "image/svg+xml" => "svg", "image/webp" => "webp")

"Los bytes y la extensión de una imagen (un fichero local, un data: o una dirección de la web), o nothing."
function bytes_imagen(src)
    try
        if startswith(src, "data:")
            m = match(r"^data:([^;,]+)(;base64)?,(.*)$"s, src)
            m === nothing && return nothing
            ext = get(EXTENSION, m.captures[1], nothing)
            ext === nothing && return nothing
            datos = m.captures[2] === nothing ? Vector{UInt8}(HTTP.URIs.unescapeuri(m.captures[3])) : base64decode(m.captures[3])
            return (datos, ext)
        elseif startswith(src, "file://")
            ruta = HTTP.URIs.unescapeuri(replace(src, r"^file://" => ""))
            Sys.iswindows() && (ruta = lstrip(ruta, '/'))
            ruta = split(ruta, r"[?#]")[1]
            ext = lowercase(splitext(ruta)[2][2:end])
            (isfile(ruta) && haskey(TIPOS, ext)) || return nothing
            return (read(ruta), ext == "jpeg" ? "jpg" : ext)
        elseif occursin(r"^https?://", src)
            r = HTTP.get(src; readtimeout = 30, retry = false, status_exception = false)
            r.status == 200 || return nothing
            tipo = lowercase(split(HTTP.header(r, "Content-Type", ""), ';')[1])
            ext = get(EXTENSION, strip(tipo), nothing)
            ext === nothing && (ext = lowercase(splitext(split(src, r"[?#]")[1])[2][2:end]); haskey(TIPOS, ext) || return nothing)
            return (r.body, ext)
        end
    catch
    end
    return nothing
end

"""
Los datos comprimidos con «deflate», tal como los guarda un ZIP (sin la cabecera ni la suma de zlib), o nothing si
no se puede.
"""
function desinflar(datos::Vector{UInt8})
    n = Ref{Culong}(ccall((:compressBound, Zlib_jll.libz), Culong, (Culong,), length(datos)))
    salida = Vector{UInt8}(undef, n[])
    r = ccall((:compress2, Zlib_jll.libz), Cint, (Ptr{UInt8}, Ref{Culong}, Ptr{UInt8}, Culong, Cint),
              salida, n, datos, length(datos), 9)
    (r == 0 && n[] > 6) || return nothing
    return salida[3:n[]-4]          # (fuera los 2 bytes de la cabecera de zlib y los 4 de su suma, adler32)
end

"""
Un ZIP (lo que es un EPUB), escrito a mano: sin paquetes. «mimetype», el primero y tal cual (lo pide el EPUB); lo
demás, comprimido si gana algo (las imágenes ya comprimidas, como PNG o JPEG, apenas ganan: van tal cual).
"""
function escribir_zip(destino, entradas)
    tabla = UInt32[(c = UInt32(i); for _ in 1:8; c = (c & 1) == 1 ? 0xEDB88320 ⊻ (c >> 1) : c >> 1; end; c) for i in 0:255]
    crc(b) = ~foldl((c, x) -> tabla[((c ⊻ x) & 0xff) + 1] ⊻ (c >> 8), b; init = 0xffffffff)
    ahora = now()
    hora = UInt16((hour(ahora) << 11) | (minute(ahora) << 5) | (second(ahora) ÷ 2))
    dia = UInt16(((year(ahora) - 1980) << 9) | (month(ahora) << 5) | day(ahora))
    io = IOBuffer(); central = IOBuffer()
    w(o, x) = write(o, htol(x))
    for (nombre, datos) in entradas
        n = Vector{UInt8}(nombre); c = crc(datos); pos = position(io)
        comprimido = nombre == "mimetype" ? nothing : desinflar(datos)
        metodo = UInt16(0); guardado = datos
        if comprimido !== nothing && length(comprimido) < 0.95 * length(datos)
            metodo = UInt16(8); guardado = comprimido
        end
        w(io, 0x04034b50); w(io, UInt16(20)); w(io, UInt16(0x0800)); w(io, metodo); w(io, hora); w(io, dia)
        w(io, c); w(io, UInt32(length(guardado))); w(io, UInt32(length(datos))); w(io, UInt16(length(n))); w(io, UInt16(0))
        write(io, n); write(io, guardado)
        w(central, 0x02014b50); w(central, UInt16(20)); w(central, UInt16(20)); w(central, UInt16(0x0800)); w(central, metodo)
        w(central, hora); w(central, dia); w(central, c); w(central, UInt32(length(guardado))); w(central, UInt32(length(datos)))
        w(central, UInt16(length(n))); w(central, UInt16(0)); w(central, UInt16(0)); w(central, UInt16(0)); w(central, UInt16(0))
        w(central, UInt32(0)); w(central, UInt32(pos)); write(central, n)
    end
    inicio = position(io); cd = take!(central); write(io, cd)
    w(io, 0x06054b50); w(io, UInt16(0)); w(io, UInt16(0)); w(io, UInt16(length(entradas))); w(io, UInt16(length(entradas)))
    w(io, UInt32(length(cd))); w(io, UInt32(inicio)); w(io, UInt16(0))
    write(destino, take!(io))
end

function xhtml(L, titulo, cuerpo; clase = "md")
    """<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE html>
<html xmlns="http://www.w3.org/1999/xhtml" xmlns:epub="http://www.idpf.org/2007/ops" lang="$(L.idioma)" xml:lang="$(L.idioma)">
<head><meta charset="utf-8"/><title>$(esc_html(titulo))</title><link rel="stylesheet" type="text/css" href="estilo.css"/></head>
<body class="$clase">
$cuerpo
</body>
</html>
"""
end

function hacer_epub(raiz, L, partes, datos, destino; io = stdout)
    caps = Dict(c["carpeta"] => c for c in datos["capitulos"])
    carpetas = Set(c.carpeta for p in partes for c in p.capitulos)
    ficheros = Pair{String, Vector{UInt8}}["mimetype" => Vector{UInt8}("application/epub+zip"),
        "META-INF/container.xml" => Vector{UInt8}("""<?xml version="1.0" encoding="UTF-8"?>
<container version="1.0" xmlns="urn:oasis:names:tc:opendocument:xmlns:container">
  <rootfiles><rootfile full-path="EPUB/paquete.opf" media-type="application/oebps-package+xml"/></rootfiles>
</container>
""")]
    manifiesto = String[]; orden = String[]
    imagenes = Dict{String, String}(); faltan = 0
    function imagen(src)
        haskey(imagenes, src) && return imagenes[src]
        b = bytes_imagen(src)
        b === nothing && (faltan += 1; return imagenes[src] = "")
        k = count(!isempty, values(imagenes)) + 1
        nombre = "img/i$k.$(b[2])"
        push!(ficheros, "EPUB/" * nombre => Vector{UInt8}(b[1]))
        push!(manifiesto, "<item id=\"img$k\" href=\"$nombre\" media-type=\"$(TIPOS[b[2]])\"/>")
        return imagenes[src] = nombre
    end
    # los capítulos
    partes = con_secciones(partes, caps)
    for p in partes, c in p.capitulos
        x = caps[c.carpeta]
        haskey(x, "html") || continue
        html = x["html"]
        # enlaces internos: «#Carpeta--ancla» → «Carpeta.xhtml#Carpeta--ancla»
        html = replace(html, r"href=\"#([^\"]*)\"" => function (m)
            frag = match(r"href=\"#([^\"]*)\"", m).captures[1]
            cap = split(frag, "--"; limit = 2)[1]
            cap in carpetas || return m
            return "href=\"$(cap).xhtml" * (occursin("--", frag) ? "#" * frag : "") * "\""
        end)
        # imágenes, dentro
        html = replace(html, r"(<img\b[^>]*?\bsrc=\")([^\"]+)(\")" => function (m)
            mm = match(r"(<img\b[^>]*?\bsrc=\")([^\"]+)(\")", m)
            dentro = imagen(replace(mm.captures[2], "&amp;" => "&"))     # (la dirección, sin el escape de XML)
            mm.captures[1] * dentro * mm.captures[3]
        end)
        html = replace(html, r"<img\b[^>]*\bsrc=\"\"[^>]*/?>" => "")
        cuerpo = "<section class=\"capitulo-impreso\" id=\"$(c.carpeta)\">\n$html\n</section>"
        push!(ficheros, "EPUB/$(c.carpeta).xhtml" => Vector{UInt8}(xhtml(L, c.titulo, cuerpo)))
        props = occursin("<svg", html) ? " properties=\"svg\"" : ""
        push!(manifiesto, "<item id=\"c-$(c.carpeta)\" href=\"$(c.carpeta).xhtml\" media-type=\"application/xhtml+xml\"$props/>")
        push!(orden, "c-$(c.carpeta)")
    end
    faltan > 0 && println(io, ta("Aviso: {n} imágenes no se han podido meter en el EPUB (se quitan)"; n = faltan))
    # portada, contenido, estilo y paquete
    push!(ficheros, "EPUB/portada.xhtml" => Vector{UInt8}(xhtml(L, L.titulo, portada_html(L); clase = "md portada")))
    push!(ficheros, "EPUB/contenido.xhtml" => Vector{UInt8}(xhtml(L, t("Contenido"), contenido_html(partes, c -> c * ".xhtml"; epub = true))))
    css = replace(read(joinpath(@__DIR__, "epub.css"), String), "#1d3a5f" => L.acento)
    push!(ficheros, "EPUB/estilo.css" => Vector{UInt8}(css))
    id = !isempty(L.doi) ? "https://doi.org/" * L.doi : !isempty(L.web) ? L.web : "urn:codice:" * L.clave
    modificado = Dates.format(now(UTC), "yyyy-mm-ddTHH:MM:SS") * "Z"
    opf = """<?xml version="1.0" encoding="UTF-8"?>
<package xmlns="http://www.idpf.org/2007/opf" version="3.0" unique-identifier="uid" xml:lang="$(L.idioma)">
  <metadata xmlns:dc="http://purl.org/dc/elements/1.1/">
    <dc:identifier id="uid">$(esc_html(id))</dc:identifier>
    <dc:title>$(esc_html(L.titulo))</dc:title>
    <dc:language>$(L.idioma)</dc:language>
$(isempty(L.autor) ? "" : "    <dc:creator>$(esc_html(L.autor))</dc:creator>\n")$(isempty(L.licencias) ? "" : "    <dc:rights>$(esc_html(L.licencias))</dc:rights>\n")$(isempty(L.anio) ? "" : "    <dc:date>$(esc_html(first(L.anio, 4)))</dc:date>\n")    <meta property="dcterms:modified">$modificado</meta>
  </metadata>
  <manifest>
    <item id="nav" href="contenido.xhtml" media-type="application/xhtml+xml" properties="nav"/>
    <item id="portada" href="portada.xhtml" media-type="application/xhtml+xml"/>
    <item id="estilo" href="estilo.css" media-type="text/css"/>
    $(join(manifiesto, "\n    "))
  </manifest>
  <spine>
    <itemref idref="portada"/>
    <itemref idref="nav"/>
    $(join(["<itemref idref=\"$o\"/>" for o in orden], "\n    "))
  </spine>
</package>
"""
    insert!(ficheros, 3, "EPUB/paquete.opf" => Vector{UInt8}(opf))
    tmp = destino * ".tmp"
    escribir_zip(tmp, ficheros)
    reemplazar_fichero(tmp, destino)
    return destino
end

"""
    preparar(raiz; formatos, capitulos, io) -> Vector{String}

Hace los formatos pedidos (por defecto, los de libro.toml; si no pide ninguno, los dos) en descargas/; devuelve sus rutas.
"""
function preparar(raiz = RAIZ_SISTEMA; formatos = nothing, capitulos = nothing, io = stdout)
    Idioma.cargar!(raiz)
    formatos = something(formatos, let p = formatos_pedidos(raiz); isempty(p) ? collect(FORMATOS) : p end)
    L = datos_libro(raiz)
    partes = capitulos_del_indice(raiz; solo = capitulos)
    carpetas = [c.carpeta for p in partes for c in p.capitulos]
    isempty(carpetas) && error(ta("No hay capítulos en el índice (Temas/indice.json)."))
    web = isempty(L.web) ? "" : (endswith(L.web, "/") ? L.web : L.web * "/")
    datos = extraer(raiz, carpetas, web; io)
    malos = [c["carpeta"] for c in datos["capitulos"] if haskey(c, "error")]
    isempty(malos) || println(io, ta("Aviso: no se han podido leer {lista}"; lista = join(malos, ", ")))
    datos["estilos"] === nothing && error(ta("Chrome no ha podido dibujar ningún capítulo."))
    mkpath(joinpath(raiz, "descargas"))
    hechos = String[]
    for f in formatos
        destino = fichero_edicion(raiz, f)
        println(io, ta("Preparando el {formato}…"; formato = uppercase(f)))
        f == "pdf" ? hacer_pdf(raiz, L, partes, datos, destino; io) : hacer_epub(raiz, L, partes, datos, destino; io)
        println(io, "  → ", relpath(destino, raiz), " (", round(filesize(destino) / 2^20; digits = 1), " MB)")
        push!(hechos, destino)
    end
    return hechos
end

function main(args)
    formatos = [f for f in FORMATOS if "--$f" in args]
    i = findfirst(a -> startswith(a, "--capitulos="), args)
    capitulos = i === nothing ? nothing : String.(split(split(args[i], '='; limit = 2)[2], ','))
    preparar(RAIZ_SISTEMA; formatos = isempty(formatos) ? nothing : formatos, capitulos)
    println(ta("Hecho."))
    return 0
end

end # module

abspath(PROGRAM_FILE) == (@__FILE__) && exit(Edicion.main(ARGS))
