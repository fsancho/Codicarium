#=
proponer_pieza.jl — un MODELO DE LENGUAJE propone una PIEZA INTERACTIVA para una sección de un capítulo (PLAN.md
§10.12 c). El autor dice QUÉ quiere que vea el lector y A PARTIR DE QUÉ (una fórmula, unos datos, un algoritmo); el
modelo, con la guía de las piezas (md/piezas/GUIA.md) y el texto de la sección, responde en uno de dos ESCALONES:

  1. una pieza del sistema con sus parámetros: solo la línea `:::pieza …` (lo mejor, si alguna sirve);
  2. una pieza PROPIA del códice: su código (`libroPiezas.crear(…)`, como md/piezas/plantilla.js) y la línea que la usa.

La propuesta se comprueba sola con comprobar_piezas.jl: el código, sin navegador (solo lo permitido), y la pieza, en
Chrome (que se monta, sin errores, que dibuja y que cada deslizador hace algo). Lo que falle se le devuelve al modelo
para que lo corrija (hasta dos veces); lo que quede se avisa en la bandeja. No entra en el códice: espera en
herramientas/piezas/propuestas/<id>.json (y su código en <id>.js) a que el autor la acepte, tal cual o retocada, o
la quite en «Revisar» del panel, donde se ve funcionando. Al aceptarla, la línea va al final de su sección del
capítulo y, si es una pieza propia, su código a md/libro/piezas/<nombre>.js, que se añade a `[web] scripts` de
libro.toml (y se aplica la configuración, para que las páginas la carguen).

    julia --project=Julia/Servidor herramientas/piezas/proponer_pieza.jl --capitulo=<carpeta o id>
          --que="<lo que tiene que ver el lector>" [--a_partir="<de qué: una fórmula, unos datos…>"]
          [--seccion=<parte de su título>] [--modelo=…] [--perfil=…]
          [--pedir=<fichero>] [--respuestas=<fichero> --modelo=<quién responde>]

SIN MODELO POR LA API (--pedir y --respuestas): un cuaderno con la petición, que responde una persona o un modelo en
conversación (en los códices del autor del sistema, Claude en su sesión), como en proponer_diapositivas.jl.

Desde el panel (bandeja.jl): `pendientes(raiz)`, `aceptar!(raiz, id, valor)`, `quitar!(…)` y `deshacer!(…)`.
=#
isdefined(Main, :Comun) || Base.include(Main, joinpath(@__DIR__, "..", "comun", "Comun.jl"))
isdefined(Main, :ComprobarPiezas) || Base.include(Main, joinpath(@__DIR__, "comprobar_piezas.jl"))
isdefined(Main, :EditarConfiguracion) || Base.include(Main, joinpath(@__DIR__, "..", "configuracion", "editar.jl"))

module ProponerPieza

using Main.Comun
using Main.Comun: Idioma
import Main.ComprobarPiezas
import Main.EditarConfiguracion
using Dates, TOML

# (el cliente de modelos del sistema, en su propio módulo: sus nombres no se mezclan con los de Comun)
module ClienteLLM
include(joinpath(@__DIR__, "..", "..", "Julia", "Servidor", "llm", "LLM.jl"))
end

const PROPUESTAS = joinpath("herramientas", "piezas", "propuestas")
const CARPETA_PIEZAS = "md/libro/piezas"
const MAX_FUENTE = 8000                  # caracteres del texto de la sección que se le pasan
const INTENTOS = 3                       # (el primero y dos correcciones)
const RE_PIEZA = ComprobarPiezas.RE_PIEZA
const RE_VALLA = ComprobarPiezas.RE_VALLA
const RE_TITULO = r"^(#{1,6})[ \t]+(.*?)[ \t]*$"
const FIN_CAPITULO = r"^(Referencias|References|Bibliograf)"i

