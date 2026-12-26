#=
aplicar.jl — escribe en los ficheros ESTÁTICOS lo que dice libro.toml (PLAN_PANEL.md, fase 6 bis; en Julia desde
PLAN_SISTEMA_JULIA.md, F1: hace lo mismo que aplicar.py)

Casi todo lee libro.toml al arrancar (el servidor del libro, el paquete, las herramientas), pero algunas cosas tienen que
estar escritas en ficheros que el navegador carga tal cual, antes de poder leer nada:

  - md/tema.js:  var LIBRO = {titulo, librerias, clave, autor, anio, licencias…, acento, web, asistente, lectores,
                 scripts, estilos}: la barra superior y el pie de licencia de todas las páginas, la carpeta de las librerías (ayuda y bloques
                 ejecutables), el nombre del paquete, el color de acento y los scripts y estilos propios del libro
  - index.html:  el «# título», el subtítulo, el autor (con su enlace) y la afiliación de la portada
  - Mapa/index.html: la línea de licencia de su ventana de ayuda y la del color de acento (el mapa no carga md/tema.js)
  - CITATION.cff: cómo se cita el códice (PLAN.md §10.10), entero: el título, el autor ([cita] apellidos y orcid), la
                 edición, la web, las licencias, las palabras clave ([portal] palabras) y el DOI ([cita] doi, el de Zenodo).
                 GitHub lo lee («Cite this repository») y Zenodo también, al archivar cada versión publicada

    julia --project=Julia/Servidor herramientas/configuracion/aplicar.jl              escribe lo que no coincida
    julia --project=Julia/Servidor herramientas/configuracion/aplicar.jl --comprobar  solo dice qué no coincide (código 1)

Desde el panel: `Aplicar.revisar(raiz; escribir)`. Solo toca esas líneas: el resto de la portada es del autor.
=#
isdefined(Main, :Comun) || Base.include(Main, joinpath(@__DIR__, "..", "comun", "Comun.jl"))

module Aplicar

using Main.Comun
using Main.Comun.Idioma: t
import Main.Comun.Idioma
import Main.Comun: TOML

js(s) = replace(string(s), "\\" => "\\\\", "'" => "\\'")

"""
    color_css(s) -> String

Un color CSS sencillo (`#1d3a5f`, `rebeccapurple`, `rgb(…)`, `hsl(…)`), o "" si no lo es: lo que no pase, no se escribe en
ninguna hoja de estilo (EditarConfiguracion valida con el mismo patrón).
"""
const PATRON_COLOR = raw"^(#[0-9A-Fa-f]{3,8}|[a-z]{3,20}|(rgb|rgba|hsl|hsla)\([0-9.,%/ deg]+\))$"
color_css(s) = (s = strip(string(s)); occursin(Regex(PATRON_COLOR), s) ? String(s) : "")

"El enlace de una licencia Creative Commons («CC BY-NC-SA 4.0» → creativecommons.org/…/deed.es); otra, ninguno."
function url_licencia(nombre, idioma)
    m = match(r"^CC (BY(?:-[A-Z]{2})*) (\d\.\d)$", strip(string(nombre)))
    m === nothing && return ""
    return "https://creativecommons.org/licenses/$(lowercase(m[1]))/$(m[2])/deed.$(first(string(idioma), 2))"
end

# ── CITATION.cff ──
"Una licencia con su nombre SPDX, el que pide CITATION.cff («CC BY-NC-SA 4.0» → CC-BY-NC-SA-4.0; «MIT», tal cual)."
function spdx(nombre)
    n = strip(string(nombre))
    m = match(r"^CC (BY(?:-[A-Z]{2})*) (\d\.\d)$", n)
    return m === nothing ? replace(n, r"\s+" => "-") : "CC-$(m[1])-$(m[2])"
end

"""
    nombre_autor(autor, apellidos) -> (nombre, apellidos)

El nombre y los apellidos del autor, para citarlo («García López, A.»): con [cita] apellidos, lo que va delante
es el nombre; sin ellos, la primera palabra es el nombre y el resto, los apellidos.
"""
function nombre_autor(autor, apellidos)
    autor, apellidos = strip(string(autor)), strip(string(apellidos))
    isempty(autor) && return ("", "")
    if !isempty(apellidos)
        return endswith(autor, apellidos) ? (String(strip(autor[1:end-ncodeunits(apellidos)])), String(apellidos)) : ("", String(apellidos))
    end
    partes = split(autor)
    return length(partes) == 1 ? ("", String(autor)) : (String(partes[1]), join(partes[2:end], " "))
