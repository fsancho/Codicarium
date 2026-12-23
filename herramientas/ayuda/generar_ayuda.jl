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
const CARPETAS = carpetas_codigo(RAIZ, "librerias")        # (las de cada lenguaje: Python y JavaScript, además de Julia)
# (el nombre del fichero es de cuando solo había Julia: lleva también las librerías de Python y de JavaScript)
const SALIDA = joinpath(RAIZ, "md", "ayuda_julia.js")
# (lo que se dice al AUTOR, en su idioma: ta de Julia/Servidor/src/idioma.jl, sin dependencias: corre en el entorno del
#  códice, donde Comun puede no cargar)
@isdefined(Idioma) || include(joinpath(@__DIR__, "..", "..", "Julia", "Servidor", "src", "idioma.jl"))
using .Idioma: ta, tna
Idioma.cargar_autor!(RAIZ)

# Las librerías que se CARGAN (las del primer nivel: en un libro con librerías en subcarpetas, sus ficheros de entrada)
# y TODOS los ficheros de código (también los de las subcarpetas), por su ruta desde CARPETA_LIBRERIAS («Ejemplo.jl»,
# «Paquete/src/parte.jl»): de estos se recogen las definiciones, la cabecera y lo que incluyen
librerias() = !isdir(CARPETA_LIBRERIAS) ? String[] : sort(filter(f -> endswith(f, ".jl") && isfile(joinpath(CARPETA_LIBRERIAS, f)), readdir(CARPETA_LIBRERIAS)))
todos() = [ruta_libreria(f, CARPETA_LIBRERIAS) for f in ficheros_julia(CARPETA_LIBRERIAS)]

# Las prácticas (y los proyectos): fichero => ruta desde la raíz. Con ellas, un `Busquedas.jl`
# citado en el texto de una página se enlaza a su fichero (md/ayuda.js)
function practicas()
    fs = Dict{String, String}()
    # (las de Julia, y las de Python y JavaScript si el códice las tiene: ficheros .py y .js)
    carpetas = unique(vcat([carpeta_codigo(RAIZ, "practicas"), carpeta_codigo(RAIZ, "proyectos")],
                           [c[l] for c in (carpetas_codigo(RAIZ, "practicas"), carpetas_codigo(RAIZ, "proyectos"))
                            for l in ("python", "javascript")]))
    for carpeta in carpetas
        isdir(carpeta) || continue
        for (dir, _, ficheros) in walkdir(carpeta)
            (occursin("_antiguos", dir) || occursin("__pycache__", dir)) && continue
            for f in ficheros
                any(e -> endswith(f, e), (".jl", ".py", ".js")) && !haskey(fs, f) &&
                    (fs[f] = replace(relpath(joinpath(dir, f), RAIZ), '\\' => '/'))
            end
        end
    end
    return fs
end

# Los ficheros de las librerías de Python y JavaScript (rutas completas)
otros_ficheros() = vcat(ficheros_codigo(CARPETAS["python"], ".py"), ficheros_codigo(CARPETAS["javascript"], ".js"))

"¿Hay que regenerar el índice? (alguna librería es más reciente, o no existe)"
hace_falta() = !isfile(SALIDA) || any(mtime(joinpath(CARPETA_LIBRERIAS, f)) > mtime(SALIDA) for f in todos()) ||
               any(mtime(f) > mtime(SALIDA) for f in otros_ficheros()) ||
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

# ── Las librerías de Python y de JavaScript: se LEEN, sin ejecutarlas (no hace falta tener Python ni Node) ───────
# De cada fichero: su cabecera (el docstring del módulo o el primer comentario), lo que carga (sus import o sus cargar)
# y sus funciones y clases del primer nivel con su firma (la de su definición o, si la primera línea del docstring es
# una firma, esa), su documentación (el docstring; en JavaScript, el comentario JSDoc /** … */ de justo antes) y su
# línea. Lo que empieza por _ es interno y no sale.

