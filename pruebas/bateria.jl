# bateria.jl — la BATERÍA DE PRUEBAS del sistema: lo que hay que pasar antes de propagar un cambio a los códices.
#
#   julia --project=Julia/Servidor pruebas/bateria.jl [<códice>] [--rapida] [--solo=a,b] [--conservar]
#
# Prueba el sistema de ESTE repositorio (tal como está, también lo que aún no tiene commit) sobre un códice: el de ejemplo
# (sin <códice>) u otro (p. ej. ../HowACodexIsMade, el tutorial en inglés), al que se le pone encima el sistema de aquí,
# como haría actualizar_sistema.jl. Trabaja SIEMPRE EN UNA COPIA, en una carpeta temporal (los ficheros que ve git,
# también los nuevos sin commit): el códice de verdad no se toca. --conservar deja la copia para mirarla.
#
# Las pruebas, en orden (--solo=sintaxis,editor… para hacer solo unas; --rapida, sin las tres lentas):
#   sintaxis      todo el Julia se lee (Meta.parseall) y todo el JavaScript también (node --check)
#   json          todos los .json se leen
#   traducciones  no falta ninguna traducción (herramientas/idiomas/traducciones.jl --estricto)
#   editor        los capítulos del índice, sin avisos del editor del panel (Editor.comprobar)
#   choques       ningún choque de nombres entre las librerías
#   regenerar     lo que se deriva solo se rehace sin errores (la configuración, el índice, el mapa sin anclas, la ayuda,
#                 el índice del asistente, los cursos, las imágenes, la bibliografía)…
#   idempotencia  …y sale IGUAL que lo que tiene el códice (salvo las fechas de generación): si difiere, o el códice no
#                 estaba al día o una herramienta ha cambiado lo que escribe
#   resultados    (lenta) los bloques de todas las páginas se ejecutan y las soluciones de los ejercicios pasan sus pruebas
#                 (guardar_resultados.jl); dice qué salidas han cambiado respecto a las guardadas
#   practicas     (lenta) todas las prácticas se ejecutan (Julia, Python con uv y JavaScript con Node)
#   paginas       (lenta) cada página, dibujada en Chrome, sin errores de la consola, enlaces rotos, fórmulas que MathJax
#                 no entiende, marcado sin convertir ni referencias sin resolver (herramientas/comprobar/paginas.jl)
#
# Al final, una tabla con cada prueba (✓, ✗ o «aviso») y lo que ha tardado; sale con 1 si alguna falla. Lo que dice cada
# herramienta queda en <copia>/../bateria.log. Necesita Node 22+ y Chrome (o Edge), como las herramientas que llama.
#
# Es de ESTE repositorio (pruebas/ no viaja a los códices).

include(joinpath(@__DIR__, "..", "herramientas", "comun", "Comun.jl"))
include(joinpath(@__DIR__, "..", "herramientas", "nuevo_libro", "sistema_libro.jl"))
using .Comun, .SistemaLibro, JSON, Dates

const SISTEMA = normpath(joinpath(@__DIR__, ".."))
const LENTAS = ["resultados", "practicas", "paginas"]
const TODAS = ["sintaxis", "json", "traducciones", "editor", "choques", "regenerar", "idempotencia", LENTAS...]
const JL = Base.julia_cmd()
# (lo que no se copia ni se compara: lo retirado y lo que se genera para publicar)
const FUERA = r"(^|/)(_antiguos|publicar|descargas|node_modules)/"

mutable struct Resultado
    nombre::String
    estado::Symbol            # :bien, :aviso, :mal, :saltada
    segundos::Float64
    detalle::Vector{String}
end

const LOG = Ref{IO}(stdout)

