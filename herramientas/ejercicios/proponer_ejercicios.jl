#=
proponer_ejercicios.jl — un MODELO DE LENGUAJE propone EJERCICIOS QUE SE CORRIGEN SOLOS para las secciones de un
capítulo: su enunciado (`!!!ejercicio:#`), el código de partida (`live ejercicio`), sus pruebas y su solución, como los
escribe el autor (CONVENCIONES.md §3). No van al capítulo: esperan en herramientas/ejercicios/propuestas/<carpeta>.json
a que el autor los acepte (tal cual o retocados) o los quite en la bandeja de «Revisar» del panel, como todo lo que
propone un modelo. Al aceptarlos, se añaden al final de su sección.

    julia --project=Julia/Servidor herramientas/ejercicios/proponer_ejercicios.jl --capitulo=<carpeta o id>
          [--lenguaje=julia|python|javascript] [--seccion=<parte del título>] [--desfasadas] [--forzar] [--limite=N]
          [--modelo=…] [--perfil=…] [--pedir=<fichero>] [--respuestas=<fichero> --modelo=<quién responde>]
          [--comprobar]

Por omisión, las secciones que aún no tienen propuesta; --desfasadas, también las que han cambiado desde entonces;
--forzar, todas. El lenguaje, el principal del códice si no se dice otro. El modelo recibe el texto de la sección (de
Mapa/secciones.json) y el código de los bloques anteriores del capítulo en ese lenguaje (lo que ya está definido).

SE COMPRUEBAN SOLOS, de verdad: la forma (un ejercicio con sus pruebas y su solución, en el lenguaje pedido) y, sobre
todo, que LA SOLUCIÓN PASA SUS PRUEBAS. Para eso, cada propuesta se pone en una página provisional (el capítulo hasta el
final de su sección y el ejercicio detrás) y se pasa por Julia/Servidor/guardar_resultados.jl --ejercicios, en el
entorno del códice, como se comprueban los ejercicios del autor: los de Julia, con su servidor; los de Python, con su
núcleo (si hay uv); los de JavaScript, con Node. Todas las de una vez, al final (un proceso). Con el modelo por la API,
a las que no pasan se les pide una vez que lo corrijan, con lo que ha fallado; lo que quede se avisa en la bandeja.
--comprobar vuelve a comprobar las propuestas pendientes (p. ej. tras cortarse). A prueba de cortes: cada sección se
guarda al terminar.

SIN MODELO POR LA API (--pedir y --respuestas): un cuaderno con las peticiones, que responde una persona o un modelo en
conversación (en los códices del autor del sistema, Claude en su sesión), como en proponer_conceptos.jl.

Desde el panel (bandeja.jl): `pendientes(raiz)`, `aceptar!(raiz, carpeta, clave, texto)`, `quitar!(…)` y `deshacer!(…)`.
=#
isdefined(Main, :Comun) || Base.include(Main, joinpath(@__DIR__, "..", "comun", "Comun.jl"))
isdefined(Main, :SeccionesCapitulo) || Base.include(Main, joinpath(@__DIR__, "..", "comun", "secciones_capitulo.jl"))

module ProponerEjercicios

using Main.Comun
using Main.SeccionesCapitulo
using Dates

# (el cliente de modelos del sistema, en su propio módulo: sus nombres no se mezclan con los de Comun)
module ClienteLLM
include(joinpath(@__DIR__, "..", "..", "Julia", "Servidor", "llm", "LLM.jl"))
end

const PROPUESTAS = joinpath("herramientas", "ejercicios", "propuestas")
const MAX_FUENTE = 16000                 # caracteres del texto de la sección que se le pasan
const MAX_CODIGO = 6000                  # y del código de los bloques anteriores (los últimos)
const VALLA = Dict("julia" => "Julia", "python" => "Python", "javascript" => "JS")
const ETIQ = raw"[A-Za-z0-9_:\-\u00C0-\u024F]+"
const RE_CABECERA = Regex("^!!![ \\t]*([A-Za-z][\\w-]*)[ \\t]*:[ \\t]*#(" * ETIQ * ")?")

# Las palabras de un ejercicio, en el idioma del códice (las dos valen siempre: src/bloques.jl)
palabras(raiz) = Comun.Idioma.idioma_del_libro(raiz) == "en" ?
    (bloque = "exercise", ejercicio = "exercise", pruebas = "tests", solucion = "solution") :
    (bloque = "ejercicio", ejercicio = "ejercicio", pruebas = "pruebas", solucion = "solucion")

"El lenguaje de los ejercicios: el que se pide o el principal del códice."
function lenguaje_de(raiz, pedido)
    pedido === nothing || isempty(pedido) || return lenguaje_normalizado(pedido)
    return first(first(lenguajes_codigo(raiz)))
end

