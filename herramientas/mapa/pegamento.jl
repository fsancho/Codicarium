#=
pegamento.jl — el «pegamento» de los cursos montados a partir de itinerarios (fase F2 de PLAN_ITINERARIOS.md):
la introducción, las transiciones entre secciones y el cierre, redactados por un LLM a partir de DATOS
estructurados del mapa (nunca del texto libre), y guardados para que Mapa/curso.html los intercale.

    julia --project=. herramientas/mapa/pegamento.jl "o=mdp.q_learning,reduccion.tsne" ["o=…" …]
    julia --project=. herramientas/mapa/pegamento.jl --pruebas           # los itinerarios de prueba (§7)
    julia --project=. herramientas/mapa/pegamento.jl --catalogo          # los del catálogo (Mapa/itinerarios.json) sin pegamento
                                                                         # (--forzar: rehacerlos todos)
    opciones: --perfil=nombre (perfil de llm.toml)  --elegir (marca esta versión como la que se muestra)
              --ronda=r2 (se añade al nombre del modelo: conserva las versiones de rondas anteriores)
              --modelo=nombre (por defecto, el de libro.toml [modelos] pegamento: gpt-oss:120b desde el 26-11-2026; gemma4:31b, el mejor en la evaluación, ya no está en LLAMUS)
              --solo-entrada (no llama al modelo: solo escribe la entrada en la carpeta de evaluación)

Para cada itinerario:
  1. node herramientas/mapa/plan_curso.mjs calcula el plan del curso (el MISMO código que la página) y la
     entrada del LLM: objetivos, capítulos y, por sección, sus conceptos con su descripción, lo que se
     recuerda antes y los «por qué» de los requisitos que la unen con lo ya visto;
  2. se le pide al modelo (LLM.jl, con la configuración de llm.toml) un JSON con «introduccion»,
     «transicion_2» … «transicion_n» y «cierre» (pedir_json lo valida y le pide que corrija);
  3. se comprueba la longitud de cada texto (avisos) y se guarda en Mapa/pegamentos.json (+ .js), con una
     versión por modelo: { clave: { elegido, versiones: { modelo: { fecha, introduccion, transiciones, cierre } } } },
     y en herramientas/mapa/evaluacion_pegamento/<itinerario>/ (entrada.json y <modelo>.json) para comparar.
=#
include(joinpath(@__DIR__, "..", "..", "Julia", "Servidor", "llm", "LLM.jl"))   # (el cliente de modelos del sistema)
using JSON, Dates
@isdefined(reemplazar_fichero) || include(joinpath(@__DIR__, "..", "comun", "reemplazar.jl"))

const RAIZ = normpath(joinpath(@__DIR__, "..", ".."))
# El modelo por defecto (decidido el 19-11-2026 tras la evaluación: evaluacion_pegamento/EVALUACION.md). Es un modelo
# de LLAMUS: con otro servidor (otro perfil de llm.toml), indica el suyo con --modelo=…
include(joinpath(@__DIR__, "..", "..", "Julia", "Servidor", "src", "configuracion.jl"))
# (las instrucciones al modelo, en el idioma del códice: herramientas/idiomas/modelos_<código>.toml)
@isdefined(instrucciones_modelo) || include(joinpath(@__DIR__, "..", "comun", "instrucciones_modelo.jl"))
# (lo que se dice al AUTOR, en su idioma: ta y tna de Julia/Servidor/src/idioma.jl, que ya ha cargado instrucciones_modelo.jl)
using .Idioma: ta, tna
Idioma.cargar_autor!(RAIZ)
const MODELO_POR_DEFECTO = dato(configuracion_libro(normpath(joinpath(@__DIR__, "..", ".."))), "modelos", "pegamento", "gpt-oss:120b")   # (libro.toml)
const PEGAMENTOS = joinpath(RAIZ, "Mapa", "pegamentos.json")
const EVALUACION = joinpath(@__DIR__, "evaluacion_pegamento")

