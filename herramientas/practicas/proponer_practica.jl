#=
proponer_practica.jl — la PRÁCTICA de un capítulo a partir de sus bloques ejecutables (CONVENCIONES.md §4: un script de
VS Code con celdas y explicaciones, en la carpeta de las prácticas con el nombre del capítulo). Casi todo es MECÁNICO:
una celda por bloque, en el orden del capítulo, con las rutas de las librerías relativas a la carpeta de la práctica y
la cabecera «CÓMO USARLO EN VS CODE». Un MODELO DE LENGUAJE solo redacta lo que no se puede sacar solo: un párrafo para
la cabecera y el título y la explicación de cada celda, que conecta su código con la teoría del capítulo. No va a la
carpeta de las prácticas: espera en herramientas/practicas/practicas_propuestas.json a que el autor la acepte (tal
cual o retocada) o la quite en la bandeja de «Revisar» del panel, como todo lo que propone un modelo.

    julia --project=Julia/Servidor herramientas/practicas/proponer_practica.jl --capitulo=<carpeta o id>
          [--lenguaje=julia|python|javascript] [--sin-modelo] [--modelo=…] [--perfil=…]
          [--pedir=<fichero>] [--respuestas=<fichero> --modelo=<quién responde>] [--sin-ejecutar]

Lenguajes: Julia, Python y JavaScript (el principal del códice si no se dice otro). La de JavaScript es un script de
Node, como las que se escriben a mano (CONVENCIONES.md §4): se ejecuta entero, partido en trozos con su título.

Los bloques que no tienen sentido fuera de la página se dejan fuera, con una nota: los EJERCICIOS (se hacen en la
página, con sus pruebas), los que leen datos de otro lenguaje (`compartido`, `julia(…)`) y, en JavaScript, los que usan
lo que solo hay en la página (el lienzo, `figura`, los controles, el documento, los módulos con `import(…)`, `await`).
Si alguno deja datos para otro lenguaje (`compartir`), la práctica define al principio un `compartir` que no hace nada.
En JavaScript, además, lo que la página hace sola: `cargar("x.js")` (una vez, en el ámbito global, con la ruta de las
librerías relativa a la práctica), enseñar el valor de la última línea (aquí, con `console.log`) y dejar que un bloque
vuelva a declarar con `const` o `let` lo que declaró otro (aquí, la primera declaración pasa a `let` y las demás son
asignaciones).