# ── Las instrucciones al modelo (en el idioma del códice: herramientas/idiomas/modelos_<código>.toml) ──
const INSTRUCCIONES = instrucciones_modelo("proponer_ejercicios", raw"""
Propones EJERCICIOS para una sección de un libro universitario (un «códice»). Son ejercicios que se CORRIGEN SOLOS: el
lector escribe su código en la página, pulsa «Comprobar» y unas pruebas, que no ve, le dicen si está bien.

Escribe 1 o 2 ejercicios (uno, si la sección da para poco) en {lenguaje}, que practiquen lo que explica ESTA sección con
lo que el lector ya tiene: lo de la sección y lo de los bloques anteriores del capítulo; nada de capítulos posteriores.
Pocos y buenos: que obliguen a entender la idea, no a copiar una línea del texto.

Cada ejercicio, exactamente con esta forma (sin nada antes ni después y sin ``` alrededor de todo):

!!!{bloque}:# Un título breve
    El enunciado, sangrado con cuatro espacios: qué hay que completar, qué recibe y qué devuelve, con un ejemplo si
    ayuda. Las fórmulas, entre $…$, como en el texto.

    ```{valla} live {ejercicio}
    el código de partida: la firma y un cuerpo que todavía no lo resuelve (con un comentario «tu código»), que se pueda ejecutar tal cual (en Python, con un «pass»)
    ```

    ```{valla} {pruebas}
    una prueba por línea   # con su nombre en un comentario al final
    ```

    ```{valla} {solucion}
    una solución correcta y clara, en el estilo del libro
    ```

Las reglas:
- Cada línea de las pruebas es una expresión que tiene que dar verdadero. Mejor COMPARACIONES (`f(3) == 14`; en
  JavaScript, `===`; con decimales, `≈` en Julia o `abs(a - b) < 1e-9`): al fallar, dicen qué dio y qué se esperaba.
  De 3 a 6 pruebas por ejercicio, que comprueben de verdad (casos normales y algún caso límite), rápidas y sin azar
  (o con semilla).
- La solución TIENE QUE PASAR sus pruebas: se ejecutarán para comprobarlo, en la página, después de los bloques
  anteriores del capítulo.
- Lo que ya define la página (funciones, datos, librerías cargadas) se puede usar, sin volver a cargarlo. Lo nuevo,
  con un nombre que no choque con lo que ya hay,
  expresivo y en el idioma del texto.
- Nada de ficheros, red ni entrada por teclado; nada de figuras.
- Sin etiqueta tras el «#» del título (los ejercicios se numeran solos).
- Si la sección no enseña nada que se pueda practicar programando (una introducción, una sección de contexto o de
  historia), responde solo NINGUNO.
""")

const ROTULOS = instrucciones_modelo("proponer_ejercicios.rotulos", raw"""
LIBRO: «{libro}». CAPÍTULO: «{capitulo}». SECCIÓN: «{seccion}». LENGUAJE: {lenguaje}.

CÓDIGO DE LOS BLOQUES ANTERIORES DEL CAPÍTULO EN {lenguaje} (ya se ha ejecutado cuando llega el ejercicio):
<<<
{codigo}
>>>

TEXTO DE LA SECCIÓN:
<<<
{texto}
>>>
""")

instrucciones(raiz, lenguaje) = (p = palabras(raiz);
    rellenar(INSTRUCCIONES; lenguaje = VALLA[lenguaje] == "JS" ? "JavaScript" : VALLA[lenguaje], valla = VALLA[lenguaje],
             bloque = p.bloque, ejercicio = p.ejercicio, pruebas = p.pruebas, solucion = p.solucion))

"Todo el código de los bloques del capítulo en ese lenguaje ANTES de la unidad (o, con `con_la_unidad`, hasta su final: donde va el ejercicio)."
function codigo_previo(lineas, u, lenguaje; con_la_unidad = false)
    r = lineas_unidad(lineas, u)
    hasta = r === nothing ? 0 : con_la_unidad ? last(r) : first(r)
    return join([b.codigo for b in bloques_de_pagina(join(lineas, "\n")) if b.linea < hasta && b.lenguaje == lenguaje], "\n\n")
end

"El código de los bloques del capítulo en ese lenguaje ANTES de la unidad (los últimos MAX_CODIGO caracteres)."
function codigo_anterior(lineas, u, lenguaje)
    codigo = codigo_previo(lineas, u, lenguaje)
    length(codigo) > MAX_CODIGO && (codigo = "[…]\n" * last(codigo, MAX_CODIGO))
    return isempty(strip(codigo)) ? instrucciones_modelo("proponer_ejercicios.sin_codigo", "(ninguno)") : codigo
end