# Los itinerarios de prueba (§7 del plan): muy distintos entre sí, y con varias secciones para las transiciones
const PRUEBAS = [
    "o=generativas.vae",                              # solo redes neuronales
    "o=logica.dpll,planificacion.h_add",              # de la lógica a la planificación
    "o=busqueda.a_estrella,mdp.q_learning",           # de la búsqueda al aprendizaje por refuerzo
    "o=reduccion.tsne",                               # lo mínimo para entender t-SNE
    "o=mdp.q_learning,reduccion.tsne",                # dos partes del libro a la vez
]

# Longitudes (en palabras) que se piden y se comprueban
const LONGITUD = Dict("introduccion" => (70, 150), "transicion" => (30, 90), "cierre" => (50, 130))

# Ronda 3 (19-11-2026): un EJEMPLO DE ESTILO, escrito por Claude para un itinerario que NO está entre los de
# prueba (redes bayesianas + DBSCAN: una relación directa y un cambio de tramo), para no medir una copia.
const EJEMPLO_ESTILO = instrucciones_modelo("pegamento.ejemplo_estilo", raw"""

EJEMPLO DE ESTILO (de OTRO itinerario: imita el tono y la manera de enlazar, pero no copies sus frases).
Itinerario de ejemplo: objetivos «Red bayesiana» y «DBSCAN»; secciones: 1. Independencia, 2. Redes bayesianas
(relación directa con la 1: la red es compacta porque aprovecha las independencias condicionales), 3. DBSCAN
(NINGUNA: empieza otra parte, independiente). Respuesta:
{"introduccion": "Este recorrido tiene dos destinos que no dependen uno del otro: las redes bayesianas, del capítulo de Razonamiento Probabilístico, y DBSCAN, del de Clusterización. Por eso lo haremos en dos partes. En la primera veremos qué significa que dos variables sean condicionalmente independientes, la idea que hace compactas a las redes bayesianas, y después la propia red, con sus tablas de probabilidad condicional. En la segunda cambiaremos de tema por completo para estudiar un algoritmo de clustering basado en densidad, que no necesita fijar de antemano el número de grupos.",
 "transicion_2": "La independencia condicional es la pieza que faltaba: una red bayesiana es compacta precisamente porque aprovecha las independencias condicionales entre causas y efectos. Gracias a ellas, cada nodo solo necesita una tabla con la distribución de su variable para cada combinación de valores de sus padres, en lugar de toda la distribución conjunta.",
 "transicion_3": "Aquí termina la parte dedicada al razonamiento probabilístico. Lo que sigue no se apoya en ella: pasamos al agrupamiento de datos, y en concreto a DBSCAN, que conviene leer como alternativa a K-medias. A diferencia de este, agrupa por densidad, no necesita saber cuántos grupos hay y puede dejar fuera, como ruido, los puntos aislados.",
 "cierre": "Hemos recorrido dos caminos separados. En el primero, la independencia condicional nos ha llevado a las redes bayesianas: un grafo de influencias directas con una tabla de probabilidad condicional en cada nodo, que representa la distribución conjunta de forma compacta. En el segundo, DBSCAN nos ha mostrado otra manera de agrupar datos: a partir de un entorno de radio ε y una densidad mínima, construye grupos de forma arbitraria y deja fuera los puntos poco densos."}
""")