end

yaml(s) = json_texto(string(s))            # (una cadena entre comillas dobles, con sus escapes, es YAML válido)
sin_html(s) = strip(replace(replace(string(s), r"<br\s*/?>"i => " ", r"<[^>]+>" => ""), r"\s+" => " "))

"""
    citation_cff(raiz) -> String

El CITATION.cff del códice (formato 1.2.0, https://citation-file-format.github.io), desde libro.toml; "" si no tiene
título. El códice entero, y su cita preferida, como LIBRO.
"""
function citation_cff(raiz)
    c = configuracion_libro(raiz)
    d(s, k) = strip(texto_python(dato(c, s, k)))
    titulo = d("libro", "titulo")
    isempty(titulo) && return ""
    Idioma.cargar!(raiz)
    nombre, apellidos = nombre_autor(d("libro", "autor"), d("cita", "apellidos"))
    orcid, afiliacion, doi = d("cita", "orcid"), sin_html(d("libro", "afiliacion")), d("cita", "doi")
    edicion, web, idioma = d("libro", "edicion"), d("web", "url"), d("libro", "idioma")
    anio = match(r"\d{4}", d("libro", "anio"))
    resumen = sin_html(d("libro", "subtitulo"))
    palabras = [strip(string(p)) for p in (verdadero(dato(c, "portal", "palabras")) ? dato(c, "portal", "palabras") : []) if verdadero(p)]
    licencias = [spdx(l) for l in (d("libro", "licencia_textos"), d("libro", "licencia_codigo")) if !isempty(l)]
    autores(sangria) = isempty(apellidos) ? String[] : vcat(
        [sangria * "  - family-names: " * yaml(apellidos)],
        isempty(nombre) ? String[] : [sangria * "    given-names: " * yaml(nombre)],
        isempty(orcid) ? String[] : [sangria * "    orcid: " * yaml(startswith(orcid, "http") ? orcid : "https://orcid.org/" * orcid)],
        isempty(afiliacion) ? String[] : [sangria * "    affiliation: " * yaml(afiliacion)])
    l = String["# CITATION.cff — cómo citar este códice. Lo escribe «Aplicar la configuración del códice»",
               "# (herramientas/configuracion/aplicar.jl) desde libro.toml: no se edita a mano.",
               "cff-version: 1.2.0",
               "message: " * yaml(t("Si usas este códice, cítalo así.")),
               "type: software",
               "title: " * yaml(titulo)]
    a = autores("")
    isempty(a) || (push!(l, "authors:"); append!(l, a))
    isempty(edicion) || push!(l, "version: " * yaml(edicion))
    isempty(doi) || push!(l, "doi: " * yaml(doi))
    isempty(web) || push!(l, "url: " * yaml(web))
    if !isempty(licencias)
        push!(l, "license:"); append!(l, ["  - " * yaml(x) for x in unique(licencias)])
    end
    isempty(palabras) || (push!(l, "keywords:"); append!(l, ["  - " * yaml(p) for p in palabras]))
    isempty(resumen) || push!(l, "abstract: " * yaml(resumen))
    # (la cita PREFERIDA: el códice como un libro)
    append!(l, ["preferred-citation:", "  type: book", "  title: " * yaml(titulo)])
    isempty(a) || (push!(l, "  authors:"); append!(l, autores("  ")))
    anio === nothing || push!(l, "  year: " * anio.match)
    isempty(edicion) || push!(l, "  edition: " * yaml(edicion))
    isempty(doi) || push!(l, "  doi: " * yaml(doi))
    isempty(web) || push!(l, "  url: " * yaml(web))
    isempty(idioma) || push!(l, "  languages:", "    - " * yaml(first(idioma, 2)))
    return join(l, "\n") * "\n"
end