# ── Las instrucciones al modelo (en el idioma del códice: herramientas/idiomas/modelos_<código>.toml) ──
const INSTRUCCIONES = instrucciones_modelo("proponer_pieza", raw"""
Preparas una PIEZA INTERACTIVA para una sección de un libro universitario (un «códice»): una figura con la que el
lector juega (deslizadores, puntos que se arrastran, pasos) para ver lo que explica el texto. El autor te dice qué
quiere que vea el lector y a partir de qué. Debajo tienes la GUÍA de las piezas: síguela al pie de la letra.

Primero mira si sirve una pieza que ya existe (apartado 1 de la guía): casi siempre es lo mejor. Entonces responde
SOLO con su línea, sin nada más:

:::pieza funcion f="a*sin(b*x)" a=0..2 b=1..5 x=-6..6

Si lo que tiene que ver el lector son unos objetos (puntos, segmentos, vectores, circunferencias, polígonos, curvas,
textos) que dependen de unos deslizadores o que se mueven solos, usa la pieza escena (guía, apartado 1): es una línea,
sin código. Un movimiento (una rueda que gira, un punto que recorre una curva) se hace con animar=t.

Si ninguna sirve, escribe una pieza propia con libroPiezas.crear, como los ejemplos de la guía: primero su línea y
después su código, entero, en un bloque ```javascript. Sin explicaciones antes ni después. El nombre de la pieza, en
minúsculas y sin tildes (como «trapecios»); sus textos para el lector (la leyenda), en el idioma del texto. Pocos
deslizadores (de uno a tres), con valores iniciales en los que ya se vea lo interesante. Si se pide una tabla de
valores o fórmulas, la tabla (tabla(d)) y las fórmulas TeX ($…$, con la barra doble) de la guía, apartado 3.

:::pieza nombre parametro=valor
```javascript
libroPiezas.crear('nombre', {
  ...
});
```

GUÍA DE LAS PIEZAS:

{guia}
""")

const ROTULOS = instrucciones_modelo("proponer_pieza.rotulos", raw"""
LIBRO: «{libro}». CAPÍTULO: «{capitulo}». SECCIÓN: «{seccion}».

LO QUE TIENE QUE VER EL LECTOR: {que}
A PARTIR DE: {a_partir}

TEXTO DE LA SECCIÓN (para que la pieza use su notación y sus ejemplos):
<<<
{texto}
>>>
""")

function rellenar(plantilla; pares...)
    t = plantilla
    for (k, v) in pares
        t = replace(t, "{" * string(k) * "}" => string(v))
    end
    return t
end

"""
La guía de las piezas para el modelo: md/piezas/GUIA.md sin lo que no le sirve (cómo comprobarla, más allá). En un
códice en otro idioma, su versión en ese idioma si la hay (GUIA.en.md, con la misma numeración de secciones).
"""
function guia(raiz)
    f = joinpath(raiz, "md", "piezas", "GUIA.md")
    otra = joinpath(raiz, "md", "piezas", "GUIA." * Idioma.idioma_del_libro(raiz) * ".md")
    isfile(otra) && (f = otra)
    isfile(f) || error(ta("Falta md/piezas/GUIA.md: pon el sistema al día."))
    trozos = split(replace(read(f, String), "\r\n" => "\n"), r"\n(?=## )")
    return strip(join(filter(t -> !occursin(r"^## (6|8)\.", t), trozos), "\n"))
end

# ── El capítulo y la sección ──
pagina_de(carpeta) = carpeta * "/index.html"                 # (la clave de Mapa/secciones.json)
nivel_de(s) = parse(Int, string(get(s, "nivel", "2")))
fuente_capitulo(raiz, carpeta) = joinpath(raiz, "Temas", carpeta, "index.html")

"La carpeta de un capítulo a partir de su carpeta o de su id de unidad del mapa."
function carpeta_capitulo(raiz, cap)
    isdir(joinpath(raiz, "Temas", cap)) && return cap
    f = joinpath(raiz, "Mapa", "conceptos.json")
    if isfile(f)
        for u in get(leer_json(f), "unidades", [])
            u["id"] == cap && return dirname(u["pagina"])
        end
    end
    error(ta("Capítulo desconocido: {capitulo} (la carpeta en Temas/ o su id en el mapa)"; capitulo = cap))
end

