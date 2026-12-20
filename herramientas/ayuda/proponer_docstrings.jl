#=
proponer_docstrings.jl — un MODELO DE LENGUAJE propone los DOCSTRINGS que faltan en las librerías del códice (de Julia,
Python y JavaScript), y la FIRMA de los de Julia que no empiezan por ella (CONVENCIONES.md §4: de ellos sale la ayuda
emergente de las páginas). No van a las librerías: esperan en herramientas/ayuda/docstrings_propuestos.json a que el
autor los acepte (tal cual o retocados) o los quite en la bandeja de «Revisar» del panel, como todo lo que propone un
modelo. Al aceptarlo, el docstring va a su sitio en el fichero (deshacer lo devuelve como estaba).

    julia --project=Julia/Servidor herramientas/ayuda/proponer_docstrings.jl [--libreria=<parte del nombre>]
          [--lenguaje=julia|python|javascript] [--nombre=<función>] [--forzar] [--limite=N] [--modelo=…] [--perfil=…]
          [--pedir=<fichero>] [--respuestas=<fichero> --modelo=<quién responde>]

Lo que falta lo dice el índice de la ayuda (md/ayuda_julia.js, que se rehace antes si está desfasado): lo que no tiene
docstring y, en Julia, el docstring de una función que no empieza por su firma. Por omisión, lo que aún no tiene
propuesta (o se quitó); --forzar, también lo ya propuesto. El modelo recibe el código de la definición, la cabecera de
la librería, dos docstrings suyos como muestra del estilo y las líneas del códice que la usan.

SE COMPRUEBAN SOLOS: la forma (sin las comillas ni el /** */, que pone la herramienta), que la firma de Julia sea la
primera línea, sangrada, y sus argumentos los de la definición; que los @param de JavaScript sean sus parámetros; y que
el fichero, con el docstring puesto, siga siendo código válido (Julia: Meta.parseall; JavaScript: node --check; Python:
ast.parse, si hay Python). Con el modelo por la API, lo que no vale se le pide una vez que lo corrija.

SIN MODELO POR LA API (--pedir y --respuestas): un cuaderno con las peticiones, que responde una persona o un modelo en
conversación (en los códices del autor del sistema, Claude en su sesión), como en proponer_ejercicios.jl.

Desde el panel (bandeja.jl): `pendientes(raiz)`, `aceptar!(raiz, clave, texto)`, `quitar!(…)` y `deshacer!(…)`.
=#
isdefined(Main, :Comun) || Base.include(Main, joinpath(@__DIR__, "..", "comun", "Comun.jl"))
isdefined(Main, :SeccionesCapitulo) || Base.include(Main, joinpath(@__DIR__, "..", "comun", "secciones_capitulo.jl"))

module ProponerDocstrings

using Main.Comun
using Main.SeccionesCapitulo: MARCA_CUADERNO, leer_cuaderno, rellenar, titulo_libro
using Dates

# (el cliente de modelos del sistema, en su propio módulo: sus nombres no se mezclan con los de Comun)
module ClienteLLM
include(joinpath(@__DIR__, "..", "..", "Julia", "Servidor", "llm", "LLM.jl"))
end

const REGISTRO = joinpath("herramientas", "ayuda", "docstrings_propuestos.json")
const INDICE = joinpath("md", "ayuda_julia.js")
const MAX_LINEAS = 80                    # del código de una definición que se le pasa al modelo
const MAX_CABECERA = 1500                # caracteres de la cabecera de la librería
const NOMBRE_LENGUAJE = Dict("julia" => "Julia", "python" => "Python", "javascript" => "JavaScript")
const EXTENSION = Dict(".jl" => "julia", ".py" => "python", ".js" => "javascript")

# ── Las instrucciones al modelo (en el idioma del códice: herramientas/idiomas/modelos_<código>.toml) ──
const INSTRUCCIONES = instrucciones_modelo("proponer_docstrings", raw"""
Escribes el DOCSTRING de una función (o de un tipo) de una librería de un libro universitario (un «códice»). De él sale
la ayuda que ve el lector al pasar el ratón sobre su nombre en los bloques de código del libro: tiene que decirle, en
pocas líneas y en español, QUÉ hace, qué recibe y qué devuelve, con los nombres del código y sin repetir el código.

{forma}

Las reglas:
- Breve: de 2 a 10 líneas. Lo que hace, en una frase; después, los argumentos que no se explican solos y lo que
  devuelve; si ayuda, una línea sobre cuándo usarla o un ejemplo corto. Nada de lo que no esté en el código.
- Con el estilo de los docstrings de muestra de la misma librería, si los hay (su tono, su forma, cómo nombra las cosas).
- Las fórmulas, si hacen falta, como en el texto del libro ($…$).
- Responde SOLO con el contenido del docstring, sin las comillas ni el comentario que lo rodean (los pone la
  herramienta) y sin nada antes ni después.
""")

const FORMA_JULIA = instrucciones_modelo("proponer_docstrings.forma_julia", raw"""
En Julia, la PRIMERA línea es la FIRMA, sangrada con cuatro espacios, como se llama (con sus argumentos, los de palabra
clave tras «;» y, si se sabe, lo que devuelve: `    media(xs) -> Float64`); si tiene varias formas, una línea sangrada
por cada una. Después, una línea en blanco y la explicación, sin sangría. En un tipo, la primera línea es su constructor
(`    Punto(x, y)`). Dentro de un docstring de Julia, `$` y `\` se escriben `\$` y `\\` (una fórmula: `\$\\sqrt{n}\$`):
sin la barra, Julia interpolaría el `$` y tomaría `\f` o `\n` por caracteres especiales.""")

