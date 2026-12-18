#=
huellas.jl — HUELLAS DEL CÓDIGO para el panel (PLAN_PANEL.md, fase 2).

El panel decidía si algo estaba desfasado comparando FECHAS («la librería es posterior al modelo entrenado»), y eso
daba falsos avisos: cambiar un comentario o un docstring no cambia lo que calcula el código. Aquí:

  - `huella_codigo(ficheros)`: una huella del CÓDIGO de unos ficheros de Julia, leído con el propio analizador de Julia
    (Meta.parseall), así que no cuentan los comentarios, los docstrings ni los números de línea;
  - `librerias_de(texto)`: las librerías del códice que carga un texto con include("X.jl"), y las que estas cargan;
  - un REGISTRO (herramientas/panel/huellas.json) con la huella del código cuando se rehízo cada cosa: lo apunta el panel
    al terminar bien la tarea que la rehace, o cuando el autor confirma que «sigue valiendo». Clave = «salidas:<página>»
    o «modelo:<nombre>».

Regla: algo está AL DÍA si es posterior a todo su código (por fecha) o si la huella de su código es la registrada; si
no, «quizá» (con fechas no se sabe si cambió el código o solo los comentarios) hasta que se rehaga o se confirme.
=#
using SHA
@isdefined(reemplazar_fichero) || include(joinpath(@__DIR__, "..", "comun", "reemplazar.jl"))

const CARPETA_LIBRERIAS = carpeta_codigo(RAIZ, "librerias")   # (libro.toml)
const CARPETAS_LIBRERIAS = carpetas_codigo(RAIZ, "librerias")  # (las de cada lenguaje: Julia, Python, JavaScript)
const REGISTRO_HUELLAS = joinpath(@__DIR__, "huellas.json")

# El código sin lo que no cuenta: los docstrings («"doc" f(x) = …» es un @doc), y los números de línea (todos iguales)
_limpiar(x) = x
_limpiar(::LineNumberNode) = LineNumberNode(0, :codigo)
function _limpiar(ex::Expr)
    # (se compara por módulo y nombre: en Julia ≥ 1.12 un GlobalRef lleva además un campo interno y `==` puede fallar)
    m = isempty(ex.args) ? nothing : ex.args[1]
    if ex.head == :macrocall && m isa GlobalRef && m.mod === Core && m.name === Symbol("@doc")
        return _limpiar(ex.args[end])          # (el objeto documentado, sin su documentación)
    end
    # Fuera de las macros (que la necesitan en su segunda posición), las marcas de línea sobran: se quitan
    args = map(_limpiar, ex.head == :macrocall ? ex.args : filter(a -> !(a isa LineNumberNode), ex.args))
    # en el nivel superior, una cadena suelta no hace nada (p. ej. un docstring separado de su función por una línea en
    # blanco, que Julia ya no le asocia): no cuenta
    ex.head == :toplevel && (args = filter(a -> !(a isa AbstractString), args))
    return Expr(ex.head, args...)
end

# Las huellas ya calculadas no se repiten mientras los ficheros no cambien (clave: rutas y fechas); las de git, mientras
# no cambie la fecha pedida (la historia anterior a una fecha no cambia). Así /api/estado tarda segundos la primera vez
# y casi nada después.
const CACHE_HUELLAS = Dict{Any, Any}()

"""
    huella_codigo(ficheros) -> String

Huella (12 cifras hexadecimales) del código de los ficheros de Julia, sin comentarios, docstrings ni números de línea.
Un fichero que no se puede leer cuenta por su texto completo (así un error de sintaxis también la cambia).
"""
function huella_codigo(ficheros)
    fs = sort(unique(filter(isfile, ficheros)))
    get!(CACHE_HUELLAS, (:codigo, fs, mtime.(fs))) do
        huella_textos([(nombre_huella(f), read(f, String)) for f in fs])
    end
end

# La huella de unos textos de código (nombre, contenido): el de Julia, leído con su analizador; el de Python y el de
# JavaScript (por la extensión del nombre), sin comentarios, docstrings ni líneas en blanco (codigo_sin_comentarios)
function huella_textos(pares)
    partes = String[]
    for (nombre, texto) in sort(pares; by = first)
        push!(partes, nombre * "\n" * try
            endswith(nombre, ".py") ? codigo_sin_comentarios(texto, :python) :
            endswith(nombre, ".js") ? codigo_sin_comentarios(texto, :javascript) :
            string(_limpiar(Meta.parseall(texto)))
        catch
            texto
        end)
    end
    return bytes2hex(sha1(join(partes, "\n")))[1:12]
end