"Ejecuta una orden en la copia; su salida, al registro. Devuelve (código de salida, salida)."
function orden(cmd, dir; entorno = Pair{String,String}[])
    buf = IOBuffer()
    t = time()
    p = run(pipeline(ignorestatus(addenv(Cmd(cmd; dir = dir), entorno...)); stdout = buf, stderr = buf))
    s = String(take!(buf))
    println(LOG[], "\n\$ ", join(cmd.exec, " "), "   (en ", dir, ")\n", s, "→ salida ", p.exitcode, " en ", round(Int, time() - t), " s")
    flush(LOG[])
    return p.exitcode, s
end
herramienta(ruta, args...; dir, entorno = Pair{String,String}[]) =
    orden(`$JL --startup-file=no --project=Julia/Servidor $ruta $(collect(args))`, dir; entorno)

# ── La copia ──

ficheros_de(raiz) = sort([String(x) for x in split(read(`git -C $raiz ls-files -z --cached --others --exclude-standard`, String), '\0')
                          if !isempty(x) && !occursin(FUERA, x) && isfile(joinpath(raiz, x))])

function copiar(origen, destino, rels)
    for r in rels
        d = joinpath(destino, r)
        mkpath(dirname(d))
        cp(joinpath(origen, r), d; force = true)
    end
end

# ── Las pruebas ──

function prueba_sintaxis(copia)
    mal = String[]
    for (base, _, fs) in walkdir(copia), f in fs
        ruta = joinpath(base, f)
        rel = replace(relpath(ruta, copia), '\\' => '/')
        occursin(FUERA, rel) && continue
        if endswith(f, ".jl")
            e = try Meta.parseall(read(ruta, String); filename = rel) catch err; Expr(:error, sprint(showerror, err)) end
            malo = Ref{Any}(nothing)
            buscar(x) = x isa Expr && (x.head in (:error, :incomplete) ? (malo[] = x) : foreach(buscar, x.args))
            buscar(e)
            malo[] === nothing || push!(mal, rel * ": " * first(replace(string(malo[].args[end]), r"\s+" => " "), 160))
        elseif (endswith(f, ".js") || endswith(f, ".mjs")) && !occursin(r"(^|/)(img|Bibliografia)/|\.salidas\.js$|^md/(ayuda_julia|asistente_indice)\.js$", rel)
            # (los guiones de la portada de una biblioteca llevan sus textos en huecos {{tjs:…}}: se miran con ellos puestos)
            mirado = startswith(rel, "portal/motor/") ? joinpath(mktempdir(), f) : ruta
            mirado == ruta || write(mirado, replace(read(ruta, String), r"\{\{tjs:.*?\}\}(?!\})"s => "\"\"", r"\{\{\w+\}\}" => "0"))
            c, s = orden(`node --check $mirado`, copia)
            c == 0 || push!(mal, rel * ": " * first(replace(s, r"\s+" => " "), 200))
        end
    end
    return isempty(mal) ? (:bien, String[]) : (:mal, mal)
end

function prueba_json(copia)
    mal = String[]
    for (base, _, fs) in walkdir(copia), f in fs
        endswith(f, ".json") || continue
        rel = replace(relpath(joinpath(base, f), copia), '\\' => '/')
        occursin(FUERA, rel) && continue
        try JSON.parsefile(joinpath(base, f)) catch err; push!(mal, rel * ": " * first(sprint(showerror, err), 160)) end
    end
    return isempty(mal) ? (:bien, String[]) : (:mal, mal)
end

function prueba_traducciones(copia)
    c, s = herramienta("herramientas/idiomas/traducciones.jl", "--estricto"; dir = copia)
    faltan = [strip(l) for l in split(s, '\n') if occursin(r"sin traducir: [1-9]|huérfanas: [1-9]", l)]
    return c == 0 && isempty(faltan) ? (:bien, String[]) : (:mal, isempty(faltan) ? [last(s, 400)] : faltan)
end