# Instrucciones. Ronda 2 (19-11-2026), tras la evaluación de la ronda 1 (evaluacion_pegamento/EVALUACION.md):
# tramos independientes (no inventar relaciones), precisión, y estilo sin plantillas ni cursivas sueltas.
# El libro, para presentárselo al modelo («de un libro de texto universitario («Título»)…»; libro.toml)
const DEL_LIBRO = let t = dato(configuracion_libro(RAIZ), "libro", "titulo", ""); isempty(t) ? "" : " («$t»)" end
const INSTRUCCIONES = replace(instrucciones_modelo("pegamento", raw"""
Eres el editor de un libro de texto universitario{libro}, escrito en español. A partir de un
ITINERARIO (unos conceptos objetivo y las secciones del libro que llevan hasta ellos, en orden de estudio) se monta
un curso con las secciones originales del libro. Tu tarea es escribir SOLO los textos de enlace:

- «introduccion» (entre 70 y 150 palabras): a dónde lleva el itinerario (los objetivos), cómo se organiza el
  recorrido y de qué capítulos salen sus secciones («capitulos_de_las_secciones»). Sin enumerar todas las secciones.
  Si «tramos» dice que hay varios tramos independientes, dilo con claridad: los objetivos no dependen unos de otros.
- «transicion_k» (entre 30 y 90 palabras cada una), una por cada sección k a partir de la 2, para colocar ANTES de
  la sección k: qué se acaba de ver en la sección k-1 y qué viene ahora. Usa «relacion_con_la_anterior»:
  · si es «directa», explica por qué lo anterior hace falta, apoyándote en los «por_que» de «viene_de»;
  · si es «cercana» o «indirecta», di qué se retoma, sin exagerar la relación;
  · si es «NINGUNA», di explícitamente que se cierra un tramo y empieza otro independiente; NO inventes ninguna
    relación ni ninguna utilidad de lo anterior para lo siguiente.
- «cierre» (entre 50 y 130 palabras): recapitula el recorrido. Si hay varios tramos, recapitula cada uno por separado
  y no los presentes como partes de un mismo argumento.

Reglas obligatorias:
- Menciona SOLO conceptos, secciones y capítulos que aparezcan en los datos. No introduzcas conceptos nuevos.
- No atribuyas a un concepto nada que no digan su descripción o un «por_que». No des definiciones, fórmulas ni
  explicaciones técnicas nuevas: eso lo hacen las secciones del libro.
- Los capítulos de «capitulos_de_repaso» solo aportan conceptos que se recuerdan en resumen: no digas que el
  recorrido pasa por ellos.
- Estilo: claro y sobrio, en primera persona del plural («veremos», «hemos visto»). Sin adornos ni valoraciones
  («fundamental», «avanzadas», «completa», «potente»...), sin listas, sin títulos, sin markdown.
- No empieces con fórmulas hechas como «En este itinerario», «Buscamos», «Tras haber analizado» o «Una vez
  comprendido»; varía el arranque de cada texto.
- Sin LaTeX ni signos de dólar: escribe los símbolos directamente (ε, γ, α, KL...).
- Como mucho UNA *cursiva* por texto, y nunca en nombres de secciones ni de capítulos.
- Escribe «satisfactible» (no «satisfacible»).
- No copies en el texto las etiquetas de los datos («tramo», «bloque», «relación directa», «cercana», «NINGUNA»,
  «viene_de»...): son instrucciones para ti, no vocabulario para el lector. Puedes hablar de «dos partes» o «dos
  caminos».
- Nombra las secciones por lo que tratan, no por su título literal ni con la fórmula «la sección X».
- Nombra los capítulos por su nombre («el capítulo de» y su título), nunca por un número.

Si los datos traen «hilo», el itinerario se ofrece con ese título y esa descripción: es la razón por la que se han
reunido sus objetivos, y manda sobre «tramos».
- La introducción presenta ese hilo y las transiciones y el cierre lo siguen. Aunque una sección no dependa de la
  anterior («NINGUNA»), di cómo encaja la parte que empieza en el hilo, apoyándote SOLO en el título y la descripción
  del hilo: no inventes relaciones técnicas entre conceptos que los datos no den. No presentes como «independientes»
  partes que el hilo presenta como un recorrido.
- Si «hilo» trae «proyecto», el itinerario es lo que hay que estudiar antes de ese proyecto: la introducción lo dice
  (con el título del proyecto) y el cierre recuerda qué piezas de lo visto se usarán en él, según su «planteamiento».
  No des pistas de cómo resolverlo ni detalles que no estén en el planteamiento.
"""), "{libro}" => DEL_LIBRO) * EJEMPLO_ESTILO

