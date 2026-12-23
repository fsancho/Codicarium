#=
Comun.jl — la BASE COMÚN de las herramientas del sistema escritas en Julia (PLAN_SISTEMA_JULIA.md, fase F0)

Las herramientas del sistema (las que mantienen cualquier libro: índice, cursos, configuración, publicación…) se
escriben en Julia y corren en el entorno del SISTEMA, `Julia/Servidor` (no en el del libro). Cada herramienta es un
módulo propio que hace `using ..Comun` (o `using .Comun` tras incluirlo), así el panel puede cargar muchas en su
proceso sin que choquen sus nombres. Aquí está lo que todas comparten:

  - la configuración del libro (`configuracion_libro`, `dato`, `carpeta_codigo`, `lenguajes_codigo`, `incluidos`, `ficheros_julia`…,
    de Julia/Servidor/src/configuracion.jl) y `carpeta_relativa` (la carpeta del código como «Julia/Librerias»);
  - JSON IGUAL que el de las herramientas de Python a las que sustituyen (`leer_json`, `json_texto`): mismo orden de
    las claves, mismos separadores, mismos escapes y mismos números, para que migrar una herramienta no cambie ni un
    byte de los registros (`*.json`) ni de sus copias (`*.js`);
  - texto con su fin de línea (`leer_texto`, `escribir_texto`): los ficheros conservan CRLF o LF;
  - comodines como `fnmatch.fnmatchcase` de Python (`casa_comodin`), rutas con «/» (`ruta_desde`) y
    `desescapar_html` (como `html.unescape`, con las entidades de HTML 4 y las numéricas).

    include("herramientas/comun/Comun.jl"); using .Comun
=#
module Comun

using JSON, TOML
# (las variables de entorno se llamaban IAJ_*: las que haya se copian a CODICE_*, que es lo que se lee, si no está ya)
for (k, v) in collect(ENV); startswith(k, "IAJ_") && !haskey(ENV, "CODICE_" * k[5:end]) && (ENV["CODICE_" * k[5:end]] = v); end


include(joinpath(@__DIR__, "..", "..", "Julia", "Servidor", "src", "configuracion.jl"))
include(joinpath(@__DIR__, "..", "..", "Julia", "Servidor", "src", "bloques.jl"))   # los bloques ejecutables de una página
using .Bloques
include(joinpath(@__DIR__, "entidades_html.jl"))
include(joinpath(@__DIR__, "sintaxis.jl"))           # codigo_valido: ¿se puede leer este código, sin ejecutarlo?
include(joinpath(@__DIR__, "reemplazar.jl"))
# (t y tn, los del servidor del códice: los textos que una herramienta ESCRIBE en las páginas del códice —un capítulo o
#  un curso nuevos—, en su idioma. En la herramienta: using Main.Comun.Idioma: t, tn; e Idioma.cargar!(raiz) antes)
include(joinpath(@__DIR__, "..", "..", "Julia", "Servidor", "src", "idioma.jl"))

export RAIZ_SISTEMA, ta, tna, ta_luego, ta_dato, instrucciones_modelo, configuracion_libro, dato, carpeta_codigo, lenguajes_codigo, solo_navegador, carpeta_relativa, incluidos, ficheros_julia,
       bloques_de_pagina, lenguaje_normalizado,
       ruta_libreria, leer_json, json_texto, leer_texto, escribir_texto, casa_comodin, casa_algun_comodin,
       ruta_desde, desescapar_html, objeto, texto_python, verdadero, Objeto, copiar_con_fecha, recorrer, sustituir_con, FIN_TEXTO_PYTHON, lineas_python, codificar_url,
       reemplazar_fichero, codigo_valido, titulo_sin_nivel, seccion_avanzada, ALIAS_BLOQUES, tipo_bloque, es_bloque,
       ruta_pagina, es_otra_pagina, otras_paginas

