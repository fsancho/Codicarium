#=
revision_critica.jl — un MODELO DE LENGUAJE hace la REVISIÓN CRÍTICA de un capítulo, sección a sección, como un buen
colega antes de publicarlo: no reescribe nada, SEÑALA lo que conviene arreglar. Cada observación (con su LENTE, el trozo
LITERAL del texto donde está, el problema y una sugerencia) espera en la bandeja de «Revisar» del panel, donde el autor
la arregla en el texto (con «Escribir») y la marca como atendida, o la descarta. Las lentes:

  - lector      un lector que empieza: un término sin explicar, un salto en el razonamiento, una frase ambigua;
  - adelante    usa como sabido algo que el códice explica MÁS ADELANTE (con los conceptos del mapa: Mapa/conceptos.json);
  - error       una afirmación falsa, una fórmula o un cálculo mal, una definición incompleta;
  - coherencia  la notación o los nombres cambian, o no casan con los conceptos del códice;
  - resultados  lo que el texto dice de un bloque no coincide con su resultado guardado (index.salidas.js);
  - cita        una afirmación que necesita una fuente y no la tiene (nunca propone una referencia concreta).

    julia --project=Julia/Servidor herramientas/revision/revision_critica.jl --capitulo=<carpeta o id>
          [--seccion=<parte del título>] [--desfasadas] [--forzar] [--limite=N] [--modelo=…] [--perfil=…]
          [--pedir=<fichero>] [--respuestas=<fichero> --modelo=<quién responde>]

Por omisión, las secciones que aún no se han revisado; --desfasadas, también las que han cambiado desde su revisión
(sus observaciones se sustituyen por las nuevas); --forzar, todas. Cada observación se comprueba sola: su trozo del texto
tiene que estar, tal cual, en la sección (si no, se descarta: un modelo no puede señalar lo que no está). En la bandeja,
una observación cuyo trozo ya no está en la sección se marca: quizá ya está atendida. A prueba de cortes: cada sección
se guarda al terminar. Las observaciones, en herramientas/revision/observaciones/<carpeta>.json.

SIN MODELO POR LA API (--pedir y --respuestas): un cuaderno con las peticiones, que responde una persona o un modelo en
conversación (en los códices del autor del sistema, Claude en su sesión), como en proponer_conceptos.jl.

Desde el panel (bandeja.jl): `pendientes(raiz)`, `marcar!(raiz, carpeta, clave, id, estado)` y `nombre_lente(l)`.
=#
isdefined(Main, :Comun) || Base.include(Main, joinpath(@__DIR__, "..", "comun", "Comun.jl"))
isdefined(Main, :SeccionesCapitulo) || Base.include(Main, joinpath(@__DIR__, "..", "comun", "secciones_capitulo.jl"))

module RevisionCritica

using Main.Comun
using Main.SeccionesCapitulo
using Dates

# (el cliente de modelos del sistema, en su propio módulo: sus nombres no se mezclan con los de Comun)
module ClienteLLM
include(joinpath(@__DIR__, "..", "..", "Julia", "Servidor", "llm", "LLM.jl"))
end

const OBSERVACIONES = joinpath("herramientas", "revision", "observaciones")
const MAX_FUENTE = 16000                 # caracteres del texto de la sección que se le pasan
const MAX_CONCEPTOS = 150                # conceptos de cada lista
const MAX_BLOQUE = 1200                  # caracteres del código y del resultado de cada bloque
const MAX_OBSERVACIONES = 6
const LENTES = ("lector", "adelante", "error", "coherencia", "resultados", "cita")

"El nombre de una lente, para el autor."
nombre_lente(l) = l == "lector" ? ta("Un lector que empieza") : l == "adelante" ? ta("Dependencia hacia delante") :
                  l == "error" ? ta("Error o imprecisión") : l == "coherencia" ? ta("Coherencia y notación") :
                  l == "resultados" ? ta("El texto y los resultados") : l == "cita" ? ta("Falta una fuente") : string(l)

