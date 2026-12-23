#=
traducciones.jl — los TEXTOS DEL SISTEMA en otros idiomas: qué falta por traducir y qué sobra (diseno/PLAN_IDIOMAS.md,
en el repositorio del sistema; fase 1, paso 1.8).

    julia --project=Julia/Servidor herramientas/idiomas/traducciones.jl [--estricto]     # comprobar todos los idiomas
    julia --project=Julia/Servidor herramientas/idiomas/traducciones.jl --fusionar [autor|scriptorium] en [--sin-huerfanas] a.json [b.json…]

Los scripts del sistema pasan cada texto visible por `t('…')` o `tn(n, '…', '…')` de md/idioma.js, con el texto en
español como clave y siempre LITERAL: así se encuentran todos leyendo el código. Cada idioma tiene su catálogo,
md/idiomas/<código>.js: un objeto JSON (clave española → traducción, o {"one": …, "other": …} para los plurales)
dentro de una línea de JavaScript.

  - Comprobar: por idioma, los textos SIN TRADUCIR (con su fichero y línea) y las traducciones HUÉRFANAS (claves que
    ya no usa el código: p. ej. porque se retocó el texto en español). Con --estricto, sale con 1 si falta algo (para
    una comprobación automática; en el panel, la tarea solo informa: lo que falta lo dice la pieza «Traducciones»).
  - --fusionar: añade al catálogo las traducciones de unos JSON (las que propone un modelo o una persona) y lo reescribe
    en el ORDEN en que salen los textos en el código, con las huérfanas al final (no se borran: se ven y se deciden).
=#
isdefined(Main, :Comun) || Base.include(Main, joinpath(@__DIR__, "..", "comun", "Comun.jl"))

module Traducciones

using Main.Comun
using JSON

const IDIOMA_ORIGEN = "es"
# Dónde se buscan los textos (rutas desde la raíz, con comodines): los scripts de las páginas, sin los minificados de
# otros ni los índices que se derivan de cada códice, y el servidor del códice (Julia/Servidor/src/idioma.jl: t y tn
# en Julia, con los mismos catálogos), el motor del mapa de conceptos, las herramientas que ESCRIBEN páginas del códice
# (un capítulo o un curso nuevos, una práctica) y los textos {{t:…}} del esqueleto de un códice nuevo (nuevo_libro.jl)
const ESQUELETO = "herramientas/nuevo_libro/esqueleto"      # (y esqueleto_javascript)
const CARPETAS = ["md", joinpath("Julia", "Servidor"), "Mapa", "herramientas"]
const FUENTES = ["md/*.js", "Julia/Servidor/*.jl", "Julia/Servidor/paginas/*.html", "Mapa/*.js", "Mapa/index.html",
                 "herramientas/indice/capitulos.jl", "herramientas/cursos/nuevo_curso.jl", "herramientas/nuevo_libro/nuevo_libro.jl",
                 "herramientas/bibliografia/comun.jl", "herramientas/bibliografia/fuentes_mapa.jl", "herramientas/bibliografia/bibtex.jl",
                 "herramientas/imagenes/generar_creditos.jl", "herramientas/edicion/edicion.jl", "herramientas/practicas/proponer_practica.jl",
                 ESQUELETO * "/*", ESQUELETO * "_javascript/*"]   # («*» vale también «/»)
const SIN_TEXTOS = ["md/*.min.js", "md/asistente_indice.js", "md/ayuda_julia.js", "md/idiomas/*",
                    # (lo propio de cada códice: si está en varios idiomas, con su propio catálogo)
                    "md/libro/*",
                    # (los datos del mapa de cada códice, que se generan)
                    "Mapa/conceptos.js", "Mapa/secciones.js", "Mapa/itinerarios.js", "Mapa/fuentes.js",
                    "Mapa/otros_codices.js", "Mapa/pegamentos.js", "Mapa/resumenes.js", "Mapa/glosario.js",
                    "Mapa/glosario_terminos.js"]
const CATALOGOS = "md/idiomas"