# ───────────────────── el NIVEL de una sección (PLAN.md §4): «## Título {avanzado}» ─────────────────────
# El autor marca una sección como avanzada al final de su título; markdeep-plus quita la marca del texto (el ancla no
# cambia) y la convierte en una etiqueta. Las herramientas que leen los títulos del texto fuente la quitan con esto.
# (en inglés, `{advanced}`: diseno/PLAN_IDIOMAS.md, fase 1)
const MARCA_AVANZADO = r"[ \t]*\{(?:avanzad[oa]|advanced)\}[ \t]*$"i
"El título de una sección sin su marca de nivel (`Búsqueda bidireccional {avanzado}` → `Búsqueda bidireccional`)."
titulo_sin_nivel(t) = replace(String(t), MARCA_AVANZADO => "")
"¿Lleva el título de la sección la marca `{avanzado}`?"
seccion_avanzada(t) = occursin(MARCA_AVANZADO, String(t))

# ───────────────────── los TIPOS de los bloques !!!, también con su nombre en inglés ─────────────────────
# El autor de un códice en inglés escribe `!!!theorem`, `!!!exercise`… (diseno/PLAN_IDIOMAS.md, fase 1): son ALIAS del
# tipo de siempre, que es el que usan las herramientas, las clases de las páginas y los colores. Esta tabla tiene su
# COPIA en md/markdeep-plus.js (ALIAS_BLOQUES) y en el editor (herramientas/panel/escribir.html): si cambia, en los tres.
const ALIAS_BLOQUES = Dict("definition" => "def", "theorem" => "teorema", "lemma" => "lema",
                           "proposition" => "proposicion", "corollary" => "corolario", "principle" => "principio",
                           "remark" => "observacion", "algorithm" => "alg", "example" => "ejemplo",
                           "exercise" => "ejercicio", "proof" => "demo", "advanced" => "avanzado")
"El tipo de un bloque `!!!` con su nombre de siempre (`theorem` → `teorema`; los demás, en minúsculas, tal cual)."
tipo_bloque(t) = (k = lowercase(String(t)); get(ALIAS_BLOQUES, k, k))
"¿Es `linea` la cabecera de un bloque `!!!` de ese tipo (o de su alias: `es_bloque(l, \"ejercicio\")` vale para `!!!exercise`)?"
function es_bloque(linea, tipo)
    m = match(r"^[ \t]*!!![ \t]*([A-Za-z][\w-]*)", String(linea))
    return m !== nothing && tipo_bloque(m[1]) == tipo
end

"La raíz del libro en el que está este sistema (herramientas/comun/ → ../..), sin separador final (como en Python)."
const RAIZ_SISTEMA = rstrip(normpath(joinpath(@__DIR__, "..", "..")), ['\\', '/'])

# (ta y tna: los mensajes al AUTOR —el panel, las herramientas—, en SU idioma, que es una preferencia personal y no del
#  códice: Julia/Servidor/src/idioma.jl; el catálogo, herramientas/idiomas/<código>.js. Se cargan aquí, una vez)
using .Idioma: ta, tna, ta_luego, ta_dato
Idioma.cargar_autor!(RAIZ_SISTEMA)

# ── Las INSTRUCCIONES a los modelos que proponen algo para el códice (fase 2 de diseno/PLAN_IDIOMAS.md, paso 2.6) ──
#    instrucciones_modelo(nombre, texto; raiz): en su fichero, sin dependencias fuera de Base y TOML, porque lo incluyen
#    también, sueltas, las herramientas con modelos que corren en el entorno del CÓDICE y no cargan Comun
include(joinpath(@__DIR__, "instrucciones_modelo.jl"))

"""
    carpeta_relativa(raiz, clave = "librerias") -> String

La carpeta del código según libro.toml, RELATIVA a la raíz y con «/» («Julia/Librerias»), como `carpeta_codigo` de
herramientas/configuracion/libro.py.
"""
carpeta_relativa(raiz, clave = "librerias") =
    strip(replace(string(dato(configuracion_libro(raiz), "codigo", clave, CONFIGURACION_POR_DEFECTO["codigo"][clave])),
                  '\\' => '/'), '/')

# ───────────────────────────────────────── valores como los de Python ─────────────────────────────────────────

"Un diccionario CON ORDEN (el de inserción), como un `dict` de Python: lo que se escribe en un registro va en uno."
const Objeto = JSON.Object{String, Any}
"""
    objeto("a" => 1, "b" => 2) -> Objeto

Un `Objeto` con esos pares, en ese orden.
"""
function objeto(pares::Pair...)
    o = Objeto()
    for (k, v) in pares
        o[string(k)] = v
    end
    return o