"""
    codigo_sin_comentarios(texto, lenguaje) -> String

El código de Python (`:python`) o de JavaScript (`:javascript`) sin lo que no cambia lo que calcula: los comentarios
(`#`; `//` y `/* … */`, también los JSDoc), los docstrings de Python (una cadena que es ella sola una sentencia) y los
espacios del final y las líneas en blanco. Sin ejecutar nada: un pequeño lector que sabe dónde empiezan y acaban las
cadenas (y, en JavaScript, las expresiones regulares), para no tomar un `#` o un `//` de dentro de una por un comentario.
"""
function codigo_sin_comentarios(texto, lenguaje)
    s = replace(texto, "\r\n" => "\n")
    n = lastindex(s)
    out = IOBuffer()
    linea = IOBuffer()            # la sentencia (de Python) en curso: si es solo una cadena, es un docstring
    solo_cadena = Ref(true)       # ¿lo que va de sentencia es solo cadenas (y espacios)?
    hay_cadena = Ref(false)
    profundidad = 0               # paréntesis abiertos: dentro de ellos, un salto de línea no acaba la sentencia
    ultimo = ' '                  # el último carácter significativo (para distinguir una expresión regular de una división)
    function cerrar_sentencia()
        t = String(take!(linea))
        if !(lenguaje == :python && hay_cadena[] && solo_cadena[])
            for l in split(t, '\n')
                l = rstrip(l)
                isempty(strip(l)) || println(out, l)
            end
        end
        solo_cadena[] = true; hay_cadena[] = false
    end
    i = firstindex(s)
    while i <= n
        c = s[i]
        if c == '\n'
            if profundidad > 0 || lenguaje == :javascript
                write(linea, '\n')
                lenguaje == :javascript && cerrar_sentencia()
            else
                cerrar_sentencia()
            end
            i = nextind(s, i); continue
        end
        # comentarios
        if lenguaje == :python && c == '#'
            while i <= n && s[i] != '\n'; i = nextind(s, i); end
            continue
        end
        if lenguaje == :javascript && c == '/' && i < n
            d = s[nextind(s, i)]
            if d == '/'
                while i <= n && s[i] != '\n'; i = nextind(s, i); end
                continue
            elseif d == '*'
                j = findnext("*/", s, nextind(s, i, 2))
                fin = j === nothing ? n : last(j)
                saltos = count(==('\n'), s[i:fin])
                write(linea, ' ' * "\n"^saltos)
                i = nextind(s, fin); continue
            elseif !(ultimo in ")]}\"'`" || isletter(ultimo) || isdigit(ultimo) || ultimo == '_' || ultimo == '$')
                # una expresión regular literal: hasta la «/» que la cierra (fuera de […])
                j, clase = nextind(s, i), false
                while j <= n && s[j] != '\n'
                    x = s[j]
                    if x == '\\'; j = nextind(s, j); elseif x == '['; clase = true; elseif x == ']'; clase = false
                    elseif x == '/' && !clase; break; end
                    j = nextind(s, j)
                end
                j = min(j, n)
                write(linea, s[i:j]); solo_cadena[] = false; ultimo = '/'
                i = nextind(s, j); continue
            end
        end
        # cadenas
        comillas = lenguaje == :javascript ? ('"', '\'', '`') : ('"', '\'')
        if c in comillas
            triple = lenguaje == :python && i + 2 <= n && s[nextind(s, i)] == c && s[nextind(s, i, 2)] == c
            delim = triple ? string(c, c, c) : string(c)
            j = nextind(s, i, length(delim))
            while j <= n
                if s[j] == '\\'
                    j = nextind(s, j, 2); continue
                end
                if startswith(SubString(s, j), delim)
                    j = nextind(s, j, length(delim) - 1); break
                end
                (!triple && c != '`' && s[j] == '\n') && break       # (una cadena sin cerrar acaba en la línea)
                j = nextind(s, j)
            end
            j = min(j, n)
            # (un prefijo de Python, r"…", f"…", b"…": la sentencia ya no es «solo una cadena» si hay algo más)
            write(linea, s[i:j]); hay_cadena[] = true; ultimo = c
            i = nextind(s, j); continue
        end
        c in "([{" && (profundidad += 1)
        c in ")]}" && (profundidad = max(0, profundidad - 1))
        if !isspace(c)
            # (las letras de un prefijo de cadena de Python, justo antes de las comillas, no rompen el docstring: no
            #  importa, un docstring nunca lleva prefijo)
            solo_cadena[] = false
            ultimo = c
        end
        write(linea, c)
        i = nextind(s, i)
    end
    cerrar_sentencia()
    return String(take!(out))
end