# (n_palabras, no «palabras»: un códice puede ampliar LLM.jl con una librería que ya use ese nombre, como Prob.jl en IA)
n_palabras(t) = length(split(strip(String(t))))

function plan_de(enlace)
    salida = read(`node $(joinpath(@__DIR__, "plan_curso.mjs")) $enlace`, String)
    return JSON.parse(salida)
end

slug(clave) = replace(replace(clave, r"^o=" => ""), r"[^A-Za-z0-9_.,-]" => "_")

function leer_pegamentos()
    isfile(PEGAMENTOS) || return Dict{String, Any}()
    p = JSON.parsefile(PEGAMENTOS)
    return p isa AbstractDict ? Dict{String, Any}(p) : Dict{String, Any}()
end
# Se escribe en un fichero temporal y se renombra: así no falla si la sincronización (Nextcloud) tiene el
# fichero abierto en ese momento (pasó el 19-11-2026: «Invalid argument» al abrirlo para escribir)
function escribir_seguro(ruta, escribir)
    tmp = ruta * ".tmp"
    open(escribir, tmp, "w")
    # En Windows, si otro programa tiene el fichero abierto (Nextcloud mientras lo sincroniza, un editor...), no se
    # puede reemplazar: se reintenta con esperas crecientes, unos 4 minutos en total, antes de rendirse
    reemplazar_fichero(tmp, ruta; espera_max = 240, io = stdout)
end
function guardar_pegamentos(p)
    escribir_seguro(PEGAMENTOS, f -> JSON.print(f, p, 1))
    escribir_seguro(replace(PEGAMENTOS, ".json" => ".js"), f -> begin
        println(f, "// Generado por herramientas/mapa/pegamento.jl (copia de pegamentos.json): el «pegamento» de los itinerarios")
        println(f, "window.MAPA_PEGAMENTOS = ", JSON.json(p), ";")
    end)
end

# ---------------------------------------------------------------- el HILO de un itinerario del catálogo (21-11-2026)
# Sin él, el modelo solo ve conceptos y requisitos, y presenta como «partes independientes» itinerarios que se han
# reunido para contar una historia (o para preparar un proyecto). Si el itinerario está en Mapa/itinerarios.json, la
# entrada lleva su título y su descripción; si es de un proyecto integrador (grupo «proyectos»), también su planteamiento.
const CATALOGO_POR_CLAVE = Ref{Union{Nothing, Dict{String, Any}}}(nothing)
function catalogo_por_clave()
    if CATALOGO_POR_CLAVE[] === nothing
        ruta = joinpath(RAIZ, "Mapa", "itinerarios.json")
        d = Dict{String, Any}()
        isfile(ruta) && for it in JSON.parsefile(ruta)["itinerarios"]
            d[plan_de(it["enlace"])["clave"]] = it
        end
        CATALOGO_POR_CLAVE[] = d
    end
    return CATALOGO_POR_CLAVE[]
end

# El planteamiento de un proyecto de Julia/Proyectos/index.html: el texto de su enunciado hasta «Se pide» (o, si no
# tiene introducción, los primeros apartados), sin enlaces ni marcas, y como mucho unos 1200 caracteres
function planteamiento_proyecto(titulo)
    ruta = joinpath(RAIZ, "Julia", "Proyectos", "index.html")
    isfile(ruta) || return ""
    lineas = split(replace(read(ruta, String), "\r\n" => "\n"), '\n')
    k = findfirst(l -> occursin(r"^!!!(?:ejercicio|exercise)"i, l) && occursin("**" * titulo * "**", l), lineas)
    k === nothing && return ""
    texto = String[]
    pide = false
    for l in lineas[k+1:end]
        startswith(l, "!!!") && break                                        # el proyecto siguiente
        s = strip(l)
        (isempty(s) || startswith(s, "*Capítulos:") || startswith(s, "*Antes de empezar:")) && continue
        startswith(s, "<") && continue                                       # (pistas desplegables)
        if startswith(s, "Se pide")
            isempty(texto) || break
            pide = true; continue
        end
        pide && !occursin(r"^\d+\.", s) && continue
        push!(texto, s)
        pide && length(texto) ≥ 2 && break
    end
    t = join(texto, " ")
    t = replace(t, r"\[([^\]]*)\]\([^)]*\)" => s"\1", r"\*\*?|`" => "", r"\$" => "")
    t = replace(t, "\\times" => "×", "\\le" => "≤", "\\ge" => "≥", "\\neq" => "≠", r"\\[a-zA-Z]+\s?" => "", r"[{}]" => "")
    return length(t) > 1200 ? first(t, 1200) * "…" : t
