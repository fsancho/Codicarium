#=
actualizar_cursos.jl — el manifiesto del códice y el registro de los cursos que lo usan
(En Julia desde PLAN_SISTEMA_JULIA.md, F1: hace lo mismo que actualizar_cursos.py.)

El códice es un recurso compartido; cada curso que lo usa es un ITINERARIO sobre él (Cursos/<id>/curso.json) con su
página (Cursos/<id>/index.html). Este programa:

  1. escribe libro.json (raíz): el MANIFIESTO del códice, su «API» estática: título, edición, web, bloques y unidades
     (con su página y su descripción) y dónde están el mapa de conceptos y el registro de cursos;
  2. valida cada Cursos/<id>/curso.json (campos obligatorios, unidades que existen) y escribe su copia
     Cursos/<id>/curso.js (las páginas abiertas como fichero no pueden leer un JSON con fetch);
  3. escribe el REGISTRO Cursos/cursos.json (y cursos.js): los cursos que usan el códice.

    julia --project=Julia/Servidor herramientas/cursos/actualizar_cursos.jl

Las unidades salen de Mapa/conceptos.json (el mapa las toma de la portada): ejecutar después de añadir o renombrar un
capítulo (y de actualizar_mapa). Formato y uso, en Cursos/README.md. Desde el panel: `ActualizarCursos.actualizar(raiz)`.
=#
isdefined(Main, :Comun) || Base.include(Main, joinpath(@__DIR__, "..", "comun", "Comun.jl"))

module ActualizarCursos

using Main.Comun
using Dates

const OBLIGATORIOS = ["id", "titulo", "corto", "titulacion", "institucion", "periodo", "estado", "itinerario"]
const SEP = Sys.iswindows() ? "\\" : "/"          # (los mensajes nombran los cursos como glob de Python: Cursos\x\curso.json)

function escribir_json(raiz, ruta, datos, variable = nothing; tambien_json = true)
    if tambien_json                                  # (el curso.json lo escribe el profesor: no se toca)
        escribir_texto(joinpath(raiz, ruta), json_texto(datos; sangria = 1) * "\n")
    end
    if variable !== nothing
        escribir_texto(joinpath(raiz, ruta[1:end-5] * ".js"),
                       "// Copia de $(basename(replace(ruta, '\\' => '/'))) para las páginas abiertas como fichero. GENERADO por " *
                       "herramientas/cursos/actualizar_cursos.jl: no editar a mano.\n" *
                       "window.$variable = " * json_texto(datos) * ";\n")
    end
end

"Las áreas del códice ([portal] area de libro.toml): una lista; un texto solo (como se escribía antes) vale por una."
areas(v) = v isa AbstractVector ? String[strip(string(x)) for x in v if !isempty(strip(string(x)))] :
           isempty(strip(string(v))) ? String[] : [String(strip(string(v)))]

"""
Las cifras del códice, para su ficha: capítulos (unidades del mapa), conceptos, bloques ejecutables (las vallas
`Julia live` de sus páginas), prácticas (ficheros .jl de la carpeta de prácticas) e imágenes registradas.
"""
function cifras(raiz, mapa)
    bloques = 0
    for u in mapa["unidades"]
        p = joinpath(raiz, "Temas", u["pagina"])
        isfile(p) || continue
        bloques += count(_ -> true, eachmatch(r"^[ \t]*(?:~{3,}|`{3,})[ \t]*julia(?:[ \t]+\w+)*[ \t]+live\b"mi, read(p, String)))
    end
    dir = joinpath(raiz, carpeta_relativa(raiz, "practicas"))
    practicas = isdir(dir) ? count(f -> endswith(f, ".jl"), (f for (_, _, fs) in walkdir(dir) for f in fs)) : 0
    creditos = joinpath(raiz, "img", "creditos.json")
    return objeto("capitulos" => length(mapa["unidades"]), "conceptos" => length(get(mapa, "conceptos", Any[])),
                  "bloques_ejecutables" => bloques, "practicas" => practicas,
                  "imagenes" => isfile(creditos) ? length(leer_json(creditos)) : 0)
end