# Los CONJUNTOS de textos, cada uno con su catálogo (fase 2 de PLAN_IDIOMAS.md): lo que ve el LECTOR (en el idioma del
# códice: t y tn en todas sus fuentes), lo que ve el AUTOR (en el suyo: el panel —sus páginas, con t y tn de
# md/idioma.js— y los mensajes de las herramientas y del panel, con ta y tna de Julia) y el SCRIPTORIUM (como el autor;
# solo en el repositorio del sistema: biblioteca/ no viaja a los códices). Así, las páginas del lector no cargan los
# textos del autor. Un conjunto sin su carpeta (el Scriptorium en un códice) no se mira.
const CONJUNTOS = [
    (id = "lector", nombre = "lo que ve el lector", catalogos = CATALOGOS, carpetas = CARPETAS, fuentes = FUENTES,
     sin = SIN_TEXTOS, julia = ("t", "tn")),
    (id = "autor", nombre = "el panel y las herramientas", catalogos = "herramientas/idiomas", carpetas = ["herramientas"],
     fuentes = ["herramientas/panel/*.html", "herramientas/panel/*.js", "herramientas/*.jl"],
     sin = [ESQUELETO * "/*", ESQUELETO * "_javascript/*", "herramientas/libro/*"], julia = ("ta", "tna")),
    (id = "scriptorium", nombre = "el Scriptorium", catalogos = "biblioteca/idiomas", carpetas = ["biblioteca"],
     fuentes = ["biblioteca/*.html", "biblioteca/*.js", "biblioteca/*.jl"], sin = String[], julia = ("ta", "tna")),
]
conjunto(id) = CONJUNTOS[findfirst(c -> c.id == id, CONJUNTOS)]

# Las DEFINICIONES del panel (datos, no código): de tareas.json y piezas.json, los textos que ve el autor, en los campos
# de CAMPOS_DEFINICIONES (de los parámetros de una tarea, solo «etiqueta»: su «nombre» es un identificador). El panel
# los traduce al mandarlos a la página (traducir_definiciones, aquí abajo); son del conjunto «autor».
const DEFINICIONES = ["herramientas/panel/tareas.json", "herramientas/panel/piezas.json"]
const CAMPOS_DEFINICIONES = Set(["seccion", "titulo", "cuando", "duracion", "etiqueta", "nombre", "descripcion", "que",
                                 "por_que", "ficheros",
                                 # (los textos de las reglas de una pieza y de los argumentos de una tarea, que reglas.jl
                                 #  y tareas.jl traducen con ta_dato al usarlos)
                                 "detalle", "mensaje", "al_dia", "error", "rotulo"])

"Recorre unas definiciones y aplica `f` a cada texto traducible (con su campo); devuelve la copia con los resultados."
function sobre_definiciones(f, x, campo = "")
    if x isa AbstractDict
        return Dict{String, Any}(String(k) => (String(k) == "parametros" && v isa AbstractVector ?
                 [p isa AbstractDict ? Dict{String, Any}(String(a) => (String(a) == "etiqueta" && b isa AbstractString ? f(b) : b)
                                                       for (a, b) in p) : p for p in v] :
                 String(k) in CAMPOS_DEFINICIONES && v isa AbstractString ? f(v) : sobre_definiciones(f, v, String(k)))
               for (k, v) in x if String(k) != "_comentario")
    elseif x isa AbstractVector
        return Any[sobre_definiciones(f, v, campo) for v in x]
    end
    return x
end

"Las definiciones (o una parte: una tarea, la lista de piezas…) con sus textos en el idioma del autor."
traducir_definiciones(x) = Comun.Idioma.idioma_autor() == IDIOMA_ORIGEN ? x : sobre_definiciones(Comun.Idioma.ta_dato, x)

function textos_definiciones!(textos, raiz)
    for rel in DEFINICIONES
        f = joinpath(raiz, rel)
        isfile(f) || continue
        sobre_definiciones(JSON.parsefile(f)) do v
            isempty(strip(v)) || push!(textos, (clave = v, plural = false, fichero = rel, linea = 0))
            v
        end
    end
end

# Una cadena literal de JavaScript ('…' o "…") a partir de la posición i (la comilla): su valor y dónde acaba
function literal(s, i)
    q = s[i]
    io = IOBuffer()
    j = nextind(s, i)
    while j <= ncodeunits(s)
        c = s[j]
        if c == '\\'
            j = nextind(s, j)
            e = s[j]
            if e == 'n'
                write(io, '\n')
            elseif e == 't'
                write(io, '\t')
            elseif e == 'u'
                write(io, Char(parse(Int, s[nextind(s, j):nextind(s, j, 4)]; base = 16)))
                j = nextind(s, j, 4)
            else
                write(io, e)
            end
        elseif c == q
            return String(take!(io)), j
        elseif c == '\n'
            return nothing, j                              # (no era una cadena: una comilla suelta)
        else
            write(io, c)
        end
        j = nextind(s, j)
    end
    return nothing, j