const FORMA_PYTHON = instrucciones_modelo("proponer_docstrings.forma_python", raw"""
En Python, la primera línea es un resumen de una frase; después, una línea en blanco y el resto (los argumentos, en una
lista corta si son varios). Sin la firma: la ayuda la toma de su `def`.""")

const FORMA_JAVASCRIPT = instrucciones_modelo("proponer_docstrings.forma_javascript", raw"""
En JavaScript es un comentario JSDoc: primero la explicación; después, una línea `@param {tipo} nombre - qué es` por
cada parámetro (con los nombres EXACTOS de la definición) y una `@returns {tipo} qué devuelve`. Sin los «/**», «*/» ni
los asteriscos del principio de cada línea.""")

const SIN_FIRMA = instrucciones_modelo("proponer_docstrings.sin_firma", raw"""
Esta función YA tiene docstring, pero no empieza por su firma. Devuélvelo COMPLETO con la firma delante (la línea
sangrada y una en blanco), sin cambiar el resto salvo un error evidente.""")

const ROTULOS = instrucciones_modelo("proponer_docstrings.rotulos", raw"""
LIBRO: «{libro}». LIBRERÍA: {libreria} ({lenguaje}). {cual}: {nombre}.
{caso}
CABECERA DE LA LIBRERÍA:
<<<
{cabecera}
>>>

DOCSTRINGS DE MUESTRA (de la misma librería):
<<<
{muestras}
>>>

DÓNDE LA USA EL LIBRO:
<<<
{usos}
>>>

SU DEFINICIÓN:
<<<
{codigo}
>>>
{actual}""")

const DOCSTRING_ACTUAL = instrucciones_modelo("proponer_docstrings.actual", raw"""
SU DOCSTRING ACTUAL (sin la firma):
<<<
{doc}
>>>
""")

forma(lenguaje) = lenguaje == "julia" ? FORMA_JULIA : lenguaje == "python" ? FORMA_PYTHON : FORMA_JAVASCRIPT
instrucciones(lenguaje) = rellenar(INSTRUCCIONES; forma = forma(lenguaje))

# ── El índice de la ayuda: qué hay en cada librería ──
"El índice de la ayuda (md/ayuda_julia.js), rehecho antes si está desfasado (con generar_ayuda.jl, en el entorno del códice)."
function indice(raiz; io = stdout)
    guion = joinpath(raiz, "herramientas", "ayuda", "generar_ayuda.jl")
    try
        run(pipeline(Cmd(`$(Base.julia_cmd()) --startup-file=no --project=$raiz $guion --si-hace-falta`; dir = raiz);
                     stdout = devnull, stderr = devnull))
    catch
        println(io, ta("(no se ha podido poner al día el índice de la ayuda: uso el que hay)"))
    end
    f = joinpath(raiz, INDICE)
    isfile(f) || error(ta("Falta {fichero}: regenera el índice de la ayuda emergente."; fichero = INDICE))
    s = read(f, String)
    i = findfirst('{', s)
    return Comun.JSON.parse(s[i:findlast('}', s)])
end

"La ruta (completa) y el lenguaje del fichero de una librería del índice."
function fichero_libreria(raiz, ind, lib)
    l = get(ind["librerias"], lib, Dict())
    haskey(l, "ruta") && return joinpath(raiz, l["ruta"]), get(l, "lenguaje", "julia")
    return joinpath(carpeta_codigo(raiz, "librerias"), lib), "julia"
end

# ── Dónde está una definición en su fichero, su código y su docstring ──
sangria(l) = length(l) - length(lstrip(l))
sangria_texto(l) = l[1:prevind(l, ncodeunits(l) - ncodeunits(lstrip(l)) + 1)]

function patrones(lenguaje, nombre)
    n = "\\Q" * nombre * "\\E"
    lenguaje == "julia" && return [
        Regex("^\\s*(?:@[\\w.]+\\s+)*function\\s+(?:[\\w.]+\\.)?" * n * "\\s*[({]"),
        Regex("^\\s*(?:@[\\w.]+\\s+)*(?:[\\w.]+\\.)?" * n * "(?:\\{[^}]*\\})?\\s*\\(.*\\)\\s*(?:::[^=]*)?(?:where\\s.*)?=(?!=)"),
        Regex("^\\s*(?:@[\\w.]+\\s+)*(?:mutable\\s+)?struct\\s+" * n * "(?![\\w!])"),
        Regex("^\\s*abstract\\s+type\\s+" * n * "(?![\\w!])"),
        Regex("^\\s*const\\s+" * n * "\\s*=")]
    lenguaje == "python" && return [Regex("^(?:async\\s+def|def|class)\\s+" * n * "\\b")]
    return [Regex("^(?:export\\s+)?(?:async\\s+)?function\\s*\\*?\\s+" * n * "\\b"),
            Regex("^(?:export\\s+)?class\\s+" * n * "\\b"),
            Regex("^(?:export\\s+)?(?:const|let|var)\\s+" * n * "\\s*=")]
end