end

function hilo_de(clave)
    it = get(catalogo_por_clave(), clave, nothing)
    it === nothing && return nothing
    h = Dict{String, Any}("titulo" => it["titulo"], "descripcion" => get(it, "descripcion", ""))
    if get(it, "grupo", "") == "proyectos"
        h["proyecto"] = Dict("titulo" => replace(it["titulo"], "\$" => ""), "planteamiento" => planteamiento_proyecto(it["titulo"]))
    end
    return h
end

"""
    generar(enlace; modelo, elegir = false, solo_entrada = false) -> versión (Dict) o nothing

Genera (o solo prepara) el pegamento de un itinerario y lo guarda.
"""
function generar(enlace; modelo = nothing, elegir = false, solo_entrada = false, etiqueta = "")
    plan = plan_de(enlace)
    clave, n, entrada = plan["clave"], plan["piezas"], plan["entrada"]
    hilo = hilo_de(clave)
    hilo === nothing || (entrada["hilo"] = hilo)
    carpeta = joinpath(EVALUACION, slug(clave))
    mkpath(carpeta)
    open(f -> JSON.print(f, Dict("clave" => clave, "entrada" => entrada), 1), joinpath(carpeta, "entrada.json"), "w")
    println("\n== ", ta("{clave}: {n} secciones"; clave = clave, n = n))
    solo_entrada && return nothing

    secciones = entrada["secciones"]
    # (las descripciones de los campos, en el idioma del códice; sus nombres, los de siempre: son los que se leen)
    campos = [Campo("introduccion", :texto; descripcion = instrucciones_modelo("pegamento.campo_introduccion", "70-150 palabras"))]
    transicion = instrucciones_modelo("pegamento.campo_transicion", "30-90 palabras: de «{anterior}» a «{siguiente}»")
    for k in 2:n
        push!(campos, Campo("transicion_$k", :texto;
            descripcion = replace(transicion, "{anterior}" => secciones[k-1]["titulo"], "{siguiente}" => secciones[k]["titulo"])))
    end
    push!(campos, Campo("cierre", :texto; descripcion = instrucciones_modelo("pegamento.campo_cierre", "50-130 palabras")))
    instruccion = INSTRUCCIONES * "\n" * instrucciones_modelo("pegamento.etiqueta_datos", "Datos del itinerario (JSON):") * "\n" *
                  JSON.json(entrada, 1)

    t0 = time()
    valor, intentos, errores = pedir_json(modelo, instruccion, campos; reintentos = 2)
    segundos = round(time() - t0; digits = 1)
    if valor === nothing
        println("  ✗ ", ta("el modelo no ha dado un JSON válido tras {intentos} intentos: {errores}"; intentos = intentos, errores = errores))
        return nothing
    end
    # Comprobación de longitudes (avisos, no errores)
    for c in campos
        tipo = startswith(c.nombre, "transicion") ? "transicion" : c.nombre
        lo, hi = LONGITUD[tipo]
        np = n_palabras(valor[c.nombre])
        (lo ≤ np ≤ hi) || println("  ⚠ ", ta("«{campo}»: {n} palabras (se pedían {minimo}-{maximo})"; campo = c.nombre, n = np, minimo = lo, maximo = hi))
    end
    nombre_modelo = modelo isa ModeloAPI ? modelo.modelo : string(typeof(modelo))
    isempty(etiqueta) || (nombre_modelo *= " " * etiqueta)
    version = Dict{String, Any}(
        "fecha" => string(Dates.format(now(), "yyyy-mm-dd HH:MM")),
        "segundos" => segundos, "intentos" => intentos,
        "introduccion" => valor["introduccion"],
        "transiciones" => Dict(string(k) => valor["transicion_$k"] for k in 2:n),
        "cierre" => valor["cierre"])
    open(f -> JSON.print(f, version, 1), joinpath(carpeta, replace(nombre_modelo, r"[^A-Za-z0-9_.-]" => "_") * ".json"), "w")
    p = leer_pegamentos()
    e = get!(p, clave, Dict{String, Any}("versiones" => Dict{String, Any}()))
    e["versiones"][nombre_modelo] = version
    (elegir || !haskey(e, "elegido")) && (e["elegido"] = nombre_modelo)
    # Si ha cambiado el texto que se publica (otra versión elegida, o la misma regenerada), hay que revisarlo de nuevo
    get(e, "elegido", "") == nombre_modelo && (e["revisado"] = false)
    guardar_pegamentos(p)
    println("  ✓ ", ta("{modelo}: {segundos} s, {intentos} intento(s)"; modelo = nombre_modelo, segundos = segundos, intentos = intentos))
    return version