end

"""
    texto_python(x) -> String

Lo que da `str(x)` en Python para los valores de un JSON o un TOML: `None`, `True`/`False`, los números con decimales
como Python (`numero_python`), el resto con `string`.
"""
texto_python(x) = x === nothing ? "None" : x isa Bool ? (x ? "True" : "False") :
                  x isa AbstractFloat ? numero_python(Float64(x)) : string(x)

"¿Es «verdadero» `x` para Python? (falso: `None`, `False`, 0, la cadena vacía y las colecciones vacías)"
verdadero(x) = !(x === nothing || x === false || (x isa Number && x == 0) ||
                 ((x isa AbstractString || x isa AbstractDict || x isa AbstractVector) && isempty(x)))

# ───────────────────────────────────────── JSON ─────────────────────────────────────────

"""
    leer_json(ruta) -> valor

Un fichero JSON, con los objetos en el ORDEN del fichero (`JSON.Object`), los números con decimales como Float64 y los
enteros como Int (o BigInt si no caben): lo mismo que `json.load` de Python.
"""
leer_json(ruta) = JSON.parse(read(ruta, String))

"""
    json_llano(x)

Los mismos datos con los tipos más corrientes (diccionarios `String` → `Any`, listas de `Any`, `String`), para dárselos a
`JSON.json`: así Julia compila su escritura una vez y no por cada tipo distinto de diccionario que haga el panel o el
Scriptorium (en ellos se compila en cada arranque). Los diccionarios con orden lo conservan.
"""
json_llano(x) = x
json_llano(x::AbstractString) = String(x)
json_llano(x::Symbol) = String(x)
function json_llano(d::Union{AbstractDict, NamedTuple})
    r = d isa Union{Dict, NamedTuple} ? Dict{String, Any}() : JSON.Object{String, Any}()
    for (k, v) in pairs(d); r[string(k)] = json_llano(v); end
    return r
end
json_llano(l::Union{AbstractVector, Tuple, AbstractSet}) = Any[json_llano(v) for v in l]

"""
    json_texto(x; sangria = nothing, compacto = false, solo_ascii = false) -> String

El texto JSON de `x` EXACTAMENTE como lo escribe `json.dumps` de Python:

  - por defecto, `json.dumps(x, ensure_ascii=False)`: separadores «, » y «: », en una línea;
  - `sangria = 1`: `json.dumps(x, ensure_ascii=False, indent=1)` (una línea por elemento, «,» al final de línea);
  - `compacto = true`: `separators=(',', ':')`, sin espacios;
  - `solo_ascii = true`: `ensure_ascii=True` (lo que no es ASCII imprimible, como \\uXXXX).

Los objetos salen en su orden (el de `JSON.Object`, o el de inserción de un `Dict` ordenado; un `Dict` normal de Julia
no tiene orden: no usarlo para lo que se escribe en un registro).
"""
function json_texto(x; sangria::Union{Nothing, Int} = nothing, compacto::Bool = false, solo_ascii::Bool = false)
    io = IOBuffer()
    sep_item = sangria !== nothing ? "," : compacto ? "," : ", "
    sep_clave = compacto ? ":" : ": "
    _json(io, x, sangria, 0, sep_item, sep_clave, solo_ascii)
    return String(take!(io))
end

function _json(io, x, sangria, nivel, sep_item, sep_clave, solo_ascii)
    if x === nothing
        print(io, "null")
    elseif x isa Bool
        print(io, x ? "true" : "false")
    elseif x isa Integer
        print(io, string(x))
    elseif x isa AbstractFloat
        print(io, numero_python(Float64(x)))
    elseif x isa AbstractString || x isa Symbol
        _cadena(io, string(x), solo_ascii)
    elseif x isa AbstractDict
        isempty(x) && return print(io, "{}")
        print(io, "{")
        primero = true
        for (k, v) in x
            primero || print(io, sep_item)
            primero = false
            sangria === nothing || print(io, "\n", " "^(sangria * (nivel + 1)))
            _cadena(io, string(k), solo_ascii)
            print(io, sep_clave)
            _json(io, v, sangria, nivel + 1, sep_item, sep_clave, solo_ascii)
        end
        sangria === nothing || print(io, "\n", " "^(sangria * nivel))
        print(io, "}")
    elseif x isa AbstractVector || x isa Tuple
        isempty(x) && return print(io, "[]")
        print(io, "[")
        for (i, v) in enumerate(x)
            i > 1 && print(io, sep_item)
            sangria === nothing || print(io, "\n", " "^(sangria * (nivel + 1)))
            _json(io, v, sangria, nivel + 1, sep_item, sep_clave, solo_ascii)
        end
        sangria === nothing || print(io, "\n", " "^(sangria * nivel))
        print(io, "]")
    else
        error("json_texto: no sé escribir un $(typeof(x))")
    end