"""
    buscar_definicion(lineas, lenguaje, nombre; cerca = 0, texto = "") -> índice de línea o nothing

La línea donde se define `nombre`: la que es igual a `texto` (la que se apuntó al proponerlo), si la hay; si no, la más
cercana a `cerca` (o, sin `cerca`, la primera: la de su primer método).
"""
function buscar_definicion(lineas, lenguaje, nombre; cerca = 0, texto = "")
    ps = patrones(lenguaje, nombre)
    cand = [i for (i, l) in enumerate(lineas) if any(p -> occursin(p, l), ps)]
    isempty(cand) && return nothing
    if !isempty(texto)
        k = findfirst(i -> strip(lineas[i]) == strip(texto), cand)
        k === nothing || return cand[k]
    end
    cerca > 0 || return first(cand)
    return cand[argmin([abs(i - cerca) for i in cand])]
end

"La última línea de la cabecera de una definición de Python (la que acaba en «:», con los paréntesis cerrados)."
function fin_cabecera_python(lineas, i)
    nivel = 0
    for j in i:min(length(lineas), i + 30)
        nivel += count(==('('), lineas[j]) - count(==(')'), lineas[j])
        nivel <= 0 && endswith(rstrip(replace(lineas[j], r"#.*$" => "")), ":") && return j
    end
    return i
end

"(inicio, fin) del código de la definición que empieza en la línea `i`."
function rango_codigo(lineas, lenguaje, i)
    n = length(lineas)
    s = sangria(lineas[i])
    fin = i
    if lenguaje == "julia"
        l = lineas[i]
        bloque = occursin(r"^\s*(?:@[\w.]+\s+)*(?:function|(?:mutable\s+)?struct|macro)\b", l) && !occursin(r"\bend\s*$", l)
        if bloque
            fin = something(findfirst(j -> sangria(lineas[j]) == s && occursin(r"^\s*end\b", lineas[j]), i+1:n), n - i) + i
        else
            while fin < n && !isempty(strip(lineas[fin + 1])) && sangria(lineas[fin + 1]) > s
                fin += 1
            end
        end
    elseif lenguaje == "python"
        fin = fin_cabecera_python(lineas, i)
        while fin < n && (isempty(strip(lineas[fin + 1])) || sangria(lineas[fin + 1]) > s)
            fin += 1
        end
        while fin > i && isempty(strip(lineas[fin])); fin -= 1; end
    else
        nivel = count(==('{'), lineas[i]) - count(==('}'), lineas[i])
        while nivel > 0 && fin < n
            fin += 1
            nivel += count(==('{'), lineas[fin]) - count(==('}'), lineas[fin])
        end
        if nivel <= 0 && fin == i
            while fin < n && !endswith(rstrip(lineas[fin]), ";") && !isempty(strip(lineas[fin + 1]))
                fin += 1
            end
        end
    end
    return i, min(fin, n, i + MAX_LINEAS - 1)
end

"""
    rango_docstring(lineas, lenguaje, i) -> (inicio, fin) o nothing

Las líneas del docstring de la definición de la línea `i`: en Julia, justo antes (sin líneas en blanco por medio, o no
sería suyo); en JavaScript, el comentario /** … */ de antes; en Python, la cadena que abre su cuerpo.
"""
function rango_docstring(lineas, lenguaje, i)
    if lenguaje == "julia"
        j = i - 1
        j >= 1 || return nothing
        l = strip(lineas[j])
        if endswith(l, "\"\"\"")
            (startswith(l, "\"\"\"") || startswith(l, "raw\"\"\"") || startswith(l, "@doc")) && length(l) > 6 && return (j, j)
            k = findlast(x -> occursin(r"^\s*(?:@doc\s+)?(?:raw)?\"\"\"", x), lineas[1:j-1])
            return k === nothing ? nothing : (k, j)
        end
        startswith(l, "\"") && endswith(l, "\"") && length(l) > 1 && return (j, j)
        return nothing
    elseif lenguaje == "python"
        h = fin_cabecera_python(lineas, i)
        j = findfirst(x -> !isempty(strip(x)), lineas[h+1:end])
        j === nothing && return nothing
        j += h
        m = match(r"^\s*[rRuU]?(\"\"\"|''')", lineas[j])
        m === nothing && return nothing
        d = m.captures[1]
        resto = lineas[j][m.offset + ncodeunits(m.match):end]
        occursin(d, resto) && return (j, j)
        k = findfirst(x -> occursin(d, x), lineas[j+1:end])
        return k === nothing ? nothing : (j, j + k)
    else
        j = i - 1
        while j >= 1 && isempty(strip(lineas[j])); j -= 1; end
        (j >= 1 && endswith(strip(lineas[j]), "*/")) || return nothing
        k = findlast(x -> occursin("/**", x), lineas[1:j])
        return k === nothing ? nothing : (k, j)
    end
end

"El CONTENIDO de un docstring (sin comillas, asteriscos ni sangría común), como lo escribe el modelo."
function contenido_docstring(lineas, lenguaje, r)
    r === nothing && return ""
    t = join(lineas[first(r):last(r)], "\n")
    if lenguaje == "javascript"
        t = replace(t, r"^\s*/\*\*\s?" => "", r"\s*\*/\s*$" => "")
        return strip(join([replace(l, r"^\s*\* ?" => "") for l in split(t, '\n')], "\n"), '\n')
    end
    t = replace(t, r"^\s*(?:@doc\s+)?(?:raw|[rRuU])?(\"\"\"|'''|\")" => "", r"(\"\"\"|'''|\")\s*$" => "")
    ls = split(t, '\n')
    resto = [l for l in ls[2:end] if !isempty(strip(l))]
    s = isempty(resto) ? 0 : minimum(sangria, resto)
    # (en Julia la sangría de todo el docstring es la de las comillas: se quita la común; la firma conserva sus cuatro)
    ls = vcat([lenguaje == "julia" ? ls[1] : lstrip(ls[1])],
              [length(l) >= s ? l[nextind(l, 0, s + 1):end] : lstrip(l) for l in ls[2:end]])
    return strip(join(rstrip.(ls), "\n"), '\n')