# Un docstring sin su sangría común (como inspect.cleandoc de Python)
function sin_sangria(texto)
    lineas = split(replace(texto, "\r" => ""), '\n')
    resto = [l for l in lineas[2:end] if !isempty(strip(l))]
    s = isempty(resto) ? 0 : minimum(length(l) - length(lstrip(l)) for l in resto)
    lineas = vcat([strip(lineas[1])], [length(l) >= s ? l[nextind(l, 0, s + 1):end] : lstrip(l) for l in lineas[2:end]])
    return strip(join(rstrip.(lineas), "\n"), '\n')
end

# Si el docstring empieza por una firma («media(datos) -> float», sangrada o no), se separa: (firmas, resto)
function firma_inicial(nombre, doc)
    lineas = split(doc, '\n')
    firmas = String[]
    patron = Regex("^\\s*" * replace(nombre, "\$" => "\\\$") * "\\s*\\(")
    while !isempty(lineas) && occursin(patron, lineas[1])
        push!(firmas, strip(popfirst!(lineas)))
    end
    return firmas, strip(join(lineas, '\n'))
end

# La cadena de Python que empieza en `texto[i]` (con o sin triples comillas): (contenido, índice tras ella) o nothing
function cadena_python(texto, i)
    m = match(r"^[rRuU]?(\"\"\"|'''|\"|')", SubString(texto, i))
    m === nothing && return nothing
    d = m.captures[1]
    ini = i + ncodeunits(m.match)
    j = findnext(d, texto, ini)
    j === nothing && return nothing
    return texto[ini:prevind(texto, first(j))], last(j) + 1
end

function leer_python(fichero)
    texto = replace(read(fichero, String), "\r\n" => "\n")
    defs = Dict{String, Any}[]
    # la cabecera: el docstring del módulo (tras los comentarios iniciales) o, si no lo tiene, esos comentarios
    m = match(r"^(?:\s*#[^\n]*\n)*\s*", texto)
    c = cadena_python(texto, ncodeunits(m.match) + 1)
    cab = c === nothing ? join([replace(l, r"^\s*#\s?" => "") for l in split(m.match, '\n') if startswith(lstrip(l), "#")][1:min(end, 45)], "\n") :
                          sin_sangria(c[1])
    for d in eachmatch(r"(?m)^(def|async def|class)[ \t]+([A-Za-z]\w*)[ \t]*(\((?:[^()]|\([^()]*\))*\))?[ \t]*(->[ \t]*[^:\n]+)?[ \t]*:", texto)
        nombre = d.captures[2]
        linea = count(==('\n'), texto[1:d.offset]) + 1
        es_clase = d.captures[1] == "class"
        args = something(d.captures[3], "")
        firma = es_clase ? "" : nombre * replace(args, r"\s*\n\s*" => " ") * (d.captures[4] === nothing ? "" : " " * strip(d.captures[4]))
        # su docstring: la primera sentencia del cuerpo, si es una cadena
        despues = d.offset + ncodeunits(d.match)
        k = match(r"^[ \t]*(?:#[^\n]*)?\n(?:[ \t]*(?:#[^\n]*)?\n)*[ \t]+", SubString(texto, despues))
        doc = ""
        if k !== nothing
            cad = cadena_python(texto, despues + ncodeunits(k.match))
            cad === nothing || (doc = sin_sangria(cad[1]))
        end
        firmas, doc = firma_inicial(nombre, doc)
        isempty(firmas) && !isempty(firma) && push!(firmas, firma)
        push!(defs, Dict("nombre" => nombre, "tipo" => es_clase ? "tipo" : "función", "firmas" => firmas, "doc" => doc, "linea" => linea))
    end
    return cab, defs
end