function peticion(raiz, carpeta, u, lenguaje, lineas)
    texto = length(u.texto) > MAX_FUENTE ? first(u.texto, MAX_FUENTE) * "\n[…]" : u.texto
    rellenar(ROTULOS; libro = titulo_libro(raiz), capitulo = titulo_capitulo(raiz, carpeta), seccion = u.titulo,
             lenguaje = VALLA[lenguaje] == "JS" ? "JavaScript" : VALLA[lenguaje],
             codigo = codigo_anterior(lineas, u, lenguaje), texto = texto)
end

# ── Leer y comprobar la forma de la respuesta ──
"El texto de los ejercicios, sin lo que el modelo ponga alrededor (una valla ```markdown que lo envuelve todo)."
function limpiar_respuesta(texto)
    t = strip(replace(string(texto), "\r\n" => "\n"))
    m = match(r"^```[A-Za-z]*\n(.*)\n```$"s, t)
    m === nothing || (t = strip(m.captures[1]))
    return String(t) * "\n"
end

aviso(texto; huecos...) = rellenar(texto; huecos...)

"Los nombres que DEFINE un código (funciones, tipos, constantes; no las variables sueltas)."
function nombres_definidos(codigo, lenguaje)
    patrones = lenguaje == "julia" ? [r"(?m)^\s*function\s+([^\W\d][\w!]*)", r"(?m)^\s*([^\W\d][\w!]*)\s*\([^()]*\)\s*=(?!=)",
                                      r"(?m)^\s*(?:mutable\s+)?struct\s+([^\W\d]\w*)", r"(?m)^\s*const\s+([^\W\d]\w*)"] :
               lenguaje == "python" ? [r"(?m)^\s*(?:async\s+)?def\s+([A-Za-z_]\w*)", r"(?m)^\s*class\s+([A-Za-z_]\w*)"] :
               [r"(?m)^\s*(?:async\s+)?function\s*\*?\s+([A-Za-z_$][\w$]*)", r"(?m)^\s*(?:const|let|var|class)\s+([A-Za-z_$][\w$]*)"]
    return Set(String(m.captures[1]) for p in patrones for m in eachmatch(p, codigo))
end

"""
    nombres_de_la_pagina(raiz, codigo, lenguaje) -> Set{String}

Lo que ya está definido en la sesión de la página cuando llega el ejercicio: lo que definen los bloques anteriores y lo
que traen al espacio de nombres las librerías que cargan (los `include` de Julia, con lo que incluyen; los `cargar` de
JavaScript; los `from x import` de Python, porque un `import x` deja sus nombres dentro de `x`). Del índice de la ayuda.
"""
function nombres_de_la_pagina(raiz, codigo, lenguaje)
    ya = nombres_definidos(codigo, lenguaje)
    f = joinpath(raiz, "md", "ayuda_julia.js")
    isfile(f) || return ya
    s = read(f, String)
    ind = try Comun.JSON.parse(s[findfirst('{', s):findlast('}', s)]) catch; return ya end
    libs = get(ind, "librerias", Dict())
    cargadas, sueltos = Set{String}(), Set{String}()
    if lenguaje == "julia"
        pendientes = [String(m.captures[1]) for m in eachmatch(r"include\(\s*\"([^\"]+)\"", codigo)]
        while !isempty(pendientes)
            l = basename(pop!(pendientes))
            l in cargadas && continue
            push!(cargadas, l)
            append!(pendientes, get(get(libs, l, Dict()), "incluye", String[]))
        end
    elseif lenguaje == "javascript"
        union!(cargadas, [basename(String(m.captures[1])) for m in eachmatch(r"(?:cargar|load)\(\s*[\"']([^\"']+)[\"']", codigo)])
    else
        for m in eachmatch(r"(?m)^\s*from\s+([\w.]+)\s+import\s+([^\n#]+)", codigo)
            lib = replace(m.captures[1], '.' => '/') * ".py"
            nombres = strip(replace(m.captures[2], r"[()]" => ""))
            nombres == "*" ? push!(cargadas, lib) : union!(sueltos, [strip(first(split(x, " as "))) for x in split(nombres, ',')])
        end
    end
    for (nombre, es) in get(ind, "nombres", Dict()), e in es
        (e["lib"] in cargadas || basename(e["lib"]) in cargadas) && push!(ya, nombre)
    end
    return union!(ya, sueltos)
end