end

"Los scripts donde se buscan los textos de un conjunto (rutas desde la raíz, con «/»): sus fuentes, sin las de `sin`."
function ficheros_con_textos(raiz, cj = conjunto("lector"))
    res = String[]
    for c in cj.carpetas
        isdir(joinpath(raiz, c)) || continue
        for (carpeta, _, ficheros) in recorrer(joinpath(raiz, c)), f in ficheros
            rel = replace(relpath(joinpath(carpeta, f), raiz), '\\' => '/')
            casa_algun_comodin(rel, cj.fuentes) && !casa_algun_comodin(rel, cj.sin) && push!(res, rel)
        end
    end
    return sort(res)
end

"""
    textos_del_sistema(raiz) -> Vector{NamedTuple}

Los textos de `t('…')` y `tn(n, '…', '…')` de los scripts del sistema, en orden: (clave, plural, fichero, linea). En
`tn`, la clave es el PLURAL (el tercer argumento) y `uno` el singular.
"""
function textos_del_sistema(raiz, cj = conjunto("lector"))
    textos = NamedTuple[]
    cj.id == "autor" && textos_definiciones!(textos, raiz)
    for rel in ficheros_con_textos(raiz, cj)
        s = read(joinpath(raiz, rel), String)
        if any(s -> startswith(rel, ESQUELETO * s), ("/", "_javascript/"))              # (del esqueleto, solo los {{t:…}}: lo demás es su texto)
            for m in eachmatch(r"\{\{t:(.*?)\}\}"s, s)
                push!(textos, (clave = m[1], plural = false, fichero = rel,
                               linea = count(==('\n'), SubString(s, 1, m.offset)) + 1))
            end
            continue
        end
        endswith(rel, ".html") && textos_fijos!(textos, s, rel)
        # (en Julia, las funciones del conjunto: t y tn para el lector, ta y tna para el autor; en las páginas, t y tn)
        uno_, plural_ = endswith(rel, ".jl") ? cj.julia : ("t", "tn")
        # (y ta_luego: un texto del autor escrito en unos datos, que se traduce al usarlo; Julia/Servidor/src/idioma.jl)
        otros_ = endswith(rel, ".jl") && cj.julia[1] == "ta" ? "|ta_luego" : ""
        for m in eachmatch(Regex("(?<![\\w.\$])($uno_|$plural_$otros_)\\("), s)
            i = m.offset + length(m.match)
            linea = count(==('\n'), SubString(s, 1, m.offset)) + 1
            # (en una línea de COMENTARIO, // o * de /* … */, es un ejemplo, no un texto: md/idioma.js explica así t())
            ini = something(findprev('\n', s, m.offset), 0)
            # (salvo «## $(t(…))»: un título de markdeep dentro de una cadena de Julia, la página que escribe una herramienta)
            antes = SubString(s, ini + 1, prevind(s, m.offset))
            occursin(r"^\s*(//|\*|/\*|#)", antes) && !occursin(r"^\s*#+ \$\($", antes) && continue
            # (tn: se salta el primer argumento, el número, hasta la coma de primer nivel)
            if m.captures[1] == plural_
                nivel = 0
                while i <= ncodeunits(s)
                    c = s[i]
                    c in ('(', '[', '{') && (nivel += 1)
                    c in (')', ']', '}') && (nivel -= 1)
                    (c == ',' && nivel == 0) && break
                    i = nextind(s, i)
                end
                i = nextind(s, i)
            end
            while i <= ncodeunits(s) && isspace(s[i]); i = nextind(s, i); end
            i <= ncodeunits(s) && s[i] in ('\'', '"') || continue        # (no es un literal: la comprobación no lo ve)
            uno, j = literal(s, i)
            uno === nothing && continue
            if m.captures[1] == plural_
                j = nextind(s, j)
                while j <= ncodeunits(s) && (isspace(s[j]) || s[j] == ','); j = nextind(s, j); end
                j <= ncodeunits(s) && s[j] in ('\'', '"') || continue
                varios, _ = literal(s, j)
                varios === nothing && continue
                push!(textos, (clave = varios, plural = true, fichero = rel, linea = linea))
            else
                push!(textos, (clave = uno, plural = false, fichero = rel, linea = linea))
            end
        end
    end
    return textos
end