"Un título sin lo que no es suyo (la marca de nivel, {avanzado}, las notas al margen), para compararlo."
limpio_titulo(t) = lowercase(strip(replace(titulo_sin_nivel(string(t)), r"\{avanzado\}"i => "", r"\^\[[^\]]*\]" => "")))

"""
    seccion_de(raiz, carpeta, buscada) -> (titulo, nivel, texto, capitulo)

La sección cuyo título contiene `buscada` (la primera), con el texto de sus subsecciones; sin `buscada`, el capítulo
(su introducción y sus títulos). Del mapa (Mapa/secciones.json: «Actualizar el mapa» lo pone al día).
"""
function seccion_de(raiz, carpeta, buscada)
    f = joinpath(raiz, "Mapa", "secciones.json")
    isfile(f) || error(ta("Falta Mapa/secciones.json: pon el mapa al día («Actualizar el mapa»)."))
    lista = get(leer_json(f), pagina_de(carpeta), nothing)
    lista === nothing && error(ta("Mapa/secciones.json no tiene el capítulo {carpeta}: pon el mapa al día."; carpeta = carpeta))
    capitulo = isempty(lista) ? carpeta : titulo_sin_nivel(lista[1]["titulo"])
    if buscada === nothing || isempty(strip(buscada))
        texto = join([("#"^nivel_de(s)) * " " * titulo_sin_nivel(s["titulo"]) * "\n\n" * (nivel_de(s) == 1 ? string(get(s, "cuerpo", "")) : "")
                      for s in lista], "\n\n")
        return (titulo = "", nivel = 1, texto = texto, capitulo = capitulo)
    end
    i = findfirst(s -> nivel_de(s) >= 2 && occursin(lowercase(strip(buscada)), lowercase(titulo_sin_nivel(s["titulo"]))), lista)
    i === nothing && error(ta("El capítulo no tiene ninguna sección cuyo título contenga «{seccion}»"; seccion = buscada))
    s = lista[i]
    n = nivel_de(s)
    texto = string(get(s, "cuerpo", ""))
    for j in i+1:length(lista)
        nivel_de(lista[j]) <= n && break
        texto *= "\n\n" * "#"^nivel_de(lista[j]) * " " * titulo_sin_nivel(lista[j]["titulo"]) * "\n\n" * string(get(lista[j], "cuerpo", ""))
    end
    return (titulo = titulo_sin_nivel(s["titulo"]), nivel = n, texto = texto, capitulo = capitulo)
end

function peticion(raiz, sec, que, a_partir)
    texto = length(sec.texto) > MAX_FUENTE ? first(sec.texto, MAX_FUENTE) * "\n[…]" : sec.texto
    libro = string(something(dato(configuracion_libro(raiz), "libro", "titulo", ""), ""))
    return rellenar(ROTULOS; libro = libro, capitulo = sec.capitulo,
                    seccion = isempty(sec.titulo) ? "—" : sec.titulo, que = que,
                    a_partir = isempty(strip(a_partir)) ? "—" : a_partir, texto = texto)
end

# ── Leer y comprobar la respuesta ──
"""
    leer_respuesta(texto) -> (linea, codigo)

La línea `:::pieza …` (la primera fuera de un bloque de código; si el modelo la pone dentro de uno, también vale) y
el código de la pieza propia (el del bloque que llama a libroPiezas), o `nothing`.
"""
function leer_respuesta(texto)
    lineas = split(replace(string(texto), "\r\n" => "\n"), '\n')
    linea, codigo, dentro, actual, linea_en_valla = nothing, nothing, false, String[], nothing
    for l in lineas
        if match(RE_VALLA, l) !== nothing
            if dentro
                c = join(actual, "\n")
                if codigo === nothing && occursin(r"libroPiezas\s*\.\s*(crear|registrar)", c)
                    codigo = strip(c) * "\n"
                elseif linea_en_valla === nothing
                    k = findfirst(x -> occursin(r":::(pieza|widget)[ \t]", x), actual)
                    k === nothing || (linea_en_valla = actual[k])
                end
                empty!(actual)
            end
            dentro = !dentro
            continue
        end
        if dentro
            push!(actual, l)
        elseif linea === nothing
            m = match(r":::(pieza|widget)[ \t].*$", l)
            m === nothing || (linea = m.match)
        end
    end
    linea === nothing && linea_en_valla !== nothing && (linea = match(r":::(pieza|widget)[ \t].*$", linea_en_valla).match)
    return linea === nothing ? nothing : String(strip(linea)), codigo === nothing ? nothing : String(codigo)