"""
    problemas(texto, lenguaje, seccion, etiquetas_capitulo, ya = Set()) -> [String]

Lo que no vale de la FORMA de unos ejercicios (para pedir al modelo que lo corrija, y para avisar al autor). `ya`: los
nombres que ya están definidos en la página (`nombres_de_la_pagina`): un ejercicio que los vuelve a definir cambiaría
lo que usan los bloques siguientes.
"""
function problemas(texto, lenguaje, seccion, etiq, ya = Set{String}())
    p = String[]
    cabeceras = [m for m in (match(RE_CABECERA, l) for l in split(texto, '\n')) if m !== nothing]
    ejercicios = filter(m -> tipo_bloque(m.captures[1]) == "ejercicio", cabeceras)
    isempty(ejercicios) && push!(p, aviso(instrucciones_modelo("proponer_ejercicios.ninguno", "no hay ningún ejercicio (cada uno empieza con «!!!ejercicio:# Título», sin sangría)")))
    length(ejercicios) > 3 && push!(p, aviso(instrucciones_modelo("proponer_ejercicios.muchos", "son demasiados: 1 o 2")))
    length(cabeceras) > length(ejercicios) && push!(p, aviso(instrucciones_modelo("proponer_ejercicios.otros", "sobra un bloque «!!!» que no es un ejercicio")))
    for m in ejercicios
        e = m.captures[2]
        e !== nothing && e in etiq && push!(p, aviso(instrucciones_modelo("proponer_ejercicios.etiqueta", "la etiqueta #{etiqueta} ya está en el capítulo: quítala"); etiqueta = e))
    end
    bloques = bloques_de_pagina(texto)
    vivos = filter(b -> b.ejercicio, bloques)
    length(bloques) > length(vivos) && push!(p, aviso(instrucciones_modelo("proponer_ejercicios.no_ejercicio", "sobra un bloque «live» que no es un ejercicio")))
    length(vivos) < length(ejercicios) && push!(p, aviso(instrucciones_modelo("proponer_ejercicios.sin_bloque", "un ejercicio no tiene su bloque «live ejercicio»")))
    for b in vivos
        b.lenguaje == lenguaje || push!(p, aviso(instrucciones_modelo("proponer_ejercicios.lenguaje", "un ejercicio está en {otro}: tienen que ser de {lenguaje}");
                                                 otro = b.lenguaje, lenguaje = lenguaje))
        isempty(strip(b.pruebas)) && push!(p, aviso(instrucciones_modelo("proponer_ejercicios.sin_pruebas", "un ejercicio no tiene sus pruebas (el bloque de pruebas, justo detrás)")))
        isempty(strip(b.solucion)) && push!(p, aviso(instrucciones_modelo("proponer_ejercicios.sin_solucion", "un ejercicio no tiene su solución (el bloque de la solución, tras las pruebas)")))
        # (el código de partida, tal cual, tiene que poder ejecutarse: el lector puede pulsar «Ejecutar» antes de escribir
        #  nada, y un `def f():` con solo un comentario dentro ni siquiera es Python)
        ok, error = codigo_valido(b.codigo, b.lenguaje)
        ok === false && push!(p, aviso(instrucciones_modelo("proponer_ejercicios.partida", "el código de partida no es código válido tal cual ({error}): que se pueda ejecutar antes de completarlo (en Python, con un «pass»)"); error = error))
        for n in sort(collect(intersect(union(nombres_definidos(b.codigo, b.lenguaje), nombres_definidos(b.solucion, b.lenguaje)), ya)))
            push!(p, aviso(instrucciones_modelo("proponer_ejercicios.redefine", "el ejercicio vuelve a definir «{nombre}», que ya está definido en la página (por una librería o un bloque anterior): los bloques siguientes usarían el del lector; pide algo con otro nombre"); nombre = n))
        end
    end
    for m in eachmatch(r"[\[{;]\s*@([\w:.\-]+)", texto)
        occursin("@" * m.captures[1], seccion) ||
            push!(p, aviso(instrucciones_modelo("proponer_ejercicios.cita", "la cita @{clave} no está en la sección: no inventes citas"); clave = m.captures[1]))
    end
    return unique(p)
end