# (los textos FIJOS de una página HTML: los elementos data-t, con su contenido como clave, y los atributos data-t-x,
#  con el valor del atributo x; md/idioma.js, traducirPagina)
clave_fija(s) = strip(replace(s, r"\s+" => " "))
function textos_fijos!(textos, s, rel)
    linea(k) = count(==('\n'), SubString(s, 1, k)) + 1
    for m in eachmatch(r"<(\w+)\b([^>]*)\bdata-t\b(?!-)([^>]*)>(.*?)</\1>"s, s)
        push!(textos, (clave = clave_fija(m[4]), plural = false, fichero = rel, linea = linea(m.offset)))
    end
    for m in eachmatch(r"<\w+\b[^>]*\bdata-t-([\w-]+)\b[^>]*>"s, s), a in eachmatch(r"\bdata-t-([\w-]+)", m.match)
        v = match(Regex("\\s" * a[1] * "=\"([^\"]*)\""), m.match)
        v === nothing || push!(textos, (clave = clave_fija(v[1]), plural = false, fichero = rel, linea = linea(m.offset)))
    end
end

"Los idiomas con catálogo en una carpeta (`en`, …; por omisión, la del lector)."
idiomas(raiz, carpeta = CATALOGOS) = isdir(joinpath(raiz, carpeta)) ?
    sort([replace(f, r"\.js$" => "") for f in readdir(joinpath(raiz, carpeta)) if occursin(r"^[a-z]{2,3}\.js$", f)]) :   # (no las instrucciones del asistente, asistente_<código>.js)
    String[]

"""
    leer_catalogo(raiz, codigo, carpeta = CATALOGOS) -> (cabecera, catalogo::JSON.Object)

El catálogo de un idioma: los comentarios de antes de la asignación y el objeto, en su orden.
"""
function leer_catalogo(raiz, codigo, carpeta = CATALOGOS)
    ruta = joinpath(raiz, carpeta, codigo * ".js")
    isfile(ruta) || return ("", JSON.parse("{}"))
    s = replace(read(ruta, String), "\r\n" => "\n")
    k = findfirst(r"^\(window\.CODICE_TRADUCCIONES"m, s)
    k === nothing && error("$ruta: no encuentro la línea «(window.CODICE_TRADUCCIONES ||= {})[…] = {»")
    cabecera = s[1:prevind(s, first(k))]
    a = findnext('{', s, findnext(" = ", s, first(k)).start)
    b = findlast('}', s)
    return cabecera, JSON.parse(s[a:b])
end

function escribir_catalogo(raiz, codigo, cabecera, pares, carpeta = CATALOGOS)
    ruta = joinpath(raiz, carpeta, codigo * ".js")
    mkpath(dirname(ruta))
    io = IOBuffer()
    print(io, cabecera, "(window.CODICE_TRADUCCIONES ||= {})[\"", codigo, "\"] = {\n")
    print(io, join([json_texto(k) * ": " * json_texto(v) for (k, v) in pares], ",\n"))
    print(io, "\n};\n")
    tmp = ruta * ".tmp"
    write(tmp, String(take!(io)))
    reemplazar_fichero(tmp, ruta)
end

# Las INSTRUCCIONES del asistente en un idioma (md/idiomas/asistente_<código>.js, la traducción de
# md/asistente_instrucciones.js): "" si están y tienen las mismas claves que las españolas; si no, qué les pasa.
function claves_instrucciones(ruta)
    s = read(ruta, String)
    k = findfirst(r"(\] = |INSTRUCCIONES = )\{", s)        # (no el «||= {}» de la cabecera)
    k === nothing && return nothing
    d = JSON.parse(s[findnext('{', s, first(k)):findlast('}', s)])
    seg = get(d, "seguimientos", Dict())
    return sort(vcat([String(x) for x in keys(d)], ["seguimientos." * String(x) for x in keys(seg)]))
end
function estado_instrucciones(raiz, codigo)
    f = joinpath(raiz, CATALOGOS, "asistente_$codigo.js")
    isfile(f) || return ta("faltan")
    es = joinpath(raiz, "md", "asistente_instrucciones.js")
    a, b = try (claves_instrucciones(f), claves_instrucciones(es)) catch; return ta("no se pueden leer") end
    return a == b ? "" : ta("no tienen las mismas partes que las españolas")
end