# ── Las instrucciones al modelo (en el idioma del códice: herramientas/idiomas/modelos_<código>.toml) ──
const INSTRUCCIONES = instrucciones_modelo("revision_critica", raw"""
Eres un REVISOR exigente y útil de un libro universitario (un «códice»). Lees UNA sección y señalas lo que conviene
arreglar antes de publicarla, como lo haría un buen colega. No la reescribes: señalas problemas concretos.

Mírala con estas lentes (la palabra entre paréntesis es la que va en "lente"):
- (lector) Un lector que empieza: un término que se usa sin explicar, un salto en el razonamiento, una frase ambigua,
  un ejemplo que falta donde hace falta.
- (adelante) Una dependencia hacia delante: la sección usa como sabida una idea que el libro explica MÁS ADELANTE (te
  doy la lista). Un anticipo explícito («lo veremos en…») no es un problema.
- (error) Un error o una imprecisión: una afirmación falsa, una fórmula o un cálculo mal, una definición incompleta.
- (coherencia) La notación o los nombres cambian dentro de la sección o no casan con los conceptos que el libro ya ha
  explicado (te doy sus nombres), o el texto dice que el código hace algo que no hace.
- (resultados) Lo que el texto dice del resultado de un bloque no coincide con su resultado guardado (te los doy).
- (cita) Una afirmación que necesita una fuente (un dato, un hecho histórico, un resultado que no se demuestra) y no la
  tiene. NUNCA propongas una referencia concreta: solo di que falta.

Responde SOLO con un objeto JSON, sin nada antes ni después:
{"observaciones": [{"lente": "…", "cita": "…", "problema": "…", "sugerencia": "…"}]}

- "cita": un trozo LITERAL y breve de la sección (de 3 a 25 palabras), copiado tal cual, donde está el problema. Se
  comprobará que está en el texto: si no está, la observación se descarta.
- "problema": qué pasa, concreto, en una o dos frases.
- "sugerencia": cómo arreglarlo, en una o dos frases (puede ser el texto corregido).
- De 0 a 6 observaciones, las más importantes primero. Si la sección está bien: {"observaciones": []}. Mejor ninguna
  que una de relleno. Nada de gustos ni de estilo, ni del formato del libro (los bloques «!!!», las vallas «~~~~»,
  «[[#etiqueta]]», «^[nota]», «{avanzado}» son del sistema y están bien).
- En el idioma del texto.
""")

const ROTULOS = instrucciones_modelo("revision_critica.rotulos", raw"""
LIBRO: «{libro}». CAPÍTULO: «{capitulo}». SECCIÓN: «{seccion}».

CONCEPTOS QUE EL LIBRO EXPLICA MÁS ADELANTE (para la lente «adelante»):
{despues}

CONCEPTOS QUE EL LIBRO YA HA EXPLICADO (para la lente «coherencia»):
{antes}

RESULTADOS GUARDADOS DE LOS BLOQUES DE LA SECCIÓN (para la lente «resultados»):
{resultados}

TEXTO DE LA SECCIÓN:
<<<
{texto}
>>>
""")

ninguno() = instrucciones_modelo("revision_critica.ninguno", "(ninguno)")