# ── Comprobar que la solución pasa sus pruebas (guardar_resultados.jl --ejercicios, en el entorno del códice) ──
"""
    comprobar(raiz, carpeta, propuestas; io) -> Dict(clave => (estado, avisos))

`propuestas`: [(clave, unidad, texto)]. Cada una, en una página provisional (el capítulo hasta el final de su sección y
el ejercicio detrás); todas, en un solo proceso. Estado «pasa» (todas sus soluciones pasan sus pruebas), «falla» o
«sin_comprobar» (sin uv, sin Node, sin la sección en el fuente…).
"""
function comprobar(raiz, carpeta, propuestas; io = stdout)
    resultado = Dict{String, Any}()
    isempty(propuestas) && return resultado
    lineas = split(replace(fuente_capitulo(raiz, carpeta), "\r\n" => "\n"), '\n')
    dir = mktempdir()
    paginas = Dict{String, Tuple{String, Int}}()           # clave → (página, última línea del capítulo)
    for (i, (clave, u, texto)) in enumerate(propuestas)
        r = lineas_unidad(lineas, u)
        if r === nothing
            resultado[clave] = ("sin_comprobar", [ta("no encuentro la sección en el capítulo: pon el mapa al día")])
            continue
        end
        f = joinpath(dir, string(i), "index.html")
        mkpath(dirname(f))
        write(f, join(lineas[1:last(r)], "\n") * "\n\n" * rstrip(texto) * "\n")
        paginas[clave] = (replace(f, '\\' => '/'), last(r))
    end
    isempty(paginas) && return resultado
    salida = joinpath(dir, "resultados.json")
    guion = joinpath(raiz, "Julia", "Servidor", "guardar_resultados.jl")
    registro = joinpath(dir, "registro.txt")
    println(io, tna(length(paginas), "Comprobando {n} propuesta (que la solución pasa sus pruebas)…",
                    "Comprobando {n} propuestas (que cada solución pasa sus pruebas)…"; n = length(paginas))); flush(io)
    orden = `$(Base.julia_cmd()) --startup-file=no --project=$raiz $guion --ejercicios=$salida $(first.(values(paginas)))`
    ok = try
        run(pipeline(Cmd(orden; dir = raiz); stdout = registro, stderr = registro)); true
    catch
        false
    end
    datos = ok && isfile(salida) ? leer_json(salida) : nothing
    for (clave, (pagina, ultima)) in paginas
        if datos === nothing
            cola = isfile(registro) ? last(strip(read(registro, String)), 400) : ""
            resultado[clave] = ("sin_comprobar", [ta("no se ha podido comprobar: {error}"; error = cola)])
            continue
        end
        suyos = [x for x in get(datos, pagina, []) if x["linea"] > ultima]
        avisos = String[]
        for (n, x) in enumerate(suyos)
            x["estado"] == "pasa" && continue
            append!(avisos, [(length(suyos) > 1 ? ta("Ejercicio {n}: "; n = n) : "") * a for a in x["avisos"]][1:min(end, 6)])
        end
        estado = isempty(suyos) ? "sin_comprobar" : any(x -> x["estado"] == "falla", suyos) ? "falla" :
                 all(x -> x["estado"] == "pasa", suyos) ? "pasa" : "sin_comprobar"
        isempty(suyos) && push!(avisos, ta("no se ha encontrado el ejercicio en la página provisional"))
        resultado[clave] = (estado, avisos)
    end
    rm(dir; recursive = true, force = true)
    return resultado
end

# ── El registro: herramientas/ejercicios/propuestas/<carpeta>.json ──
# {pagina, secciones: {clave: {titulo, huella, orden, lenguaje, texto, avisos, comprobacion, modelo, fecha[, estado, insertado]}}}
# (comprobacion: pasa, falla, sin_comprobar o pendiente; estado: «aceptada» o «quitada» mientras se puede deshacer)
leer(raiz, carpeta) = leer_registro(raiz, PROPUESTAS, carpeta)
guardar(raiz, carpeta, reg) = guardar_registro(raiz, PROPUESTAS, carpeta, reg)

function entrada_registro(u, lenguaje, texto, avisos, nombre_modelo)
    objeto("titulo" => u.titulo, "huella" => u.huella, "orden" => u.orden, "lenguaje" => lenguaje, "texto" => texto,
           "avisos" => avisos, "comprobacion" => "pendiente", "modelo" => nombre_modelo,
           "fecha" => Dates.format(now(), "yyyy-mm-dd HH:MM"))
end

"Comprueba las propuestas PENDIENTES de comprobar del capítulo y guarda lo que dan. Devuelve el Dict de `comprobar`."
function comprobar_pendientes(raiz, carpeta; io = stdout)
    reg = leer(raiz, carpeta)
    us = Dict(u.clave => u for u in unidades(raiz, carpeta))
    lista = [(k, us[k], e["texto"]) for (k, e) in reg["secciones"]
             if !haskey(e, "estado") && get(e, "comprobacion", "") == "pendiente" && haskey(us, k)]
    r = comprobar(raiz, carpeta, lista; io)
    reg = leer(raiz, carpeta)                               # (releído: la bandeja puede haber cambiado algo mientras)
    for (k, (estado, avisos)) in r
        e = get(reg["secciones"], k, nothing)
        e === nothing && continue
        e["comprobacion"] = estado
        e["avisos_comprobacion"] = avisos
        println(io, "  ", estado == "pasa" ? "✓ " : estado == "falla" ? "✗ " : "· ", "«", e["titulo"], "»: ",
                estado == "pasa" ? ta("la solución pasa sus pruebas") : estado == "falla" ? ta("la solución NO pasa sus pruebas") :
                ta("sin comprobar"), isempty(avisos) ? "" : " — " * join(avisos, " | "))
    end
    guardar(raiz, carpeta, reg)
    return r
end