SE COMPRUEBA SOLA: los títulos y las explicaciones (una por celda, sin lo que rompería el script: lo que cerraría un
comentario, una línea que empiece por «##»…), que el fichero sea código válido y, sobre todo, EJECUTÁNDOLA: con
herramientas/comprobar/ejecutar_practicas.jl, como «Ejecutar todas las prácticas» (Julia en el entorno del códice;
Python con uv y los paquetes de [codigo.python]), desde su carpeta. --sin-ejecutar se lo salta.

SIN MODELO (--sin-modelo): la práctica con el título de su sección en cada celda y sin explicaciones, para escribirlas
a mano. SIN MODELO POR LA API (--pedir y --respuestas): un cuaderno con las peticiones, que responde una persona o un
modelo en conversación (en los códices del autor del sistema, Claude en su sesión), como en proponer_ejercicios.jl.

Desde el panel (bandeja.jl): `pendientes(raiz)`, `aceptar!(raiz, clave, texto)`, `quitar!(…)` y `deshacer!(…)`.
=#
isdefined(Main, :Comun) || Base.include(Main, joinpath(@__DIR__, "..", "comun", "Comun.jl"))
isdefined(Main, :SeccionesCapitulo) || Base.include(Main, joinpath(@__DIR__, "..", "comun", "secciones_capitulo.jl"))

module ProponerPractica

using Main.Comun
using Main.Comun.Idioma: t
const Idioma = Main.Comun.Idioma
using Main.SeccionesCapitulo: MARCA_CUADERNO, leer_cuaderno, rellenar, titulo_libro, titulo_capitulo, carpeta_capitulo,
                              fuente_capitulo, encabezados
using Dates

# (el cliente de modelos del sistema, en su propio módulo: sus nombres no se mezclan con los de Comun)
module ClienteLLM
include(joinpath(@__DIR__, "..", "..", "Julia", "Servidor", "llm", "LLM.jl"))
end

const REGISTRO = joinpath("herramientas", "practicas", "practicas_propuestas.json")
const LENGUAJES = ("julia", "python", "javascript")
const NOMBRE_LENGUAJE = Dict("julia" => "Julia", "python" => "Python", "javascript" => "JavaScript")
const EXTENSION = Dict("julia" => ".jl", "python" => ".py", "javascript" => ".js")
const MAX_LINEAS_BLOQUE = 40             # del código de un bloque que se le pasa al modelo
const MAX_PROSA = 500                    # caracteres del texto de antes de cada bloque
const CELDAS_POR_LOTE = 12               # celdas por petición al modelo (un capítulo con muchos bloques, en varias)
const TIEMPO_EJECUCION = 20 * 60         # segundos (el de ejecutar_practicas.jl)

# ── Las instrucciones al modelo (en el idioma del códice: herramientas/idiomas/modelos_<código>.toml) ──
const INSTRUCCIONES = instrucciones_modelo("proponer_practica", raw"""
Redactas las EXPLICACIONES de una PRÁCTICA de un libro universitario (un «códice»): un script de {lenguaje} que el
lector ejecuta {como}, con los bloques de código de un capítulo, en su orden. El código ya está escrito y no se
cambia: tú escribes lo que lo acompaña.

Te doy el capítulo celda a celda: para cada una, la sección del capítulo en la que está, el texto que la precede y su
código. Escribe:

- (solo si te lo pido) CABECERA: de 2 a 5 líneas que digan qué se practica en el capítulo y qué hará el lector.
- Para CADA celda, en orden y sin saltarte ninguna: «CELDA n: un título breve» (lo que hace la celda, en pocas
  palabras, como un rótulo) y, en las líneas siguientes, una explicación de 1 a 4 líneas que conecte el código con la
  teoría del capítulo: qué idea ilustra, qué mirar en el resultado o qué probar a cambiar. Si el título lo dice todo,
  sin explicación.

La forma, exactamente (sin nada antes ni después y sin ``` alrededor):

CABECERA:
…

CELDA 1: …
…

CELDA 2: …

Las reglas:
- En el idioma del texto del capítulo, con su notación y sus nombres; nada que no esté en el capítulo o en el código.
- Texto sencillo, sin Markdown (sin **, sin listas con viñetas): va en los comentarios del script. Las fórmulas, si
  hacen falta, en texto plano (n(n+1)/2) o como en el libro ($…$).
- No copies el código en la explicación ni la empieces con «Esta celda…».
- El lector la ejecuta fuera de la página: nada de los botones, los avisos ni las pestañas de la página.
""")

const COMO_CELDAS = instrucciones_modelo("proponer_practica.como_celdas", "en VS Code, celda a celda")
const COMO_NODE = instrucciones_modelo("proponer_practica.como_node", "con Node, entero y de arriba abajo (cada CELDA es un trozo del script con su título)")

const ROTULOS = instrucciones_modelo("proponer_practica.rotulos", raw"""
LIBRO: «{libro}». CAPÍTULO: «{capitulo}». LENGUAJE: {lenguaje}.
{cabecera}
{celdas}""")

const PIDE_CABECERA = instrucciones_modelo("proponer_practica.cabecera", "Escribe también la CABECERA.")
const SIN_CABECERA = instrucciones_modelo("proponer_practica.sin_cabecera", "Sin CABECERA: solo las celdas de la {desde} a la {hasta}.")

const CELDA = instrucciones_modelo("proponer_practica.celda", raw"""
── CELDA {n} (sección «{seccion}»)
EL TEXTO DE ANTES:
<<<
{prosa}
>>>
SU CÓDIGO:
<<<
{codigo}
>>>
""")

instrucciones(lenguaje) = rellenar(INSTRUCCIONES; lenguaje = NOMBRE_LENGUAJE[lenguaje],
                                  como = lenguaje == "javascript" ? COMO_NODE : COMO_CELDAS)

# (en JavaScript, lo que solo hay en la página: el lienzo, las figuras, los controles, el documento, los módulos ES y
#  el `await` de primer nivel, que la página admite porque ejecuta cada bloque dentro de una función asíncrona)
const SOLO_PAGINA_JS = r"(?<![\w.$])(lienzo|canvas|figura|figure|deslizador|slider|boton|button)\s*\(|(?<![\w.$])(document|window|requestAnimationFrame|OffscreenCanvas|localStorage)\b|(?<![\w.$])import\s*\(|^\s*await\b|[=(,]\s*await\b"m

# ── Las celdas: los bloques del capítulo en ese lenguaje ──
"""
    celdas(raiz, carpeta, lenguaje) -> (celdas, fuera, compartir)

Las celdas de la práctica: un NamedTuple por bloque (`codigo` con las rutas de la práctica, `seccion`, `prosa`, `linea`),
los bloques que se quedan FUERA (`(linea, motivo)`) y los nombres de `compartir` que usan (para definirlos).
"""
function celdas(raiz, carpeta, lenguaje)
    texto = replace(fuente_capitulo(raiz, carpeta), "\r\n" => "\n")
    lineas = split(texto, '\n')
    encs = encabezados(lineas)
    destino = carpeta_practica(raiz, carpeta, lenguaje)
    libs = Comun.carpetas_codigo(raiz, "librerias")[lenguaje]
    lista, fuera, comparte = Any[], Any[], Set{String}()
    con_error = bloques_con_error(raiz, carpeta)
    anterior = 0                         # (la línea donde acabó el bloque anterior: la prosa va desde ahí)
    for b in bloques_de_pagina(texto)
        b.lenguaje == lenguaje || continue
        seccion = let k = findlast(e -> e[1] < b.linea && e[2] >= 2, encs)
            k === nothing ? titulo_capitulo(raiz, carpeta) : titulo_sin_nivel(encs[k][3])
        end
        if b.ejercicio
            push!(fuera, (linea = b.linea, seccion, motivo = "ejercicio"))
        elseif occursin(r"(?<![\w.])(compartido|shared)\b|(?<![\w.])julia\s*\("m, b.codigo) ||
               (lenguaje == "python" && occursin(r"^\s*await\b"m, b.codigo))
            push!(fuera, (linea = b.linea, seccion, motivo = "otro_lenguaje"))
        elseif lenguaje == "javascript" && occursin(SOLO_PAGINA_JS, b.codigo)
            push!(fuera, (linea = b.linea, seccion, motivo = "pagina"))
        else
            for m in eachmatch(r"(?<![\w.])(compartir|share)\s*\(", b.codigo)
                push!(comparte, m.captures[1])
            end
            push!(lista, (codigo = rutas_practica(b.codigo, lenguaje, libs, destino), seccion, linea = b.linea,
                          prosa = prosa(lineas, anterior, b.linea, encs), falla = strip(b.codigo) in con_error))
        end
        # (el final del bloque, para la prosa del siguiente: su valla de cierre)
        anterior = b.linea + length(split(b.codigo, '\n')) + 1
    end
    lenguaje == "javascript" && (lista = preparar_js(lista))
    return lista, fuera, sort(collect(comparte))
end

# ── JavaScript: lo que la página hace sola y un script de Node no ──
const DECLARACION_JS = r"^(const|let)\s+([A-Za-z_$][\w$]*)\s*="m
const NO_EXPRESION_JS = r"^(?:(?:const|let|var|function|async\s+function|class|if|else|for|while|do|switch|try|catch|finally|return|throw|import|export|break|continue)\b|console\.\w+\s*\(|[{}.])"

"¿Están equilibrados los paréntesis, corchetes y llaves de una línea (sin mirar dentro de las cadenas)?"
function equilibrada(l)
    s = replace(l, r"\"(?:\\.|[^\"\\])*\"|'(?:\\.|[^'\\])*'|`(?:\\.|[^`\\])*`" => "\"\"")
    return all(count(a, s) == count(b, s) for (a, b) in (('(', ')'), ('[', ']'), ('{', '}')))
end

"""
    ultima_expresion(codigo) -> String

En la página, el valor de la ÚLTIMA LÍNEA de un bloque de JavaScript se enseña debajo; en un script de Node no se
enseñaría nada. Si la última línea es una expresión completa (sus paréntesis cerrados, la anterior acabada en `;` o en
`}` y nada de declaraciones, asignaciones ni órdenes), va dentro de `console.log(…)`. Si no, se deja como está.
"""
function ultima_expresion(codigo)
    ls = split(rstrip(codigo), '\n')
    k = findlast(l -> !isempty(strip(l)) && !startswith(strip(l), "//"), ls)
    k === nothing && return codigo
    l = strip(ls[k])
    e = rstrip(l, ';')
    previa = findlast(x -> !isempty(strip(x)) && !startswith(strip(x), "//"), ls[1:k-1])
    completa = previa === nothing || endswith(rstrip(ls[previa]), r"[;}]")
    (completa && !isempty(e) && equilibrada(e) && !occursin(NO_EXPRESION_JS, e) &&
     !occursin(r"(?<![=!<>])=(?![=>])|\+\+|--|\+=|-=", e) && !endswith(e, r"[,({\[+\-*/&|?:]")) || return codigo
    sangria = match(r"^\s*", ls[k]).match
    ls[k] = sangria * "console.log(" * e * ");"
    return join(ls, '\n')
end

"""
    preparar_js(celdas) -> celdas

Lo que la página de JavaScript permite y un script no: volver a declarar con `const` o `let`, en un bloque, lo que
declaró uno anterior (la primera declaración pasa a `let` y las siguientes a asignaciones), y enseñar el valor de la
última línea (`ultima_expresion`).
"""
function preparar_js(cs)
    primera = Dict{String, Int}()          # nombre → la celda donde se declaró primero
    repetidos = Set{String}()
    for (i, c) in enumerate(cs), m in eachmatch(DECLARACION_JS, c.codigo)
        n = m.captures[2]
        haskey(primera, n) ? (primera[n] != i && push!(repetidos, n)) : (primera[n] = i)
    end
    return map(enumerate(cs)) do (i, c)
        codigo = c.codigo
        for n in repetidos
            r = Regex("^(const|let)(\\s+)" * replace(n, "\$" => "\\\$") * "(\\s*=)", "m")
            if primera[n] == i
                codigo = replace(codigo, r => SubstitutionString("let\\2" * n * "\\3"); count = 1)
            else
                codigo = replace(codigo, r => SubstitutionString(n * "\\3"))
            end
        end
        merge(c, (codigo = ultima_expresion(codigo),))
    end
end

"""
    bloques_con_error(raiz, carpeta) -> Set{String}

El código de los bloques cuyo resultado GUARDADO (index.salidas.js) es un error: los que fallan a propósito, para
enseñar cómo se ve un error. En la práctica van dentro de un `try`, para que el error se vea sin pararla.
"""
function bloques_con_error(raiz, carpeta)
    f = joinpath(raiz, "Temas", carpeta, "index.salidas.js")
    isfile(f) || return Set{String}()
    s = read(f, String)
    i, j = findfirst('{', s), findlast('}', s)
    (i === nothing || j === nothing) && return Set{String}()
    datos = try Comun.JSON.parse(s[i:j]) catch; return Set{String}() end
    return Set{String}(strip(string(b["codigo"])) for b in get(datos, "bloques", [])
                       if b isa AbstractDict && (r = get(b, "resultado", nothing); r isa AbstractDict && get(r, "error", nothing) !== nothing))
end

"El texto de antes de un bloque (desde el anterior o desde su encabezado), sin las líneas de las vallas, acortado."
function prosa(lineas, desde, hasta, encs)
    k = findlast(e -> e[1] < hasta, encs)
    k === nothing || (desde = max(desde, encs[k][1]))
    trozo = strip(join(lineas[max(desde + 1, 1):hasta-1], "\n"))
    trozo = replace(trozo, r"^\s*(~{3,}|`{3,}).*$"m => "")
    trozo = strip(replace(trozo, r"\n{3,}" => "\n\n"))
    length(trozo) > MAX_PROSA && (trozo = "[…] " * last(trozo, MAX_PROSA))
    return isempty(trozo) ? "—" : trozo
end

"La carpeta de la práctica de un capítulo: la de las prácticas de ese lenguaje y, dentro, la del capítulo."
carpeta_practica(raiz, carpeta, lenguaje) = joinpath(Comun.carpetas_codigo(raiz, "practicas")[lenguaje], carpeta)

"La ruta de `destino` a `libs`, con «/» (la que escribe la práctica)."
ruta_relativa(libs, destino) = replace(relpath(libs, destino), '\\' => '/')

"""
    rutas_practica(codigo, lenguaje, libs, destino) -> String

El código de un bloque con las rutas de la práctica: en Julia, `include("Libreria.jl")` (que en la página se busca en la
carpeta de las librerías) pasa a ser relativo a la carpeta de la práctica. En Python, nada: la cabecera pone la carpeta
de las librerías en `sys.path`.
"""
function rutas_practica(codigo, lenguaje, libs, destino)
    lenguaje == "julia" || return codigo
    return replace(codigo, r"include\(\s*\"([^\"]+\.jl)\"\s*\)" => function (s)
        f = match(r"\"([^\"]+)\"", s).captures[1]
        (isabspath(f) || !isfile(joinpath(libs, f))) && return s
        return "include(\"" * ruta_relativa(libs, destino) * "/" * f * "\")"
    end)
end

# ── El fichero de la práctica ──
nombre_fichero(raiz, lenguaje) = (Idioma.cargar!(raiz); t("practica") * EXTENSION[lenguaje])

"Una línea larga, partida por palabras en líneas de `ancho` caracteres como mucho (las de los comentarios del script)."
function partir(l, ancho = 110)
    length(l) <= ancho && return [String(l)]
    lineas, actual = String[], ""
    for p in split(l, ' ')
        if !isempty(actual) && length(actual) + 1 + length(p) > ancho
            push!(lineas, actual)
            actual = String(p)
        else
            actual = isempty(actual) ? String(p) : actual * " " * p
        end
    end
    isempty(actual) || push!(lineas, actual)
    return lineas
end

"Un comentario de la práctica (las líneas de una explicación), con la forma de su lenguaje."
function comentario(texto, lenguaje)
    ls = reduce(vcat, [partir(l) for l in split(strip(texto), '\n')]; init = String[])
    lenguaje == "python" && return join(["# " * l for l in ls], "\n")
    lenguaje == "javascript" && return join(["// " * l for l in ls], "\n")
    length(ls) == 1 && return "#= " * ls[1] * " =#"
    return join(vcat(["#="], ls, ["=#"]), "\n")
end

"""
    con_try(codigo, lenguaje) -> String

El código de un bloque que falla a propósito, dentro de un `try` que muestra el error y sigue. Los nombres que pone
la práctica (aquí, el del error) van en el idioma del códice, como los del autor: `t("error_del_bloque")`.
"""
function con_try(codigo, lenguaje)
    dentro = join([isempty(strip(l)) ? "" : "    " * l for l in split(codigo, '\n')], "\n")
    e = t("error_del_bloque")
    lenguaje == "python" && return "try:\n" * dentro * "\nexcept Exception as " * e * ":\n    print(repr(" * e * "))"
    lenguaje == "javascript" && return "try {\n" * dentro * "\n} catch (" * e * ") {\n    console.log(String(" * e * "));\n}"
    return "try\n" * dentro * "\ncatch " * e * "\n    showerror(stdout, " * e * ")\n    println()\nend"
end

"Una celda: su marca con el título, su explicación (si la hay) y su código."
function celda_texto(titulo, explicacion, codigo, lenguaje)
    marca = lenguaje == "python" ? "# %% " : lenguaje == "javascript" ? "// ── " : "## "
    partes = [marca * titulo]
    isempty(strip(explicacion)) || push!(partes, comentario(explicacion, lenguaje))
    isempty(strip(codigo)) || push!(partes, codigo)
    return join(partes, "\n")
end

"""
    montar(raiz, carpeta, lenguaje, cs, fuera, comparte, cabecera, textos) -> String

La práctica entera: la cabecera (el nombre, el capítulo, el párrafo del modelo y «CÓMO USARLO»), las celdas que
preparan (la carpeta de las librerías en Python; el `compartir` que no hace nada) y una celda por bloque, con su título
y su explicación (`textos[i] = (titulo, explicacion)`; sin ellos, el título de su sección).
"""
function montar(raiz, carpeta, lenguaje, cs, fuera, comparte, cabecera, textos)
    Idioma.cargar!(raiz)
    nombre = nombre_fichero(raiz, lenguaje)
    cap = titulo_capitulo(raiz, carpeta)
    uso = lenguaje == "julia" ?
        [t("CÓMO USARLO EN VS CODE"),
         "  " * t("Abre la carpeta del paquete entera (Archivo → Abrir carpeta), para que VS Code use el entorno del códice."),
         "  " * t("Cada bloque que empieza con «##» es una CELDA: ponte en ella y pulsa Mayús+Intro para ejecutarla."),
         "  " * t("Ejecuta las celdas en orden: muchas usan lo que han definido las anteriores.")] :
          lenguaje == "javascript" ?
        [t("CÓMO USARLO"),
         "  " * t("Con Node, desde esta carpeta: node {fichero} (o, en VS Code, «Ejecutar y depurar»)."; fichero = nombre),
         "  " * t("Se ejecuta entero, de arriba abajo: cada trozo usa lo que han definido los anteriores.")] :
        [t("CÓMO USARLO EN VS CODE"),
         "  " * t("Abre la carpeta del paquete entera (Archivo → Abrir carpeta), con la extensión de Python instalada."),
         "  " * t("Cada bloque que empieza con «# %%» es una CELDA: ponte en ella y pulsa Mayús+Intro para ejecutarla."),
         "  " * t("Ejecuta las celdas en orden: muchas usan lo que han definido las anteriores.")]
    cab = [nombre * " — " * t("prácticas del capítulo «{capitulo}»"; capitulo = cap)]
    isempty(strip(cabecera)) || push!(cab, "", reduce(vcat, [partir(l) for l in split(strip(cabecera), '\n')])...)
    if !isempty(fuera)
        push!(cab, "", t("Se quedan en el capítulo (no tienen sentido fuera de la página):"))
        for f in fuera
            push!(cab, "  - " * (f.motivo == "ejercicio" ? t("un ejercicio de «{seccion}» (se hace en la página, con sus pruebas)"; seccion = f.seccion) :
                                 f.motivo == "pagina" ? t("un bloque de «{seccion}» que usa lo que solo hay en la página (el lienzo, las figuras, los controles)"; seccion = f.seccion) :
                                                        t("un bloque de «{seccion}» que usa datos de otro lenguaje"; seccion = f.seccion)))
        end
    end
    push!(cab, "", uso...)
    partes = String[lenguaje == "julia" ? join(vcat(["#="], cab, ["=#"]), "\n") :
                    lenguaje == "javascript" ? join(vcat(["/**"], [rstrip(" * " * replace(l, "*/" => "* /")) for l in cab], [" */"]), "\n") :
                                          join(vcat(["\"\"\""], cab, ["\"\"\""]), "\n")]
    libs = Comun.carpetas_codigo(raiz, "librerias")[lenguaje]
    destino = carpeta_practica(raiz, carpeta, lenguaje)
    # (los nombres del código que pone la práctica, en el idioma del códice, como los del autor)
    nom, val, ruta, cargadas = t("nombre"), t("valor"), t("ruta"), t("cargadas")
    if lenguaje == "python" && isdir(libs)
        push!(partes, celda_texto(t("La carpeta de las librerías del códice (relativa a esta)"), "",
                                  "import sys\nsys.path.insert(0, \"" * ruta_relativa(libs, destino) * "\")", lenguaje))
    end
    if lenguaje == "javascript" && any(c -> occursin(r"(?<![\w.$])(cargar|load)\s*\(", c.codigo), cs)
        usa_load = any(c -> occursin(r"(?<![\w.$])load\s*\(", c.codigo), cs)
        usa_cargar = any(c -> occursin(r"(?<![\w.$])cargar\s*\(", c.codigo), cs)
        fn = usa_cargar ? "cargar" : "load"           # (el nombre que usan los bloques; los dos, si usan los dos)
        push!(partes, celda_texto(t("{funcion}(): una librería del códice, como en la página"; funcion = fn),
                                  t("Como en la página, {funcion}(\"x.js\") ejecuta la librería en el ámbito global, una sola vez; aquí la busca en la carpeta de las librerías, relativa a esta."; funcion = fn),
                                  "const " * cargadas * " = new Set();\n" *
                                  "function " * fn * "(" * nom * ") {\n" *
                                  "    if (" * cargadas * ".has(" * nom * ")) return;\n" *
                                  "    " * cargadas * ".add(" * nom * ");\n" *
                                  "    const " * ruta * " = require(\"path\").join(__dirname, \"" * ruta_relativa(libs, destino) * "\", " * nom * ");\n" *
                                  "    require(\"vm\").runInThisContext(require(\"fs\").readFileSync(" * ruta * ", \"utf8\"), {filename: " * ruta * "});\n" *
                                  "}" * (usa_load && usa_cargar ? "\nconst load = cargar;" : ""), lenguaje))
    end
    if !isempty(comparte)
        args = nom * ", " * val
        defs = lenguaje == "julia" ? join([c * "(" * args * "; kw...) = " * val for c in comparte], "\n") :
               lenguaje == "javascript" ? join(["function " * c * "(" * args * ") { return " * val * "; }" for c in comparte], "\n") :
                                     join(["def " * c * "(" * args * ", **kw):\n    return " * val for c in comparte], "\n\n")
        push!(partes, celda_texto(t("Lo que en el capítulo pasa datos a otro lenguaje"),
                                  t("En el capítulo, {funcion}(nombre, valor) deja un dato para los bloques de otro lenguaje; aquí no hace falta, así que no hace nada."; funcion = first(comparte)),
                                  defs, lenguaje))
    end
    for (i, c) in enumerate(cs)
        titulo, explicacion = i <= length(textos) && textos[i] !== nothing ? textos[i] : (c.seccion, "")
        codigo = c.codigo
        if c.falla
            nota = t("En el capítulo, este bloque falla a propósito: aquí va dentro de un «try», para que se vea el error sin parar la práctica.")
            explicacion = isempty(strip(explicacion)) ? nota : explicacion * "\n" * nota
            codigo = con_try(codigo, lenguaje)
        end
        push!(partes, celda_texto(titulo, explicacion, codigo, lenguaje))
    end
    return join(partes, "\n\n") * "\n"
end

# ── Lo que se le pide al modelo y lo que responde ──
function peticion(raiz, carpeta, lenguaje, cs, rango)
    texto_celdas = join([rellenar(CELDA; n = i, seccion = cs[i].seccion, prosa = cs[i].prosa,
                                  codigo = (ls = split(cs[i].codigo, '\n'); length(ls) > MAX_LINEAS_BLOQUE ?
                                            join(ls[1:MAX_LINEAS_BLOQUE], "\n") * "\n[…]" : cs[i].codigo))
                         for i in rango], "\n")
    rellenar(ROTULOS; libro = titulo_libro(raiz), capitulo = titulo_capitulo(raiz, carpeta),
             lenguaje = NOMBRE_LENGUAJE[lenguaje],
             cabecera = first(rango) == 1 ? PIDE_CABECERA * "\n" : rellenar(SIN_CABECERA; desde = first(rango), hasta = last(rango)) * "\n",
             celdas = texto_celdas)
end

"""
    leer_respuesta(texto) -> (cabecera, Dict(n => (titulo, explicacion)))

Lo que ha escrito el modelo, por sus marcas «CABECERA:» y «CELDA n: título» (también en inglés, «HEADER:» y «CELL n:»).
"""
function leer_respuesta(texto)
    t_ = replace(string(texto), "\r\n" => "\n")
    m = match(r"^\s*```[A-Za-z]*\n(.*)\n\s*```\s*$"s, t_)
    m === nothing || (t_ = m.captures[1])
    cabecera, actual, textos = String[], nothing, Dict{Int, Any}()
    for l in split(t_, '\n')
        if (c = match(r"^\s*\**\s*(?:CELDA|CELL)\s+(\d+)\s*\**\s*[:.]\s*\**\s*(.*?)\s*\**\s*$"i, l)) !== nothing
            actual = parse(Int, c.captures[1])
            textos[actual] = (strip(c.captures[2]), String[])
        elseif (c = match(r"^\s*\**\s*(?:CABECERA|HEADER)\s*\**\s*:\s*(.*)$"i, l)) !== nothing
            actual = 0
            isempty(strip(c.captures[1])) || push!(cabecera, strip(c.captures[1]))
        elseif actual == 0
            push!(cabecera, rstrip(l))
        elseif actual !== nothing
            push!(textos[actual][2], rstrip(l))
        end
    end
    limpiar(ls) = strip(join(ls, "\n"))
    return limpiar(cabecera), Dict(n => (String(v[1]), String(limpiar(v[2]))) for (n, v) in textos)
end

aviso(texto; huecos...) = rellenar(texto; huecos...)

"Lo que no vale de los textos de un lote (para pedir que lo corrija y para avisar al autor)."
function problemas(lenguaje, rango, textos)
    p = String[]
    for i in rango
        haskey(textos, i) || (push!(p, aviso(instrucciones_modelo("proponer_practica.falta", "falta la CELDA {n}"); n = i)); continue)
        titulo, expl = textos[i]
        isempty(titulo) && push!(p, aviso(instrucciones_modelo("proponer_practica.sin_titulo", "la CELDA {n} no tiene título"); n = i))
        length(titulo) > 100 && push!(p, aviso(instrucciones_modelo("proponer_practica.titulo_largo", "el título de la CELDA {n} es demasiado largo: un rótulo breve"); n = i))
        length(split(expl, '\n')) > 8 && push!(p, aviso(instrucciones_modelo("proponer_practica.larga", "la explicación de la CELDA {n} es demasiado larga: de 1 a 4 líneas"); n = i))
        if lenguaje == "julia"
            occursin(r"#=|=#", titulo * "\n" * expl) && push!(p, aviso(instrucciones_modelo("proponer_practica.comentario", "la CELDA {n} lleva «#=» o «=#», que cerrarían el comentario del script"); n = i))
            occursin(r"^\s*##"m, expl) && push!(p, aviso(instrucciones_modelo("proponer_practica.marca", "una línea de la explicación de la CELDA {n} empieza por «##», que en el script es una celda nueva"); n = i))
        elseif lenguaje == "python"
            occursin(r"^\s*%%"m, expl) && push!(p, aviso(instrucciones_modelo("proponer_practica.marca_python", "una línea de la explicación de la CELDA {n} empieza por «%%», que en el script es una celda nueva"); n = i))
        end
    end
    extra = sort([n for n in keys(textos) if !(n in rango)])
    isempty(extra) || push!(p, aviso(instrucciones_modelo("proponer_practica.sobran", "sobran celdas: {celdas}"); celdas = join(extra, ", ")))
    return p
end

# ── Ejecutarla, como «Ejecutar todas las prácticas» ──
"""
    ejecutar(raiz, carpeta, lenguaje, texto) -> (comprobacion, salida)

Ejecuta la práctica desde su carpeta con herramientas/comprobar/ejecutar_practicas.jl (en el entorno del códice): la
escribe en esa carpeta con un nombre provisional y la borra después (y la carpeta, si la ha creado). «pasa», «falla» o
«sin_comprobar» (falta el programa que la ejecuta), y lo que dijo al fallar.
"""
function ejecutar(raiz, carpeta, lenguaje, texto)
    dir = carpeta_practica(raiz, carpeta, lenguaje)
    creada = !isdir(dir)
    mkpath(dir)
    nombre = "_comprobar_practica_" * string(rand(UInt32); base = 16) * EXTENSION[lenguaje]
    f = joinpath(dir, nombre)
    write(f, texto)
    salida = IOBuffer()
    try
        guion = joinpath(raiz, "herramientas", "comprobar", "ejecutar_practicas.jl")
        p = run(pipeline(Cmd(`$(Base.julia_cmd()) --startup-file=no --project=$raiz $guion $nombre`; dir = raiz, ignorestatus = true);
                         stdout = salida, stderr = salida))
        s = String(take!(salida))
        occursin(r"SALTADA|SKIPPED"i, s) && return "sin_comprobar", ""
        p.exitcode == 0 && return "pasa", ""
        # (lo que dijo al fallar: las líneas sangradas tras la de la práctica)
        ls = split(s, '\n')
        k = findfirst(l -> occursin(nombre, l), ls)
        trozo = k === nothing ? last(ls, 8) : [strip(l) for l in ls[k+1:end] if startswith(l, "        ")]
        return "falla", join(trozo, "\n")
    finally
        rm(f; force = true)
        creada && isempty(readdir(dir)) && rm(dir; force = true)
    end
end

# ── El registro: herramientas/practicas/practicas_propuestas.json ──
# {practicas: {«carpeta|lenguaje»: {carpeta, capitulo, lenguaje, fichero, huella, texto, avisos, comprobacion, salida,
#  modelo, fecha[, estado, escrito]}}} (estado: «aceptada» o «quitada»; escrito: el fichero que se creó al aceptarla)
function leer(raiz)
    f = joinpath(raiz, REGISTRO)
    isfile(f) ? leer_json(f) : objeto("practicas" => Objeto())
end
function guardar(raiz, reg)
    f = joinpath(raiz, REGISTRO)
    mkpath(dirname(f))
    write(f * ".tmp", json_texto(reg; sangria = 1) * "\n")
    reemplazar_fichero(f * ".tmp", f)
end

"La huella de los bloques de la práctica (cambia si cambia el código de alguno, o si se añade o se quita uno)."
huella(cs) = string(hash(join([c.codigo for c in cs], "\n\0\n")); base = 16)

function apuntar!(raiz, carpeta, lenguaje, cs, texto, avisos, comprobacion, salida, modelo)
    reg = leer(raiz)                                        # (releído: la bandeja puede haber cambiado algo mientras)
    reg["practicas"][carpeta * "|" * lenguaje] = objeto("carpeta" => carpeta, "capitulo" => titulo_capitulo(raiz, carpeta),
        "lenguaje" => lenguaje,
        "fichero" => replace(relpath(joinpath(carpeta_practica(raiz, carpeta, lenguaje), nombre_fichero(raiz, lenguaje)), raiz), '\\' => '/'),
        "celdas" => length(cs), "huella" => huella(cs), "texto" => texto, "avisos" => avisos, "comprobacion" => comprobacion,
        "salida" => salida, "modelo" => modelo, "fecha" => Dates.format(now(), "yyyy-mm-dd HH:MM"))
    guardar(raiz, reg)
end

"El lenguaje de la práctica: el que se pide o el principal del códice (si es Julia, Python o JavaScript)."
function lenguaje_de(raiz, pedido)
    l = pedido === nothing || isempty(pedido) ? first(first(lenguajes_codigo(raiz))) : lenguaje_normalizado(pedido)
    l in LENGUAJES || error(ta("Las prácticas que se proponen solas son de Julia, Python o JavaScript; las de {lenguaje} se escriben a mano."; lenguaje = l))
    return l
end

lotes(n) = [i:min(i + CELDAS_POR_LOTE - 1, n) for i in 1:CELDAS_POR_LOTE:max(n, 1)]

# ── La orden ──
function proponer(raiz; capitulo, lenguaje = nothing, sin_modelo = false, nombre_modelo = "", perfil = nothing,
                  pedir = nothing, respuestas = nothing, ejecutarla = true, io = stdout)
    carpeta = carpeta_capitulo(raiz, capitulo)
    lenguaje = lenguaje_de(raiz, lenguaje)
    cs, fuera, comparte = celdas(raiz, carpeta, lenguaje)
    println(io, ta("«{capitulo}»: {n} bloques de {lenguaje} para la práctica"; capitulo = titulo_capitulo(raiz, carpeta),
                   n = length(cs), lenguaje = NOMBRE_LENGUAJE[lenguaje]),
            isempty(fuera) ? "" : " " * tna(length(fuera), "({n} se queda en el capítulo)", "({n} se quedan en el capítulo)"; n = length(fuera)))
    flush(io)
    isempty(cs) && error(ta("Ese capítulo no tiene bloques de {lenguaje} que llevar a una práctica."; lenguaje = NOMBRE_LENGUAJE[lenguaje]))
    if pedir !== nothing
        buf = IOBuffer()
        println(buf, "# ", ta("Cuaderno de la práctica de «{capitulo}»"; capitulo = titulo_capitulo(raiz, carpeta)), "\n")
        println(buf, ta("Escribe lo que se pide DEBAJO de cada «RESPUESTA:». Después:"), "\n",
                "    proponer_practica.jl --capitulo=", carpeta, " --lenguaje=", lenguaje, " --respuestas=<", ta("este fichero"),
                "> --modelo=<", ta("quién responde"), ">\n\n", instrucciones(lenguaje))
        for (k, r) in enumerate(lotes(length(cs)))
            println(buf, "\n\n", MARCA_CUADERNO, carpeta, "|", lenguaje, "|", k, " — ", ta("celdas {desde} a {hasta}"; desde = first(r), hasta = last(r)), "\n")
            println(buf, peticion(raiz, carpeta, lenguaje, cs, r), "\nRESPUESTA:\n")
        end
        write(pedir, String(take!(buf)))
        return println(io, ta("Cuaderno: {fichero}"; fichero = pedir))
    end
    cabecera, textos, avisos, quien = "", Dict{Int, Any}(), String[], nombre_modelo
    if respuestas !== nothing
        r = leer_cuaderno(respuestas)
        for (k, rango) in enumerate(lotes(length(cs)))
            texto = get(r, carpeta * "|" * lenguaje * "|" * string(k), "")
            isempty(texto) && (push!(avisos, ta("celdas {desde} a {hasta}: sin respuesta en el cuaderno"; desde = first(rango), hasta = last(rango))); continue)
            cab, ts = leer_respuesta(texto)
            first(rango) == 1 && (cabecera = cab)
            append!(avisos, problemas(lenguaje, rango, ts))
            merge!(textos, filter(p -> first(p) in rango, ts))
        end
    elseif !sin_modelo
        isempty(nombre_modelo) && (nombre_modelo = string(something(dato(configuracion_libro(raiz), "modelos", "generar", ""), "")))
        modelo = ClienteLLM.ModeloAPI(; perfil, modelo = isempty(nombre_modelo) ? nothing : nombre_modelo)
        quien = modelo.modelo
        M = ClienteLLM
        for rango in lotes(length(cs))
            t0 = time()
            mensajes = [M.sistema(instrucciones(lenguaje)), M.usuario(peticion(raiz, carpeta, lenguaje, cs, rango))]
            cab, ts, ps = "", Dict{Int, Any}(), String[]
            for intento in 1:2
                r = try
                    M.responder(modelo, mensajes; temperatura = 0.3)
                catch err
                    println(io, "  ✗ ", first(sprint(showerror, err), 200)); nothing
                end
                r === nothing && break
                cab, ts = leer_respuesta(r.texto)
                ps = problemas(lenguaje, rango, ts)
                push!(mensajes, M.asistente(r.texto))
                (isempty(ps) || intento == 2) && break
                push!(mensajes, M.usuario(aviso(instrucciones_modelo("proponer_practica.reintento", "Hay problemas: {problemas}. Repítelo COMPLETO, corregido, con la misma forma.");
                                                problemas = join(ps, "; "))))
            end
            first(rango) == 1 && (cabecera = cab)
            append!(avisos, ps)
            merge!(textos, filter(p -> first(p) in rango, ts))
            println(io, "  ", isempty(ps) ? "✓ " : "⚠ ", ta("celdas {desde} a {hasta}"; desde = first(rango), hasta = last(rango)),
                    " · $(round(Int, time() - t0)) s", isempty(ps) ? "" : " — " * join(ps, "; "))
            flush(io)
        end
    else
        quien = ta("sin modelo")
    end
    texto = montar(raiz, carpeta, lenguaje, cs, fuera, comparte, cabecera, [get(textos, i, nothing) for i in 1:length(cs)])
    ok, err = codigo_valido(texto, lenguaje)
    ok === false && push!(avisos, ta("La práctica no es código válido: {error}"; error = err))
    comprobacion, salida = "sin_comprobar", ""
    if ejecutarla && ok !== false
        println(io, ta("Ejecutándola, como «Ejecutar todas las prácticas»…")); flush(io)
        comprobacion, salida = ejecutar(raiz, carpeta, lenguaje, texto)
        println(io, "  ", comprobacion == "pasa" ? ta("✓ se ejecuta entera sin errores") :
                          comprobacion == "falla" ? ta("✗ falla al ejecutarla:") * "\n" * salida : ta("sin comprobar (falta el programa que la ejecuta)"))
    end
    apuntar!(raiz, carpeta, lenguaje, cs, texto, avisos, comprobacion, salida, quien)
    println(io, ta("Hecho: la práctica propuesta espera en «Revisar» del panel."))
end

# ── La revisión (bandeja.jl) ──
"""
    pendientes(raiz) -> [Dict]

Las prácticas que esperan al autor, con `desfasada` si los bloques de su capítulo han cambiado desde que se propuso, y
`existe` si ya hay un fichero con su nombre (al aceptarla, irá con otro).
"""
function pendientes(raiz = RAIZ_SISTEMA)
    isfile(joinpath(raiz, REGISTRO)) || return Any[]
    lista = Any[]
    for (k, e) in leer(raiz)["practicas"]
        haskey(e, "estado") && continue
        desfasada = try huella(celdas(raiz, e["carpeta"], e["lenguaje"])[1]) != e["huella"] catch; true end
        push!(lista, merge(Dict{String, Any}(e), Dict{String, Any}("clave" => k, "desfasada" => desfasada,
                                                                   "existe" => isfile(joinpath(raiz, e["fichero"])))))
    end
    return sort(lista; by = e -> e["clave"])
end

function entrada(reg, clave)
    e = get(reg["practicas"], clave, nothing)
    e === nothing && error(ta("no hay una práctica propuesta para eso"))
    return e
end

"El fichero donde va la práctica: el suyo o, si ya existe, el primero libre (practica_2.jl…)."
function fichero_libre(raiz, rel)
    f = joinpath(raiz, rel)
    base, ext = splitext(f)
    k = 2
    while isfile(f)
        f = base * "_" * string(k) * ext
        k += 1
    end
    return f
end

"Acepta una práctica (con `texto`, si el autor la ha retocado): se escribe en la carpeta de las prácticas."
function aceptar!(raiz, clave, texto = nothing)
    reg = leer(raiz)
    e = entrada(reg, clave)
    contenido = replace(string(something(texto, e["texto"])), "\r\n" => "\n")
    isempty(strip(contenido)) && error(ta("la práctica está vacía"))
    ok, err = codigo_valido(contenido, e["lenguaje"])
    ok === false && error(ta("La práctica no es código válido: {error}"; error = err))
    f = fichero_libre(raiz, e["fichero"])
    mkpath(dirname(f))
    escribir_texto(f * ".tmp", rstrip(contenido) * "\n")
    reemplazar_fichero(f * ".tmp", f)
    e["estado"] = "aceptada"
    e["escrito"] = replace(relpath(f, raiz), '\\' => '/')
    e["escrito_huella"] = string(hash(read(f, String)); base = 16)
    guardar(raiz, reg)
    return Dict("ok" => true, "fichero" => e["escrito"])
end

"Quita una práctica propuesta (no vale)."
function quitar!(raiz, clave)
    reg = leer(raiz)
    entrada(reg, clave)["estado"] = "quitada"
    guardar(raiz, reg)
    return Dict("ok" => true)
end

"Deshace lo último que se hizo con una práctica en la bandeja (si se aceptó, su fichero se borra, si nadie lo ha tocado)."
function deshacer!(raiz, clave)
    reg = leer(raiz)
    e = entrada(reg, clave)
    if get(e, "estado", "") == "aceptada" && haskey(e, "escrito")
        f = joinpath(raiz, e["escrito"])
        if isfile(f)
            string(hash(read(f, String)); base = 16) == e["escrito_huella"] ||
                error(ta("La práctica ya ha cambiado ({fichero}): quítala a mano si ya no la quieres."; fichero = e["escrito"]))
            rm(f)
            d = dirname(f)
            isempty(readdir(d)) && rm(d)
        end
    end
    for k in ("estado", "escrito", "escrito_huella"); delete!(e, k); end
    guardar(raiz, reg)
    return Dict("ok" => true)
end

function main(args)
    opcion(n) = (i = findfirst(a -> startswith(a, "--$n="), args); i === nothing ? nothing : String(split(args[i], '='; limit = 2)[2]))
    capitulo = opcion("capitulo")
    capitulo === nothing && (println(ta("Falta --capitulo=<carpeta o id del capítulo>")); return 1)
    proponer(RAIZ_SISTEMA; capitulo, lenguaje = opcion("lenguaje"), sin_modelo = "--sin-modelo" in args,
             nombre_modelo = something(opcion("modelo"), ""), perfil = opcion("perfil"), pedir = opcion("pedir"),
             respuestas = opcion("respuestas"), ejecutarla = !("--sin-ejecutar" in args))
    return 0
end

end # module

abspath(PROGRAM_FILE) == (@__FILE__) && exit(ProponerPractica.main(ARGS))