function prueba_editor(copia)
    guion = """
    include(joinpath(pwd(), "herramientas", "editor", "editor.jl"))
    using JSON
    ind = JSON.parsefile(joinpath(pwd(), "Temas", "indice.json"))
    for parte in get(ind, "partes", []), cap in get(parte, "capitulos", [])
        c = cap["carpeta"]
        isfile(joinpath(pwd(), "Temas", c, "index.html")) || continue
        for a in Editor.comprobar(pwd(), Editor.leer(pwd(), c)["texto"])
            println("AVISO\t", c, "\t", get(a, "linea", ""), "\t", get(a, "texto", get(a, "mensaje", string(a))))
        end
    end
    """
    c, s = orden(`$JL --startup-file=no --project=Julia/Servidor -e $guion`, copia)
    avisos = [replace(l[7:end], '\t' => " · ") for l in split(s, '\n') if startswith(l, "AVISO\t")]
    c == 0 || return (:mal, ["el editor no ha podido comprobar: " * last(s, 300)])
    return isempty(avisos) ? (:bien, String[]) : (:mal, avisos)
end

function prueba_choques(copia)
    c, s = herramienta("herramientas/comprobar/choques.jl"; dir = copia)
    return c == 0 ? (:bien, String[]) : (:mal, [last(s, 600)])
end

# (lo que se deriva solo, en el orden en que se rehace)
const REGENERAR = [
    ("la configuración", "herramientas/configuracion/aplicar.jl", String[]),
    ("el índice", "herramientas/indice/indice.jl", String[]),
    ("el mapa (sin anclas)", "herramientas/mapa/actualizar_mapa.jl", ["--sin-anclas"]),
    ("la ayuda", "herramientas/ayuda/generar_ayuda.jl", String[]),
    ("el índice del asistente", "herramientas/asistente/indice.jl", String[]),
    ("los cursos", "herramientas/cursos/actualizar_cursos.jl", String[]),
    ("el inventario de imágenes", "herramientas/imagenes/inventario.jl", String[]),
    ("los créditos", "herramientas/imagenes/generar_creditos.jl", String[]),
    ("la bibliografía", "herramientas/bibliografia/actualizar_bibliografia.jl", String[]),
]

function prueba_regenerar(copia)
    mal = String[]
    for (que, ruta, args) in REGENERAR
        isfile(joinpath(copia, ruta)) || (push!(mal, "falta " * ruta); continue)
        c, s = herramienta(ruta, args...; dir = copia)
        c == 0 || push!(mal, que * " (" * ruta * "): salida " * string(c) * " · " * first(replace(last(s, 300), r"\s+" => " "), 300))
    end
    return isempty(mal) ? (:bien, String[]) : (:mal, mal)
end

# (para comparar: sin los fines de línea, las fechas de generación ni los tiempos)
normalizar(t) = replace(replace(t, "\r\n" => "\n"),
                        r"\"generado\"\s*:\s*\"[^\"]*\"" => "\"generado\":\"\"",
                        r"\"generado\"\s*:\s*\d+" => "\"generado\":0",
                        # (lo que tardó cada bloque, en las salidas guardadas)
                        r"\"segundos\"\s*:\s*[0-9.eE+-]+" => "\"segundos\":0")

"Los ficheros de la copia que difieren del códice (o que son nuevos), salvo `excepto`."
function diferencias(copia, codice; excepto = Set{String}(), solo = nothing)
    distintos = String[]
    for (base, _, fs) in walkdir(copia), f in fs
        rel = replace(relpath(joinpath(base, f), copia), '\\' => '/')
        (occursin(FUERA, rel) || rel in excepto) && continue
        solo === nothing || solo(rel) || continue
        o = joinpath(codice, rel)
        if !isfile(o)
            push!(distintos, rel * " (nuevo)")
        elseif read(o) != read(joinpath(base, f))
            a, b = read(o, String), read(joinpath(base, f), String)
            normalizar(a) == normalizar(b) || push!(distintos, rel)
        end
    end
    return sort(distintos)
end