end

"Hace `f()` con los textos del autor en el idioma del CÓDICE (lo que se le devuelve al modelo va en el de sus instrucciones)."
function en_idioma_del_codice(f, raiz)
    autor, libro = Idioma.idioma_autor(), Idioma.idioma_del_libro(raiz)
    autor == libro && return f()
    Idioma.cargar_autor!(raiz; codigo = libro)
    try
        return f()
    finally
        Idioma.cargar_autor!(raiz; codigo = autor)
    end
end

"""
    revisar(raiz, linea, codigo, fichero_codigo, carpeta; captura) -> (avisos, errores, captura, para_modelo)

Comprueba una propuesta: la línea y el código, sin navegador, y la pieza, en Chrome. `errores` es lo que la hace
inservible y `avisos`, lo que conviene mirar (los dos, en el idioma del autor, para la bandeja); `para_modelo`, los
dos juntos en el idioma del códice, para pedirle al modelo que lo corrija.
"""
function revisar(raiz, linea, codigo, fichero_codigo, carpeta; captura = nothing)
    errores, avisos = String[], String[]
    if linea === nothing
        p = instrucciones_modelo("proponer_pieza.sin_linea", "falta la línea «:::pieza nombre parámetros…»")
        return avisos, [p], nothing, [p]
    end
    m = match(RE_PIEZA, linea)
    nombre_linea = m === nothing ? "" : lowercase(m.captures[1])
    nombre_codigo = nothing
    if codigo !== nothing
        nombre_codigo, errs = ComprobarPiezas.revisar_codigo(raiz, codigo)
        if !isempty(errs)                                  # (con algo no permitido, no se abre en el navegador)
            return avisos, errs, nothing, en_idioma_del_codice(() -> last(ComprobarPiezas.revisar_codigo(raiz, codigo)), raiz)
        end
    end
    if !(nombre_linea in ComprobarPiezas.piezas_del_sistema(raiz)) && nombre_linea != something(nombre_codigo, "")
        p = rellenar(instrucciones_modelo("proponer_pieza.desconocida",
              "la pieza «{nombre}» no existe: usa una de la guía o escribe su código con libroPiezas.crear('{nombre}', …)"); nombre = nombre_linea)
        return avisos, [p], nothing, [p]
    end
    try
        r = only(ComprobarPiezas.comprobar(raiz, [(id = "1", linea = linea, codigo = codigo === nothing ? nothing : fichero_codigo,
                                                   carpeta = joinpath(raiz, "Temas", carpeta), captura = captura)]; io = devnull))
        append!(errores, string.(r["fallos"]))
        append!(avisos, string.(r["avisos"]))
        rm_ = en_idioma_del_codice(() -> ComprobarPiezas.veredicto(deepcopy(r)), raiz)
        return avisos, errores, get(r, "captura", nothing), vcat(string.(rm_["fallos"]), string.(rm_["avisos"]))
    catch err
        push!(avisos, ta("No se ha podido comprobar en Chrome: {error}"; error = first(sprint(showerror, err), 200)))
        return avisos, errores, nothing, String[]
    end
end

# ── El registro: herramientas/piezas/propuestas/<id>.json (y <id>.js, su código; <id>.png, cómo se veía) ──
# {id, capitulo, seccion, que, a_partir, linea, codigo, nombre, avisos, errores, modelo, fecha[, estado, aceptada]}
# (estado: «aceptada» o «quitada» mientras se puede deshacer en la bandeja; sin estado, pendiente)
ruta_registro(raiz, id) = joinpath(raiz, PROPUESTAS, id * ".json")
ruta_codigo(raiz, id) = joinpath(raiz, PROPUESTAS, id * ".js")
function leer_registro(raiz, id)
    occursin(r"^[A-Za-z0-9_\-]+$", id) || error(ta("propuesta no válida"))
    f = ruta_registro(raiz, id)
    isfile(f) || error(ta("no hay ninguna pieza propuesta con ese nombre"))
    return leer_json(f)