# Las INSTRUCCIONES de los modelos que proponen algo para el códice (Comun.instrucciones_modelo("nombre", …), en las
# herramientas; y _instrucciones_llm("llm.…", …), lo que pedir_json de Julia/Servidor/llm/LLM.jl le dice al modelo): en
# cada idioma, herramientas/idiomas/modelos_<código>.toml tiene que traer todas. "" si están; si no, cuáles faltan.
function nombres_modelos(raiz)
    res = String[]
    for d in (joinpath(raiz, "herramientas"), joinpath(raiz, "Julia", "Servidor", "llm"))
        isdir(d) || continue
        for (carpeta, _, fs) in recorrer(d), f in fs
            endswith(f, ".jl") || continue
            occursin("idiomas", carpeta) && continue
            for m in eachmatch(r"(?:instrucciones_modelo|_instrucciones_llm)\(\s*\"([\w.]+)\"", read(joinpath(carpeta, f), String))
                push!(res, m[1])
            end
        end
    end
    return sort(unique(res))
end
function estado_modelos(raiz, codigo)
    nombres = nombres_modelos(raiz)
    isempty(nombres) && return ""
    f = joinpath(raiz, "herramientas", "idiomas", "modelos_$codigo.toml")
    tabla = isfile(f) ? (try Comun.TOML.parsefile(f) catch; return ta("{fichero} no se puede leer"; fichero = "herramientas/idiomas/modelos_$codigo.toml") end) : Dict()
    faltan = [n for n in nombres if !(get(tabla, n, "") isa AbstractString) || isempty(strip(get(tabla, n, "")))]
    return isempty(faltan) ? "" : ta("faltan las instrucciones de los modelos en {fichero}: {nombres}";
                                     fichero = "herramientas/idiomas/modelos_$codigo.toml", nombres = join(faltan, ", "))
end

"""
    estado(raiz) -> (textos, usos, idiomas, idioma_libro, conjuntos)

Lo que miran la comprobación y la pieza «Traducciones» del panel. Por CONJUNTO de textos (`conjuntos`: lector, autor,
Scriptorium; los que tienen su carpeta), `(id, nombre, catalogos, textos, usos, idiomas)`, y en cada uno, por idioma con
catálogo, `(codigo, traducciones, faltan, sobran, instrucciones)` (los que faltan, con su fichero y línea; los que
sobran, sus claves; `instrucciones`, solo en el del lector: "" si las del asistente en ese idioma están bien, o qué les
pasa). `textos`, `usos` e `idiomas`, los del LECTOR (como antes). `idioma_libro` es el de libro.toml («es» si no lo
dice): si no es el español y no tiene catálogo, todo lo que el sistema pone en sus páginas sale en español.
"""
function estado(raiz)
    conjuntos = map(filter(c -> any(d -> isdir(joinpath(raiz, d)), c.carpetas), CONJUNTOS)) do cj
        textos = textos_del_sistema(raiz, cj)
        claves = Set(x.clave for x in textos)
        porIdioma = map(idiomas(raiz, cj.catalogos)) do codigo
            _, cat = leer_catalogo(raiz, codigo, cj.catalogos)
            (codigo = codigo, traducciones = length(cat),
             faltan = unique(x -> x.clave, [x for x in textos if !haskey(cat, x.clave)]),
             sobran = [String(k) for k in keys(cat) if !(k in claves)],
             instrucciones = cj.id == "lector" ? join(filter(!isempty, [(a = estado_instrucciones(raiz, codigo); isempty(a) ? a : ta("las del asistente ({fichero}): {estado}"; fichero = "md/idiomas/asistente_$codigo.js", estado = a)), estado_modelos(raiz, codigo)]), "; ") : "")
        end
        (id = cj.id, nombre = cj.nombre, catalogos = cj.catalogos, textos = length(claves), usos = length(textos),
         idiomas = porIdioma)
    end
    l = conjuntos[1]
    return (textos = l.textos, usos = l.usos, idiomas = l.idiomas,
            idioma_libro = Comun.Idioma.idioma_del_libro(raiz), conjuntos = conjuntos)
end