function prueba_idempotencia(copia, codice, del_sistema)
    d = diferencias(copia, codice; excepto = del_sistema)
    return isempty(d) ? (:bien, String[]) : (:aviso, ["rehecho, sale distinto: " * x for x in d])
end

"Las páginas con bloques ejecutables (lo que guardar_resultados.jl sabe ejecutar)."
function paginas_con_bloques(copia)
    ps = String[]
    temas = joinpath(copia, "Temas")
    for c in sort(readdir(temas)), f in (isdir(joinpath(temas, c)) ? sort(readdir(joinpath(temas, c))) : String[])
        endswith(f, ".html") || continue
        occursin(r"(~~~~|```)\s*\w+\s+live"i, read(joinpath(temas, c, f), String)) && push!(ps, "Temas/$c/$f")
    end
    return ps
end

function prueba_resultados(copia, codice)
    ps = paginas_con_bloques(copia)
    c, s = orden(`$JL --startup-file=no --project=. Julia/Servidor/guardar_resultados.jl $ps`, copia)
    c == 0 || return (:mal, ["guardar_resultados.jl: salida $c · " * first(replace(last(s, 300), r"\s+" => " "), 300)])
    # (los ejercicios, por su estado: la solución tiene que pasar sus pruebas; un bloque que falla A PROPÓSITO no es un
    #  fallo: si su error cambia, lo dice la comparación de las salidas)
    json = joinpath(dirname(copia), "ejercicios.json")
    c, s = orden(`$JL --startup-file=no --project=. Julia/Servidor/guardar_resultados.jl --ejercicios=$json $ps`, copia)
    c == 0 && isfile(json) || return (:mal, ["la comprobación de los ejercicios: salida $c · " * first(replace(last(s, 300), r"\s+" => " "), 300)])
    mal, n = String[], 0
    for (pagina, ejs) in JSON.parsefile(json), e in ejs
        n += 1
        get(e, "estado", "") == "falla" &&
            push!(mal, pagina * ", línea " * string(get(e, "linea", "?")) * " (" * string(get(e, "lenguaje", "")) * "): la solución no pasa sus pruebas · " *
                       join(string.(get(e, "avisos", [])), " · "))
    end
    isempty(mal) || return (:mal, mal)
    cambiadas = diferencias(copia, codice; solo = r -> endswith(r, ".salidas.js"))
    return isempty(cambiadas) ? (:bien, ["$(length(ps)) páginas, $n ejercicios"]) :
        (:aviso, ["$(length(ps)) páginas, $n ejercicios; salidas distintas de las guardadas (mirar si es un cambio esperado):"; cambiadas])
end

function prueba_practicas(copia)
    c, s = orden(`$JL --startup-file=no --project=. herramientas/comprobar/ejecutar_practicas.jl`, copia)
    return c == 0 ? (:bien, String[]) : (:mal, [l for l in split(s, '\n') if occursin(r"✗|falla|FALLA|error"i, l)][1:min(end, 20)])
end

function prueba_paginas(copia)
    c, s = herramienta("herramientas/comprobar/paginas.jl"; dir = copia)
    c == 0 && return (:bien, String[])
    c == 2 && return (:aviso, ["no se ha podido comprobar (¿Chrome?): " * last(s, 200)])
    return (:mal, [strip(l) for l in split(s, '\n') if !isempty(strip(l))][max(1, end - 30):end])
end

# ── Todo ──