end

"El literal del docstring, listo para el fichero, con la sangría `s` (la de la definición o la de su cuerpo)."
function literal(contenido, lenguaje, s)
    ls = split(rstrip(contenido), '\n')
    con(l) = isempty(strip(l)) ? "" : s * l
    if lenguaje == "javascript"
        return join(vcat([s * "/**"], [isempty(strip(l)) ? s * " *" : s * " * " * l for l in ls], [s * " */"]), "\n")
    elseif lenguaje == "python"
        # (con barras —una fórmula de LaTeX—, una cadena «r»: si no, «\f» o «\n» serían caracteres especiales)
        abre = (occursin('\\', contenido) ? "r" : "") * "\"\"\""
        length(ls) == 1 && return s * abre * ls[1] * "\"\"\""
        return join(vcat([s * abre * ls[1]], con.(ls[2:end]), [s * "\"\"\""]), "\n")
    end
    return join(vcat([s * "\"\"\""], con.(ls), [s * "\"\"\""]), "\n")
end

"""
    con_docstring(lineas, lenguaje, i, contenido) -> (lineas nuevas, original, insertado)

El fichero con el docstring `contenido` en la definición de la línea `i` (sustituye al que tenga). `original` e
`insertado`: el texto que había y el que se pone (para deshacerlo).
"""
function con_docstring(lineas, lenguaje, i, contenido)
    r = rango_docstring(lineas, lenguaje, i)
    original = r === nothing ? "" : join(lineas[first(r):last(r)], "\n")
    if lenguaje == "python"
        h = fin_cabecera_python(lineas, i)
        cuerpo = findfirst(x -> !isempty(strip(x)), lineas[h+1:end])
        s = cuerpo === nothing ? sangria_texto(lineas[i]) * "    " : sangria_texto(lineas[h + cuerpo])
        nuevo = literal(contenido, lenguaje, s)
        r === nothing && return vcat(lineas[1:h], [nuevo], lineas[h+1:end]), original, nuevo
    else
        nuevo = literal(contenido, lenguaje, sangria_texto(lineas[i]))
        r === nothing && return vcat(lineas[1:i-1], [nuevo], lineas[i:end]), original, nuevo
    end
    return vcat(lineas[1:first(r)-1], [nuevo], lineas[last(r)+1:end]), original, nuevo
end

# ── Lo que falta (del índice de la ayuda) ──
"""
    faltan(raiz, ind) -> [(clave, lib, lenguaje, fichero, nombre, tipo, caso, linea)]

Lo que no tiene docstring (caso «falta») y las funciones de Julia cuyo docstring no empieza por su firma («sin_firma»).
"""
function faltan(raiz, ind)
    lista = Any[]
    for (nombre, es) in ind["nombres"], e in es
        lib = e["lib"]
        f, lenguaje = fichero_libreria(raiz, ind, lib)
        isfile(f) || continue
        caso = isempty(strip(string(e["doc"]))) ? "falta" :
               lenguaje == "julia" && e["tipo"] == "función" && isempty(e["firmas"]) ? "sin_firma" : nothing
        caso === nothing && continue
        e["tipo"] in ("función", "tipo") || continue
        push!(lista, (clave = lib * "|" * nombre, lib = lib, lenguaje = lenguaje, fichero = f, nombre = nombre,
                      tipo = e["tipo"], caso = caso, linea = Int(e["linea"])))
    end
    return sort(lista; by = x -> (x.lib, x.linea))
end

# ── Lo que se le pasa al modelo ──
"Dos docstrings de muestra de la misma librería (tal como están escritos)."
function muestras(ind, lib, lenguaje, f, excluir)
    lineas = split(replace(read(f, String), "\r\n" => "\n"), '\n')
    hechas = String[]
    for (nombre, es) in sort(collect(ind["nombres"]); by = first), e in es
        length(hechas) >= 2 && break
        (e["lib"] == lib && nombre != excluir && !isempty(strip(string(e["doc"]))) &&
         (lenguaje != "julia" || !isempty(e["firmas"]))) || continue      # (en Julia, solo los que empiezan por su firma)
        i = buscar_definicion(lineas, lenguaje, nombre; cerca = Int(e["linea"]))
        i === nothing && continue
        r = rango_docstring(lineas, lenguaje, i)
        r === nothing && continue
        lenguaje == "python" ? push!(hechas, join(lineas[i:last(r)], "\n")) : push!(hechas, join(lineas[first(r):i], "\n"))
    end
    return isempty(hechas) ? instrucciones_modelo("proponer_docstrings.sin_muestras", "(ninguno: esta librería aún no tiene docstrings)") :
                             join(hechas, "\n\n")
end

"Hasta tres líneas del códice (texto y bloques de sus capítulos) donde se usa `nombre`."
function usos(raiz, nombre)
    p = Regex("(?<![\\w!.])\\Q" * nombre * "\\E\\s*\\(")
    salida = String[]
    temas = joinpath(raiz, "Temas")
    isdir(temas) || return ""
    for d in sort(readdir(temas))
        f = joinpath(temas, d, "index.html")
        isfile(f) || continue
        for l in eachline(f)
            occursin(p, l) || continue
            push!(salida, d * ": " * first(strip(l), 300))
            length(salida) >= 3 && return join(salida, "\n")
        end
    end
    return isempty(salida) ? instrucciones_modelo("proponer_docstrings.sin_usos", "(no aparece en los capítulos)") : join(salida, "\n")