end

# Los escapes de Python: con ensure_ascii=False, solo «"», «\» y los caracteres de control; con ensure_ascii=True,
# además todo lo que no está entre « » y «~» (\uXXXX en minúsculas; fuera del plano básico, como par sustituto)
function _cadena(io, s, solo_ascii)
    print(io, '"')
    for c in s
        if c == '"'
            print(io, "\\\"")
        elseif c == '\\'
            print(io, "\\\\")
        elseif c == '\n'
            print(io, "\\n")
        elseif c == '\r'
            print(io, "\\r")
        elseif c == '\t'
            print(io, "\\t")
        elseif c == '\b'
            print(io, "\\b")
        elseif c == '\f'
            print(io, "\\f")
        elseif c < ' ' || (solo_ascii && !(' ' <= c <= '~'))
            n = UInt32(c)
            if n > 0xffff                                  # (par sustituto, como Python)
                n -= 0x10000
                print(io, "\\u", string(0xd800 + (n >> 10), base = 16, pad = 4),
                          "\\u", string(0xdc00 + (n & 0x3ff), base = 16, pad = 4))
            else
                print(io, "\\u", string(n, base = 16, pad = 4))
            end
        else
            print(io, c)
        end
    end
    print(io, '"')
end

"""
    numero_python(x::Float64) -> String

Un número con decimales como lo escribe Python (`repr(float)`): los mismos dígitos (los más cortos que lo recuperan,
como Julia), pero en notación científica solo si el exponente es < -4 o ≥ 16, y con su formato: `1e+20`, `2.5e-07`,
`0.0001`, `100.0`.
"""
function numero_python(x::Float64)
    isnan(x) && return "NaN"
    isinf(x) && return x > 0 ? "Infinity" : "-Infinity"
    x == 0 && return signbit(x) ? "-0.0" : "0.0"
    s = repr(abs(x))                                       # «1.0e20», «2.5e-7», «0.1», «123.45»
    m, k = occursin('e', s) ? (split(s, 'e')[1], parse(Int, split(s, 'e')[2])) : (s, 0)
    entera, decimales = split(m, '.')
    digitos = entera * decimales
    punto = length(entera) + k                             # el valor es digitos[1:punto] , digitos[punto+1:end]
    i = findfirst(!=('0'), digitos)
    digitos = digitos[i:end]; punto -= i - 1
    digitos = rstrip(digitos, '0')
    e10 = punto - 1                                        # el exponente de la primera cifra
    texto = if -4 <= e10 < 16
        punto <= 0 ? "0." * "0"^(-punto) * digitos :
        punto >= length(digitos) ? digitos * "0"^(punto - length(digitos)) * ".0" :
        digitos[1:punto] * "." * digitos[punto+1:end]
    else
        (length(digitos) == 1 ? digitos : digitos[1:1] * "." * digitos[2:end]) *
        "e" * (e10 < 0 ? "-" : "+") * lpad(string(abs(e10)), 2, '0')
    end
    return (x < 0 ? "-" : "") * texto
end

# ───────────────────────────────────────── texto ─────────────────────────────────────────

"""
    leer_texto(ruta) -> (texto, fin)

El texto de un fichero con los fines de línea como «\\n», y el fin de línea que usaba («\\r\\n» si tenía alguno, si no
«\\n»), para escribirlo después igual (`escribir_texto(ruta, texto; fin)`).
"""
function leer_texto(ruta)
    t = read(ruta, String)
    return replace(t, "\r\n" => "\n"), occursin("\r\n", t) ? "\r\n" : "\n"
