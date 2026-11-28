#=
aplicar.jl — escribe en los ficheros ESTÁTICOS lo que dice libro.toml (PLAN_PANEL.md, fase 6 bis; en Julia desde
PLAN_SISTEMA_JULIA.md, F1: hace lo mismo que aplicar.py)

Casi todo lee libro.toml al arrancar (el servidor del libro, el paquete, las herramientas), pero algunas cosas tienen que
estar escritas en ficheros que el navegador carga tal cual, antes de poder leer nada:

  - md/tema.js:  var LIBRO = {titulo, librerias, clave, autor, anio, licencias…, scripts}: la barra superior y el pie de
                 licencia de todas las páginas, la carpeta de las librerías (ayuda y bloques ejecutables), el nombre del
                 paquete y los scripts propios del libro
  - index.html:  el «# título», el subtítulo, el autor (con su enlace) y la afiliación de la portada
  - Mapa/index.html: la línea de licencia de su ventana de ayuda (el mapa no carga md/tema.js)

    julia --project=Julia/Servidor herramientas/configuracion/aplicar.jl              escribe lo que no coincida
    julia --project=Julia/Servidor herramientas/configuracion/aplicar.jl --comprobar  solo dice qué no coincide (código 1)

Desde el panel: `Aplicar.revisar(raiz; escribir)`. Solo toca esas líneas: el resto de la portada es del autor.
=#
isdefined(Main, :Comun) || Base.include(Main, joinpath(@__DIR__, "..", "comun", "Comun.jl"))

module Aplicar

using Main.Comun

js(s) = replace(string(s), "\\" => "\\\\", "'" => "\\'")

"El enlace de una licencia Creative Commons («CC BY-NC-SA 4.0» → creativecommons.org/…/deed.es); otra, ninguno."
function url_licencia(nombre, idioma)
    m = match(r"^CC (BY(?:-[A-Z]{2})*) (\d\.\d)$", strip(string(nombre)))
    m === nothing && return ""
    return "https://creativecommons.org/licenses/$(lowercase(m[1]))/$(m[2])/deed.$(first(string(idioma), 2))"
end

"""
    lineas_esperadas(raiz) -> (cambios, afiliacion)

Lo que tiene que haber: una lista de (fichero, patrón de la línea, línea que debe haber, qué es), y la afiliación (que
solo se comprueba).
"""
function lineas_esperadas(raiz)
    c = configuracion_libro(raiz)
    d(s, k) = texto_python(dato(c, s, k))
    titulo, subtitulo = d("libro", "titulo"), d("libro", "subtitulo")
    autor, autor_url, afiliacion = d("libro", "autor"), d("libro", "autor_url"), d("libro", "afiliacion")
    anio, idioma = d("libro", "anio"), d("libro", "idioma")
    lic_textos, lic_codigo = d("libro", "licencia_textos"), d("libro", "licencia_codigo")
    campos = ["titulo" => titulo, "librerias" => carpeta_relativa(raiz, "librerias"), "clave" => d("libro", "nombre_clave"),
              "autor" => autor, "anio" => anio, "licencia_textos" => lic_textos,
              "licencia_textos_url" => url_licencia(lic_textos, idioma), "licencia_codigo" => lic_codigo]
    # ([web] scripts: los scripts propios del libro, que tema.js carga en todas las páginas; sin ellos, la línea no los lleva)
    scripts = [string(s) for s in (verdadero(dato(c, "web", "scripts")) ? dato(c, "web", "scripts") : []) if verdadero(s)]
    linea_libro = "var LIBRO = {" * join(["$k: '$(js(v))'" for (k, v) in campos], ", ") *
                  (isempty(scripts) ? "" : ", scripts: [" * join(["'$(js(s))'" for s in scripts], ", ") * "]") * "};"
    derechos = (!isempty(anio) || !isempty(autor)) ? "© " * join(filter(!isempty, [anio, autor]), " ") * " · " : ""
    u = url_licencia(lic_textos, idioma)
    textos = isempty(u) ? lic_textos : "<a href=\"$u\" rel=\"license\">$lic_textos</a>"
    pie_mapa = "  <p class=\"licencia\">$(derechos)Textos: $textos · Código: <a href=\"../LICENSE\">$lic_codigo</a> · " *
               "Cytoscape.js (MIT) · <a href=\"../LICENCIA.md\">Detalles</a></p>"
    cambios = Any[
        ("md/tema.js", r"^var LIBRO = \{titulo: .*\};$", linea_libro, "datos del libro para las páginas (título, autor, licencias…)"),
        ("Mapa/index.html", r"^\s*<p class=\"licencia\">.*</p>\s*$", pie_mapa, "pie de licencia del mapa"),
        ("index.html", r"^# .*$", "# $titulo", "título de la portada")]
    if !isempty(subtitulo)
        push!(cambios, ("index.html", r"^<div class=\"portada-sub\">(?!Dpto)(?!.*afiliacion).*</div>\s*$",
                        "<div class=\"portada-sub\">$subtitulo</div>", "subtítulo de la portada"))
    end
    if !isempty(autor)
        enlace = isempty(autor_url) ? autor : "<a href=\"$autor_url\">$autor</a>"
        push!(cambios, ("index.html", r"^<div class=\"portada-autor\">.*</div>\s*$", "<div class=\"portada-autor\">$enlace</div>",
                        "autor de la portada"))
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
    for (f, patron, linea, que) in cambios
        i = findfirst(p -> p.first == f, por_fichero)
        i === nothing ? push!(por_fichero, f => Any[(patron, linea, que)]) : push!(por_fichero[i].second, (patron, linea, que))
    end
    for (f, cs) in por_fichero
        ruta = joinpath(raiz, f)
        isfile(ruta) || (push!(distintos, "$f: no existe"); continue)
        texto = read(ruta, String)
        nl = occursin("\r\n", texto) ? "\r\n" : "\n"
        lineas = split(texto, nl)
        tocado = false
        for (patron, linea, que) in cs
            k = findfirst(l -> occursin(patron, l), lineas)
            k === nothing && (push!(distintos, "$f: no encuentro la línea del $que"); continue)
            if rstrip(lineas[k]) != linea
                push!(distintos, "$f: $que: «$(first(strip(lineas[k]), 80))» → «$(first(linea, 80))»")
                lineas[k] = linea
                tocado = true
            end
        end
        escribir && tocado && write(ruta, join(lineas, nl))
    end
    # La afiliación (la segunda línea portada-sub, tras el autor): solo se avisa
    portada = read(joinpath(raiz, "index.html"), String)
    !isempty(afiliacion) && !occursin(afiliacion, portada) &&
        push!(distintos, "index.html: la afiliación «$afiliacion» no aparece en la portada (cámbiala a mano)")
    return distintos
end

function main(args)
    comprobar = "--comprobar" in args
    d = revisar(RAIZ_SISTEMA; escribir = !comprobar)
    if isempty(d)
        println("Todo coincide con libro.toml.")
    else
        println(comprobar ? "No coincide con libro.toml:" : "Cambiado según libro.toml:")
        foreach(x -> println("  - ", x), d)
    end
    return comprobar && !isempty(d) ? 1 : 0
end

end # module Aplicar

abspath(PROGRAM_FILE) == (@__FILE__) && exit(Aplicar.main(ARGS))