end

cabecera_lib(ind, lib) = (c = string(get(get(ind["librerias"], lib, Dict()), "cabecera", "")); length(c) > MAX_CABECERA ? first(c, MAX_CABECERA) * "\n[…]" : c)

function peticion(raiz, ind, x, lineas, i)
    a, b = rango_codigo(lineas, x.lenguaje, i)
    actual = x.caso == "sin_firma" ? rellenar(DOCSTRING_ACTUAL; doc = contenido_docstring(lineas, x.lenguaje, rango_docstring(lineas, x.lenguaje, i))) : ""
    rellenar(ROTULOS; libro = titulo_libro(raiz), libreria = x.lib, lenguaje = NOMBRE_LENGUAJE[x.lenguaje],
             cual = x.tipo == "tipo" ? instrucciones_modelo("proponer_docstrings.tipo", "TIPO") :
                                       instrucciones_modelo("proponer_docstrings.funcion", "FUNCIÓN"),
             nombre = x.nombre, caso = x.caso == "sin_firma" ? SIN_FIRMA * "\n" : "",
             cabecera = cabecera_lib(ind, x.lib), muestras = muestras(ind, x.lib, x.lenguaje, x.fichero, x.nombre),
             usos = usos(raiz, x.nombre), codigo = join(lineas[a:b], "\n"), actual = actual)
end

# ── Leer y comprobar la respuesta ──
"""
    limpiar_respuesta(texto, lenguaje = "", nombre = "") -> String

El contenido del docstring, sin lo que el modelo ponga alrededor (una valla ```, las comillas, el /** */). En Julia, la
firma sin sangrar (como queda en el cuaderno, o si el modelo la olvida) se sangra con sus cuatro espacios.
"""
function limpiar_respuesta(texto, lenguaje = "", nombre = "")
    t = strip(replace(string(texto), "\r\n" => "\n"), '\n')
    m = match(r"^\s*```[A-Za-z]*\n(.*)\n\s*```\s*$"s, t)
    m === nothing || (t = m.captures[1])
    t = replace(t, r"^\s*(?:raw)?(\"\"\"|''')[ \t]*\n?" => "", r"\n?[ \t]*(\"\"\"|''')\s*$" => "")
    if occursin(r"^\s*/\*\*", t)
        t = replace(t, r"^\s*/\*\*[ \t]*\n?" => "", r"\n?\s*\*/\s*$" => "")
        t = join([replace(l, r"^\s*\* ?" => "") for l in split(t, '\n')], "\n")
    end
    t = rstrip(strip(t, '\n'))
    if lenguaje == "julia" && !isempty(nombre)
        ls = split(t, '\n')
        k = 1
        firma = Regex("^\\Q" * nombre * "\\E\\s*[({]")      # (una línea que empieza por «nombre(», no una frase)
        while k <= length(ls) && (occursin(firma, ls[k]) || strip(ls[k]) == nombre)
            ls[k] = "    " * ls[k]
            k += 1
        end
        t = join(ls, "\n")
    end
    return String(t)
end

aviso(texto; huecos...) = rellenar(texto; huecos...)

"Los nombres de los argumentos de una firma («f(a, b::Int = 2; c...) -> T» → a, b, c)."
function argumentos(firma)
    i = findfirst('(', firma)
    i === nothing && return String[]
    nivel, j = 0, i
    for (k, c) in pairs(firma)
        k < i && continue
        c in "([{" && (nivel += 1)
        c in ")]}" && (nivel -= 1; nivel == 0 && (j = k; break))
    end
    dentro = firma[nextind(firma, i):prevind(firma, j)]
    partes, nivel, actual = String[], 0, IOBuffer()
    for c in dentro
        c in "([{" && (nivel += 1)
        c in ")]}" && (nivel -= 1)
        if nivel == 0 && c in ",;"
            push!(partes, String(take!(actual)))
        else
            print(actual, c)
        end
    end
    push!(partes, String(take!(actual)))
    nombres = String[]
    for p in partes
        m = match(r"^\s*([^\W\d][\w!]*)", replace(p, r"^\s*(?:\.\.\.)" => ""))
        m === nothing || push!(nombres, m.captures[1])
    end
    return nombres
end

# (¿es el fichero, con el docstring puesto, código válido? codigo_valido, de Comun: herramientas/comun/sintaxis.jl)
sintaxis(texto, lenguaje) = codigo_valido(texto, lenguaje)

