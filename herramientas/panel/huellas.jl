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

# La huella de unos textos de código (nombre, contenido)
function huella_textos(pares)
    partes = String[]
    for (nombre, texto) in sort(pares; by = first)
        push!(partes, nombre * "\n" * try
            string(_limpiar(Meta.parseall(texto)))
        catch
            texto
        end)
    end
    return bytes2hex(sha1(join(partes, "\n")))[1:12]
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
    vistas = Set{String}()
    while !isempty(pendientes)
        f = normpath(pop!(pendientes))
        (f in vistas || !isfile(f)) && continue
        push!(vistas, f)
        append!(pendientes, incluidos(f))
    end
    return sort(collect(vistas))
end

"El nombre de un fichero de código en la huella: su ruta desde la carpeta de las librerías (en un solo nivel, su nombre)."
nombre_huella(f) = (r = relpath(f, CARPETA_LIBRERIAS); startswith(r, "..") ? basename(f) : replace(r, '\\' => '/'))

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