end
function guardar_registro(raiz, reg)
    f = ruta_registro(raiz, reg["id"])
    mkpath(dirname(f))
    write(f * ".tmp", json_texto(reg; sangria = 1) * "\n")
    reemplazar_fichero(f * ".tmp", f)
end

"Un id nuevo para una propuesta: la carpeta del capítulo y la hora."
function id_nuevo(raiz, carpeta)
    base = carpeta * "-" * Dates.format(now(), "yyyymmdd-HHMMSS")
    id, k = base, 1
    while isfile(ruta_registro(raiz, id))
        id = base * "-" * string(k += 1)
    end
    return id
end

"Pide la pieza al modelo y la comprueba (con correcciones). Devuelve (linea, codigo, avisos, errores, captura)."
function proponer_con_modelo(modelo, raiz, carpeta, id, sec, que, a_partir)
    M = ClienteLLM
    mensajes = [M.sistema(rellenar(INSTRUCCIONES; guia = guia(raiz))), M.usuario(peticion(raiz, sec, que, a_partir))]
    resultado = nothing
    for intento in 1:INTENTOS
        r = M.responder(modelo, mensajes; temperatura = 0.2)
        linea, codigo = leer_respuesta(r.texto)
        codigo === nothing || (mkpath(dirname(ruta_codigo(raiz, id))); write(ruta_codigo(raiz, id), codigo))
        avisos, errores, captura, para_modelo = revisar(raiz, linea, codigo, ruta_codigo(raiz, id), carpeta;
                                                        captura = joinpath(raiz, PROPUESTAS, id * ".png"))
        resultado = (linea, codigo, avisos, errores, captura)
        println("  ", intento, ": ", something(linea, "—"), isempty(errores) ? "" : "  ✗ " * join(errores, "; "),
                isempty(avisos) ? "" : "  ⚠ " * join(avisos, "; ")); flush(stdout)
        (isempty(para_modelo) || intento == INTENTOS) && break
        push!(mensajes, M.asistente(r.texto))
        push!(mensajes, M.usuario(rellenar(instrucciones_modelo("proponer_pieza.reintento",
              "Al comprobar tu respuesta (y la pieza, en el navegador): {problemas}. Corrígelo y repite la respuesta COMPLETA (la línea y, si es una pieza propia, todo su código), con el mismo formato.");
              problemas = join([rstrip(x, '.') for x in para_modelo], "; "))))
    end
    return resultado
end

function registrar(raiz, carpeta, id, sec, que, a_partir, linea, codigo, avisos, errores, nombre_modelo)
    nombre = codigo === nothing ? nothing : first(ComprobarPiezas.revisar_codigo(raiz, codigo))
    codigo === nothing && rm(ruta_codigo(raiz, id); force = true)
    reg = objeto("id" => id, "capitulo" => carpeta, "seccion" => sec.titulo, "nivel" => sec.nivel,
                 "que" => que, "a_partir" => a_partir, "linea" => something(linea, ""),
                 "codigo" => codigo, "nombre" => nombre, "avisos" => avisos, "errores" => errores,
                 "modelo" => nombre_modelo, "fecha" => Dates.format(now(), "yyyy-mm-dd HH:MM"))
    guardar_registro(raiz, reg)
    return reg
end

# ── Sin modelo por la API: el cuaderno ──
const MARCA = "##### RESPUESTA"