"""
    problemas(contenido, x, lineas, i) -> ([String], comprobacion)

Lo que no vale de un docstring propuesto (para pedir al modelo que lo corrija y para avisar al autor), y si el fichero
con él sigue siendo código válido: «pasa», «falla» o «sin_comprobar».
"""
function problemas(contenido, x, lineas, i)
    p = String[]
    isempty(strip(contenido)) && return [aviso(instrucciones_modelo("proponer_docstrings.vacio", "la respuesta está vacía"))], "falla"
    delim = x.lenguaje == "javascript" ? "*/" : "\"\"\""
    occursin(delim, contenido) && push!(p, aviso(instrucciones_modelo("proponer_docstrings.comillas", "no escribas «{delimitador}»: solo el contenido del docstring"); delimitador = delim))
    length(split(contenido, '\n')) > 25 && push!(p, aviso(instrucciones_modelo("proponer_docstrings.largo", "es demasiado largo: de 2 a 10 líneas")))
    a, b = rango_codigo(lineas, x.lenguaje, i)
    codigo = join(lineas[a:b], "\n")
    tiene(n) = occursin(Regex("(?<![\\w!])\\Q" * n * "\\E(?![\\w!])"), codigo)
    if x.lenguaje == "julia"
        # (en un docstring de Julia, un «$» sin barra se interpola —la librería fallaría al cargarse— y «\f», «\n»… son
        #  caracteres especiales: Meta.parseall no lo ve)
        occursin(r"(?<!\\)\$", contenido) && push!(p, aviso(instrucciones_modelo("proponer_docstrings.dolar", "en Julia, «\$» se escribe «\\\$» dentro de un docstring (si no, se interpola)")))
        occursin(r"(?<!\\)\\[A-Za-z]", contenido) && push!(p, aviso(instrucciones_modelo("proponer_docstrings.barra", "en Julia, la barra de una fórmula se escribe doble dentro de un docstring («\\\\frac», no «\\frac»)")))
        firmas = String[]
        for l in split(contenido, '\n')
            (startswith(l, "    ") && !isempty(strip(l))) || break
            push!(firmas, strip(l))
        end
        # (la de un tipo abstracto no es una llamada: basta con que lo nombre)
        if isempty(firmas) || !any(f -> x.tipo == "tipo" ? occursin(x.nombre, f) : startswith(f, x.nombre), firmas)
            push!(p, aviso(instrucciones_modelo("proponer_docstrings.firma", "la primera línea tiene que ser la firma, sangrada con cuatro espacios: «    {nombre}(…)»"); nombre = x.nombre))
        else
            for f in firmas, n in argumentos(f)
                tiene(n) || push!(p, aviso(instrucciones_modelo("proponer_docstrings.argumento", "«{argumento}», de la firma, no está en la definición"); argumento = n))
            end
        end
    elseif x.lenguaje == "javascript"
        cab = lineas[i]
        for m in eachmatch(r"@param\s+(?:\{[^}]*\}\s*)?\[?([A-Za-z_$][\w$]*)", contenido)
            occursin(Regex("\\b\\Q" * m.captures[1] * "\\E\\b"), cab) ||
                push!(p, aviso(instrucciones_modelo("proponer_docstrings.param", "@param {parametro} no es un parámetro de la función"); parametro = m.captures[1]))
        end
    end
    nuevas, _, _ = con_docstring(lineas, x.lenguaje, i, contenido)
    ok, error = sintaxis(join(nuevas, "\n"), x.lenguaje)
    ok === false && push!(p, aviso(instrucciones_modelo("proponer_docstrings.sintaxis", "con él, el fichero ya no es código válido: {error}"); error = error))
    return unique(p), ok === nothing ? "sin_comprobar" : ok ? "pasa" : "falla"
end

# ── El registro: herramientas/ayuda/docstrings_propuestos.json ──
# {docstrings: {«lib|nombre»: {libreria, lenguaje, fichero, nombre, tipo, caso, definicion, linea, huella, codigo, texto,
#  avisos, comprobacion, modelo, fecha[, estado, original, insertado]}}} (estado: «aceptada» o «quitada»)
function leer(raiz)
    f = joinpath(raiz, REGISTRO)
    isfile(f) ? leer_json(f) : objeto("docstrings" => Objeto())
end
function guardar(raiz, reg)
    f = joinpath(raiz, REGISTRO)
    mkpath(dirname(f))
    write(f * ".tmp", json_texto(reg; sangria = 1) * "\n")
    reemplazar_fichero(f * ".tmp", f)
end

huella(codigo) = string(hash(strip(codigo)); base = 16)
lineas_de(f) = split(replace(read(f, String), "\r\n" => "\n"), '\n')

function apuntar!(raiz, x, lineas, i, contenido, avisos, comprobacion, modelo)
    a, b = rango_codigo(lineas, x.lenguaje, i)
    codigo = join(lineas[a:b], "\n")
    reg = leer(raiz)                                        # (releído: la bandeja puede haber cambiado algo mientras)
    reg["docstrings"][x.clave] = objeto("libreria" => x.lib, "lenguaje" => x.lenguaje,
        "fichero" => replace(relpath(x.fichero, raiz), '\\' => '/'), "nombre" => x.nombre, "tipo" => x.tipo, "caso" => x.caso,
        "definicion" => strip(lineas[i]), "linea" => i, "huella" => huella(codigo), "codigo" => codigo, "texto" => contenido,
        "avisos" => avisos, "comprobacion" => comprobacion, "modelo" => modelo,
        "fecha" => Dates.format(now(), "yyyy-mm-dd HH:MM"))
    guardar(raiz, reg)
end

# ── Sin modelo por la API: el cuaderno ──
function escribir_cuaderno(raiz, ind, fichero, hacer)
    io = IOBuffer()
    println(io, "# ", ta("Cuaderno de docstrings"), "\n")
    println(io, ta("Escribe el docstring de cada definición DEBAJO de su «RESPUESTA:». Después:"), "\n",
            "    proponer_docstrings.jl --respuestas=<", ta("este fichero"), "> --modelo=<", ta("quién responde"), ">\n")
    for l in unique(x.lenguaje for x in hacer)
        println(io, "## ", NOMBRE_LENGUAJE[l], "\n\n", instrucciones(l), "\n")
    end
    for x in hacer
        lineas = lineas_de(x.fichero)
        i = buscar_definicion(lineas, x.lenguaje, x.nombre; cerca = x.caso == "sin_firma" ? x.linea : 0)
        i === nothing && continue
        println(io, "\n\n", MARCA_CUADERNO, x.clave, " — «", x.nombre, "» (", NOMBRE_LENGUAJE[x.lenguaje], ")\n")
        println(io, peticion(raiz, ind, x, lineas, i), "\nRESPUESTA:\n")
    end
    write(fichero, String(take!(io)))
    println(tna(length(hacer), "Cuaderno con {n} docstring: {fichero}", "Cuaderno con {n} docstrings: {fichero}"; n = length(hacer), fichero = fichero))