end

"""
    escribir_texto(ruta, texto; fin = "\\n", solo_si_cambia = false) -> Bool

Escribe `texto` (con «\\n») en UTF-8 sin BOM, con el fin de línea `fin`. Crea la carpeta si hace falta. Con
`solo_si_cambia`, no toca el fichero si ya tenía ese contenido. Devuelve si lo ha escrito.
"""
function escribir_texto(ruta, texto; fin = "\n", solo_si_cambia = false)
    datos = fin == "\n" ? texto : replace(replace(texto, "\r\n" => "\n"), "\n" => fin)
    solo_si_cambia && isfile(ruta) && read(ruta, String) == datos && return false
    mkpath(dirname(abspath(ruta)))
    write(ruta, datos)
    return true
end

"""
    sustituir_con(f, patron, texto) -> String

Como `re.sub(patron, f, texto)` de Python con una FUNCIÓN: `f` recibe el `RegexMatch` (con sus grupos, `m[1]`…) y
devuelve el texto que lo sustituye.
"""
function sustituir_con(f, patron::Regex, texto::AbstractString)
    io, ultimo = IOBuffer(), 1
    for m in eachmatch(patron, texto)
        print(io, SubString(texto, ultimo, prevind(texto, m.offset)), f(m))
        ultimo = m.offset + ncodeunits(m.match)
    end
    print(io, SubString(texto, ultimo))
    return String(take!(io))
end

"""
    lineas_python(texto) -> Vector{String}

Como `str.splitlines()` de Python: parte por cualquier fin de línea (\\n, \\r\\n, \\r y los separadores de Unicode) y
sin una línea vacía al final.
"""
function lineas_python(texto::AbstractString)
    partes = split(texto, r"\r\n|[\n\r\x0b\x0c\x1c\x1d\x1e\x{85}\x{2028}\x{2029}]")
    !isempty(partes) && isempty(partes[end]) && pop!(partes)
    return String.(partes)
end

"""
    codificar_url(s; seguros = "/") -> String

Como `urllib.parse.quote(s, safe=…)` de Python: deja letras, cifras, «_.-~» y los `seguros`; el resto, %XX (UTF-8).
Con `mas = true`, como `quote_plus`: los espacios, «+».
"""
function codificar_url(s::AbstractString; seguros::AbstractString = "/", mas::Bool = false)
    io = IOBuffer()
    for b in codeunits(String(s))
        c = Char(b)
        if b < 0x80 && (isletter(c) || isdigit(c) || c in "_.-~" || c in seguros)
            print(io, c)
        elseif mas && c == ' '
            print(io, '+')
        else
            print(io, '%', uppercase(string(b, base = 16, pad = 2)))
        end
    end
    return String(take!(io))
end

"""
El fin de línea con el que escribe Python un fichero abierto en modo texto SIN `newline=` (en Windows, «\\r\\n»): algunas
herramientas lo hacían así y sus ficheros tienen que seguir igual.
"""
const FIN_TEXTO_PYTHON = Sys.iswindows() ? "\r\n" : "\n"

# ───────────────────────────────────────── ficheros ─────────────────────────────────────────

"""
    copiar_con_fecha(origen, destino)

Copia un fichero conservando su fecha de modificación, como `shutil.copy2` de Python (las reglas del panel que comparan
fechas dependen de ella). Crea la carpeta de destino si hace falta.
"""
function copiar_con_fecha(origen, destino)
    mkpath(dirname(abspath(destino)))
    cp(origen, destino; force = true)
    try
        s = stat(origen)
        f = Base.Filesystem.open(destino, Base.Filesystem.JL_O_WRONLY)
        try
            Base.Filesystem.futime(f, s.mtime, s.mtime)
        finally
            close(f)
        end
    catch
        # (si no se puede poner la fecha, la copia vale igual)
    end
    return destino
end