"""
    apartar_piezas(raiz, scripts) -> (los que van en todas las páginas, (; comunes, propias))

De los scripts propios del códice ([web] scripts), los de sus PIEZAS interactivas (los de md/libro/piezas/): `propias`, qué
fichero trae cada pieza (por lo que registra: `libroPiezas.crear('nombre'` o `.registrar('nombre'`), y `comunes`, los que
no registran ninguna (lo que comparten). Se piden al usarlas (md/piezas.js), no en todas las páginas. Si ninguno registra
nada, no se aparta ninguno.
"""
function apartar_piezas(raiz, scripts)
    comunes, propias, demas = String[], Pair{String, String}[], String[]
    for s in scripts
        f = joinpath(raiz, s)
        if !startswith(s, "md/libro/piezas/") || !isfile(f)
            push!(demas, s)
            continue
        end
        # (sin sus comentarios: el de la cabecera suele llevar un ejemplo)
        codigo = replace(read(f, String), r"/\*.*?\*/"s => "", r"^\s*//.*$"m => "")
        nombres = unique(lowercase(m[2]) for m in eachmatch(r"\.(?:registrar|crear)\(\s*(['\"`])([^'\"`]+)\1", codigo))
        isempty(nombres) ? push!(comunes, s) : append!(propias, [n => s for n in nombres])
    end
    isempty(propias) && return scripts, (; comunes = String[], propias)
    return demas, (; comunes, propias)
end