# ── Sin modelo por la API: el cuaderno ──
function escribir_cuaderno(raiz, carpeta, fichero, hacer, lenguaje)
    lineas = split(replace(fuente_capitulo(raiz, carpeta), "\r\n" => "\n"), '\n')
    io = IOBuffer()
    println(io, "# ", ta("Cuaderno de ejercicios: «{capitulo}»"; capitulo = titulo_capitulo(raiz, carpeta)), "\n")
    println(io, ta("Escribe los ejercicios de cada sección DEBAJO de su «RESPUESTA:». Después:"), "\n",
            "    proponer_ejercicios.jl --capitulo=$carpeta --lenguaje=$lenguaje --respuestas=<", ta("este fichero"), "> --modelo=<", ta("quién responde"), ">\n")
    println(io, instrucciones(raiz, lenguaje))
    for u in hacer
        println(io, "\n\n", MARCA_CUADERNO, u.clave, " — «", u.titulo, "»\n")
        println(io, peticion(raiz, carpeta, u, lenguaje, lineas), "\nRESPUESTA:\n")
    end
    write(fichero, String(take!(io)))
    println(ta("Cuaderno con {n} secciones: {fichero}"; n = length(hacer), fichero = fichero))
end

# ── La orden ──
cuantos(texto) = count(l -> match(RE_CABECERA, l) !== nothing, split(texto, '\n'))
"¿Dice el modelo que la sección no da para un ejercicio?"
ninguno(texto) = uppercase(strip(string(texto), [' ', '\n', '.', '*', '«', '»', '"'])) in ("NINGUNO", "NONE")
function proponer(raiz, carpeta; lenguaje = nothing, seccion = nothing, desfasadas = false, forzar = false,
                  limite = typemax(Int), nombre_modelo = "", perfil = nothing, pedir = nothing, respuestas = nothing,
                  solo_comprobar = false, io = stdout)
    lenguaje = lenguaje_de(raiz, lenguaje)
    haskey(VALLA, lenguaje) || error(ta("Lenguaje no válido para los ejercicios: {lenguaje} (julia, python o javascript)"; lenguaje = lenguaje))
    solo_comprobar && (comprobar_pendientes(raiz, carpeta; io); return)
    secs = leer(raiz, carpeta)["secciones"]
    hacer = [u for u in unidades(raiz, carpeta)
             if (seccion === nothing || occursin(lowercase(seccion), lowercase(u.titulo))) &&
                (forzar || !haskey(secs, u.clave) || (desfasadas && secs[u.clave]["huella"] != u.huella))]
    hacer = first(hacer, limite)
    pedir === nothing || return escribir_cuaderno(raiz, carpeta, pedir, hacer, lenguaje)
    lineas = split(replace(fuente_capitulo(raiz, carpeta), "\r\n" => "\n"), '\n')
    etiq = Set(m.captures[2] for m in (match(RE_CABECERA, lstrip(l)) for l in lineas) if m !== nothing && m.captures[2] !== nothing)
    titulo = titulo_capitulo(raiz, carpeta)
    # (una sección para la que el modelo dice NINGUNO queda apuntada así: no se le vuelve a pedir, salvo con --forzar)
    function apuntar(u, texto, avisos, nombre)
        reg = leer(raiz, carpeta)                           # (releído: la bandeja puede haber cambiado algo mientras)
        e = entrada_registro(u, lenguaje, ninguno(texto) ? "" : texto, ninguno(texto) ? String[] : avisos, nombre)
        ninguno(texto) && (e["estado"] = "ninguno"; e["comprobacion"] = "sin_comprobar")
        reg["secciones"][u.clave] = e
        guardar(raiz, carpeta, reg)
    end
    decir(u, texto, avisos) = println(io, "  ✓ ", ninguno(texto) ? ta("«{titulo}»: ninguno (no da para un ejercicio)"; titulo = u.titulo) :
        tna(cuantos(texto), "«{titulo}»: {n} ejercicio", "«{titulo}»: {n} ejercicios"; titulo = u.titulo, n = cuantos(texto)),
        isempty(avisos) || ninguno(texto) ? "" : " · " * ta("avisos: {avisos}"; avisos = join(avisos, "; ")))
    if respuestas !== nothing
        r = leer_cuaderno(respuestas)
        for u in hacer
            texto = get(r, u.clave, "")
            isempty(texto) && (println(io, "  · ", ta("«{titulo}»: sin respuesta en el cuaderno"; titulo = u.titulo)); continue)
            texto = limpiar_respuesta(texto)
            avisos = ninguno(texto) ? String[] : problemas(texto, lenguaje, u.texto, etiq, nombres_de_la_pagina(raiz, codigo_previo(lineas, u, lenguaje; con_la_unidad = true), lenguaje))
            apuntar(u, texto, avisos, nombre_modelo)
            decir(u, texto, avisos)
        end
        comprobar_pendientes(raiz, carpeta; io)
        return println(io, ta("Hecho: los ejercicios propuestos esperan en «Revisar» del panel."))
    end
    println(io, ta("«{titulo}»: {n} secciones por proponer"; titulo = titulo, n = length(hacer))); flush(io)
    isempty(hacer) && return
    isempty(nombre_modelo) && (nombre_modelo = string(something(dato(configuracion_libro(raiz), "modelos", "generar", ""), "")))
    modelo = ClienteLLM.ModeloAPI(; perfil, modelo = isempty(nombre_modelo) ? nothing : nombre_modelo)
    nombre = modelo.modelo
    M = ClienteLLM
    conversaciones = Dict{String, Any}()                    # (para pedir que corrija lo que no pase las pruebas)
    # (una respuesta del modelo, con reintentos si la red falla; nothing si no llega)
    function preguntar(u, mensajes)
        ESPERAS = (30, 120)
        for intento in 0:length(ESPERAS)
            try
                return M.responder(modelo, mensajes; temperatura = 0.3)
            catch err
                msg = first(sprint(showerror, err), 200)
                intento < length(ESPERAS) || (println(io, "  ✗ «$(u.titulo)»: $msg"); return nothing)
                println(io, "  … ", ta("«{titulo}»: {error} → reintento en {s} s"; titulo = u.titulo, error = msg, s = ESPERAS[intento + 1])); flush(io)
                sleep(ESPERAS[intento + 1])
            end
        end
    end
    # (los ejercicios de una unidad, con un reintento si su forma no vale: (texto, avisos) o nothing)
    function proponer_unidad(u, mensajes)
        texto, avisos = "", String[]
        for intento in 1:2
            r = preguntar(u, mensajes)
            r === nothing && return nothing
            texto = limpiar_respuesta(r.texto)
            ninguno(texto) && return texto, String[]
            avisos = problemas(texto, lenguaje, u.texto, etiq, nombres_de_la_pagina(raiz, codigo_previo(lineas, u, lenguaje; con_la_unidad = true), lenguaje))
            push!(mensajes, M.asistente(r.texto))
            (isempty(avisos) || intento == 2) && break
            push!(mensajes, M.usuario(aviso(instrucciones_modelo("proponer_ejercicios.reintento", "Hay problemas: {problemas}. Repite los ejercicios COMPLETOS, corregidos, con la misma forma.");
                                            problemas = join(avisos, "; "))))
        end
        return texto, avisos
    end
    fallos = 0
    for (n, u) in enumerate(hacer)
        t0 = time()
        mensajes = [M.sistema(instrucciones(raiz, lenguaje)), M.usuario(peticion(raiz, carpeta, u, lenguaje, lineas))]
        hecho = proponer_unidad(u, mensajes)
        if hecho === nothing
            (fallos += 1) >= 3 && (println(io, ta("3 secciones seguidas sin respuesta: me paro (al relanzarlo sigue donde lo dejó).")); break)
            continue
        end
        fallos = 0
        texto, avisos = hecho
        conversaciones[u.clave] = (u, mensajes)
        apuntar(u, texto, avisos, nombre)
        decir(u, texto, avisos)
        println(io, "    $(round(Int, time() - t0)) s · [$n/$(length(hacer))]"); flush(io)
    end
    # Que la solución pase sus pruebas: todas de una vez; a las que no, se les pide una vez que lo corrijan
    r = comprobar_pendientes(raiz, carpeta; io)
    otra = [k for (k, (estado, _)) in r if estado == "falla" && haskey(conversaciones, k)]
    if !isempty(otra)
        println(io, ta("Pido que corrija lo que no pasa sus pruebas…")); flush(io)
        for k in otra
            u, mensajes = conversaciones[k]
            push!(mensajes, M.usuario(aviso(instrucciones_modelo("proponer_ejercicios.no_pasa", "Al ejecutarlos, la solución NO pasa sus pruebas: {problemas}. Corrige la solución o las pruebas (lo que esté mal) y repite los ejercicios COMPLETOS, con la misma forma.");
                                            problemas = join(r[k][2], "; "))))
            hecho = proponer_unidad(u, mensajes)
            hecho === nothing && continue
            apuntar(u, hecho[1], hecho[2], nombre)
        end
        comprobar_pendientes(raiz, carpeta; io)
    end
    println(io, ta("Hecho: los ejercicios propuestos esperan en «Revisar» del panel."))