"""
    recorrer(carpeta) -> [(carpeta, subcarpetas, ficheros)]

Como `os.walk` de Python en Windows: de arriba abajo y, en cada carpeta, los nombres en el orden de NTFS (sin distinguir
mayúsculas). Así los recorridos salen en el mismo orden que en las herramientas de Python.
"""
function recorrer(carpeta)
    res = Tuple{String, Vector{String}, Vector{String}}[]
    function visitar(d)
        nombres = sort(readdir(d); by = x -> (uppercase(x), x))
        dirs = [n for n in nombres if isdir(joinpath(d, n))]
        fs = [n for n in nombres if !isdir(joinpath(d, n))]
        push!(res, (d, dirs, fs))
        foreach(n -> visitar(joinpath(d, n)), dirs)
    end
    isdir(carpeta) && visitar(carpeta)
    return res
end

# ───────────────────────────────────────── rutas y comodines ─────────────────────────────────────────

"La ruta de `f` desde `raiz`, con «/» (como las guardan los registros y sistema.toml)."
ruta_desde(f, raiz) = replace(relpath(f, raiz), '\\' => '/')

"""
    casa_comodin(nombre, patron) -> Bool

Como `fnmatch.fnmatchcase` de Python: distingue mayúsculas; `*` es cualquier cosa (también «/»), `?` un carácter,
`[abc]`, `[a-z]` y `[!abc]` conjuntos; lo demás, literal.
"""
casa_comodin(nombre, patron) = occursin(regex_comodin(patron), nombre)
casa_algun_comodin(nombre, patrones) = any(p -> casa_comodin(nombre, p), patrones)

const _COMODINES = Dict{String, Regex}()
function regex_comodin(patron)
    get!(_COMODINES, patron) do
        r = IOBuffer()
        cs = collect(patron)
        j = 1
        while j <= length(cs)
            c = cs[j]
            if c == '*'
                print(r, ".*")
            elseif c == '?'
                print(r, ".")
            elseif c == '['
                k = j + 1
                k <= length(cs) && cs[k] == '!' && (k += 1)
                k <= length(cs) && cs[k] == ']' && (k += 1)
                while k <= length(cs) && cs[k] != ']'; k += 1; end
                if k > length(cs)
                    print(r, "\\[")                       # (sin cierre: literal, como Python)
                else
                    dentro = String(cs[j+1:k-1])
                    dentro = replace(dentro, "\\" => "\\\\")
                    if startswith(dentro, "!")                  # [!abc]: negación
                        dentro = "^" * dentro[2:end]
                    elseif startswith(dentro, "^")              # [^abc] en fnmatch es un «^» literal
                        dentro = "\\" * dentro
                    end
                    print(r, "[", dentro, "]")
                    j = k
                end
            else
                print(r, c in "\\.^\$|()[]{}+*?#-" || isspace(c) ? "\\" * c : c)
            end
            j += 1
        end
        Regex("^(?s:" * String(take!(r)) * ")\\z")
    end
end

# ───────────────────────────────────────── HTML ─────────────────────────────────────────

"""
    desescapar_html(s) -> String

Como `html.unescape` de Python para lo que aparece en los libros: entidades con nombre de HTML 4 terminadas en «;»
(`&amp;`, `&shy;`, `&aacute;`…) y numéricas (`&#233;`, `&#xe9;`; las inválidas, «�»). Las de HTML 5 que no están en
HTML 4 y las escritas sin «;» se dejan como están (Python sí las traduciría: no aparecen en estos libros).
"""
function desescapar_html(s::AbstractString)
    occursin('&', s) || return String(s)
    replace(s, r"&(#[0-9]+|#[xX][0-9a-fA-F]+|[A-Za-z][A-Za-z0-9]*);" => function (m)
        cuerpo = m[2:end-1]
        if startswith(cuerpo, "#")
            n = startswith(cuerpo, "#x") || startswith(cuerpo, "#X") ? tryparse(UInt64, cuerpo[3:end]; base = 16) :
                                                                       tryparse(UInt64, cuerpo[2:end])
            (n === nothing || n == 0 || n > 0x10ffff || 0xd800 <= n <= 0xdfff) && return "\ufffd"
            return string(Char(n))
        end
        haskey(ENTIDADES_HTML, cuerpo) ? string(Char(ENTIDADES_HTML[cuerpo])) : m
    end)
end

# ── Las páginas que escribe el autor: los capítulos y las otras (la portada, las de «Recursos»…) ──
include(joinpath(@__DIR__, "paginas.jl"))

end # module Comun