# ── Lo que el modelo recibe además del texto ──
"Los conceptos del mapa antes (o en) y después de la unidad: dos listas de líneas «- nombre (alias…) — «capítulo»»."
function conceptos_alrededor(raiz, carpeta, u)
    f = joinpath(raiz, "Mapa", "conceptos.json")
    isfile(f) || return String[], String[]
    datos = leer_json(f)
    orden = Dict(x["id"] => get(x, "orden", 0) for x in get(datos, "unidades", []))
    titulo = Dict(x["id"] => get(x, "titulo", x["id"]) for x in get(datos, "unidades", []))
    i = findfirst(x -> x["pagina"] == pagina_de(carpeta), get(datos, "unidades", []))
    i === nothing && return String[], String[]
    esta = datos["unidades"][i]["id"]
    # (dentro del capítulo, por la posición de su sección en Mapa/secciones.json: la unidad va de su encabezado al siguiente «##»)
    secs = get(leer_json(joinpath(raiz, "Mapa", "secciones.json")), pagina_de(carpeta), [])
    posicion = Dict(string(something(get(s, "ancla", ""), "")) => k for (k, s) in enumerate(secs))
    fin_unidad = something(findnext(s -> parse(Int, string(get(s, "nivel", "2"))) <= 2, secs, u.indice + 1), length(secs) + 1) - 1
    antes, despues = String[], String[]
    for c in get(datos, "conceptos", [])
        d = get(c, "definido_en", nothing)
        d isa AbstractDict || continue
        un = get(d, "unidad", get(c, "unidad", ""))
        alias = [a for a in get(c, "alias", []) if a isa AbstractString]
        linea = "- " * c["nombre"] * (isempty(alias) ? "" : " (" * join(alias, ", ") * ")") * " — «" * titulo_sin_nivel(get(titulo, un, un)) * "»"
        if un == esta
            k = get(posicion, string(something(get(d, "ancla", ""), "")), nothing)
            k === nothing && continue
            k > fin_unidad ? push!(despues, linea) : push!(antes, linea)
        else
            get(orden, un, 0) > get(orden, esta, 0) ? push!(despues, linea) : push!(antes, linea)
        end
    end
    return last(antes, MAX_CONCEPTOS), first(despues, MAX_CONCEPTOS)
end

recorta(s, n) = (s = string(s); length(s) > n ? first(s, n) * " […]" : s)

"Los bloques de la unidad con su resultado guardado (index.salidas.js), si su código es el de ahora."
function resultados_unidad(raiz, carpeta, u)
    f = joinpath(raiz, "Temas", carpeta, "index.salidas.js")
    isfile(f) || return ninguno()
    t = read(f, String)
    i, j = findfirst("= ", t), findlast(';', t)
    (i === nothing || j === nothing) && return ninguno()
    guardados = get(Comun.JSON.parse(t[last(i)+1:j-1]), "bloques", [])
    lineas = split(replace(fuente_capitulo(raiz, carpeta), "\r\n" => "\n"), '\n')
    r = lineas_unidad(lineas, u)
    r === nothing && return ninguno()
    trozos = String[]
    for (k, b) in enumerate(bloques_de_pagina(join(lineas, "\n")))
        first(r) < b.linea <= last(r) && k <= length(guardados) || continue
        g = guardados[k]
        (get(g, "codigo", nothing) == b.codigo && get(g, "resultado", nothing) isa AbstractDict) || continue
        res = g["resultado"]
        salida = strip(string(something(get(res, "salida", ""), "")) * "\n" * string(something(get(res, "valor", ""), "")))
        consola = get(res, "consola", nothing)
        consola isa AbstractVector && (salida = join([string(something(get(e, "valor", ""), "")) for e in consola], "\n"))
        nfig = length(something(get(res, "figuras", []), []))
        err = get(res, "error", nothing)
        push!(trozos, "[$(b.lenguaje) · $(b.linea)]\n" * recorta(b.codigo, MAX_BLOQUE) * "\n→ " * recorta(salida, MAX_BLOQUE) *
                      (nfig > 0 ? " [$nfig figura(s)]" : "") * (err === nothing ? "" : "\n→ error: " * recorta(err, 300)))
    end
    return isempty(trozos) ? ninguno() : join(trozos, "\n\n")
end