end

# ── La orden ──
function proponer(raiz; libreria = nothing, lenguaje = nothing, nombre = nothing, forzar = false, limite = typemax(Int),
                  nombre_modelo = "", perfil = nothing, pedir = nothing, respuestas = nothing, io = stdout)
    ind = indice(raiz; io)
    lenguaje = lenguaje === nothing || isempty(lenguaje) ? nothing : lenguaje_normalizado(lenguaje)
    reg = leer(raiz)["docstrings"]
    todos = faltan(raiz, ind)
    hacer = [x for x in todos
             if (libreria === nothing || occursin(lowercase(libreria), lowercase(x.lib))) &&
                (lenguaje === nothing || x.lenguaje == lenguaje) && (nombre === nothing || x.nombre == nombre) &&
                (forzar || !haskey(reg, x.clave) || (get(reg[x.clave], "estado", "") == "aceptada"))]
    hacer = first(hacer, limite)
    pedir === nothing || return escribir_cuaderno(raiz, ind, pedir, hacer)
    println(io, tna(length(todos), "{n} definición sin docstring (o, en Julia, sin su firma)", "{n} definiciones sin docstring (o, en Julia, sin su firma)"; n = length(todos)),
            "; ", tna(length(hacer), "{n} por proponer", "{n} por proponer"; n = length(hacer))); flush(io)
    isempty(hacer) && return
    decir(x, avisos, comprobacion) = println(io, "  ", isempty(avisos) ? "✓ " : "⚠ ", x.lib, " · ", x.nombre,
        x.caso == "sin_firma" ? " (" * ta("su firma") * ")" : "",
        comprobacion == "pasa" ? "" : comprobacion == "falla" ? " · " * ta("el fichero no sería válido") : " · " * ta("sin comprobar"),
        isempty(avisos) ? "" : " — " * join(avisos, "; "))
    if respuestas !== nothing
        r = leer_cuaderno(respuestas)
        for x in hacer
            texto = get(r, x.clave, "")
            isempty(texto) && (println(io, "  · ", ta("«{nombre}»: sin respuesta en el cuaderno"; nombre = x.nombre)); continue)
            lineas = lineas_de(x.fichero)
            i = buscar_definicion(lineas, x.lenguaje, x.nombre; cerca = x.caso == "sin_firma" ? x.linea : 0)
            i === nothing && continue
            contenido = limpiar_respuesta(texto, x.lenguaje, x.nombre)
            avisos, comprobacion = problemas(contenido, x, lineas, i)
            apuntar!(raiz, x, lineas, i, contenido, avisos, comprobacion, nombre_modelo)
            decir(x, avisos, comprobacion)
        end
        return println(io, ta("Hecho: los docstrings propuestos esperan en «Revisar» del panel."))
    end
    isempty(nombre_modelo) && (nombre_modelo = string(something(dato(configuracion_libro(raiz), "modelos", "generar", ""), "")))
    modelo = ClienteLLM.ModeloAPI(; perfil, modelo = isempty(nombre_modelo) ? nothing : nombre_modelo)
    M = ClienteLLM
    function preguntar(x, mensajes)
        ESPERAS = (30, 120)
        for intento in 0:length(ESPERAS)
            try
                return M.responder(modelo, mensajes; temperatura = 0.2)
            catch err
                msg = first(sprint(showerror, err), 200)
                intento < length(ESPERAS) || (println(io, "  ✗ «$(x.nombre)»: $msg"); return nothing)
                println(io, "  … ", ta("«{nombre}»: {error} → reintento en {s} s"; nombre = x.nombre, error = msg, s = ESPERAS[intento + 1])); flush(io)
                sleep(ESPERAS[intento + 1])
            end
        end
    end
    fallos = 0
    for (n, x) in enumerate(hacer)
        t0 = time()
        lineas = lineas_de(x.fichero)
        i = buscar_definicion(lineas, x.lenguaje, x.nombre; cerca = x.caso == "sin_firma" ? x.linea : 0)
        i === nothing && (println(io, "  · ", ta("«{nombre}»: no encuentro su definición en {fichero}"; nombre = x.nombre, fichero = x.lib)); continue)
        mensajes = [M.sistema(instrucciones(x.lenguaje)), M.usuario(peticion(raiz, ind, x, lineas, i))]
        contenido, avisos, comprobacion = "", String[], "sin_comprobar"
        for intento in 1:2
            r = preguntar(x, mensajes)
            r === nothing && break
            contenido = limpiar_respuesta(r.texto, x.lenguaje, x.nombre)
            avisos, comprobacion = problemas(contenido, x, lineas, i)
            push!(mensajes, M.asistente(r.texto))
            (isempty(avisos) || intento == 2) && break
            push!(mensajes, M.usuario(aviso(instrucciones_modelo("proponer_docstrings.reintento", "Hay problemas: {problemas}. Repite el docstring COMPLETO, corregido, con la misma forma.");
                                            problemas = join(avisos, "; "))))
        end
        if isempty(contenido)
            (fallos += 1) >= 3 && (println(io, ta("3 definiciones seguidas sin respuesta: me paro (al relanzarlo sigue donde lo dejó).")); break)
            continue
        end
        fallos = 0
        apuntar!(raiz, x, lineas, i, contenido, avisos, comprobacion, modelo.modelo)
        decir(x, avisos, comprobacion)
        println(io, "    $(round(Int, time() - t0)) s · [$n/$(length(hacer))]"); flush(io)
    end
    println(io, ta("Hecho: los docstrings propuestos esperan en «Revisar» del panel."))