function escribir_cuaderno(raiz, carpeta, fichero, sec, que, a_partir)
    io = IOBuffer()
    println(io, "# ", ta("Cuaderno de una pieza: «{capitulo}»"; capitulo = sec.capitulo), "\n")
    println(io, ta("Escribe la respuesta DEBAJO de la marca del final. Después:"), "\n",
            "    proponer_pieza.jl --capitulo=$carpeta --seccion=… --que=… --respuestas=<", ta("este fichero"), "> --modelo=<", ta("quién responde"), ">\n")
    println(io, rellenar(INSTRUCCIONES; guia = guia(raiz)))
    println(io, "\n\n", peticion(raiz, sec, que, a_partir))
    println(io, "\n", MARCA, "\n")
    write(fichero, String(take!(io)))
    println(ta("Cuaderno: {fichero}"; fichero = fichero))
end

function leer_cuaderno(fichero)
    texto = replace(read(fichero, String), "\r" => "")
    k = findlast(MARCA, texto)
    return k === nothing ? "" : strip(texto[last(k)+1:end])
end

# ── La orden ──
function proponer(raiz, carpeta; que, a_partir = "", seccion = nothing, nombre_modelo = "", perfil = nothing,
                  pedir = nothing, respuestas = nothing, io = stdout)
    isempty(strip(que)) && error(ta("Falta qué tiene que ver el lector (--que=…)"))
    sec = seccion_de(raiz, carpeta, seccion)
    pedir === nothing || return escribir_cuaderno(raiz, carpeta, pedir, sec, que, a_partir)
    id = id_nuevo(raiz, carpeta)
    mkpath(joinpath(raiz, PROPUESTAS))                 # (la captura se guarda allí desde el primer intento)
    if respuestas !== nothing
        linea, codigo = leer_respuesta(leer_cuaderno(respuestas))
        codigo === nothing || (mkpath(dirname(ruta_codigo(raiz, id))); write(ruta_codigo(raiz, id), codigo))
        avisos, errores, _, _ = revisar(raiz, linea, codigo, ruta_codigo(raiz, id), carpeta; captura = joinpath(raiz, PROPUESTAS, id * ".png"))
    else
        isempty(nombre_modelo) && (nombre_modelo = string(something(dato(configuracion_libro(raiz), "modelos", "generar", ""), "")))
        modelo = ClienteLLM.ModeloAPI(; perfil, modelo = isempty(nombre_modelo) ? nothing : nombre_modelo)
        nombre_modelo = modelo.modelo
        println(io, ta("Pidiendo la pieza a {modelo}…"; modelo = nombre_modelo)); flush(io)
        hecho = nothing
        for (intento, espera) in enumerate((30, 120, 0))
            try
                hecho = proponer_con_modelo(modelo, raiz, carpeta, id, sec, que, a_partir)
                break
            catch err
                msg = first(sprint(showerror, err), 200)
                espera == 0 && (println(io, "  ✗ ", msg); return 1)
                println(io, "  … ", ta("{error} → reintento en {s} s"; error = msg, s = espera)); flush(io)
                sleep(espera)
            end
        end
        linea, codigo, avisos, errores, _ = hecho
    end
    if linea === nothing                               # (sin la línea no hay nada que revisar: no se guarda)
        rm(ruta_codigo(raiz, id); force = true); rm(joinpath(raiz, PROPUESTAS, id * ".png"); force = true)
        println(io, "✗ ", ta("El modelo no ha propuesto ninguna pieza (falta la línea «:::pieza …»). Prueba con otro modelo o di más claro qué quieres."))
        return 1
    end
    reg = registrar(raiz, carpeta, id, sec, que, a_partir, linea, codigo, avisos, errores, nombre_modelo)
    println(io, isempty(errores) ? "✓ " : "✗ ", something(linea, "—"))
    reg["nombre"] === nothing || println(io, "  ", ta("con una pieza propia: «{nombre}»"; nombre = reg["nombre"]))
    for e in errores; println(io, "  ✗ ", e); end
    for a in avisos; println(io, "  ⚠ ", a); end
    println(io, ta("Hecho: la pieza propuesta espera en «Revisar» del panel."))
    return 0
end

# ── La revisión (bandeja.jl) ──
"Las piezas propuestas que esperan al autor."
function pendientes(raiz = RAIZ_SISTEMA)
    dir = joinpath(raiz, PROPUESTAS)
    isdir(dir) || return Any[]
    lista = Any[]
    for f in sort(readdir(dir))
        endswith(f, ".json") || continue
        reg = try leer_json(joinpath(dir, f)) catch; continue end
        haskey(reg, "estado") && continue
        push!(lista, reg)
    end
    return lista