end

# ── La revisión (bandeja.jl) ──
"""
    pendientes(raiz) -> [(carpeta, clave, capitulo, titulo, texto, lenguaje, avisos, comprobacion, desfasada, modelo, ancla)]

Los ejercicios que esperan al autor (los de una sección que ha cambiado desde que se propusieron, marcados).
"""
function pendientes(raiz = RAIZ_SISTEMA)
    dir = joinpath(raiz, PROPUESTAS)
    isdir(dir) || return Any[]
    lista = Any[]
    for f in sort(readdir(dir))
        endswith(f, ".json") || continue
        carpeta = f[1:end-5]
        reg = leer_json(joinpath(dir, f))
        pend = [(k, e) for (k, e) in reg["secciones"] if !haskey(e, "estado")]
        isempty(pend) && continue
        actuales = Dict(u.clave => u.huella for u in (try unidades(raiz, carpeta) catch; [] end))
        cap = try titulo_capitulo(raiz, carpeta) catch; carpeta end
        for (k, e) in sort(pend; by = x -> get(x[2], "orden", 0))
            push!(lista, (carpeta = carpeta, clave = k, capitulo = cap, titulo = e["titulo"], texto = e["texto"],
                          lenguaje = get(e, "lenguaje", ""), avisos = vcat(get(e, "avisos", String[]), get(e, "avisos_comprobacion", String[])),
                          comprobacion = get(e, "comprobacion", "pendiente"),
                          desfasada = get(actuales, k, e["huella"]) != e["huella"],
                          modelo = get(e, "modelo", ""), ancla = k == INTRO ? "" : k))
        end
    end
    return lista