function main(args)
    codice = normpath(abspath(something(findfirst(a -> !startswith(a, "--"), args) |> i -> i === nothing ? nothing : args[i], SISTEMA)))
    isfile(joinpath(codice, "libro.toml")) || (println("No es un códice (no tiene libro.toml): ", codice); return 2)
    solo = let a = findfirst(x -> startswith(x, "--solo="), args)
        a === nothing ? copy(TODAS) : String.(split(args[a][8:end], ','))
    end
    "--rapida" in args && filter!(p -> !(p in LENTAS), solo)
    "idempotencia" in solo && !("regenerar" in solo) && push!(solo, "regenerar")
    desconocidas = setdiff(solo, TODAS)
    isempty(desconocidas) || (println("Pruebas que no existen: ", join(desconocidas, ", "), " (hay: ", join(TODAS, ", "), ")"); return 2)

    tmp = mktempdir(; cleanup = false)
    copia = joinpath(tmp, "codice")
    LOG[] = open(joinpath(tmp, "bateria.log"), "w")
    println("Batería de pruebas del sistema sobre «", basename(rstrip(codice, ['/', '\\'])), "»")
    println("  copia en ", copia)
    t0 = time()
    copiar(codice, copia, ficheros_de(codice))
    # (los entornos de Julia, que git no guarda: sin ellos, las herramientas no arrancan)
    copiar(codice, copia, filter(r -> isfile(joinpath(codice, r)), ["Manifest.toml", "Julia/Servidor/Manifest.toml"]))
    # (y el PDF y el EPUB del códice, que tampoco van a git: la portada los enlaza)
    isdir(joinpath(codice, "descargas")) && cp(joinpath(codice, "descargas"), joinpath(copia, "descargas"); force = true)
    del_sistema = Set{String}()
    if normpath(codice) != normpath(SISTEMA)
        # (el sistema de aquí, encima, como lo pondría actualizar_sistema.jl; la configuración lo ajusta al códice)
        sis = ficheros_sistema(SISTEMA)
        copiar(SISTEMA, copia, sis)
        union!(del_sistema, sis)
        # (y lo que el sistema de aquí todavía no tiene en git no puede ser del códice: la lista, la de este)
    end
    println("  ", length(ficheros_de(codice)), " ficheros copiados en ", round(Int, time() - t0), " s\n")

    resultados = Resultado[]
    for nombre in TODAS
        nombre in solo || continue
        print(rpad("  " * nombre, 18), "… "); flush(stdout)
        t = time()
        estado, detalle = try
            nombre == "sintaxis"     ? prueba_sintaxis(copia) :
            nombre == "json"         ? prueba_json(copia) :
            nombre == "traducciones" ? prueba_traducciones(copia) :
            nombre == "editor"       ? prueba_editor(copia) :
            nombre == "choques"      ? prueba_choques(copia) :
            nombre == "regenerar"    ? prueba_regenerar(copia) :
            nombre == "idempotencia" ? prueba_idempotencia(copia, codice, del_sistema) :
            nombre == "resultados"   ? prueba_resultados(copia, codice) :
            nombre == "practicas"    ? prueba_practicas(copia) :
                                       prueba_paginas(copia)
        catch err
            (:mal, ["la prueba ha fallado: " * first(sprint(showerror, err), 400)])
        end
        r = Resultado(nombre, estado, time() - t, detalle)
        push!(resultados, r)
        println(estado == :bien ? "✓" : estado == :aviso ? "aviso" : "✗", "  (", round(Int, r.segundos), " s)")
        for d in detalle[1:min(end, 25)]
            println("      ", d)
        end
        length(detalle) > 25 && println("      … y ", length(detalle) - 25, " más (en el registro)")
        foreach(d -> println(LOG[], "[", nombre, "] ", d), detalle)
    end
    close(LOG[])
    malas = count(r -> r.estado == :mal, resultados)
    avisos = count(r -> r.estado == :aviso, resultados)
    println("\n", malas == 0 ? "✓ " : "✗ ", length(resultados) - malas - avisos, " bien, ", avisos, " con avisos, ", malas,
            " mal · ", ceil(Int, (time() - t0) / 60), " min · registro: ", joinpath(tmp, "bateria.log"))
    if "--conservar" in args
        println("  (la copia se queda en ", copia, ")")
    else
        try rm(copia; recursive = true, force = true) catch; end
    end
    return malas == 0 ? 0 : 1
end

exit(main(ARGS))
