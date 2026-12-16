#=
proponer_diapositivas.jl — un MODELO DE LENGUAJE propone las DIAPOSITIVAS de las secciones de un capítulo (PLAN.md
§10.8). No van a la presentación: esperan en herramientas/presentaciones/propuestas/<carpeta>.json a que el autor las
acepte (tal cual o retocadas) o las quite en la bandeja de «Revisar» del panel, como todo lo que propone un modelo. Al
aceptarlas, se añaden a la presentación del capítulo (Temas/<carpeta>/presentacion.html; si no la tiene, se crea), en
el orden de sus secciones.

    julia --project=Julia/Servidor herramientas/presentaciones/proponer_diapositivas.jl --capitulo=<carpeta o id>
          [--seccion=<parte del título>] [--desfasadas] [--forzar] [--limite=N] [--modelo=…] [--perfil=…]
          [--pedir=<fichero>] [--respuestas=<fichero> --modelo=<quién responde>]

Por omisión, las secciones que aún no tienen propuesta; --desfasadas, también las que han cambiado desde entonces;
--forzar, todas. Cada «##» del capítulo (con sus subsecciones) y su introducción son una unidad: el modelo recibe su
texto (de Mapa/secciones.json: «Actualizar el mapa» lo pone al día) y las etiquetas de sus bloques, figuras y tablas, y
escribe las diapositivas en el formato de una presentación del códice: «## Título» (con {pasos}, si sus puntos tienen
que aparecer de uno en uno), puntos breves, «[[> #etiqueta]]» para TRAER un bloque del capítulo (no copiarlo) y
«!!!notas» para el ponente. Se comprueban solas: que haya diapositivas, que las etiquetas existan en el capítulo y que
las imágenes, las citas y el código estén en la sección (no inventados); si no, se le pide una vez que lo corrija, y lo
que quede se avisa en la bandeja. A prueba de cortes: cada sección se guarda al terminar.

SIN MODELO POR LA API (--pedir y --respuestas): un cuaderno con las peticiones, que responde una persona o un modelo en
conversación (en los códices del autor del sistema, Claude en su sesión), como en proponer_conceptos.jl.

Desde el panel (bandeja.jl): `pendientes(raiz)`, `aceptar!(raiz, carpeta, clave, texto)`, `quitar!(…)` y `deshacer!(…)`.
=#
isdefined(Main, :Comun) || Base.include(Main, joinpath(@__DIR__, "..", "comun", "Comun.jl"))

module ProponerDiapositivas

using Main.Comun
using Dates

# (el cliente de modelos del sistema, en su propio módulo: sus nombres no se mezclan con los de Comun)
module ClienteLLM
include(joinpath(@__DIR__, "..", "..", "Julia", "Servidor", "llm", "LLM.jl"))
end

const PROPUESTAS = joinpath("herramientas", "presentaciones", "propuestas")
const MAX_FUENTE = 16000                 # caracteres del texto de la sección que se le pasan
const MIN_PALABRAS = 40                  # (una sección más corta no da para una diapositiva propia)
const SIN_DIAPOSITIVAS = r"^(Referencias|References|Bibliograf|Lecturas|Further reading|Para saber más)"i
const INTRO = "_introduccion"
const ETIQ = raw"[A-Za-z0-9_:\-\u00C0-\u024F]+"
const RE_VALLA = r"^[ \t]*(~{3,}|`{3,})"
const RE_BLOQUE = Regex("^[ \\t]*!!![ \\t]*([A-Za-z][\\w-]*)[ \\t]*:[ \\t]*#(" * ETIQ * ")[ \\t]*(.*)\$")
const RE_NATIVA = Regex("\\[(Figura|Tabla|Listado|Figure|Table|Listing) \\[(" * ETIQ * ")\\]:?[ \\t]*([^\\]\\n]*)")
const MARCA_INSERTADO = "<!-- diapositivas: "

# ── Las instrucciones al modelo (en el idioma del códice: herramientas/idiomas/modelos_<código>.toml) ──
const INSTRUCCIONES = instrucciones_modelo("proponer_diapositivas", raw"""
Preparas las DIAPOSITIVAS de una clase a partir de UNA sección de un libro universitario (un «códice»). El profesor
las proyecta mientras explica: tienen que ayudarle a contar la sección, no repetirla entera.

Se escriben en el formato de las presentaciones del libro. Escribe SOLO las diapositivas, sin comentarios antes ni
después y sin ``` alrededor:
- Cada diapositiva empieza con «## Título» (un título corto). Nunca un «#» solo: la portada ya está hecha.
- Dentro, pocos puntos y breves (de 3 a 5, de una línea cada uno), en el idioma del texto: ideas, no párrafos. Las
  fórmulas, como en el texto ($…$ o $$…$$).
- Si los puntos de una lista tienen que aparecer de uno en uno mientras se explican (un razonamiento que se
  construye), «{pasos}» al final del título: «## Título {pasos}». No en todas.
- Un bloque del texto (una definición, un teorema, un algoritmo, un ejemplo…), una figura o una tabla que tengan
  etiqueta NO se copian: se TRAEN con una línea sola «[[> #etiqueta]]», con las etiquetas de la lista que te doy (y
  solo esas). Es la mejor forma de poner una definición o un teorema: sale con su número del libro.
- Puedes poner una imagen o un bloque de código corto de la sección copiándolo TAL CUAL. No inventes código, ni
  imágenes, ni citas bibliográficas que no estén en la sección.
- Detrás de cada diapositiva, sus NOTAS para el profesor: un bloque «!!!notas» con 2 a 4 frases sangradas con cuatro
  espacios: qué contar, qué ejemplo poner, qué preguntar a la clase.
- De 1 a 4 diapositivas, según lo que dé la sección (una sección breve, una o dos).

La forma (no el contenido), por ejemplo:

## La idea {pasos}

- Un primer punto.
- Un segundo punto, con $x^2$.

!!!notas
    Qué contar aquí, y qué preguntar.

## La definición

[[> #una_etiqueta]]

!!!notas
    Leerla despacio y señalar…
""")

const ROTULOS = instrucciones_modelo("proponer_diapositivas.rotulos", raw"""
LIBRO: «{libro}». CAPÍTULO: «{capitulo}». SECCIÓN: «{seccion}».

ETIQUETAS QUE SE PUEDEN TRAER (con «[[> #etiqueta]]»):
{etiquetas}

TEXTO DE LA SECCIÓN:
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

# ── Las secciones de un capítulo: la introducción y cada «##» con sus subsecciones ──
pagina_de(carpeta) = carpeta * "/index.html"                 # (la clave de Mapa/secciones.json)
nivel_de(s) = parse(Int, string(get(s, "nivel", "2")))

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

"""
    unidades(raiz, carpeta) -> [(clave, titulo, texto, huella, orden)]

Las unidades para las que se proponen diapositivas: la introducción (clave `_introduccion`) y cada sección «##», con el
texto de sus subsecciones detrás (con su título); la huella junta las de todas.
"""
function unidades(raiz, carpeta)
    f = joinpath(raiz, "Mapa", "secciones.json")
    isfile(f) || error(ta("Falta Mapa/secciones.json: pon el mapa al día («Actualizar el mapa»)."))
    lista = get(leer_json(f), pagina_de(carpeta), nothing)
    lista === nothing && error(ta("Mapa/secciones.json no tiene el capítulo {carpeta}: pon el mapa al día."; carpeta = carpeta))
    us = Any[]
    actual = nothing
    for s in lista
        n = nivel_de(s)
        titulo = titulo_sin_nivel(s["titulo"])
        if n <= 2
            actual = Dict{String, Any}("clave" => n == 1 ? INTRO : string(get(s, "ancla", "")), "titulo" => titulo,
                                       "texto" => string(get(s, "cuerpo", "")), "huellas" => [string(get(s, "huella", ""))],
                                       "orden" => length(us))
            push!(us, actual)
        elseif actual !== nothing
            actual["texto"] *= "\n\n" * "#"^n * " " * titulo * "\n\n" * string(get(s, "cuerpo", ""))
            push!(actual["huellas"], string(get(s, "huella", "")))
        end
    end
    filter!(u -> !isempty(u["clave"]) && !occursin(SIN_DIAPOSITIVAS, u["titulo"]) &&
                 length(split(u["texto"])) >= MIN_PALABRAS, us)
    return [(clave = u["clave"], titulo = u["titulo"], texto = u["texto"], huella = join(u["huellas"], ","), orden = u["orden"])
            for u in us]
end

"Las líneas de un texto que no están dentro de una valla de código (para no tomar por etiquetas los ejemplos)."
function fuera_de_vallas(texto)
    fuera, valla = String[], nothing
    for l in split(replace(texto, "\r\n" => "\n"), '\n')
        m = match(RE_VALLA, l)
        if m !== nothing
            if valla === nothing
                valla = m.captures[1]
            elseif first(m.captures[1]) == first(valla) && occursin(r"^[ \t]*(~{3,}|`{3,})[ \t]*$", l)
                valla = nothing
            end
            continue
        end
        valla === nothing && push!(fuera, l)
    end
    return fuera
end

"Las etiquetas de un texto: [(etiqueta, tipo, título)] de sus bloques `!!!tipo:#etiqueta` y sus leyendas nativas."
function etiquetas(texto)
    lista = Tuple{String, String, String}[]
    for l in fuera_de_vallas(texto)
        m = match(RE_BLOQUE, l)
        m === nothing || push!(lista, (m.captures[2], tipo_bloque(m.captures[1]), strip(m.captures[3])))
        for n in eachmatch(RE_NATIVA, l)
            push!(lista, (n.captures[2], lowercase(n.captures[1]), strip(n.captures[3])))
        end
    end
    return lista
end

fuente_capitulo(raiz, carpeta) = read(joinpath(raiz, "Temas", carpeta, "index.html"), String)
"El título del capítulo (su `# `), sin la marca de nivel."
function titulo_capitulo(raiz, carpeta)
    for l in split(replace(fuente_capitulo(raiz, carpeta), "\r\n" => "\n"), '\n')
        startswith(l, "# ") && return titulo_sin_nivel(strip(l[3:end]))
    end
    return replace(carpeta, '_' => ' ')
end

function peticion(raiz, carpeta, u)
    et = etiquetas(u.texto)
    texto = length(u.texto) > MAX_FUENTE ? first(u.texto, MAX_FUENTE) * "\n[…]" : u.texto
    libro = string(something(dato(configuracion_libro(raiz), "libro", "titulo", ""), ""))
    return rellenar(ROTULOS; libro = libro,
                    capitulo = titulo_capitulo(raiz, carpeta), seccion = u.titulo,
                    etiquetas = isempty(et) ? instrucciones_modelo("proponer_diapositivas.ninguna", "(ninguna)") :
                                join(["- #$e: $tipo" * (isempty(t) ? "" : " «$t»") for (e, tipo, t) in et], "\n"),
                    texto = texto)
end

# ── Leer y comprobar la respuesta ──
"El texto de las diapositivas, sin lo que el modelo ponga alrededor (una valla ```markdown que lo envuelve todo)."
function limpiar_respuesta(texto)
    t = strip(replace(string(texto), "\r\n" => "\n"))
    m = match(r"^```[A-Za-z]*\n(.*)\n```$"s, t)
    m === nothing || (t = strip(m.captures[1]))
    return String(t) * "\n"
end

const SIN_ESPACIOS = r"\s+"
compacto(s) = replace(string(s), SIN_ESPACIOS => " ")

"""
    problemas(texto, seccion, etiquetas_capitulo) -> [String]

Lo que no vale de unas diapositivas (para pedir al modelo que lo corrija, y para avisar al autor en la bandeja).
"""
function problemas(texto, seccion, etiq)
    p = String[]
    lineas = split(texto, '\n')
    fuera = fuera_de_vallas(texto)
    any(l -> startswith(l, "## "), fuera) ||
        push!(p, instrucciones_modelo("proponer_diapositivas.sin_diapositivas", "no hay ninguna diapositiva (cada una empieza con «## Título»)"))
    any(l -> startswith(l, "# "), fuera) &&
        push!(p, instrucciones_modelo("proponer_diapositivas.sobra_titulo", "sobra el título «# …»: la portada ya la tiene la presentación"))
    texto_fuera = join(fuera, "\n")
    for m in eachmatch(Regex("\\[\\[>[ \\t]*([^#\\]\\s]*)#(" * ETIQ * ")[ \\t]*\\]\\]"), texto_fuera)
        if !isempty(m.captures[1])
            push!(p, rellenar(instrucciones_modelo("proponer_diapositivas.otro_capitulo",
                    "«{trozo}» trae de otro capítulo: trae solo de este, con «[[> #etiqueta]]»"); trozo = m.match))
        elseif !(m.captures[2] in etiq)
            push!(p, rellenar(instrucciones_modelo("proponer_diapositivas.etiqueta",
                    "la etiqueta #{etiqueta} no existe en el capítulo (usa solo las de la lista)"); etiqueta = m.captures[2]))
        end
    end
    for m in eachmatch(Regex("\\[\\[##?(" * ETIQ * ")\\]\\]"), texto_fuera)
        m.captures[1] in etiq || push!(p, rellenar(instrucciones_modelo("proponer_diapositivas.etiqueta",
                    "la etiqueta #{etiqueta} no existe en el capítulo (usa solo las de la lista)"); etiqueta = m.captures[1]))
    end
    for m in eachmatch(r"!\[[^\]]*\]\(([^)\s]+)", texto_fuera)
        occursin(m.captures[1], seccion) || push!(p, rellenar(instrucciones_modelo("proponer_diapositivas.imagen",
                    "la imagen {ruta} no está en la sección: no inventes imágenes"); ruta = m.captures[1]))
    end
    for m in eachmatch(r"[\[{;]\s*@([\w:.\-]+)", texto_fuera)
        occursin("@" * m.captures[1], seccion) || push!(p, rellenar(instrucciones_modelo("proponer_diapositivas.cita",
                    "la cita @{clave} no está en la sección: no inventes citas"); clave = m.captures[1]))
    end
    # (el código: cada bloque, tal cual en la sección —sin contar los espacios—)
    dentro, codigo = false, String[]
    for l in lineas
        if match(RE_VALLA, l) !== nothing
            if dentro
                c = compacto(join(codigo, "\n"))
                isempty(strip(c)) || occursin(strip(c), compacto(seccion)) ||
                    push!(p, instrucciones_modelo("proponer_diapositivas.codigo", "un bloque de código no está en la sección: no inventes código, cópialo tal cual"))
                empty!(codigo)
            end
            dentro = !dentro
        elseif dentro
            push!(codigo, l)
        end
    end
    return unique(p)
end

# ── El registro: herramientas/presentaciones/propuestas/<carpeta>.json ──
# {pagina, secciones: {clave: {titulo, huella, orden, texto, avisos, modelo, fecha[, estado, insertado]}}}
# (estado: «aceptada» o «quitada» mientras se puede deshacer en la bandeja; sin estado, pendiente)
ruta_registro(raiz, carpeta) = joinpath(raiz, PROPUESTAS, carpeta * ".json")
function leer_registro(raiz, carpeta)
    f = ruta_registro(raiz, carpeta)
    isfile(f) ? leer_json(f) : objeto("pagina" => "Temas/" * pagina_de(carpeta), "secciones" => Objeto())
end
function guardar_registro(raiz, carpeta, reg)
    f = ruta_registro(raiz, carpeta)
    mkpath(dirname(f))
    write(f * ".tmp", json_texto(reg; sangria = 1) * "\n")
    reemplazar_fichero(f * ".tmp", f)
end

function entrada_registro(u, texto, avisos, nombre_modelo)
    objeto("titulo" => u.titulo, "huella" => u.huella, "orden" => u.orden, "texto" => texto, "avisos" => avisos,
           "modelo" => nombre_modelo, "fecha" => Dates.format(now(), "yyyy-mm-dd HH:MM"))
end

"Pide al modelo las diapositivas de una unidad (con un reintento si hay problemas). Devuelve (texto, avisos)."
function proponer_unidad(modelo, raiz, carpeta, u, etiq)
    M = ClienteLLM
    mensajes = [M.sistema(INSTRUCCIONES), M.usuario(peticion(raiz, carpeta, u))]
    texto, avisos = "", String[]
    for intento in 1:2
        r = M.responder(modelo, mensajes; temperatura = 0.3)
        texto = limpiar_respuesta(r.texto)
        avisos = problemas(texto, u.texto, etiq)
        (isempty(avisos) || intento == 2) && break
        push!(mensajes, M.asistente(r.texto))
        push!(mensajes, M.usuario(rellenar(instrucciones_modelo("proponer_diapositivas.reintento",
              "Hay problemas: {problemas}. Repite las diapositivas COMPLETAS, corregidas, con el mismo formato."); problemas = join(avisos, "; "))))
    end
    return texto, avisos
end

# ── Sin modelo por la API: el cuaderno ──
const MARCA = "##### SECCIÓN "

function escribir_cuaderno(raiz, carpeta, fichero, hacer)
    io = IOBuffer()
    println(io, "# ", ta("Cuaderno de diapositivas: «{capitulo}»"; capitulo = titulo_capitulo(raiz, carpeta)), "\n")
    println(io, ta("Escribe las diapositivas de cada sección DEBAJO de su «RESPUESTA:». Después:"), "\n",
            "    proponer_diapositivas.jl --capitulo=$carpeta --respuestas=<", ta("este fichero"), "> --modelo=<", ta("quién responde"), ">\n")
    println(io, INSTRUCCIONES)
    for u in hacer
        println(io, "\n\n", MARCA, u.clave, " — «", u.titulo, "»\n")
        println(io, peticion(raiz, carpeta, u), "\nRESPUESTA:\n")
    end
    write(fichero, String(take!(io)))
    println(ta("Cuaderno con {n} secciones: {fichero}"; n = length(hacer), fichero = fichero))
end

"Las respuestas de un cuaderno: clave de la sección → lo escrito tras su «RESPUESTA:» (hasta la marca siguiente)."
function leer_cuaderno(fichero)
    texto = replace(read(fichero, String), "\r" => "")
    respuestas = Dict{String, String}()
    for trozo in split(texto, MARCA)[2:end]
        clave = strip(first(split(first(split(trozo, '\n')), " — ")))
        k = findlast("\nRESPUESTA:", trozo)
        respuestas[clave] = k === nothing ? "" : strip(trozo[last(k)+1:end])
    end
    return respuestas
end

# ── La orden ──
cuantas(u, texto) = (n = count(l -> startswith(l, "## "), split(texto, '\n'));
                     tna(n, "«{titulo}»: {n} diapositiva", "«{titulo}»: {n} diapositivas"; titulo = u.titulo, n = n))
function proponer(raiz, carpeta; seccion = nothing, desfasadas = false, forzar = false, limite = typemax(Int),
                  nombre_modelo = "", perfil = nothing, pedir = nothing, respuestas = nothing, io = stdout)
    reg = leer_registro(raiz, carpeta)
    secs = reg["secciones"]
    hacer = [u for u in unidades(raiz, carpeta)
             if (seccion === nothing || occursin(lowercase(seccion), lowercase(u.titulo))) &&
                (forzar || !haskey(secs, u.clave) || (desfasadas && secs[u.clave]["huella"] != u.huella))]
    hacer = first(hacer, limite)
    pedir === nothing || return escribir_cuaderno(raiz, carpeta, pedir, hacer)
    etiq = Set(first.(etiquetas(fuente_capitulo(raiz, carpeta))))
    titulo = titulo_capitulo(raiz, carpeta)
    if respuestas !== nothing
        r = leer_cuaderno(respuestas)
        for u in hacer
            texto = get(r, u.clave, "")
            isempty(texto) && (println(io, "  · ", ta("«{titulo}»: sin respuesta en el cuaderno"; titulo = u.titulo)); continue)
            texto = limpiar_respuesta(texto)
            avisos = problemas(texto, u.texto, etiq)
            isempty(avisos) || println(io, "  ! «$(u.titulo)»: $(join(avisos, "; "))")
            reg = leer_registro(raiz, carpeta)
            reg["secciones"][u.clave] = entrada_registro(u, texto, avisos, nombre_modelo)
            guardar_registro(raiz, carpeta, reg)
            println(io, "  ✓ ", cuantas(u, texto))
        end
        return println(io, ta("Hecho: las diapositivas propuestas esperan en «Revisar» del panel."))
    end
    println(io, ta("«{titulo}»: {n} secciones por proponer"; titulo = titulo, n = length(hacer))); flush(io)
    isempty(hacer) && return
    isempty(nombre_modelo) && (nombre_modelo = string(something(dato(configuracion_libro(raiz), "modelos", "generar", ""), "")))
    modelo = ClienteLLM.ModeloAPI(; perfil, modelo = isempty(nombre_modelo) ? nothing : nombre_modelo)
    nombre = modelo.modelo
    ESPERAS = (30, 120); fallos = 0
    for (n, u) in enumerate(hacer)
        t0 = time()
        hecho = nothing
        for intento in 0:length(ESPERAS)
            try
                hecho = proponer_unidad(modelo, raiz, carpeta, u, etiq)
                break
            catch err
                msg = first(sprint(showerror, err), 200)
                intento < length(ESPERAS) || (println(io, "  ✗ «$(u.titulo)»: $msg"); break)
                println(io, "  … ", ta("«{titulo}»: {error} → reintento en {s} s"; titulo = u.titulo, error = msg, s = ESPERAS[intento + 1])); flush(io)
                sleep(ESPERAS[intento + 1])
            end
        end
        if hecho === nothing
            (fallos += 1) >= 3 && (println(io, ta("3 secciones seguidas sin respuesta: me paro (al relanzarlo sigue donde lo dejó).")); break)
            continue
        end
        fallos = 0
        texto, avisos = hecho
        reg = leer_registro(raiz, carpeta)                 # (releído: la bandeja puede haber cambiado algo mientras)
        reg["secciones"][u.clave] = entrada_registro(u, texto, avisos, nombre)
        guardar_registro(raiz, carpeta, reg)
        println(io, "  ✓ ", cuantas(u, texto),
                isempty(avisos) ? "" : " · " * ta("avisos: {avisos}"; avisos = join(avisos, "; ")),
                " · $(round(Int, time() - t0)) s · [$n/$(length(hacer))]"); flush(io)
    end
    println(io, ta("Hecho: las diapositivas propuestas esperan en «Revisar» del panel."))
end

# ── La revisión (bandeja.jl) ──
"""
    pendientes(raiz) -> [(carpeta, clave, capitulo, titulo, texto, avisos, desfasada, modelo, ancla)]

Las diapositivas que esperan al autor (las de una sección que ha cambiado desde que se propusieron, marcadas).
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
                          avisos = get(e, "avisos", String[]), desfasada = get(actuales, k, e["huella"]) != e["huella"],
                          modelo = get(e, "modelo", ""), ancla = k == INTRO ? "" : k))
        end
    end
    return lista
end

function entrada(reg, clave)
    e = get(reg["secciones"], clave, nothing)
    e === nothing && error(ta("no hay diapositivas propuestas para esa sección"))
    return e
end

ruta_presentacion(raiz, carpeta) = joinpath(raiz, "Temas", carpeta, "presentacion.html")

"Una presentación nueva para el capítulo: su primera línea, con `presentacion = true`, y su título como portada."
function presentacion_nueva(raiz, carpeta)
    fuente = replace(fuente_capitulo(raiz, carpeta), "\r\n" => "\n")
    primera = first(split(fuente, '\n'))
    if !occursin("presentacion", primera)
        m = match(r"<script>([^<]*libroLive[^<]*)</script>", primera)
        primera = m !== nothing ? replace(primera, m.match => "<script>" * rstrip(m.captures[1]) * " presentacion = true;</script>"; count = 1) :
                  replace(primera, "<script src=" => "<script>presentacion = true;</script><script src="; count = 1)
    end
    return primera * "\n# " * titulo_capitulo(raiz, carpeta) * "\n"
end

"Acepta las diapositivas de una sección (con `texto`, si el autor las ha retocado): van a la presentación del capítulo."
function aceptar!(raiz, carpeta, clave, texto = nothing)
    reg = leer_registro(raiz, carpeta)
    e = entrada(reg, clave)
    cuerpo = rstrip(replace(string(something(texto, e["texto"])), "\r\n" => "\n"))
    isempty(cuerpo) && error(ta("no hay diapositivas que añadir"))
    f = ruta_presentacion(raiz, carpeta)
    if isfile(f)
        actual, fin = leer_texto(f)
    else                                               # (la primera vez, la presentación nueva, con el fin de línea del capítulo)
        actual = presentacion_nueva(raiz, carpeta)
        fin = occursin("\r\n", fuente_capitulo(raiz, carpeta)) ? "\r\n" : "\n"
    end
    bloque = "\n" * MARCA_INSERTADO * clave * " -->\n\n" * cuerpo * "\n"
    # (en el orden de las secciones: antes de las diapositivas ya aceptadas de una sección posterior)
    orden = get(e, "orden", 0)
    sitio = nothing
    for m in eachmatch(Regex("\\n" * MARCA_INSERTADO * "(\\S+) -->"), actual)
        otra = get(reg["secciones"], m.captures[1], nothing)
        if otra !== nothing && get(otra, "orden", 0) > orden
            sitio = m.offset
            break
        end
    end
    nuevo = sitio === nothing ? rstrip(actual, '\n') * "\n" * bloque : actual[1:prevind(actual, sitio)] * bloque * actual[sitio:end]
    escribir_texto(f * ".tmp", nuevo; fin)
    reemplazar_fichero(f * ".tmp", f)
    e["estado"] = "aceptada"
    e["insertado"] = bloque
    guardar_registro(raiz, carpeta, reg)
    return Dict("ok" => true, "presentacion" => "Temas/" * carpeta * "/presentacion.html")
end

"Quita unas diapositivas propuestas (no valen)."
function quitar!(raiz, carpeta, clave)
    reg = leer_registro(raiz, carpeta)
    entrada(reg, clave)["estado"] = "quitada"
    guardar_registro(raiz, carpeta, reg)
    return Dict("ok" => true)
end

"Deshace lo último que se hizo con unas diapositivas en la bandeja (si se aceptaron, las saca de la presentación)."
function deshacer!(raiz, carpeta, clave)
    reg = leer_registro(raiz, carpeta)
    e = entrada(reg, clave)
    if get(e, "estado", "") == "aceptada"
        f = ruta_presentacion(raiz, carpeta)
        actual, fin = leer_texto(f)
        occursin(e["insertado"], actual) ||
            error(ta("Las diapositivas ya han cambiado en la presentación: quítalas allí a mano ({fichero})."; fichero = "Temas/$carpeta/presentacion.html"))
        nuevo = replace(actual, e["insertado"] => ""; count = 1)
        if strip(nuevo) == strip(presentacion_nueva(raiz, carpeta))   # (solo queda lo que se puso al crearla: fuera)
            rm(f)
        else
            escribir_texto(f * ".tmp", nuevo; fin)
            reemplazar_fichero(f * ".tmp", f)
        end
    end
    delete!(e, "estado"); delete!(e, "insertado")
    guardar_registro(raiz, carpeta, reg)
    return Dict("ok" => true)
end

function main(args)
    opcion(n) = (i = findfirst(a -> startswith(a, "--$n="), args); i === nothing ? nothing : String(split(args[i], '='; limit = 2)[2]))
    cap = opcion("capitulo")
    cap === nothing && (println(stderr, ta("Falta --capitulo=<carpeta del capítulo o su id en el mapa>")); return 2)
    carpeta = carpeta_capitulo(RAIZ_SISTEMA, cap)
    limite = something(tryparse(Int, something(opcion("limite"), "")), typemax(Int))
    proponer(RAIZ_SISTEMA, carpeta; seccion = opcion("seccion"), desfasadas = "--desfasadas" in args, forzar = "--forzar" in args,
             limite, nombre_modelo = something(opcion("modelo"), ""), perfil = opcion("perfil"),
             pedir = opcion("pedir"), respuestas = opcion("respuestas"))
    return 0
end

end # module

abspath(PROGRAM_FILE) == (@__FILE__) && exit(ProponerDiapositivas.main(ARGS))