function peticion(raiz, carpeta, u)
    antes, despues = conceptos_alrededor(raiz, carpeta, u)
    texto = length(u.texto) > MAX_FUENTE ? first(u.texto, MAX_FUENTE) * "\n[…]" : u.texto
    rellenar(ROTULOS; libro = titulo_libro(raiz), capitulo = titulo_capitulo(raiz, carpeta), seccion = u.titulo,
             despues = isempty(despues) ? ninguno() : join(despues, "\n"), antes = isempty(antes) ? ninguno() : join(antes, "\n"),
             resultados = resultados_unidad(raiz, carpeta, u), texto = texto)
end

# ── Leer y comprobar la respuesta ──
"El texto normalizado para buscar una cita: sin marcas de énfasis ni de código, los espacios juntos, en minúsculas."
normal(s) = lowercase(strip(replace(replace(string(s), r"[*`]" => ""), r"\s+" => " ")))
esta_en(cita, texto) = (c = normal(strip(string(cita), [' ', '«', '»', '"', '“', '”', '…', '.'])); !isempty(c) && occursin(c, normal(texto)))

"""
    observaciones(texto_respuesta, seccion) -> (lista, descartadas) o nothing si no es un JSON con «observaciones»

Las observaciones válidas (con su cita en la sección) y cuántas se han descartado.
"""
function observaciones(respuesta, seccion)
    obj = ClienteLLM.buscar_json(string(respuesta))
    (obj isa AbstractDict && get(obj, "observaciones", nothing) isa AbstractVector) || return nothing
    lista, descartadas = Any[], 0
    for o in obj["observaciones"]
        ok = o isa AbstractDict && all(k -> get(o, k, nothing) isa AbstractString, ("cita", "problema")) &&
             !isempty(strip(o["problema"])) && esta_en(o["cita"], seccion)
        ok || (descartadas += 1; continue)
        lente = lowercase(strip(string(get(o, "lente", ""))))
        push!(lista, objeto("id" => string(length(lista) + 1), "lente" => lente in LENTES ? lente : "lector",
                            "cita" => strip(o["cita"]), "problema" => strip(o["problema"]),
                            "sugerencia" => strip(string(something(get(o, "sugerencia", ""), "")))))
        length(lista) >= MAX_OBSERVACIONES && break
    end
    return lista, descartadas
end

# ── El registro: herramientas/revision/observaciones/<carpeta>.json ──
# {pagina, secciones: {clave: {titulo, huella, orden, modelo, fecha, descartadas, observaciones: [{id, lente, cita,
#  problema, sugerencia[, estado]}]}}}   (estado: «atendida» o «descartada»; sin estado, pendiente)
leer(raiz, carpeta) = leer_registro(raiz, OBSERVACIONES, carpeta)
guardar(raiz, carpeta, reg) = guardar_registro(raiz, OBSERVACIONES, carpeta, reg)

function apuntar(raiz, carpeta, u, lista, descartadas, nombre)
    reg = leer(raiz, carpeta)                               # (releído: la bandeja puede haber cambiado algo mientras)
    reg["secciones"][u.clave] = objeto("titulo" => u.titulo, "huella" => u.huella, "orden" => u.orden, "modelo" => nombre,
                                       "fecha" => Dates.format(now(), "yyyy-mm-dd HH:MM"), "descartadas" => descartadas,
                                       "observaciones" => lista)
    guardar(raiz, carpeta, reg)
end

decir(io, u, lista, descartadas) = println(io, "  ✓ ",
    tna(length(lista), "«{titulo}»: {n} observación", "«{titulo}»: {n} observaciones"; titulo = u.titulo, n = length(lista)),
    descartadas == 0 ? "" : " · " * tna(descartadas, "{n} descartada (su cita no está en el texto)", "{n} descartadas (su cita no está en el texto)"; n = descartadas))