"""
    actualizar(raiz = RAIZ_SISTEMA; io = stdout) -> Vector{String}

Escribe libro.json, la copia .js de cada curso y el registro de cursos; cuenta lo hecho en `io` y devuelve los errores.
"""
function actualizar(raiz = RAIZ_SISTEMA; io = stdout)
    errores = String[]
    # ── 1. El manifiesto del códice ──
    mapa = leer_json(joinpath(raiz, "Mapa", "conceptos.json"))
    c = configuracion_libro(raiz)
    d(s, k) = dato(c, s, k)
    titulo = d("libro", "titulo")
    portada = replace(read(joinpath(raiz, "index.html"), String), "\r\n" => "\n", "\r" => "\n")
    descripciones = Dict{String, String}()
    for m in eachmatch(r"<a class=\"tarjeta\" href=\"\./Temas/([^\"]+)\"><span class=\"num\">[^<]*</span><span class=\"tit\">[^<]*</span><span class=\"desc\">([^<]*)</span>", portada)
        descripciones[m[1]] = desescapar_html(m[2])
    end
    desc(pagina) = get(descripciones, pagina, get(descripciones, replace(pagina, "/index.html" => "/"), ""))
    unidades = [objeto("id" => u["id"], "titulo" => u["titulo"], "bloque" => u["bloque"], "numero" => u["numero"],
                       "pagina" => "Temas/" * u["pagina"], "descripcion" => desc(u["pagina"])) for u in mapa["unidades"]]
    subtitulo = texto_python(d("libro", "subtitulo"))
    libro = objeto(
        "titulo" => titulo,
        "autor" => d("libro", "autor"),
        "descripcion" => rstrip(strip(replace(replace(subtitulo, r"<[^>]+>" => " "), r"\s+" => " ")), '.'),
        "licencia" => objeto("textos" => d("libro", "licencia_textos"), "codigo" => d("libro", "licencia_codigo"), "detalles" => "LICENCIA.md"),
        "edicion" => d("libro", "edicion"),
        "web" => d("web", "url"),
        "generado" => string(today()),
        "idioma" => string(dato(c, "libro", "idioma", "es")),
        # (la FICHA del códice en el portal de códices —PLAN.md §3, fase 4—: lo que dice [portal] de libro.toml y sus cifras)
        "portal" => objeto("area" => areas(dato(c, "portal", "area", String[])),
                           "palabras" => String[string(x) for x in dato(c, "portal", "palabras", String[])],
                           "portada" => string(dato(c, "portal", "portada", ""))),
        "cifras" => cifras(raiz, mapa),
        "bloques" => mapa["bloques"],
        "unidades" => unidades,
        # (solo los recursos que tiene ESTE códice: los demás, ni se nombran)
        "recursos" => objeto([k => v for (k, v) in ("mapa_conceptos" => "Mapa/conceptos.json", "cursos" => "Cursos/cursos.json",
                                                    "ejercicios" => "Compl/Ejercicios/index.html",
                                                    "proyectos" => carpeta_relativa(raiz, "proyectos") * "/index.html",
                                                    "librerias" => carpeta_relativa(raiz, "librerias") * "/",
                                                    "empieza" => "Julia/empieza.html")
                              if ispath(joinpath(raiz, v))]...))
    escribir_json(raiz, "libro.json", libro, "LIBRO_MANIFIESTO")
    ids = Set(u["id"] for u in unidades)
    catalogo = Set(it["id"] for it in get(leer_json(joinpath(raiz, "Mapa", "itinerarios.json")), "itinerarios", []))

    # ── 2. Los cursos ──
    registro = Any[]
    cursos = joinpath(raiz, "Cursos")
    for carpeta in (isdir(cursos) ? sort(readdir(cursos)) : String[])
        startswith(carpeta, ".") && continue
        isfile(joinpath(cursos, carpeta, "curso.json")) || continue
        f = join(["Cursos", carpeta, "curso.json"], SEP)
        cur = try
            leer_json(joinpath(cursos, carpeta, "curso.json"))
        catch e
            push!(errores, "$f: no es un JSON válido ($(sprint(showerror, e)))"); continue
        end
        for campo in OBLIGATORIOS
            haskey(cur, campo) || push!(errores, "$f: falta el campo \"$campo\"")
        end
        get(cur, "id", nothing) == carpeta ||
            push!(errores, "$f: el id (\"$(texto_python(get(cur, "id", nothing)))\") debe coincidir con el nombre de su carpeta (\"$carpeta\")")
        vistas = String[]
        for g in get(cur, "itinerario", []), u in get(g, "unidades", [])
            u in ids || push!(errores, "$f: la unidad \"$u\" no existe en el códice (ver libro.json)")
            push!(vistas, u)
        end
        repetidas = sort(unique([u for u in vistas if count(==(u), vistas) > 1]))
        isempty(repetidas) || push!(errores, "$f: unidades repetidas en el itinerario: " * join(repetidas, ", "))
        # Los itinerarios del catálogo del mapa que recomienda (opcional): ids de Mapa/itinerarios.json
        for it in get(cur, "itinerarios", [])
            it in catalogo || push!(errores, "$f: el itinerario \"$it\" no está en el catálogo (Mapa/itinerarios.json)")
        end
        isfile(joinpath(cursos, carpeta, "index.html")) || push!(errores, "Cursos/$carpeta/index.html: falta la página del curso")
        escribir_json(raiz, f, cur, "LIBRO_CURSO"; tambien_json = false)
        r = Objeto()
        for k in ["id", "titulo", "corto", "titulacion", "institucion", "periodo", "estado", "profesores", "descripcion"]
            r[k] = get(cur, k, nothing)
        end
        r["pagina"] = "Cursos/$carpeta/index.html"
        r["unidades"] = length(vistas)
        push!(registro, r)
    end

    escribir_json(raiz, "Cursos/cursos.json", objeto("libro" => titulo, "cursos" => registro), "LIBRO_CURSOS")
    println(io, "libro.json: $(length(unidades)) unidades en $(length(mapa["bloques"])) bloques")
    for r in registro
        println(io, "  curso $(r["id"]): $(r["unidades"]) unidades ($(texto_python(r["estado"])))")
    end
    println(io, "\nERRORES ($(length(errores)))")
    foreach(e -> println(io, "  ", e), errores)
    return errores
end

main(args) = isempty(actualizar()) ? 0 : 1

end # module ActualizarCursos

abspath(PROGRAM_FILE) == (@__FILE__) && exit(ActualizarCursos.main(ARGS))