end

function entrada(reg, clave)
    e = get(reg["secciones"], clave, nothing)
    e === nothing && error(ta("no hay ejercicios propuestos para esa sección"))
    return e
end

ruta_capitulo(raiz, carpeta) = joinpath(raiz, "Temas", carpeta, "index.html")

"Acepta los ejercicios de una sección (con `texto`, si el autor los ha retocado): van al final de su sección."
function aceptar!(raiz, carpeta, clave, texto = nothing)
    reg = leer(raiz, carpeta)
    e = entrada(reg, clave)
    cuerpo = rstrip(replace(string(something(texto, e["texto"])), "\r\n" => "\n"))
    isempty(cuerpo) && error(ta("no hay ejercicios que añadir"))
    u = findfirst(x -> x.clave == clave, unidades(raiz, carpeta))
    u === nothing && error(ta("La sección ya no está en el capítulo (o el mapa está desfasado: pon el mapa al día)."))
    u = unidades(raiz, carpeta)[u]
    f = ruta_capitulo(raiz, carpeta)
    actual, fin = leer_texto(f)
    lineas = split(actual, '\n')
    r = lineas_unidad(lineas, u)
    r === nothing && error(ta("No encuentro la sección en el capítulo: pon el mapa al día («Actualizar el mapa»)."))
    bloque = "\n" * cuerpo * "\n"
    nuevo = join(lineas[1:last(r)], "\n") * "\n" * bloque * join(lineas[last(r)+1:end], "\n")
    escribir_texto(f * ".tmp", nuevo; fin)
    reemplazar_fichero(f * ".tmp", f)
    e["estado"] = "aceptada"
    e["insertado"] = bloque
    guardar(raiz, carpeta, reg)
    return Dict("ok" => true, "capitulo" => "Temas/" * carpeta * "/index.html")
end

"Quita unos ejercicios propuestos (no valen)."
function quitar!(raiz, carpeta, clave)
    reg = leer(raiz, carpeta)
    entrada(reg, clave)["estado"] = "quitada"
    guardar(raiz, carpeta, reg)
    return Dict("ok" => true)
end

"Deshace lo último que se hizo con unos ejercicios en la bandeja (si se aceptaron, los saca del capítulo)."
function deshacer!(raiz, carpeta, clave)
    reg = leer(raiz, carpeta)
    e = entrada(reg, clave)
    if get(e, "estado", "") == "aceptada"
        f = ruta_capitulo(raiz, carpeta)
        actual, fin = leer_texto(f)
        occursin(e["insertado"], actual) ||
            error(ta("Los ejercicios ya han cambiado en el capítulo: quítalos allí a mano ({fichero})."; fichero = "Temas/$carpeta/index.html"))
        escribir_texto(f * ".tmp", replace(actual, e["insertado"] => ""; count = 1); fin)
        reemplazar_fichero(f * ".tmp", f)
    end
    delete!(e, "estado"); delete!(e, "insertado")
    guardar(raiz, carpeta, reg)
    return Dict("ok" => true)
end

function main(args)
    opcion(n) = (i = findfirst(a -> startswith(a, "--$n="), args); i === nothing ? nothing : String(split(args[i], '='; limit = 2)[2]))
    cap = opcion("capitulo")
    cap === nothing && (println(stderr, ta("Falta --capitulo=<carpeta del capítulo o su id en el mapa>")); return 2)
    carpeta = carpeta_capitulo(RAIZ_SISTEMA, cap)
    limite = something(tryparse(Int, something(opcion("limite"), "")), typemax(Int))
    proponer(RAIZ_SISTEMA, carpeta; lenguaje = opcion("lenguaje"), seccion = opcion("seccion"),
             desfasadas = "--desfasadas" in args, forzar = "--forzar" in args, limite,
             nombre_modelo = something(opcion("modelo"), ""), perfil = opcion("perfil"),
             pedir = opcion("pedir"), respuestas = opcion("respuestas"), solo_comprobar = "--comprobar" in args)
    return 0
end

end # module

abspath(PROGRAM_FILE) == (@__FILE__) && exit(ProponerEjercicios.main(ARGS))