end

# ── La revisión (bandeja.jl) ──
"""
    pendientes(raiz) -> [Dict]

Los docstrings que esperan al autor, con `desfasada` si el código de su definición ha cambiado desde que se propuso.
"""
function pendientes(raiz = RAIZ_SISTEMA)
    isfile(joinpath(raiz, REGISTRO)) || return Any[]
    lista = Any[]
    for (k, e) in leer(raiz)["docstrings"]
        haskey(e, "estado") && continue
        f = joinpath(raiz, e["fichero"])
        desfasada = true
        if isfile(f)
            lineas = lineas_de(f)
            i = buscar_definicion(lineas, e["lenguaje"], e["nombre"]; cerca = e["linea"], texto = e["definicion"])
            if i !== nothing
                a, b = rango_codigo(lineas, e["lenguaje"], i)
                desfasada = huella(join(lineas[a:b], "\n")) != e["huella"]
            end
        end
        push!(lista, merge(Dict{String, Any}(e), Dict{String, Any}("clave" => k, "desfasada" => desfasada)))
    end
    return sort(lista; by = e -> (e["libreria"], e["linea"]))
end

function entrada(reg, clave)
    e = get(reg["docstrings"], clave, nothing)
    e === nothing && error(ta("no hay un docstring propuesto para eso"))
    return e
end

"Acepta un docstring (con `texto`, si el autor lo ha retocado): va a su sitio en la librería."
function aceptar!(raiz, clave, texto = nothing)
    reg = leer(raiz)
    e = entrada(reg, clave)
    contenido = limpiar_respuesta(something(texto, e["texto"]), e["lenguaje"], e["nombre"])
    isempty(contenido) && error(ta("el docstring está vacío"))
    f = joinpath(raiz, e["fichero"])
    actual, fin = leer_texto(f)
    lineas = split(actual, '\n')
    i = buscar_definicion(lineas, e["lenguaje"], e["nombre"]; cerca = e["linea"], texto = e["definicion"])
    i === nothing && error(ta("No encuentro la definición de «{nombre}» en {fichero}: ¿ha cambiado de nombre?"; nombre = e["nombre"], fichero = e["fichero"]))
    nuevas, original, insertado = con_docstring(lineas, e["lenguaje"], i, contenido)
    ok, err = sintaxis(join(nuevas, "\n"), e["lenguaje"])
    ok === false && error(ta("Con este docstring, {fichero} ya no sería código válido: {error}"; fichero = e["fichero"], error = err))
    escribir_texto(f * ".tmp", join(nuevas, "\n"); fin)
    reemplazar_fichero(f * ".tmp", f)
    e["estado"] = "aceptada"
    e["original"] = original
    e["insertado"] = insertado
    guardar(raiz, reg)
    return Dict("ok" => true, "fichero" => e["fichero"])
end

"Quita un docstring propuesto (no vale)."
function quitar!(raiz, clave)
    reg = leer(raiz)
    entrada(reg, clave)["estado"] = "quitada"
    guardar(raiz, reg)
    return Dict("ok" => true)
end

"Deshace lo último que se hizo con un docstring en la bandeja (si se aceptó, la librería vuelve a estar como antes)."
function deshacer!(raiz, clave)
    reg = leer(raiz)
    e = entrada(reg, clave)
    if get(e, "estado", "") == "aceptada"
        f = joinpath(raiz, e["fichero"])
        actual, fin = leer_texto(f)
        occursin(e["insertado"], actual) ||
            error(ta("El docstring ya ha cambiado en la librería: arréglalo allí a mano ({fichero})."; fichero = e["fichero"]))
        nuevo = isempty(e["original"]) ? replace(actual, e["insertado"] * "\n" => ""; count = 1) :
                                         replace(actual, e["insertado"] => e["original"]; count = 1)
        escribir_texto(f * ".tmp", nuevo; fin)
        reemplazar_fichero(f * ".tmp", f)
    end
    delete!(e, "estado"); delete!(e, "original"); delete!(e, "insertado")
    guardar(raiz, reg)
    return Dict("ok" => true)
end

function main(args)
    opcion(n) = (i = findfirst(a -> startswith(a, "--$n="), args); i === nothing ? nothing : String(split(args[i], '='; limit = 2)[2]))
    limite = something(tryparse(Int, something(opcion("limite"), "")), typemax(Int))
    proponer(RAIZ_SISTEMA; libreria = opcion("libreria"), lenguaje = opcion("lenguaje"), nombre = opcion("nombre"),
             forzar = "--forzar" in args, limite, nombre_modelo = something(opcion("modelo"), ""), perfil = opcion("perfil"),
             pedir = opcion("pedir"), respuestas = opcion("respuestas"))
    return 0
end

end # module

abspath(PROGRAM_FILE) == (@__FILE__) && exit(ProponerDocstrings.main(ARGS))