"""
    lineas_esperadas(raiz) -> (cambios, afiliacion)

Lo que tiene que haber: una lista de (fichero, patrón de la línea, línea que debe haber, qué es), y la afiliación (que
`revisar` pone en la línea de tras el autor: por su sitio, no por su forma).
"""
function lineas_esperadas(raiz)
    c = configuracion_libro(raiz)
    d(s, k) = texto_python(dato(c, s, k))
    titulo, subtitulo = d("libro", "titulo"), d("libro", "subtitulo")
    autor, autor_url, afiliacion = d("libro", "autor"), d("libro", "autor_url"), d("libro", "afiliacion")
    anio, idioma = d("libro", "anio"), d("libro", "idioma")
    lic_textos, lic_codigo = d("libro", "licencia_textos"), d("libro", "licencia_codigo")
    campos = ["titulo" => titulo, "librerias" => carpeta_relativa(raiz, "librerias"), "clave" => d("libro", "nombre_clave"),
              "idioma" => (isempty(idioma) ? "es" : idioma), "autor" => autor, "anio" => anio, "licencia_textos" => lic_textos,
              "licencia_textos_url" => url_licencia(lic_textos, idioma), "licencia_codigo" => lic_codigo]
    # ([web] scripts y estilos: los scripts y las hojas de estilo propios del libro —en md/libro/—, que tema.js carga en
    # todas las páginas, tras los del sistema; sin ellos, la línea no los lleva)
    lenguajes = lenguajes_codigo(raiz)
    # ([codigo.<lenguaje>] solo_servidor: los módulos que el navegador no puede ejecutar —md/ejecutable.js—)
    modulos(l) = (tabla = get(get(c, "codigo", Dict()), l, nothing); v = tabla isa AbstractDict ? get(tabla, "solo_servidor", []) : [];
                  v isa AbstractVector ? [string(m) for m in v if occursin(r"^[A-Za-z_][A-Za-z0-9_.]*$", string(m))] : String[])
    solo_servidor = filter(p -> !isempty(p[2]), [l => modulos(l) for (l, _) in lenguajes])
    lista(k) = [string(s) for s in (verdadero(dato(c, "web", k)) ? dato(c, "web", k) : []) if verdadero(s)]
    scripts, estilos = lista("scripts"), lista("estilos")
    scripts, piezas = apartar_piezas(raiz, scripts)
    # ([web] edicion: el PDF y el EPUB del códice entero, en descargas/ —herramientas/edicion/edicion.jl—, que la portada
    # ofrece: md/descargas.js)
    descargas = [lowercase(f) for f in lista("edicion") if lowercase(f) in ("pdf", "epub")]
    # ([estilo]: el color de acento; solo colores CSS sencillos, que van tal cual a una hoja de estilo)
    acento, suave = color_css(d("estilo", "acento")), color_css(d("estilo", "acento_suave"))
    !isempty(acento) && isempty(suave) && (suave = "color-mix(in srgb, $acento 30%, white)")
    # ([web] url y [asistente]: la pregunta que el lector copia para un chat —md/asistente.js— se presenta como la que
    # manda el servidor del códice, y enlaza los fragmentos a la web publicada)
    # ([anotaciones] hypothesis: el botón «Anotaciones» de las páginas, md/anotaciones.js)
    hypothesis = lowercase(d("anotaciones", "hypothesis")) in ("sí", "si", "true") ? "1" : ""
    opcionales = [k => v for (k, v) in ("acento" => acento, "acento_suave" => suave, "web" => d("web", "url"),
                                        "asistente" => d("asistente", "descripcion"), "lectores" => d("asistente", "lectores"),
                                        "hypothesis" => hypothesis,
                                        # ([cita]: «Citar» del pie, md/citar.js: el autor como «Apellidos, Nombre» y el DOI)
                                        "cita_autor" => (na = nombre_autor(autor, d("cita", "apellidos"));
                                                         isempty(na[2]) ? "" : join(filter(!isempty, [na[2], na[1]]), ", ")),
                                        "doi" => d("cita", "doi"), "edicion" => d("libro", "edicion"),
                                        # ([web] glosario = "no": sin el glosario emergente, md/glosario.js)
                                        "glosario" => lowercase(d("web", "glosario")) in ("no", "false") ? "no" : "")
                  if !isempty(v)]
    # ([portal] bibliotecas —sin ella, la del sistema—: de cuáles se acepta la barra de un itinerario, md/itinera.js)
    bibliotecas = [startswith(b, "https://") ? rstrip(b, '/') * "/" : "" for b in string.(verdadero(dato(c, "portal", "bibliotecas")) ? dato(c, "portal", "bibliotecas") : [])]
    filter!(!isempty, bibliotecas)
    if isempty(bibliotecas)
        s = joinpath(raiz, "sistema.toml")
        b = isfile(s) ? string(get(get(TOML.parsefile(s), "portal", Dict()), "web", "")) : ""
        startswith(b, "https://") && push!(bibliotecas, rstrip(b, '/') * "/")
    end
    linea_libro = "var LIBRO = {" * join(["$k: '$(js(v))'" for (k, v) in vcat(campos, opcionales)], ", ") *
                  (isempty(scripts) ? "" : ", scripts: [" * join(["'$(js(s))'" for s in scripts], ", ") * "]") *
                  # (las piezas interactivas propias, que md/piezas.js pide solo en las páginas que las usan)
                  (isempty(piezas.propias) ? "" : ", piezas: {comunes: [" * join(["'$(js(s))'" for s in piezas.comunes], ", ") * "], propias: {" *
                      join(["'$(js(n))': '$(js(s))'" for (n, s) in piezas.propias], ", ") * "}}") *
                  (isempty(estilos) ? "" : ", estilos: [" * join(["'$(js(s))'" for s in estilos], ", ") * "]") *
                  (isempty(bibliotecas) ? "" : ", bibliotecas: [" * join(["'$(js(b))'" for b in bibliotecas], ", ") * "]") *
                  (isempty(descargas) ? "" : ", descargas: [" * join(["'$f'" for f in descargas], ", ") * "]") *
                  # (los LENGUAJES del código, solo si hay más de uno o el principal no es Julia: el de cada bloque ejecutable y la carpeta de sus
                  #  librerías —md/ejecutable.js—; el primero es el principal)
                  (first.(lenguajes) == ["julia"] ? "" : ", lenguajes: {" *
                      join(["$(replace(l, r"[^a-z0-9]" => "")): '$(js(d["librerias"]))'" for (l, d) in lenguajes], ", ") * "}") *
                  (isempty(solo_servidor) ? "" : ", solo_servidor: {" *
                      join(["$(replace(l, r"[^a-z0-9]" => "")): [" * join(["'$(js(m))'" for m in ms], ", ") * "]" for (l, ms) in solo_servidor], ", ") * "}") * "};"
    # El mapa no carga md/tema.js: su color, en una línea <style> (vacía si el libro usa el del sistema)
    estilo_mapa = "<style id=\"estilo-libro\">" *
                  (isempty(acento) ? "" : "html:root { --acento: $acento; --acento-claro: $suave; --acento-suave: $suave; }") * "</style>"
    # (y los datos del libro que necesitan los scripts del lector que carga el mapa —md/almacen.js, md/avance.js: la clave
    #  con la que se guarda lo del lector—, en una línea <script>)
    datos_mapa = "<script id=\"libro-datos\">window.LIBRO = window.LIBRO || {" *
                 join(["$k: '$(js(v))'" for (k, v) in ["clave" => d("libro", "nombre_clave"), "titulo" => titulo,
                                                        "idioma" => (isempty(idioma) ? "es" : idioma), "web" => d("web", "url")]
                       if !isempty(v)], ", ") * "};</script>"
    derechos = (!isempty(anio) || !isempty(autor)) ? "© " * join(filter(!isempty, [anio, autor]), " ") * " · " : ""
    u = url_licencia(lic_textos, idioma)
    textos = isempty(u) ? lic_textos : "<a href=\"$u\" rel=\"license\">$lic_textos</a>"
    # (las palabras, con data-t: md/idioma.js las pone en el idioma del códice)
    lang = isempty(idioma) ? "es" : idioma
    pie_mapa = "  <p class=\"licencia\">$(derechos)<span data-t>Textos:</span> $textos · <span data-t>Código:</span> " *
               "<a href=\"../LICENSE\">$lic_codigo</a> · Cytoscape.js (MIT) · <a href=\"../LICENCIA.md\" data-t>Detalles</a></p>"
    cambios = Any[
        ("md/tema.js", r"^var LIBRO = \{titulo: .*\};$", linea_libro, ta("datos del libro para las páginas (título, autor, licencias…)")),
        ("Mapa/index.html", r"^\s*<p class=\"licencia\">.*</p>\s*$", pie_mapa, ta("pie de licencia del mapa")),
        ("Mapa/index.html", r"^<html lang=\"[^\"]*\">\s*$", "<html lang=\"$lang\">", ta("idioma del mapa")),
        # (en un libro anterior a esta línea no está: se pone tras la de mapa.css)
        ("Mapa/index.html", r"^<style id=\"estilo-libro\">.*</style>\s*$", estilo_mapa, ta("color de acento del mapa"),
         r"^<link rel=\"stylesheet\" href=\"mapa\.css\">"),
        ("Mapa/index.html", r"^<script id=\"libro-datos\">.*</script>\s*$", datos_mapa, ta("datos del libro para el mapa (lo del lector)"),
         r"^<style id=\"estilo-libro\">"),
        ("index.html", r"^# .*$", "# $titulo", ta("título de la portada"))]
    # (la página de un curso montado desde un itinerario: su primera línea, con el lang del códice, que markdeep usa
    #  para sus propios textos, «Tabla de Contenidos»/«Contents»…)
    curso = joinpath(raiz, "Mapa", "curso.html")
    if isfile(curso)
        l1 = rstrip(first(split(read(curso, String), '\n')))
        push!(cambios, ("Mapa/curso.html", r"^<meta charset=\"utf-8\" lang=\"", replace(l1, r"lang=\"[^\"]*\"" => "lang=\"$lang\""; count = 1),
                        ta("idioma de la página de los cursos montados")))
    end
    if !isempty(subtitulo)
        push!(cambios, ("index.html", r"^<div class=\"portada-sub\">(?!.*afiliacion).*</div>\s*$",   # (la primera: la de la afiliación va tras el autor)
                        "<div class=\"portada-sub\">$subtitulo</div>", ta("subtítulo de la portada")))
    end
    if !isempty(autor)
        enlace = isempty(autor_url) ? autor : "<a href=\"$autor_url\">$autor</a>"
        push!(cambios, ("index.html", r"^<div class=\"portada-autor\">.*</div>\s*$", "<div class=\"portada-autor\">$enlace</div>",
                        ta("autor de la portada")))
    end
    return cambios, afiliacion