end

# Los itinerarios del catálogo (Mapa/itinerarios.json) que aún no tienen pegamento (o todos, con forzar)
function enlaces_catalogo(forzar)
    ruta = joinpath(RAIZ, "Mapa", "itinerarios.json")
    isfile(ruta) || return String[]
    p = leer_pegamentos()
    enlaces = String[]
    for it in JSON.parsefile(ruta)["itinerarios"]
        clave = plan_de(it["enlace"])["clave"]
        (forzar || !haskey(p, clave)) && push!(enlaces, it["enlace"])
    end
    return enlaces
end

function main(args)
    elegir = "--elegir" in args
    solo_entrada = "--solo-entrada" in args
    perfil = nothing
    etiqueta = ""
    nombre_modelo_pedido = nothing
    for a in args
        startswith(a, "--perfil=") && (perfil = a[10:end])
        startswith(a, "--modelo=") && (nombre_modelo_pedido = a[10:end])     # otro modelo del mismo servidor
        startswith(a, "--ronda=") && (etiqueta = "(" * a[9:end] * ")")     # p. ej. --ronda=r2 → «gemma4:26b (r2)»
    end
    forzar = "--forzar" in args
    enlaces = "--pruebas" in args ? PRUEBAS :
              "--catalogo" in args ? enlaces_catalogo(forzar) : filter(a -> !startswith(a, "--"), args)
    "--catalogo" in args && isempty(enlaces) && (println(ta("Todos los itinerarios del catálogo tienen ya su pegamento (usa --forzar para rehacerlos).")); return)
    isempty(enlaces) && (println("Uso: julia --project=. herramientas/mapa/pegamento.jl \"o=id1,id2\" … | --pruebas"); return)
    modelo = solo_entrada ? nothing : ModeloAPI(; perfil, modelo = something(nombre_modelo_pedido, MODELO_POR_DEFECTO))
    # Si el servidor no responde (cortes de red, LLAMUS ocupado), se reintenta con esperas crecientes, como en
    # resumenes.jl; los demás errores no se reintentan
    ESPERAS = (30, 120, 300)
    for e in enlaces
        for intento in 0:length(ESPERAS)
            try
                generar(e; modelo, elegir, solo_entrada, etiqueta)
                break
            catch err
                msg = sprint(showerror, err)
                if intento < length(ESPERAS) && occursin(r"contactar con el servidor|timed out|Could not|resolve host"i, msg)
                    println("  … ", ta("{error} → reintento en {s} s"; error = first(msg, 160), s = ESPERAS[intento + 1])); flush(stdout)
                    sleep(ESPERAS[intento + 1])
                else
                    println("  ✗ $e: ", first(msg, 300)); flush(stdout)
                    break
                end
            end
        end
    end
end

main(ARGS)
