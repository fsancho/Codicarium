#=
generar_ayuda.jl — el índice de la ayuda emergente de las librerías del libro

Carga cada librería del libro ([codigo] librerias de libro.toml) y escribe md/ayuda_julia.js con, para cada función
y cada tipo (incluidos los de las librerías que son un módulo):
  · su librería y la línea donde está definido,
  · sus firmas (las del docstring o, si no tiene, las de sus métodos),
  · su docstring.
Y, para cada librería, su cabecera (el primer comentario #= ... =#) y las librerías
que incluye. md/ayuda.js lo usa para mostrar la ayuda al pasar el ratón sobre un nombre
en los bloques de código de las páginas.

    julia --project=. herramientas/ayuda/generar_ayuda.jl            (desde la raíz)
    julia --project=. herramientas/ayuda/generar_ayuda.jl --si-hace-falta
    julia --project=. herramientas/ayuda/generar_ayuda.jl --faltan   (lista lo que no tiene docstring)

Con --si-hace-falta solo lo regenera si alguna librería es más reciente que el índice
(así lo llaman, sin coste, guardar_resultados.jl y empaquetar.jl).
=#

ENV["GKSwstype"] = "nul"
const RAIZ = normpath(joinpath(@__DIR__, "..", ".."))
include(joinpath(@__DIR__, "..", "..", "Julia", "Servidor", "src", "configuracion.jl"))   # libro.toml: las carpetas del código
const CARPETA_LIBRERIAS = carpeta_codigo(RAIZ, "librerias")
const SALIDA = joinpath(RAIZ, "md", "ayuda_julia.js")
# (lo que se dice al AUTOR, en su idioma: ta de Julia/Servidor/src/idioma.jl, sin dependencias: corre en el entorno del
#  códice, donde Comun puede no cargar)
@isdefined(Idioma) || include(joinpath(@__DIR__, "..", "..", "Julia", "Servidor", "src", "idioma.jl"))
using .Idioma: ta, tna
Idioma.cargar_autor!(RAIZ)

# Las librerías que se CARGAN (las del primer nivel: en un libro con librerías en subcarpetas, sus ficheros de entrada)
# y TODOS los ficheros de código (también los de las subcarpetas), por su ruta desde CARPETA_LIBRERIAS («Ejemplo.jl»,
# «Paquete/src/parte.jl»): de estos se recogen las definiciones, la cabecera y lo que incluyen
librerias() = sort(filter(f -> endswith(f, ".jl") && isfile(joinpath(CARPETA_LIBRERIAS, f)), readdir(CARPETA_LIBRERIAS)))
todos() = [ruta_libreria(f, CARPETA_LIBRERIAS) for f in ficheros_julia(CARPETA_LIBRERIAS)]

# Las prácticas (y los proyectos): fichero => ruta desde la raíz. Con ellas, un `Busquedas.jl`
# citado en el texto de una página se enlaza a su fichero (md/ayuda.js)
function practicas()
    fs = Dict{String, String}()
    for carpeta in (carpeta_codigo(RAIZ, "practicas"), carpeta_codigo(RAIZ, "proyectos"))
        isdir(carpeta) || continue
        for (dir, _, ficheros) in walkdir(carpeta)
            occursin("_antiguos", dir) && continue
            for f in ficheros
                endswith(f, ".jl") && !haskey(fs, f) && (fs[f] = replace(relpath(joinpath(dir, f), RAIZ), '\\' => '/'))
            end
        end
    end
    return fs
end

"¿Hay que regenerar el índice? (alguna librería es más reciente, o no existe)"
hace_falta() = !isfile(SALIDA) || any(mtime(joinpath(CARPETA_LIBRERIAS, f)) > mtime(SALIDA) for f in todos()) ||
               any(mtime(joinpath(RAIZ, r)) > mtime(SALIDA) for r in values(practicas())) ||
               mtime(@__FILE__) > mtime(SALIDA)

if "--si-hace-falta" in ARGS && !hace_falta()
    println(ta("Ayuda de las librerías: al día ({fichero})"; fichero = relpath(SALIDA, RAIZ)))
    exit(0)
end

using JSON

# ── Lo que se puede leer sin cargar nada: cabeceras e include ─────────────────────
function cabecera(texto)
    m = match(r"(?s)^\s*#=(.*?)=#", texto)
    m === nothing && return ""
    lineas = split(strip(m.captures[1], ['\n', '\r']), '\n')
    lineas = [rstrip(replace(l, r"^#+" => "")) for l in lineas]
    while !isempty(lineas) && all(c -> c in "=- ", strip(lineas[1])); popfirst!(lineas); end
    while !isempty(lineas) && all(c -> c in "=- ", strip(lineas[end])); pop!(lineas); end
    return join(first(lineas, 45), "\n") * (length(lineas) > 45 ? "\n…" : "")
end
# Lo que incluye un fichero de las librerías (`incluidos`, de configuracion.jl: no cuenta los comentarios, como el
# ejemplo de la cabecera), por su ruta desde CARPETA_LIBRERIAS; lo de fuera de CARPETA_LIBRERIAS no cuenta
incluidas(lib) = [ruta_libreria(f, CARPETA_LIBRERIAS) for f in incluidos(joinpath(CARPETA_LIBRERIAS, lib)) if !startswith(relpath(f, CARPETA_LIBRERIAS), "..")]

# ── Lo que hay que cargar: docstrings y métodos ───────────────────────────────────
const ENTRADAS = Dict{String, Vector{Dict{String, Any}}}()      # nombre => definiciones
const VISTAS = Set{Tuple{String, String}}()                       # (nombre, librería) ya apuntadas

texto_doc(d::Docs.DocStr) = join([x isa AbstractString ? x : string(x) for x in d.text], "")

# Firmas al principio de un docstring: las líneas sangradas (4 espacios) del primer bloque
function firmas_del_doc(doc)
    lineas = split(doc, '\n')
    firmas = String[]
    for l in lineas
        if startswith(l, "    ") && !isempty(strip(l))
            push!(firmas, strip(l))
        elseif !isempty(firmas) || !isempty(strip(l))
            break
        end
    end
    return firmas, join(lineas[length(firmas)+1:end], "\n")
end

function firma_de_metodo(m::Method)
    s = sprint(show, m)
    s = replace(s, r"\s*@\s.*$" => "")                       # sin "@ Modulo fichero:línea"
    s = replace(s, Regex("\\b(?:" * join(["Main", "Base", "Core", "Ayuda_\\w+", MODULOS...], "|") * ")\\.") => "")   # (y los módulos de las librerías)
    return s
end

function apuntar!(nombre, lib, tipo, firmas, doc, linea)
    (nombre, lib) in VISTAS && return
    push!(VISTAS, (nombre, lib))
    push!(get!(ENTRADAS, nombre, Dict{String, Any}[]),
          Dict("lib" => lib, "tipo" => tipo, "firmas" => firmas, "doc" => strip(doc), "linea" => linea))
end

# La ruta desde CARPETA_LIBRERIAS de un fichero de las librerías (de cualquier nivel), o nothing si no es de ellas
function esta_libreria(fichero)
    fichero === nothing && return nothing
    r = relpath(abspath(string(fichero)), abspath(CARPETA_LIBRERIAS))
    return startswith(r, "..") || isabspath(r) ? nothing : replace(r, '\\' => '/')
end

# Los módulos de las librerías (PropositionalLogic, NN…): sus nombres se quitan de las firmas
const MODULOS = Set{String}()
function modulos!(mod::Module)
    for n in names(mod; all = true)
        isdefined(mod, n) || continue
        x = getfield(mod, n)
        x isa Module && x !== mod && parentmodule(x) === mod && (push!(MODULOS, string(nameof(x))); modulos!(x))
    end
end
function recoger(mod::Module)
    # 1. Lo documentado: Docs.meta(mod) tiene cada docstring con su fichero y su línea
    for (b, multi) in Docs.meta(mod)
        nombre = string(b.var)
        startswith(nombre, "_") && continue
        todos = collect(values(multi.docs))
        isempty(todos) && continue
        objeto = isdefined(b.mod, b.var) ? getfield(b.mod, b.var) : nothing
        tipo = objeto isa Type ? "tipo" : objeto isa Function ? "función" : "constante"
        # (una función documentada en DOS librerías, como `responder` en LLM.jl y SistemasLLM.jl, tiene una entrada
        # por librería: los docstrings se agrupan por su fichero, en orden de línea, sin depender del orden del Dict)
        por_lib = Dict{String, Vector{Any}}()
        for d in todos
            lib = esta_libreria(get(d.data, :path, nothing))
            lib === nothing || push!(get!(por_lib, lib, Any[]), d)
        end
        for lib in sort(collect(keys(por_lib)))
            docs = por_lib[lib]
            firmas, resto = String[], String[]
            for d in sort(docs; by = d -> get(d.data, :linenumber, 0))
                f, r = firmas_del_doc(texto_doc(d))
                append!(firmas, f); push!(resto, strip(r))
            end
            apuntar!(nombre, lib, tipo, unique(firmas), join(filter(!isempty, resto), "\n\n"),
                     minimum(get(d.data, :linenumber, 0) for d in docs))
        end
    end
    # 2. Lo no documentado: funciones y tipos definidos en estos ficheros
    for n in names(mod; all = true)
        s = string(n)
        (startswith(s, "_") || startswith(s, "#") || n in (:eval, :include)) && continue
        isdefined(mod, n) || continue
        x = getfield(mod, n)
        if x isa Module
            x !== mod && parentmodule(x) === mod && recoger(x)    # PropositionalLogic, NN
            continue
        end
        Docs.hasdoc(mod, n) && continue                         # ya apuntado en el paso 1
        if x isa Function
            ms = [m for m in methods(x) if esta_libreria(m.file) !== nothing]
            isempty(ms) && continue
            lib = esta_libreria(ms[1].file)
            apuntar!(s, lib, "función", first(firma_de_metodo.(ms), 4), "", Int(ms[1].line))
        elseif x isa DataType && parentmodule(x) === mod
            # sin docstring: su fichero y su línea, los del constructor (si lo tiene)
            ms = isabstracttype(x) ? Method[] : [m for m in methods(x) if esta_libreria(m.file) !== nothing]
            if !isempty(ms)
                apuntar!(s, esta_libreria(ms[1].file), "tipo", String[], "", Int(ms[1].line))
            else                                                # (un tipo abstracto: se busca en los ficheros)
                for lib in todos()
                    l = findfirst(t -> occursin(Regex("^\\s*abstract\\s+type\\s+$s\\b"), t), readlines(joinpath(CARPETA_LIBRERIAS, lib)))
                    l === nothing || (apuntar!(s, lib, "tipo", String[], "", l); break)
                end
            end
        end
    end
end

println(ta("Cargando las librerías..."))
# Las que otra librería incluye (p. ej. NN_Conv.jl, dentro del módulo NN) pueden no cargarse
# solas: se recogen al cargar la que las incluye
const INCLUIDAS = Set(vcat([incluidas(l) for l in librerias()]...))
for lib in librerias()
    m = Module(Symbol("Ayuda_" * replace(lib, ".jl" => "")))
    Core.eval(m, :(include(x) = Base.include($m, x)))
    try
        redirect_stdout(devnull) do
            Base.include(m, joinpath(CARPETA_LIBRERIAS, lib))
        end
        Base.invokelatest(modulos!, m); Base.invokelatest(recoger, m)
    catch e
        lib in INCLUIDAS ||
            println("  ", ta("{libreria}: no se ha podido cargar ({error})"; libreria = lib, error = first(sprint(showerror, e), 120)))
    end
end

# ── Informe de lo que falta, o el índice ─────────────────────────────────────────
if "--faltan" in ARGS
    for lib in todos()
        sin = sort([n for (n, es) in ENTRADAS for e in es if e["lib"] == lib && isempty(e["doc"])])
        isempty(sin) || println(rpad(lib, 18), length(sin), ": ", join(sin, ", "))
    end
    exit(0)
end

libs = Dict(lib => Dict("cabecera" => cabecera(read(joinpath(CARPETA_LIBRERIAS, lib), String)),
                        "incluye" => incluidas(lib)) for lib in todos())
pracs = Dict(f => Dict("ruta" => r, "cabecera" => cabecera(read(joinpath(RAIZ, r), String))) for (f, r) in practicas())
datos = Dict("generado" => string(round(Int, time())), "librerias" => libs, "practicas" => pracs,
             "nombres" => Dict(n => sort(es; by = e -> e["lib"]) for (n, es) in ENTRADAS))
texto = sprint() do io
    println(io, "// Índice de la ayuda de las librerías del libro (lo usa md/ayuda.js).")
    println(io, "// GENERADO por herramientas/ayuda/generar_ayuda.jl: no editar a mano.")
    print(io, "window.LIBRO_AYUDA = ")
    JSON.print(io, datos)
    println(io, ";")
end
# Si solo cambiaría la fecha de «generado», el fichero se deja como está: reescribirlo lo haría más reciente que lo que
# se deriva de él (el índice del asistente) y el panel lo daría por desfasado sin que nada haya cambiado
# (ni los fines de línea, que git puede haber cambiado a CRLF en la copia de trabajo: se conservan los que tenga)
sin_fecha(t) = replace(replace(t, "\r\n" => "\n"), r"\"generado\":\"\d+\"" => "")
include(joinpath(RAIZ, "herramientas", "comun", "reemplazar.jl"))
anterior = isfile(SALIDA) ? read(SALIDA, String) : ""
if !isempty(anterior) && sin_fecha(anterior) == sin_fecha(texto)
    println(ta("Ayuda de las librerías: sin cambios ({fichero})"; fichero = relpath(SALIDA, RAIZ)))
    exit(0)
end
occursin("\r\n", anterior) && (texto = replace(texto, "\n" => "\r\n"))
write(SALIDA * ".tmp", texto)
reemplazar_fichero(SALIDA * ".tmp", SALIDA)
# (un códice sin librerías, p. ej. recién migrado con --sin-ejemplos: ENTRADAS vacío, 0 definiciones)
n = sum(length, values(ENTRADAS); init = 0)
d = count(e -> !isempty(e["doc"]), Iterators.flatten(values(ENTRADAS)))
println(ta("Ayuda de las librerías: {n} definiciones ({d} con docstring) → {fichero} ({kb} KB)"; n = n, d = d,
           fichero = relpath(SALIDA, RAIZ), kb = round(filesize(SALIDA) / 1024, digits = 1)))