end

"""
    revisar(raiz = RAIZ_SISTEMA; escribir = true) -> Vector{String}

Lo que no coincide con libro.toml (y, con `escribir`, lo corrige). Vacío si todo está al día.
"""
function revisar(raiz = RAIZ_SISTEMA; escribir::Bool = true)
    cambios, afiliacion = lineas_esperadas(raiz)
    distintos = String[]
    por_fichero = Pair{String, Vector{Any}}[]                    # (en el orden en que aparecen)
    for c in cambios
        f, patron, linea, que = c
        tras = length(c) >= 5 ? c[5] : nothing                 # dónde ponerla si falta (si no, solo se avisa)
        i = findfirst(p -> p.first == f, por_fichero)
        i === nothing ? push!(por_fichero, f => Any[(patron, linea, que, tras)]) :
                        push!(por_fichero[i].second, (patron, linea, que, tras))
    end
    for (f, cs) in por_fichero
        ruta = joinpath(raiz, f)
        isfile(ruta) || (push!(distintos, ta("{fichero}: no existe"; fichero = f)); continue)
        texto = read(ruta, String)
        nl = occursin("\r\n", texto) ? "\r\n" : "\n"
        lineas = split(texto, nl)
        tocado = false
        for (patron, linea, que, tras) in cs
            k = findfirst(l -> occursin(patron, l), lineas)
            if k === nothing && tras !== nothing
                a = findfirst(l -> occursin(tras, l), lineas)
                if a !== nothing
                    push!(distintos, ta("{fichero}: {que}: falta la línea; se añade «{linea}»"; fichero = f, que = que, linea = first(linea, 80)))
                    insert!(lineas, a + 1, linea)
                    tocado = true
                    continue
                end
            end
            k === nothing && (push!(distintos, ta("{fichero}: no encuentro la línea del {que}"; fichero = f, que = que)); continue)
            if rstrip(lineas[k]) != linea
                push!(distintos, ta("{fichero}: {que}: «{antes}» → «{despues}»"; fichero = f, que = que, antes = first(strip(lineas[k]), 80), despues = first(linea, 80)))
                lineas[k] = linea
                tocado = true
            end
        end
        escribir && tocado && write(ruta, join(lineas, nl))
    end
    # CITATION.cff, entero (no es del autor: se escribe desde libro.toml)
    cff = citation_cff(raiz)
    ruta_cff = joinpath(raiz, "CITATION.cff")
    if !isempty(cff) && (!isfile(ruta_cff) || replace(read(ruta_cff, String), "\r\n" => "\n") != cff)
        push!(distintos, isfile(ruta_cff) ? ta("CITATION.cff: no está al día con libro.toml") : ta("CITATION.cff: falta (cómo citar el códice)"))
        if escribir
            write(ruta_cff * ".tmp", cff)
            reemplazar_fichero(ruta_cff * ".tmp", ruta_cff)
        end
    end
    # La afiliación: la línea portada-sub JUSTO TRAS LA DEL AUTOR (la del subtítulo, con la misma clase, va antes); si
    # no está, se añade ahí. (Por su sitio, no por su forma: las dos líneas son iguales salvo el texto.)
    ruta = joinpath(raiz, "index.html")
    if isfile(ruta)
        texto = read(ruta, String)
        nl = occursin("\r\n", texto) ? "\r\n" : "\n"
        lineas = split(texto, nl)
        a = findfirst(l -> occursin(r"^<div class=\"portada-autor\">", l), lineas)
        linea = "<div class=\"portada-sub\">$afiliacion</div>"
        tocado = false
        if a === nothing
            isempty(afiliacion) || push!(distintos, ta("index.html: no encuentro la línea del autor de la portada (la afiliación va tras ella)"))
        elseif a < length(lineas) && occursin(r"^<div class=\"portada-sub\">.*</div>\s*$", lineas[a + 1])
            if rstrip(lineas[a + 1]) != linea
                push!(distintos, ta("index.html: afiliación de la portada: «{antes}» → «{despues}»"; antes = first(strip(lineas[a + 1]), 80), despues = first(linea, 80)))
                lineas[a + 1] = linea; tocado = true
            end
        elseif !isempty(afiliacion)
            push!(distintos, ta("index.html: afiliación de la portada: falta la línea; se añade «{linea}»"; linea = first(linea, 80)))
            insert!(lineas, a + 1, linea); tocado = true
        end
        escribir && tocado && write(ruta, join(lineas, nl))
    end
    return distintos
end

function main(args)
    comprobar = "--comprobar" in args
    d = revisar(RAIZ_SISTEMA; escribir = !comprobar)
    if isempty(d)
        println(ta("Todo coincide con libro.toml."))
    else
        println(comprobar ? ta("No coincide con libro.toml:") : ta("Cambiado según libro.toml:"))
        foreach(x -> println("  - ", x), d)
    end
    return comprobar && !isempty(d) ? 1 : 0
end

end # module Aplicar

abspath(PROGRAM_FILE) == (@__FILE__) && exit(Aplicar.main(ARGS))