"""
    huella_en_fecha(ficheros, t) -> String o nothing

La huella del código de los ficheros TAL COMO ESTABAN en el instante `t` (la última versión en git anterior a esa
fecha). Así se sabe, sin preguntar a nadie, si algo generado en `t` está al día: si su código de entonces y el de hoy
tienen la misma huella, solo cambiaron comentarios. `nothing` si git no lo sabe (fichero sin historia, sin git…).
"""
huella_en_fecha(ficheros, t) = get!(() -> _huella_en_fecha(ficheros, t), CACHE_HUELLAS, (:git, sort(unique(ficheros)), t))
function _huella_en_fecha(ficheros, t)
    pares = Tuple{String, String}[]
    antes = Dates.format(unix2datetime(t), "yyyy-mm-ddTHH:MM:SS") * "Z"
    for f in sort(unique(ficheros))
        r = replace(relpath(f, RAIZ), '\\' => '/')
        texto = try
            c = strip(read(Cmd(`git log -1 --format=%H --before=$antes -- $r`; dir = RAIZ), String))
            isempty(c) ? nothing : read(Cmd(`git show $c:$r`; dir = RAIZ), String)
        catch
            nothing
        end
        texto === nothing && return nothing
        push!(pares, (nombre_huella(f), texto))
    end
    return huella_textos(pares)
end

"""
    situacion_codigo(clave, ficheros, t) -> (estado, posteriores)

¿Está al día algo generado en el instante `t` con estos ficheros de código? `estado` = :al_dia, :desfasada (cambió el
CÓDIGO) o :quiza (no se sabe: sin historia en git ni huella registrada); `posteriores` = los ficheros posteriores a `t`.
"""
function situacion_codigo(clave, ficheros, t)
    posteriores = [nombre_huella(f) for f in ficheros if mtime(f) > t]
    isempty(posteriores) && return (:al_dia, posteriores)
    actual = huella_codigo(ficheros)
    huella_registrada(clave) == actual && return (:al_dia, posteriores)     # (confirmado o rehecho desde el panel)
    entonces = huella_en_fecha(ficheros, t)
    entonces === nothing && return (:quiza, posteriores)
    return (entonces == actual ? :al_dia : :desfasada, posteriores)
end

"""
    librerias_de(texto) -> Vector{String}

Los ficheros de las librerías que carga un texto con `include("X.jl")` (con o sin ruta: X.jl es una librería del primer
nivel), y los que estos cargan a su vez, en cualquier subcarpeta (`incluidos`, de configuracion.jl, que también sigue
`include(joinpath(@__DIR__, …))`).
"""
function librerias_de(texto)
    pendientes = [joinpath(CARPETA_LIBRERIAS, m.captures[1]) for m in eachmatch(r"include\(\s*\"(?:[^\"]*/)?([A-Za-z0-9_]+\.jl)\"\s*\)", texto)]
    # (y las de Python y JavaScript que importan o cargan sus bloques ejecutables, con lo que estas cargan a su vez)
    for b in bloques_de_pagina(texto)
        codigo = b.codigo * "\n" * b.pruebas * "\n" * b.solucion
        b.lenguaje == "python" && append!(pendientes, importados_python(codigo, CARPETAS_LIBRERIAS["python"]))
        b.lenguaje == "javascript" && append!(pendientes, cargados_javascript(codigo, CARPETAS_LIBRERIAS["javascript"]))
    end
    return cierre_cargados(pendientes, CARPETAS_LIBRERIAS)
end

"""
El nombre de un fichero de código en la huella: su ruta desde la carpeta de las librerías de su lenguaje (en un solo
nivel, su nombre).
"""
function nombre_huella(f)
    carpeta = endswith(f, ".py") ? CARPETAS_LIBRERIAS["python"] : endswith(f, ".js") ? CARPETAS_LIBRERIAS["javascript"] :
              CARPETA_LIBRERIAS
    r = relpath(f, carpeta)
    return startswith(r, "..") ? basename(f) : replace(r, '\\' => '/')
end

leer_huellas() = isfile(REGISTRO_HUELLAS) ? JSON.parsefile(REGISTRO_HUELLAS) : Dict{String, Any}()
function apuntar_huella(clave, huella)
    r = leer_huellas()
    r[clave] = Dict("huella" => huella, "fecha" => Dates.format(now(), "yyyy-mm-dd HH:MM"))
    open(f -> JSON.print(f, r, 1), REGISTRO_HUELLAS * ".tmp", "w")
    reemplazar_fichero(REGISTRO_HUELLAS * ".tmp", REGISTRO_HUELLAS)
end
huella_registrada(clave) = get(get(leer_huellas(), clave, Dict()), "huella", nothing)

# El código del que depende cada modelo entrenado: las librerías que declara la pieza «modelos» (MODELOS, en reglas.jl,
# sale de piezas.json + piezas_libro.json: los modelos son propios de cada códice)
codigo_modelo(m) = [joinpath(CARPETA_LIBRERIAS, f) for f in MODELOS[m].codigo]