# ── Sin modelo por la API: el cuaderno ──
function escribir_cuaderno(raiz, carpeta, fichero, hacer)
    io = IOBuffer()
    println(io, "# ", ta("Cuaderno de revisión crítica: «{capitulo}»"; capitulo = titulo_capitulo(raiz, carpeta)), "\n")
    println(io, ta("Escribe el JSON de cada sección DEBAJO de su «RESPUESTA:». Después:"), "\n",
            "    revision_critica.jl --capitulo=$carpeta --respuestas=<", ta("este fichero"), "> --modelo=<", ta("quién responde"), ">\n")
    println(io, INSTRUCCIONES)
    for u in hacer
        println(io, "\n\n", MARCA_CUADERNO, u.clave, " — «", u.titulo, "»\n")
        println(io, peticion(raiz, carpeta, u), "\nRESPUESTA:\n")
    end
    write(fichero, String(take!(io)))
    println(ta("Cuaderno con {n} secciones: {fichero}"; n = length(hacer), fichero = fichero))
end

# ── La orden ──
function revisar(raiz, carpeta; seccion = nothing, desfasadas = false, forzar = false, limite = typemax(Int),
                 nombre_modelo = "", perfil = nothing, pedir = nothing, respuestas = nothing, io = stdout)
    secs = leer(raiz, carpeta)["secciones"]
    hacer = [u for u in unidades(raiz, carpeta; min_palabras = 30)
             if (seccion === nothing || occursin(lowercase(seccion), lowercase(u.titulo))) &&
                (forzar || !haskey(secs, u.clave) || (desfasadas && secs[u.clave]["huella"] != u.huella))]
    hacer = first(hacer, limite)
    pedir === nothing || return escribir_cuaderno(raiz, carpeta, pedir, hacer)
    if respuestas !== nothing
        r = leer_cuaderno(respuestas)
        for u in hacer
            texto = get(r, u.clave, "")
            isempty(texto) && (println(io, "  · ", ta("«{titulo}»: sin respuesta en el cuaderno"; titulo = u.titulo)); continue)
            v = observaciones(texto, u.texto)
            v === nothing && (println(io, "  ✗ ", ta("«{titulo}»: la respuesta no es un JSON con «observaciones»"; titulo = u.titulo)); continue)
            apuntar(raiz, carpeta, u, v..., nombre_modelo)
            decir(io, u, v...)
        end
        return println(io, ta("Hecho: las observaciones esperan en «Revisar» del panel."))
    end
    println(io, ta("«{titulo}»: {n} secciones por revisar"; titulo = titulo_capitulo(raiz, carpeta), n = length(hacer))); flush(io)
    isempty(hacer) && return
    isempty(nombre_modelo) && (nombre_modelo = string(something(dato(configuracion_libro(raiz), "modelos", "generar", ""), "")))
    modelo = ClienteLLM.ModeloAPI(; perfil, modelo = isempty(nombre_modelo) ? nothing : nombre_modelo)
    nombre = modelo.modelo
    M = ClienteLLM
    ESPERAS = (30, 120); fallos = 0
    for (n, u) in enumerate(hacer)
        t0 = time()
        mensajes = [M.sistema(INSTRUCCIONES), M.usuario(peticion(raiz, carpeta, u))]
        hecho = nothing
        for intento in 0:length(ESPERAS)
            try
                r = M.responder(modelo, mensajes; temperatura = 0.2, formato_json = true)
                hecho = observaciones(r.texto, u.texto)
                if hecho === nothing                        # (una vez, que repita la respuesta como JSON)
                    push!(mensajes, M.asistente(r.texto))
                    push!(mensajes, M.usuario(instrucciones_modelo("revision_critica.reintento",
                          "Tu respuesta no es válida: tiene que ser SOLO el objeto JSON {\"observaciones\": […]}. Repítela.")))
                    hecho = observaciones(M.responder(modelo, mensajes; temperatura = 0.2, formato_json = true).texto, u.texto)
                    hecho === nothing && println(io, "  ✗ ", ta("«{titulo}»: la respuesta no es un JSON con «observaciones»"; titulo = u.titulo))
                end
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
        apuntar(raiz, carpeta, u, hecho..., nombre)
        decir(io, u, hecho...)
        println(io, "    $(round(Int, time() - t0)) s · [$n/$(length(hacer))]"); flush(io)
    end
    println(io, ta("Hecho: las observaciones esperan en «Revisar» del panel."))