# Un comentario JSDoc (/** … */) como Markdown: sin los asteriscos; @param y @returns, en una lista
function jsdoc(texto)
    lineas = [replace(l, r"^\s*\*\s?" => "") for l in split(replace(texto, "\r" => ""), '\n')]
    cuerpo, params = String[], String[]
    for l in lineas
        p = match(r"^@param\s+(?:\{([^}]*)\}\s*)?(\[?[\w.$]+\]?)\s*-?\s*(.*)$", l)
        r = match(r"^@returns?\s+(?:\{([^}]*)\}\s*)?(.*)$", l)
        if p !== nothing
            push!(params, "- `" * p.captures[2] * "`" * (p.captures[1] === nothing ? "" : " (" * p.captures[1] * ")") *
                          (isempty(p.captures[3]) ? "" : ": " * p.captures[3]))
        elseif r !== nothing
            push!(params, "- → " * (r.captures[1] === nothing ? "" : "`" * r.captures[1] * "` ") * r.captures[2])
        elseif startswith(l, "@")
            continue
        elseif !isempty(params) && !isempty(strip(l))
            params[end] *= " " * strip(l)
        else
            push!(cuerpo, l)
        end
    end
    return strip(strip(join(rstrip.(cuerpo), "\n")) * (isempty(params) ? "" : "\n\n" * join(params, "\n")))
end

function leer_javascript(fichero)
    texto = replace(read(fichero, String), "\r\n" => "\n")
    defs = Dict{String, Any}[]
    m = match(r"^\s*/\*\*?(.*?)\*/"s, texto)
    cab = m !== nothing ? sin_sangria(replace(m.captures[1], r"(?m)^[ \t]*\* ?" => "")) :
          join([replace(l, r"^\s*//\s?" => "") for l in split(texto, '\n')[1:min(end, 45)] if startswith(lstrip(l), "//")], "\n")
    # (los nombres, en cualquier alfabeto: Π, μ…; y las constantes, por si su JSDoc dice que son funciones)
    patron = r"(?m)(?:/\*\*((?:[^*]|\*(?!/))*)\*/\s*)?^(?:export\s+)?(?:(?:async\s+)?function\s*\*?\s+([\p{L}_$][\p{L}\p{N}_$]*)\s*(\([^)]*\))|class\s+([\p{L}_$][\p{L}\p{N}_$]*)|(?:const|let|var)\s+([\p{L}_$][\p{L}\p{N}_$]*)\s*=(?:\s*(?:async\s+)?(?:function\s*\*?\s*(\([^)]*\))|(\([^)]*\)|[\p{L}_$][\p{L}\p{N}_$]*)\s*=>))?)"
    for d in eachmatch(patron, texto)
        nombre = something(d.captures[2], d.captures[4], d.captures[5])
        es_clase = d.captures[4] !== nothing
        args = something(d.captures[3], d.captures[6], d.captures[7], "")
        args = startswith(args, "(") ? args : "(" * args * ")"
        if d.captures[5] !== nothing && d.captures[6] === nothing && d.captures[7] === nothing
            # (una constante: solo si su JSDoc dice que es una función, con @type {Function} o con sus @param)
            (d.captures[1] !== nothing && occursin(r"@type\s+\{\s*Function\b|@param\b", d.captures[1])) || continue
            ps = [strip(p.captures[1], ['[', ']']) for p in eachmatch(r"@param\s+(?:\{[^}]*\}\s*)?(\[?[\w.$]+\]?)", d.captures[1])]
            args = "(" * (isempty(ps) ? "…" : join(ps, ", ")) * ")"
        end
        k = d.captures[2] !== nothing ? 2 : d.captures[4] !== nothing ? 4 : 5
        linea = count(==('\n'), texto[1:d.offsets[k]]) + 1          # (la del nombre, no la de su comentario)
        doc = d.captures[1] === nothing ? "" : jsdoc(d.captures[1])
        firmas, doc = firma_inicial(nombre, doc)
        isempty(firmas) && !es_clase && push!(firmas, nombre * replace(args, r"\s*\n\s*" => " "))
        push!(defs, Dict("nombre" => nombre, "tipo" => es_clase ? "tipo" : "función", "firmas" => firmas, "doc" => doc, "linea" => linea))
    end
    return cab, defs
end