end

"Dónde empieza y acaba (la línea siguiente a su final) una sección en las líneas del capítulo, fuera de las vallas."
function sitio_en_capitulo(lineas, titulo, nivel)
    titulos = Tuple{Int, Int, String}[]                       # (línea, nivel, título)
    valla = nothing
    for (i, l) in enumerate(lineas)
        m = match(RE_VALLA, l)
        if m !== nothing
            valla = valla === nothing ? m.captures[1] : (first(m.captures[1]) == first(valla) ? nothing : valla)
            continue
        end
        valla === nothing || continue
        t = match(RE_TITULO, l)
        t === nothing || push!(titulos, (i, length(t.captures[1]), t.captures[2]))
    end
    if isempty(titulo)                                         # (sin sección: al final, antes de las referencias)
        k = findfirst(x -> x[2] == 2 && occursin(FIN_CAPITULO, limpio_titulo(x[3])), titulos)
        return k === nothing ? length(lineas) + 1 : titulos[k][1]
    end
    k = findfirst(x -> x[2] == nivel && limpio_titulo(x[3]) == limpio_titulo(titulo), titulos)
    k === nothing && error(ta("No encuentro la sección «{seccion}» en el capítulo: pon el mapa al día o pon la línea a mano."; seccion = titulo))
    sig = findfirst(x -> x[2] <= nivel, titulos[k+1:end])
    return sig === nothing ? length(lineas) + 1 : titulos[k + sig][1]
end

"""
    aceptar!(raiz, id, valor = nothing)

Acepta una pieza propuesta (con `valor = {linea, codigo}`, si el autor la ha retocado): su línea va al final de su
sección y, si es una pieza propia, su código a md/libro/piezas/<nombre>.js, en `[web] scripts` de libro.toml.
"""
function aceptar!(raiz, id, valor = nothing)
    reg = leer_registro(raiz, id)
    v(k) = (valor isa AbstractDict && haskey(valor, k) && valor[k] !== nothing) ? string(valor[k]) : reg[k]
    linea = strip(replace(string(something(v("linea"), "")), r"\s*[\r\n]+\s*" => " "))
    match(RE_PIEZA, linea) === nothing && error(ta("la línea tiene que empezar por «:::pieza nombre»"))
    codigo = v("codigo")
    codigo = codigo === nothing || isempty(strip(codigo)) ? nothing : replace(string(codigo), "\r\n" => "\n")
    hecho = objeto()
    if codigo !== nothing
        nombre, errores = ComprobarPiezas.revisar_codigo(raiz, codigo)
        isempty(errores) || error(join(errores, "; "))
        rel = CARPETA_PIEZAS * "/" * nombre * ".js"
        f = joinpath(raiz, rel)
        if isfile(f)
            strip(read(f, String)) == strip(codigo) ||
                error(ta("Ya hay una pieza con ese nombre ({fichero}): cámbiale el nombre a esta."; fichero = rel))
        else
            escribir_texto(f, codigo)
            hecho["fichero"] = rel
        end
        web = get(configuracion_libro(raiz), "web", Dict())
        scripts = [string(x) for x in get(web, "scripts", String[])]
        if !(rel in scripts)
            haskey(get(TOML.parsefile(joinpath(raiz, "libro.toml")), "web", Dict()), "scripts") || (hecho["sin_scripts"] = true)        # (al deshacer, fuera la línea entera)
            EditarConfiguracion.guardar(raiz, Dict("web" => Dict("scripts" => vcat(scripts, rel))))
            hecho["script"] = rel
        end
    end
    pagina = fuente_capitulo(raiz, reg["capitulo"])
    texto, fin = leer_texto(pagina)
    lineas = split(texto, '\n')
    k = sitio_en_capitulo(lineas, reg["seccion"], Int(get(reg, "nivel", 2)))
    # (al final de la sección: tras su última línea con texto, con una línea en blanco antes y otra después)
    j = k - 1
    while j >= 1 && isempty(strip(lineas[j]))
        j -= 1
    end
    antes = join(lineas[1:j], "\n")
    insertado = "\n\n" * linea
    nuevo = antes * insertado * "\n" * (j < length(lineas) ? join(lineas[j+1:end], "\n") : "")
    escribir_texto(pagina * ".tmp", nuevo; fin)
    reemplazar_fichero(pagina * ".tmp", pagina)
    hecho["insertado"] = insertado
    reg["estado"] = "aceptada"
    reg["aceptada"] = hecho
    guardar_registro(raiz, reg)
    return Dict("ok" => true, "pagina" => "Temas/" * reg["capitulo"] * "/index.html")