end

# ── La revisión (bandeja.jl) ──
"""
    pendientes(raiz) -> [(carpeta, clave, id, capitulo, titulo, lente, cita, problema, sugerencia, desfasada, sigue, modelo, ancla)]

Las observaciones que esperan al autor; `desfasada`, si su sección ha cambiado desde la revisión, y `sigue`, si su cita
sigue en el texto de la sección (si no, quizá ya está atendida).
"""
function pendientes(raiz = RAIZ_SISTEMA)
    dir = joinpath(raiz, OBSERVACIONES)
    isdir(dir) || return Any[]
    lista = Any[]
    for f in sort(readdir(dir))
        endswith(f, ".json") || continue
        carpeta = f[1:end-5]
        reg = leer_json(joinpath(dir, f))
        any(e -> any(o -> !haskey(o, "estado"), e["observaciones"]), values(reg["secciones"])) || continue
        actuales = Dict(u.clave => u for u in (try unidades(raiz, carpeta; min_palabras = 0) catch; [] end))
        cap = try titulo_capitulo(raiz, carpeta) catch; carpeta end
        for (k, e) in sort(collect(reg["secciones"]); by = x -> get(x[2], "orden", 0))
            u = get(actuales, k, nothing)
            for o in e["observaciones"]
                haskey(o, "estado") && continue
                push!(lista, (carpeta = carpeta, clave = k, id = o["id"], capitulo = cap, titulo = e["titulo"], lente = o["lente"],
                              cita = o["cita"], problema = o["problema"], sugerencia = get(o, "sugerencia", ""),
                              desfasada = u === nothing || u.huella != e["huella"], sigue = u !== nothing && esta_en(o["cita"], u.texto),
                              modelo = get(e, "modelo", ""), ancla = k == INTRO ? "" : k))
            end
        end
    end
    return lista
end

"Marca una observación como «atendida» o «descartada» (con `nothing`, la devuelve a la bandeja: deshacer)."
function marcar!(raiz, carpeta, clave, id, estado)
    reg = leer(raiz, carpeta)
    e = get(reg["secciones"], clave, nothing)
    e === nothing && error(ta("no hay observaciones de esa sección"))
    i = findfirst(o -> o["id"] == id, e["observaciones"])
    i === nothing && error(ta("no encuentro esa observación"))
    estado === nothing ? delete!(e["observaciones"][i], "estado") : (e["observaciones"][i]["estado"] = estado)
    guardar(raiz, carpeta, reg)
    return Dict("ok" => true)
end

function main(args)
    opcion(n) = (i = findfirst(a -> startswith(a, "--$n="), args); i === nothing ? nothing : String(split(args[i], '='; limit = 2)[2]))
    cap = opcion("capitulo")
    cap === nothing && (println(stderr, ta("Falta --capitulo=<carpeta del capítulo o su id en el mapa>")); return 2)
    carpeta = carpeta_capitulo(RAIZ_SISTEMA, cap)
    limite = something(tryparse(Int, something(opcion("limite"), "")), typemax(Int))
    revisar(RAIZ_SISTEMA, carpeta; seccion = opcion("seccion"), desfasadas = "--desfasadas" in args, forzar = "--forzar" in args,
            limite, nombre_modelo = something(opcion("modelo"), ""), perfil = opcion("perfil"),
            pedir = opcion("pedir"), respuestas = opcion("respuestas"))
    return 0
end

end # module

abspath(PROGRAM_FILE) == (@__FILE__) && exit(RevisionCritica.main(ARGS))