"""
    comprobar(raiz; io = stdout) -> Bool

Por conjunto y por idioma: los textos sin traducir y las traducciones huérfanas. `true` si no falta nada.
"""
function comprobar(raiz; io = stdout)
    e = estado(raiz)
    todo_bien = true
    for (n, c) in enumerate(e.conjuntos)
        n > 1 && println(io)
        println(io, "== ", uppercasefirst(c.nombre), " ($(c.catalogos)): $(c.textos) textos ($(c.usos) usos)",
                isempty(c.idiomas) ? "; sin catálogos" : "")
        for i in c.idiomas
            println(io, "[$(i.codigo)] $(i.traducciones) traducciones; sin traducir: $(length(i.faltan)); huérfanas: $(length(i.sobran))")
            for x in i.faltan
                println(io, "  falta  $(x.fichero):$(x.linea)  ", repr(x.clave))
            end
            for k in i.sobran
                println(io, "  sobra  ", repr(k))
            end
            if !isempty(i.instrucciones)
                println(io, "  las instrucciones de los modelos: ", i.instrucciones)
                todo_bien = false
            end
            isempty(i.faltan) || (todo_bien = false)
        end
    end
    if e.idioma_libro != IDIOMA_ORIGEN && !(e.idioma_libro in idiomas(raiz))
        println(io, "\nEl idioma del códice, «$(e.idioma_libro)», no tiene catálogo (md/idiomas/$(e.idioma_libro).js): ",
                "lo que el sistema pone en sus páginas sale en español.")
        todo_bien = false
    end
    return todo_bien
end

"""
    fusionar(raiz, codigo, fragmentos; io = stdout, conjunto_id = "lector")

Añade al catálogo de `codigo` (del conjunto: lector, autor o scriptorium) las traducciones de los JSON `fragmentos` (las
que ya estaban se conservan; si un fragmento trae otra distinta para la misma clave, gana la del fragmento y se avisa) y
lo reescribe en el orden del código.
"""
function fusionar(raiz, codigo, fragmentos; io = stdout, conjunto_id = "lector", sin_huerfanas = false)
    cj = conjunto(conjunto_id)
    cabecera, cat = leer_catalogo(raiz, codigo, cj.catalogos)
    if isempty(cabecera)
        cabecera = "// $(cj.catalogos)/$codigo.js — los textos de $(cj.nombre) en el idioma «$codigo» (md/idioma.js " *
                   "explica el formato; herramientas/idiomas/traducciones.jl dice qué falta).\n"
    end
    nuevas = Dict{String, Any}()
    for f in fragmentos
        for (k, v) in leer_json(f)
            if haskey(cat, k) && cat[k] != v
                println(io, "  cambia  ", repr(k), ": ", repr(cat[k]), " → ", repr(v))
            end
            nuevas[k] = v
        end
    end
    todas = merge(Dict{String, Any}(String(k) => v for (k, v) in cat), nuevas)
    orden = String[]
    vistos = Set{String}()
    for x in textos_del_sistema(raiz, cj)
        x.clave in vistos && continue
        push!(vistos, x.clave)
        haskey(todas, x.clave) && push!(orden, x.clave)
    end
    huerfanas = [String(k) for k in vcat(collect(keys(cat)), collect(keys(nuevas))) if !(String(k) in vistos)]
    sin_huerfanas && (println(io, "  quitadas $(length(unique(huerfanas))) huérfanas"); huerfanas = String[])
    orden = vcat(orden, unique(huerfanas))
    escribir_catalogo(raiz, codigo, cabecera, [k => todas[k] for k in orden], cj.catalogos)
    println(io, "$(cj.catalogos)/$codigo.js: $(length(orden)) traducciones ($(length(nuevas)) de los fragmentos; ",
            "$(length(unique(huerfanas))) huérfanas, al final)")
end

function main(args)
    raiz = RAIZ_SISTEMA
    if !isempty(args) && args[1] == "--fusionar"
        # (--fusionar [lector|autor|scriptorium] <idioma> <fragmento.json>…; sin conjunto, el del lector)
        cj = length(args) >= 2 && args[2] in [c.id for c in CONJUNTOS] ? args[2] : "lector"
        resto = cj == "lector" && !(length(args) >= 2 && args[2] == "lector") ? args[2:end] : args[3:end]
        # (--sin-huerfanas: quita del catálogo las traducciones que ya no usa el código, en vez de dejarlas al final)
        limpiar = "--sin-huerfanas" in resto
        resto = filter(!=("--sin-huerfanas"), resto)
        length(resto) >= 2 || (println(stderr, "uso: traducciones.jl --fusionar [lector|autor|scriptorium] <idioma> <fragmento.json>…"); return 2)
        fusionar(raiz, resto[1], resto[2:end]; conjunto_id = cj, sin_huerfanas = limpiar)
        return 0
    end
    bien = comprobar(raiz)
    return (bien || !("--estricto" in args)) ? 0 : 1
end

end # module

if abspath(PROGRAM_FILE) == @__FILE__
    exit(Traducciones.main(ARGS))
end