end

"Quita una pieza propuesta (no vale)."
function quitar!(raiz, id)
    reg = leer_registro(raiz, id)
    reg["estado"] = "quitada"
    guardar_registro(raiz, reg)
    return Dict("ok" => true)
end

"Deshace lo último que se hizo con una pieza en la bandeja (si se aceptó, la saca del capítulo y del códice)."
function deshacer!(raiz, id)
    reg = leer_registro(raiz, id)
    if get(reg, "estado", "") == "aceptada"
        hecho = reg["aceptada"]
        pagina = fuente_capitulo(raiz, reg["capitulo"])
        texto, fin = leer_texto(pagina)
        occursin(hecho["insertado"], texto) ||
            error(ta("La línea de la pieza ya ha cambiado en el capítulo: quítala allí a mano ({fichero})."; fichero = "Temas/$(reg["capitulo"])/index.html"))
        escribir_texto(pagina * ".tmp", replace(texto, hecho["insertado"] => ""; count = 1); fin)
        reemplazar_fichero(pagina * ".tmp", pagina)
        if haskey(hecho, "script")
            scripts = [string(x) for x in something(dato(configuracion_libro(raiz), "web", "scripts", String[]), String[])]
            quedan = filter(!=(hecho["script"]), scripts)
            EditarConfiguracion.guardar(raiz, Dict("web" => Dict("scripts" => quedan)))
            if isempty(quedan) && get(hecho, "sin_scripts", false)
                f = joinpath(raiz, "libro.toml")
                t, fin_ = leer_texto(f)
                # (en su sitio, como editar.jl: el panel lo vigila abierto y no se puede reemplazar)
                escribir_texto(f, replace(t, r"^scripts = \[\]\n"m => ""; count = 1); fin = fin_)
            end
        end
        if haskey(hecho, "fichero")                    # (lo creó al aceptarla; y sus carpetas, si quedan vacías)
            f = joinpath(raiz, hecho["fichero"])
            rm(f; force = true)
            for d in (dirname(f), dirname(dirname(f)))
                isdir(d) && isempty(readdir(d)) && rm(d)
            end
        end
        delete!(reg, "aceptada")
    end
    delete!(reg, "estado")
    guardar_registro(raiz, reg)
    return Dict("ok" => true)
end

function main(args)
    opcion(n) = (i = findfirst(a -> startswith(a, "--$n="), args); i === nothing ? nothing : String(split(args[i], '='; limit = 2)[2]))
    cap = opcion("capitulo")
    cap === nothing && (println(stderr, ta("Falta --capitulo=<carpeta del capítulo o su id en el mapa>")); return 2)
    que = opcion("que")
    que === nothing && (println(stderr, ta("Falta qué tiene que ver el lector (--que=…)")); return 2)
    carpeta = carpeta_capitulo(RAIZ_SISTEMA, cap)
    return something(proponer(RAIZ_SISTEMA, carpeta; que, a_partir = something(opcion("a_partir"), ""), seccion = opcion("seccion"),
                              nombre_modelo = something(opcion("modelo"), ""), perfil = opcion("perfil"),
                              pedir = opcion("pedir"), respuestas = opcion("respuestas")), 0)
end

end # module

abspath(PROGRAM_FILE) == (@__FILE__) && exit(ProponerPieza.main(ARGS))