"""
Añade a `libs` las librerías de Python y de JavaScript (clave: su ruta desde la carpeta de su lenguaje; con «lenguaje» y
«ruta» desde la raíz, para enlazarlas) y sus definiciones a ENTRADAS. Devuelve los módulos de Python: nombre con que se
importa => clave («estadistica» => «estadistica.py», «paquete» => «paquete/__init__.py»).
"""
function otras_librerias!(libs)
    modulos = Dict{String, String}()
    for (l, ext, leer) in (("python", ".py", leer_python), ("javascript", ".js", leer_javascript))
        carpeta = CARPETAS[l]
        for f in ficheros_codigo(carpeta, ext)
            clave = ruta_libreria(f, carpeta)
            cab, defs = try
                leer(f)
            catch e
                println("  ", ta("{libreria}: no se ha podido leer ({error})"; libreria = clave, error = first(sprint(showerror, e), 120)))
                continue
            end
            libs[clave] = Dict("cabecera" => cab, "lenguaje" => l, "ruta" => replace(relpath(f, RAIZ), '\\' => '/'),
                               "incluye" => [ruta_libreria(x, carpeta) for x in cargados(f, CARPETAS)
                                             if !startswith(relpath(x, carpeta), "..")])
            for d in defs
                startswith(d["nombre"], "_") && continue
                apuntar!(d["nombre"], clave, d["tipo"], d["firmas"], d["doc"], d["linea"])
            end
            if l == "python"
                partes = split(replace(clave, r"\.py$" => ""), '/')
                partes[end] == "__init__" && pop!(partes)
                isempty(partes) || (modulos[join(partes, '.')] = clave)
            end
        end
    end
    return modulos
end

"La cabecera de una práctica, según su lenguaje: el #= … =# de Julia, el docstring o los comentarios de Python y JavaScript."
cabecera_de(f) = endswith(f, ".py") ? leer_python(f)[1] : endswith(f, ".js") ? leer_javascript(f)[1] : cabecera(read(f, String))

# ── Informe de lo que falta, o el índice ─────────────────────────────────────────
if "--faltan" in ARGS
    otras_librerias!(Dict{String, Any}())
    for lib in vcat(todos(), [ruta_libreria(f, CARPETAS[l]) for (l, ext) in (("python", ".py"), ("javascript", ".js"))
                              for f in ficheros_codigo(CARPETAS[l], ext)])
        sin = sort([n for (n, es) in ENTRADAS for e in es if e["lib"] == lib && isempty(e["doc"])])
        isempty(sin) || println(rpad(lib, 18), length(sin), ": ", join(sin, ", "))
        # (en Julia, la primera línea sangrada del docstring de una función es su firma, la que muestra la ayuda)
        endswith(lib, ".jl") || continue
        sin_firma = sort([n for (n, es) in ENTRADAS for e in es
                          if e["lib"] == lib && !isempty(e["doc"]) && e["tipo"] == "función" && isempty(e["firmas"])])
        isempty(sin_firma) || println(rpad(lib, 18), ta("{n} sin su firma: {nombres}"; n = length(sin_firma), nombres = join(sin_firma, ", ")))
    end
    println(ta("(«Proponer los docstrings que faltan» los propone con un modelo de lenguaje, para revisarlos en «Revisar»)"))
    exit(0)
end

libs = Dict{String, Any}(lib => Dict("cabecera" => cabecera(read(joinpath(CARPETA_LIBRERIAS, lib), String)),
                                      "incluye" => incluidas(lib)) for lib in todos())
# Las de Python y JavaScript (leídas sin ejecutarlas: otras_librerias!), con su lenguaje y su ruta desde la raíz
modulos = otras_librerias!(libs)
pracs = Dict(f => Dict("ruta" => r, "cabecera" => cabecera_de(joinpath(RAIZ, r))) for (f, r) in practicas())
datos = Dict("generado" => string(round(Int, time())), "librerias" => libs, "practicas" => pracs,
             "nombres" => Dict(n => sort(es; by = e -> e["lib"]) for (n, es) in ENTRADAS))
isempty(modulos) || (datos["modulos"] = modulos)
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
    # (pero si alguna librería es posterior —cambió su código, no su documentación—, se le pone la fecha de hoy: si no,
    #  el panel lo seguiría dando por desfasado, y rehacerlo no lo arreglaría nunca)
    hace_falta() && touch(SALIDA)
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
