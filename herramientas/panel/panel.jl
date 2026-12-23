#=
panel.jl — el PANEL DE MANTENIMIENTO del códice (solo para la copia del autor)

    julia herramientas/panel/panel.jl          (puerto 8200; abre el navegador)
    julia herramientas/panel/panel.jl 8300     (otro puerto)

Una página local que reúne todo lo que hay que hacer para mantener el sitio
(regenerar salidas, ayuda, mapa, cursos, paquete, modelos entrenados, grabaciones
de LLM...), con su ESTADO (qué está desactualizado) y un botón para ejecutar cada
tarea viendo su salida en directo.

Seguridad: solo escucha en 127.0.0.1, solo acepta peticiones dirigidas a esa
dirección, solo ejecuta las tareas de la lista TAREAS (con sus parámetros
validados: nunca un comando libre) y cada petición a la API lleva una clave
aleatoria que se genera al arrancar y que solo conoce la página del panel.
Usa el entorno del servidor del códice (Julia/Servidor: HTTP y JSON).
=#

# (las variables de entorno se llamaban IAJ_*: las que haya se copian a CODICE_*, que es lo que se lee, si no está ya)
for (k, v) in collect(ENV); startswith(k, "IAJ_") && !haskey(ENV, "CODICE_" * k[5:end]) && (ENV["CODICE_" * k[5:end]] = v); end
# El panel es un guion, no un paquete: lo que compila se pierde al cerrarlo, y compilar por adelantado todo lo que PODRÍA
# hacer (atender llama a todo) costaba 25 s en cada arranque. Con esto, Julia interpreta su código (también el de los
# módulos que incluye); lo pesado sigue compilado, en los paquetes y en las tareas, que son otros procesos. Va aquí y
# no como opción de la orden (--compile=min) porque esa la heredarían las tareas (Base.julia_cmd).
Base.Experimental.@compiler_options compile=min optimize=0 infer=false
import Pkg
const RAIZ = normpath(joinpath(@__DIR__, "..", ".."))
# Los PASOS DEL ARRANQUE, en la salida: los lee la página de espera del Scriptorium (biblioteca/esperando.html) para
# decir qué está haciendo el panel mientras arranca (la primera vez, Julia compila todo y tarda)
# (y los anuncia también la PÁGINA DE ARRANQUE, si el panel se abre directamente —panel.bat, sin el Scriptorium—: en
#  el navegador desde el primer segundo, en el puerto del panel, y se convierte en él cuando está listo;
#  Julia/Servidor/src/arranque.jl. Abierto desde el Scriptorium, CODICE_NO_NAVEGADOR=1: no hace nada)
paso_arranque(texto, clave) = (println("· ", texto); flush(stdout); Arranque.fase(clave))
include(joinpath(RAIZ, "Julia", "Servidor", "src", "arranque.jl"))
import TOML
const PUERTO_ARRANQUE = isempty(ARGS) ? Arranque.primero_libre(8200:8219) : parse(Int, ARGS[1])
Arranque.empezar(RAIZ, PUERTO_ARRANQUE; perfil = :panel, idioma_autor = true,
                 titulo = try strip(replace(replace(string(TOML.parsefile(joinpath(RAIZ, "libro.toml"))["libro"]["titulo"]),
                                                    r"<[^>]*>" => " "), r"\s+" => " ")) catch; "" end)
try
    paso_arranque("Preparando el entorno de Julia del panel…", "entorno")
    Pkg.activate(joinpath(RAIZ, "Julia", "Servidor"); io = devnull)
    Pkg.instantiate(; io = Arranque.salida(eco = true))
    paso_arranque("Cargando HTTP y JSON…", "paquetes")
    using HTTP, JSON, Random, Dates, Base64
catch e
    Arranque.fallo(e)
    rethrow()
end
paso_arranque("Leyendo la configuración del códice…", "configuracion")
include(joinpath(RAIZ, "Julia", "Servidor", "src", "configuracion.jl"))   # libro.toml (fase 6 bis)
include(joinpath(@__DIR__, "huellas.jl"))      # huellas del código (sin comentarios) y su registro: PLAN_PANEL.md, fase 2

# ── Los puertos: con varios códices en este ordenador, cada panel (y cada servidor del códice) en uno libre ──
import Sockets
const ID_LIBRO = identificador_libro(RAIZ)     # (configuracion.jl: lo dan también /quien y el /api/salud del servidor)
const PUERTOS_PANEL = 8200:8219
const PUERTOS_LIBRO = 8100:8119

"¿Está libre el puerto en 127.0.0.1? (se intenta escuchar en él: es inmediato, no como intentar conectarse)"
function puerto_libre(p)
    try
        close(Sockets.listen(Sockets.ip"127.0.0.1", p))
        return true
    catch
        return false
    end
end

"Lo que responde en `http://127.0.0.1:p` a `ruta` (JSON), o `nothing`."
function preguntar_puerto(p, ruta)
    try
        r = HTTP.get("http://127.0.0.1:$p$ruta"; readtimeout = 3, connect_timeout = 2, retry = false, status_exception = false)
        r.status == 200 ? JSON.parse(String(r.body)) : nothing
    catch
        nothing
    end
end
"El puerto de los de `puertos` en que ya responde algo de ESTE códice (`ruta` → `libro` = ID_LIBRO), o `nothing`."
function del_libro(puertos, ruta)
    for p in puertos
        puerto_libre(p) && continue
        q = preguntar_puerto(p, ruta)
        q isa AbstractDict && get(q, "libro", "") == ID_LIBRO && return p
    end
    return nothing
end

"El primer puerto libre de `puertos` (o el primero, si no hay ninguno: ya se dirá que está ocupado)."
function primero_libre(puertos)
    for p in puertos
        puerto_libre(p) && return p
    end
    return first(puertos)
end

# El del panel: el que se pida (panel.jl 8300); si no, el del panel de este códice que ya esté abierto (se abre ese) o el
# primero libre desde 8200 (el panel de otro códice, abierto en otro puerto, no se toca)
# (con la página de arranque abierta, el puerto es el suyo, y si el panel de este códice ya estaba abierto en otro, la
#  página se va a él)
const PUERTO = if Arranque.puerto() != 0
    let otro = del_libro(filter(!=(Arranque.puerto()), PUERTOS_PANEL), "/quien")
        if otro !== nothing
            println(ta("El panel de este códice ya está abierto en el puerto {puerto} (busca su ventana)."; puerto = otro))
            Arranque.ir_a("http://127.0.0.1:$otro/")
            exit(0)
        end
        Arranque.puerto()
    end
else
    !isempty(ARGS) ? parse(Int, ARGS[1]) : something(del_libro(PUERTOS_PANEL, "/quien"), primero_libre(PUERTOS_PANEL))
end
const CLAVE = randstring(32)
# (el Julia de las tareas y del servidor, con su optimización normal: el del panel se arranca con -O1, que compila antes)
const JULIA = Cmd(filter(a -> !startswith(a, "-O"), Base.julia_cmd().exec))

# ── Utilidades de ficheros ─────────────────────────────────────────────────────
const EXCLUIR = ("_antiguos", "archivar", "examenes", ".git", "descargas", "publicar", "node_modules", "nuevo_libro")   # (publicar: la copia para la web; nuevo_libro: el esqueleto y el ejemplo de un códice nuevo)
rel(p) = replace(relpath(p, RAIZ), '\\' => '/')
function ficheros(carpeta, pred)
    r = String[]
    isdir(carpeta) || return r
    for (raiz, dirs, fs) in walkdir(carpeta)
        filter!(d -> !(d in EXCLUIR), dirs)
        for f in fs
            p = joinpath(raiz, f)
            pred(p) && push!(r, p)
        end
    end
    return sort(r)
end
mas_reciente(ps) = isempty(ps) ? 0.0 : maximum(mtime, ps)
fecha(t) = t == 0 ? "—" : Dates.format(unix2datetime(t) + (now() - now(UTC)), "dd-mm HH:MM")

# Los bloques ejecutables de una página, de cualquier lenguaje (los mismos que ven la página y guardar_resultados.jl):
# bloques_de_pagina(texto) → (codigo, lenguaje, consola, interactivo, linea) de cada uno, sin los que solo se MUESTRAN
include(joinpath(RAIZ, "Julia", "Servidor", "src", "bloques.jl"))
using .Bloques
# ¿Guarda guardar_resultados.jl también las salidas de los bloques de Python? (si el códice tiene Python y hay uv)
include(joinpath(RAIZ, "Julia", "Servidor", "src", "python.jl"))
con_python() = first(NucleoPython.disponible(configuracion_libro(RAIZ)))

"Las páginas con bloques ejecutables (`~~~~ Julia live`, `~~~~ Python live`…)."
paginas_live() = ficheros(RAIZ, p -> endswith(p, ".html") && !occursin("Cursos", p) &&
                          occursin("live", read(p, String)) && !isempty(bloques_de_pagina(read(p, String))))
salidas_de(p) = replace(p, r"\.html$" => ".salidas.js")

# El código como lo compara la página (md/ejecutable.js): sin espacios al final ni líneas vacías en los extremos
normalizar(c) = strip(join(rstrip.(split(replace(c, "\r" => ""), '\n')), '\n'), '\n')

"""
¿Están al día las salidas guardadas de una página? Se compara el CÓDIGO de cada bloque con el
guardado (lo mismo que hace la página para emparejarlos): un cambio en el texto no importa.
Devuelve `(estado, texto)`: el estado en español, que compara la lógica («al día», «quizá: …»), y el texto para el
autor, en su idioma.
"""
function situacion_salidas(p, huellas_cache = Dict{String, String}())
    s = salidas_de(p)
    isfile(s) || return ("sin salidas", ta("sin salidas"))
    pagina = read(p, String)
    texto = read(s, String)
    # (de un ejercicio cuentan también sus pruebas y su solución: guardar_resultados.jl comprueba que la solución las pasa)
    ejercicio(pruebas, solucion) = "\n\u2063" * normalizar(pruebas) * "\u2063" * normalizar(solucion)
    leidos = try
        JSON.parse(texto[findfirst('{', texto):findlast('}', texto)])["bloques"]
    catch
        return ("salidas ilegibles", ta("salidas ilegibles"))
    end
    guardados = [normalizar(string(b["codigo"])) * (haskey(b, "ejercicio") ? ejercicio(string(b["ejercicio"]["pruebas"]), string(b["ejercicio"]["solucion"])) : "")
                 for b in leidos]
    actuales = [normalizar(b.codigo) * (b.ejercicio ? ejercicio(b.pruebas, b.solucion) : "") for b in bloques_de_pagina(pagina)]
    distintos = length(actuales) != length(guardados) ? max(length(actuales), length(guardados)) :
                count(k -> actuales[k] != guardados[k], eachindex(actuales))
    distintos > 0 && return ("código cambiado en $distintos de $(length(actuales)) bloques",
                             ta("código cambiado en {n} de {total} bloques"; n = distintos, total = length(actuales)))
    # (bloques de Python guardados sin resultado, cuando ya se pueden guardar: con uv)
    sin_py = count(b -> lowercase(string(get(b, "lenguaje", ""))) == "python" && get(b, "resultado", nothing) === nothing, leidos)
    sin_py > 0 && con_python() && return ("sin resultado en $sin_py bloques de Python",
                                          ta("sin resultado en {n} bloques de Python"; n = sin_py))
    # Solo cuentan las librerías que carga ESTA página (y las que estas cargan), no todas; y si alguna es posterior, se
    # compara la HUELLA de su código (sin comentarios ni docstrings) de entonces y de hoy (huellas.jl)
    libs = librerias_de(pagina)
    est, posteriores = situacion_codigo("salidas:" * rel(p), libs, mtime(s))
    est == :al_dia && return ("al día", ta("al día"))
    cambio = join(posteriores, ", ") * (length(posteriores) == 1 ? " ha cambiado" : " han cambiado")
    texto = tna(length(posteriores), "{libs} ha cambiado", "{libs} han cambiado"; libs = join(posteriores, ", "))
    return est == :desfasada ? ("código de las librerías cambiado: " * cambio * " después",
                                ta("código de las librerías cambiado: {cambio} después"; cambio = texto)) :
                               ("quizá: " * cambio * " después (¿solo comentarios?)",
                                ta("{cambio} después (¿solo comentarios?)"; cambio = texto))
end

# El estado de un modelo entrenado: al día si sus pesos son posteriores a su código o si la huella del código es la
# registrada al entrenarlo (o al confirmarlo); si no, «quizá»
function situacion_modelo(m)     # (como situacion_salidas: el estado, en español, y el texto para el autor)
    pesos = joinpath(RAIZ, MODELOS[m].pesos)
    isfile(pesos) || return ("no hay pesos entrenados", ta("no hay pesos entrenados"))
    cod = codigo_modelo(m)
    est, posteriores = situacion_codigo("modelo:" * m, cod, mtime(pesos))
    est == :al_dia && return ("al día", ta("al día"))
    libs = join(posteriores, ", ")
    return est == :desfasada ? ("el código de " * libs * " ha cambiado después de entrenarlo",
                                ta("el código de {libs} ha cambiado después de entrenarlo"; libs = libs)) :
                               ("quizá: " * libs * " ha cambiado después de entrenarlo (¿solo comentarios?)",
                                ta("{libs} ha cambiado después de entrenarlo (¿solo comentarios?)"; libs = libs))
end

# Al terminar BIEN una tarea que rehace algo, se apunta la huella del código con que se rehízo
function apuntar_tras_tarea(id, inicio)
    if id in ("salidas_pagina", "salidas_desactualizadas", "salidas_todas")
        for p in paginas_live()
            s = salidas_de(p)
            isfile(s) && mtime(s) >= inicio - 1 && apuntar_huella("salidas:" * rel(p), huella_codigo(librerias_de(read(p, String))))
        end
    end
    for (m, x) in MODELOS
        id == x.tarea && apuntar_huella("modelo:" * m, huella_codigo(codigo_modelo(m)))
    end
end

# «✓ Sigue valiendo»: el autor confirma que algo no necesita rehacerse aunque su código sea posterior
function confirmar_huella(clave)
    if startswith(clave, "modelo:") && haskey(MODELOS, clave[8:end])
        apuntar_huella(clave, huella_codigo(codigo_modelo(clave[8:end])))
    elseif startswith(clave, "salidas:")
        p = joinpath(RAIZ, pagina_valida(clave[9:end]))
        apuntar_huella(clave, huella_codigo(librerias_de(read(p, String))))
    elseif startswith(clave, "conceptos:")             # (una sección reescrita cuyos conceptos siguen valiendo)
        carpeta, ancla = split(clave[11:end], '|'; limit = 2)
        editar_conceptos(Dict("accion" => "siguen", "carpeta" => carpeta, "ancla" => ancla))
    else
        error(ta("clave no válida"))
    end
    return Dict("ok" => true, "clave" => clave)
end

# Las piezas derivadas que el panel no comprobaba (PLAN_PANEL.md, fase 2): avisos por FECHAS de sus fuentes, que aquí
# sí son fiables (son ficheros de datos que solo cambian cuando cambia su contenido)
function posterior(destino, fuentes)
    isfile(destino) || return [ta("no existe {ruta}"; ruta = rel(destino))]
    [rel(f) for f in fuentes if isfile(f) && mtime(f) > mtime(destino)]
end
function estado_derivadas()
    r(x...) = joinpath(RAIZ, x...)
    indice_fuentes = [r("Mapa", "secciones.json"), r("md", "ayuda_julia.js"), r("Mapa", "resumenes.json"),
                      r("herramientas", "asistente", "usos.json"), r("Mapa", "itinerarios.json"), r("Mapa", "conceptos.json"),
                      r("Compl", "Ejercicios", "index.html"), r("Julia", "Proyectos", "index.html")]
    marca = r("publicar", ".publicacion")
    ultimo_commit = try parse(Float64, strip(read(Cmd(`git log -1 --format=%ct`; dir = RAIZ), String))) catch; 0.0 end
    Dict(
        "bibliografia" => vcat(posterior(r("Bibliografia", "referencias.js"), [r("Bibliografia", "referencias.json")]),
                               posterior(r("Mapa", "fuentes.js"), [r("Bibliografia", "referencias.json"), r("Mapa", "secciones.json")])),
        "creditos" => posterior(r("img", "creditos.js"), [r("img", "creditos.json")]),
        "indice" => posterior(r("md", "asistente_indice.js"), indice_fuentes),
        # (usos.jl decide por huellas qué está desfasado; aquí solo se sabe si su documentación es posterior)
        "usos" => posterior(r("herramientas", "asistente", "usos.json"), [r("md", "ayuda_julia.js"), r("Mapa", "conceptos.json")]),
        "web" => !isfile(marca) ? Dict("preparada" => "", "aviso" => ta("no hay ninguna publicación preparada en publicar/")) :
                 Dict("preparada" => fecha(mtime(marca)),
                      "aviso" => ultimo_commit > mtime(marca) ? ta("hay commits posteriores a la última publicación preparada") : ""))
end
librerias() = ficheros(CARPETA_LIBRERIAS, p -> endswith(p, ".jl"))

# ── El estado: qué está desactualizado ──────────────────────────────────────────
function estado()
    libs = librerias()
    t_libs = mas_reciente(libs)
    huellas_cache = Dict{String, String}()        # (páginas que cargan las mismas librerías: una sola huella)
    paginas = map(paginas_live()) do p
        s = salidas_de(p)
        situacion, texto = situacion_salidas(p, huellas_cache)
        Dict("pagina" => rel(p), "salidas" => isfile(s) ? fecha(mtime(s)) : "—", "estado" => situacion, "texto" => texto,
             "clave" => "salidas:" * rel(p), "llm" => occursin("ModeloGrabado", read(p, String)))
    end
    ayuda = joinpath(RAIZ, "md", "ayuda_julia.js")
    conceptos_json, conceptos_js = joinpath.(RAIZ, "Mapa", ["conceptos.json", "conceptos.js"])
    anclas = joinpath(RAIZ, "herramientas", "mapa", "anclas.json")
    temas = ficheros(joinpath(RAIZ, "Temas"), p -> endswith(p, ".html"))
    portada = joinpath(RAIZ, "index.html")
    cursos = map(ficheros(joinpath(RAIZ, "Cursos"), p -> basename(p) == "curso.json")) do f
        js = replace(f, r"\.json$" => ".js")
        Dict("curso" => basename(dirname(f)), "ruta" => rel(f),
             "estado" => !isfile(js) || mtime(f) > mtime(js) ? "curso.json más reciente que su copia" : "al día")
    end
    libro = joinpath(RAIZ, "libro.json")
    version = joinpath(RAIZ, "descargas", "version.json")
    julia_dist = ficheros(joinpath(RAIZ, "Julia"), p -> !endswith(p, ".html") && !occursin("Manifest", p) &&
                                                       !occursin("guardar_resultados", p))
    modelos = joinpath(carpeta_codigo(RAIZ, "practicas"), "modelos")
    grabaciones = map(ficheros(joinpath(modelos, "llm"), p -> endswith(p, ".json"))) do f
        Dict("fichero" => basename(f), "respuestas" => length(JSON.parsefile(f)), "fecha" => fecha(mtime(f)))
    end
    config_llm = [rel(p) for p in [joinpath(RAIZ, "mis_practicas", "llm.toml"), joinpath(RAIZ, "llm.toml"),
                                   joinpath(homedir(), ".codice", "llm.toml"), joinpath(homedir(), ".iajulia", "llm.toml")] if isfile(p)]
    git = try
        cambios = count(!isempty, split(read(Cmd(`git status --porcelain`; dir = RAIZ), String), '\n'))
        # (frente a la rama remota que sigue la actual; un códice recién creado puede no tener ninguna)
        rango = "@{u}...HEAD"
        cuenta = try
            split(strip(read(pipeline(Cmd(`git rev-list --left-right --count $rango`; dir = RAIZ); stderr = devnull), String)))
        catch
            nothing
        end
        ultimo = strip(read(Cmd(`git log -1 --format=%h·%s·%cr`; dir = RAIZ), String))
        Dict("cambios" => cambios, "remoto" => cuenta !== nothing,
             "por_bajar" => cuenta === nothing ? 0 : parse(Int, cuenta[1]), "por_subir" => cuenta === nothing ? 0 : parse(Int, cuenta[2]),
             "ultimo" => ultimo)
    catch
        Dict("error" => ta("no se ha podido consultar git"))
    end
    avisos(cond, texto) = cond ? texto : ""
    return Dict(
        "paginas" => paginas,
        "ayuda" => avisos(!isfile(ayuda) || t_libs > mtime(ayuda), ta("alguna librería es más reciente que el índice de la ayuda")),
        "mapa" => join(filter(!isempty, [
            avisos(mtime(conceptos_json) > mtime(conceptos_js), ta("conceptos.json es más reciente que conceptos.js")),
            avisos(mas_reciente(vcat(temas, [portada])) > mtime(anclas), ta("hay temas o una portada más recientes que las anclas comprobadas"))]), "; "),
        "cursos" => cursos,
        "libro" => avisos(!isfile(libro) || mtime(conceptos_json) > mtime(libro) || mtime(portada) > mtime(libro),
                          ta("el mapa o la portada son más recientes que libro.json")),
        # (sin_web: sin la web del códice en libro.toml no se puede hacer el paquete; reglas.jl lo dice en vez de lanzarlo)
        # (no_hace_falta: un códice solo de JavaScript, que se ejecuta entero en el navegador)
        "paquete" => solo_navegador(RAIZ) ? Dict("no_hace_falta" => true, "fecha" => "—", "aviso" => "") :
                     let sin_web = isempty(strip(string(dato(configuracion_libro(RAIZ), "web", "url", ""))))
                         isfile(version) ? Dict("fecha" => fecha(mtime(version)), "sin_web" => sin_web,
                                                "aviso" => avisos(mas_reciente(julia_dist) > mtime(version),
                                                                  ta("hay ficheros de Julia/ más recientes que el paquete"))) :
                                           Dict("fecha" => "—", "aviso" => ta("no hay paquete"), "sin_web" => sin_web)
                     end,
        "edicion" => (try; Main.Edicion.situacion(RAIZ); catch; Dict("pedidos" => String[], "avisos" => String[], "fecha" => ""); end),
        # (por huella del código: un cambio solo en comentarios o docstrings no los desfasa; huellas.jl)
        "modelos" => [((sit, texto) = situacion_modelo(m);
                       Dict("modelo" => x.nombre, "clave" => "modelo:" * m, "tarea" => x.tarea, "estado" => sit,
                            "texto" => texto, "aviso" => sit == "al día" ? "" : texto)) for (m, x) in sort(collect(MODELOS); by = first)],
        "derivadas" => estado_derivadas(),
        "grabaciones" => grabaciones,
        "config_llm" => isempty(config_llm) ? ta("ninguna (sin llm.toml)") : join(config_llm, ", "),
        "git" => git,
        "itinerarios" => resumen_itinerarios(),
        "referencias" => (try; resumen_referencias(); catch; Dict("total" => 0, "revisadas" => 0, "discrepancias" => 0); end),
        "resumenes" => (try; r = datos_resumenes()["resumenes"]; Dict("total" => length(r), "revisados" => count(x -> x["revisado"], r),
                        "desfasados" => count(x -> x["desfasado"], r)); catch; Dict("total" => 0, "revisados" => 0, "desfasados" => 0); end),
        "preguntas" => (try; e = estado_preguntas(); Dict(k => sum(x[k] for x in values(e); init = 0)
                        for k in ("preguntas", "revisadas", "dudosas", "fallos", "desfasadas")) |> d -> merge(d, Dict("capitulos" => length(e),
                        # (las secciones desfasadas de cada capítulo, para enseñarlas una a una)
                        "desfasadas_por_capitulo" => Dict(c => x["secciones_desfasadas"] for (c, x) in e if !isempty(x["secciones_desfasadas"]))));
                        catch; Dict("capitulos" => 0, "preguntas" => 0, "revisadas" => 0, "dudosas" => 0, "fallos" => 0, "desfasadas" => 0); end),
        "imagenes" => (c = leer_creditos();Dict("total" => length(c), "revisadas" => count(e -> get(e, "revisado", false) === true, values(c)),
                                                 "sin_uso" => count(e -> get(e, "sin_uso", false) === true, values(c)))),
        "ahora" => Dates.format(now(), "dd-mm-yyyy HH:MM"))
end

# ── Las tareas (lista CERRADA: es lo único que el panel puede ejecutar) ─────────

struct Tarea
    id::String
    seccion::String
    titulo::String
    cuando::String
    duracion::String
    parametros::Vector{Dict{String, Any}}         # para la página: [(nombre, tipo, etiqueta, opciones)]
    comando::Function                            # parámetros validados -> (Cmd, entorno extra)
end

function pagina_valida(p)
    p isa AbstractString || error(ta("falta la página"))
    any(x -> rel(x) == p, paginas_live()) || error(ta("página no válida: {pagina}"; pagina = p))
    return p
end

# Las tareas están en tareas.json (DATOS, validados al arrancar: si algo no es válido, el panel no arranca); tareas.jl es
# su intérprete (PLAN_PANEL.md, fase 3). La lista sigue siendo cerrada: es lo único que el panel puede ejecutar
paso_arranque("Cargando las tareas y las reglas del estado del códice…", "tareas")
include(joinpath(@__DIR__, "tareas.jl"))
const TAREAS = cargar_tareas()
# El estado de cada pieza del códice, según las reglas declaradas en piezas.json (reglas.jl; validadas al arrancar)
include(joinpath(@__DIR__, "reglas.jl"))
validar_piezas()
# La bandeja de revisión (todo lo pendiente, en una cola; usa las funciones de guardar de cada editor)
include(joinpath(@__DIR__, "bandeja.jl"))
const POR_ID = Dict(t.id => t for t in TAREAS)

# ── La ejecución (una tarea a la vez; su salida va a un fichero que la página lee) ──
mutable struct Ejecucion
    tarea::String
    proceso::Union{Base.Process, Nothing}
    log::String
    inicio::Float64
    fin::Float64
    codigo::Union{Int, Nothing}
end
const ACTUAL = Ref{Union{Ejecucion, Nothing}}(nothing)
activa() = ACTUAL[] !== nothing && ACTUAL[].proceso !== nothing && process_running(ACTUAL[].proceso)

function lanzar(id, parametros)
    activa() && error(ta("ya hay una tarea en marcha: espera a que termine o detenla"))
    t = get(POR_ID, id, nothing)
    t === nothing && error(ta("tarea desconocida"))
    cmd, extra = t.comando(parametros)
    entorno = merge(Dict(ENV), Dict("GKSwstype" => "nul", "JULIA_PROJECT" => RAIZ), Dict(extra))
    log = tempname() * ".log"
    open(log, "w") do io
        println(io, "\$ ", join(cmd.exec, " "), isempty(extra) ? "" : "   (" * join(["$k=$v" for (k, v) in extra], " ") * ")")
        println(io)
    end
    salida = open(log, "a")
    proceso = run(pipeline(Cmd(Cmd(cmd; dir = RAIZ); env = entorno, ignorestatus = true); stdout = salida, stderr = salida); wait = false)
    Arranque.velocidad_normal(getpid(proceso))
    e = Ejecucion(id, proceso, log, time(), 0.0, nothing)
    ACTUAL[] = e
    @async begin
        wait(proceso)
        close(salida)
        e.fin = time()
        e.codigo = proceso.exitcode
        e.codigo == 0 && try apuntar_tras_tarea(id, e.inicio) catch err; @warn "no se ha podido apuntar la huella" err end
        # (la comprobación de TODAS las páginas, para la migración desde LaTeX: con avisos o sin ellos)
        id == "comprobar_paginas" && isempty(strip(string(get(parametros, "filtro", "")))) &&
            try MigracionLatex.apuntar_comprobacion(RAIZ, e.codigo) catch err; @warn "no se ha podido apuntar la comprobación" err end
    end
    return e
end

function informe(desde::Int)
    e = ACTUAL[]
    e === nothing && return Dict("tarea" => "", "texto" => "", "desde" => 0, "activa" => false)
    bytes = isfile(e.log) ? read(e.log) : UInt8[]
    texto = desde < length(bytes) ? String(bytes[desde+1:end]) : ""
    return Dict("tarea" => e.tarea, "titulo" => Comun.Idioma.ta_dato(POR_ID[e.tarea].titulo), "texto" => texto, "desde" => length(bytes),
                "activa" => activa(), "codigo" => e.codigo,
                "segundos" => round(Int, (e.fin > 0 ? e.fin : time()) - e.inicio))
end

# ── El servidor del códice (Julia/Servidor/arrancar.jl), lanzado desde el panel ──
# Para ver el códice con sus bloques ejecutables mientras se mantiene, sin otra ventana: el panel lo arranca como proceso
# hijo (CODICE_PANEL=1, sin navegador), lo para con orden escribiendo una línea en su entrada (arrancar.jl) y, si el panel
# se cierra, se para con él. PUERTO: el primero libre desde 8100 (con varios códices, cada uno en el suyo; los servidores
# dicen de qué libro son en /api/salud). Si ya hay uno de ESTE códice arrancado fuera del panel, se usa ese (no se puede
# parar desde aquí). CODICE_PUERTO_LIBRO fija el puerto.
const PUERTO_FIJO_LIBRO = haskey(ENV, "CODICE_PUERTO_LIBRO") ? parse(Int, ENV["CODICE_PUERTO_LIBRO"]) : nothing
mutable struct ServidorHijo
    proceso::Base.Process
    puerto::Int
    log::String
    inicio::Float64
end
const LIBRO = Ref{Union{ServidorHijo, Nothing}}(nothing)
libro_propio() = LIBRO[] !== nothing && process_running(LIBRO[].proceso)

"""El puerto del servidor de este códice: el del que arrancó el panel o, si no, el de uno de este códice que ya esté en
marcha (buscado entre 8100 y 8119; solo se pregunta en los puertos ocupados), o `nothing`."""
function puerto_libro()
    libro_propio() && return LIBRO[].puerto
    PUERTO_FIJO_LIBRO === nothing || return PUERTO_FIJO_LIBRO
    return del_libro(PUERTOS_LIBRO, "/api/salud")
end

"Lo que responde el servidor del códice a /api/salud, o `nothing` si no está en marcha."
function salud_libro(p = puerto_libro())
    p === nothing && return nothing
    s = preguntar_puerto(p, "/api/salud")
    # (con el puerto fijo puede responder un servidor anterior, que no dice de qué libro es: se acepta)
    return s isa AbstractDict && get(s, "libro", ID_LIBRO) == ID_LIBRO ? s : nothing
end

function estado_libro()
    p = puerto_libro()
    s = salud_libro(p)
    propio = libro_propio()
    e = LIBRO[]
    lineas = String[]
    if e !== nothing && isfile(e.log)
        lineas = filter(!isempty, split(read(e.log, String), r"\r?\n"))
        lineas = lineas[max(1, end - 11):end]
    end
    return Dict("url" => p === nothing ? "" : "http://127.0.0.1:$p", "en_marcha" => s !== nothing,
                "propio" => propio, "arrancando" => propio && s === nothing,
                "asistente" => s === nothing ? false : get(s, "asistente", false) !== false,
                "segundos" => e === nothing ? 0 : round(Int, time() - e.inicio),
                "terminado" => e !== nothing && !propio ? e.proceso.exitcode : nothing,
                "salida" => join(lineas, "\n"))
end

function arrancar_libro()
    libro_propio() && return estado_libro()
    salud_libro() === nothing || error(ta("ya hay un servidor de este códice en marcha, arrancado fuera del panel: se usa ese"))
    puerto = something(PUERTO_FIJO_LIBRO, primero_libre(PUERTOS_LIBRO))
    puerto_libre(puerto) || error(ta("el puerto {puerto} está ocupado (por otro programa o el servidor de otro códice)"; puerto = puerto))
    log = tempname() * ".log"
    salida = open(log, "w")
    entorno = merge(Dict(ENV), Dict("CODICE_PANEL" => "1", "CODICE_NO_NAVEGADOR" => "1", "GKSwstype" => "nul"))
    # (y que acepte las peticiones de la VISTA PREVIA del editor, que es una página del panel: su origen)
    entorno["CODICE_ORIGENES"] = join(filter(!isempty, [get(ENV, "CODICE_ORIGENES", ""), "http://127.0.0.1:$PUERTO"]), ",")
    delete!(entorno, "JULIA_PROJECT")
    cmd = Cmd(`$JULIA --startup-file=no $(joinpath(RAIZ, "Julia", "Servidor", "arrancar.jl")) $puerto`;
              dir = RAIZ, env = entorno, ignorestatus = true)
    # Su entrada, para pedirle que pare; su salida, por una tubería y línea a línea al registro (escrita directamente en un
    # fichero, Julia la guarda en búfer y el progreso del arranque no se vería hasta el final)
    tubo = Pipe()
    proceso = open(pipeline(cmd; stdout = tubo, stderr = tubo), "w")
    close(tubo.in)
    LIBRO[] = ServidorHijo(proceso, puerto, log, time())
    @async begin
        for linea in eachline(tubo)
            println(salida, linea)
            flush(salida)
        end
        close(salida)
    end
    return estado_libro()
end

function parar_libro()
    libro_propio() || error(salud_libro() === nothing ? ta("el servidor del códice no está en marcha") :
                            ta("el servidor del códice se arrancó fuera del panel: páralo en su ventana"))
    p = LIBRO[].proceso
    try println(p, "parar"); flush(p) catch end
    for _ in 1:150                      # hasta 15 s para que cierre con orden (con su proceso de trabajo)
        process_running(p) || break
        sleep(0.1)
    end
    process_running(p) && kill(p)
    return estado_libro()
end

reiniciar_libro() = (libro_propio() && parar_libro(); arrancar_libro())

# Al cerrar el panel, se para también el servidor que arrancó (si no, se para solo al acabarse su entrada)
atexit(() -> libro_propio() && try parar_libro() catch end)

# ── Abrir un fichero del códice (en VS Code o con el programa del sistema) ───────
function abrir(ruta, con)
    p = normpath(joinpath(RAIZ, ruta))
    (startswith(p, RAIZ) && ispath(p)) || error(ta("ruta no válida"))
    if con == "code" && Sys.which(Sys.iswindows() ? "code.cmd" : "code") !== nothing
        Sys.iswindows() ? run(`cmd /c code $p`; wait = false) : run(`code $p`; wait = false)
    elseif Sys.iswindows()
        run(`cmd /c start "" $p`; wait = false)
    else
        run(Sys.isapple() ? `open $p` : `xdg-open $p`; wait = false)
    end
end

# ── El registro de créditos de las imágenes (img/creditos.json) ─────────────────
const CREDITOS = joinpath(RAIZ, "img", "creditos.json")
const CAMPOS_EDITABLES = ("tipo", "origen", "autor", "fuente", "licencia", "accion", "nota", "revisado")
const TIPOS_IMAGEN = Dict(".png" => "image/png", ".jpg" => "image/jpeg", ".jpeg" => "image/jpeg", ".gif" => "image/gif",
                          ".webp" => "image/webp", ".svg" => "image/svg+xml")
leer_creditos() = isfile(CREDITOS) ? JSON.parsefile(CREDITOS) : Dict{String, Any}()

# Lo escribe herramientas/imagenes/editar.py (Python conserva el orden y el formato del
# fichero, el mismo que deja inventario.py: así los cambios se ven limpios en git)
function guardar_credito(ruta, cambios)
    haskey(leer_creditos(), ruta) || error(ta("imagen no registrada: {ruta}"; ruta = ruta))
    all(k -> k in CAMPOS_EDITABLES, keys(cambios)) || error(ta("campo no editable"))
    return herramienta(() -> EditarImagen.editar(RAIZ, ruta, cambios))     # (herramientas/imagenes/editar.jl, en este proceso)
end

"Una imagen del registro (solo las registradas: nunca un fichero cualquiera)."
function imagen(ruta)
    haskey(leer_creditos(), ruta) || return HTTP.Response(404)
    p = normpath(joinpath(RAIZ, ruta))
    (startswith(p, RAIZ) && isfile(p)) || return HTTP.Response(404)
    tipo = get(TIPOS_IMAGEN, lowercase(splitext(p)[2]), "application/octet-stream")
    return HTTP.Response(200, ["Content-Type" => tipo, "Cache-Control" => "max-age=600"], read(p))
end

# ── La bibliografía (Bibliografia/referencias.json; herramientas/bibliografia/) ──────────
const BIBLIO = joinpath(RAIZ, "Bibliografia")
function datos_referencias()
    reg = isfile(joinpath(BIBLIO, "referencias.json")) ? JSON.parsefile(joinpath(BIBLIO, "referencias.json")) : Dict("referencias" => [])
    ver = isfile(joinpath(BIBLIO, "verificacion.json")) ? JSON.parsefile(joinpath(BIBLIO, "verificacion.json")) : Dict{String, Any}()
    js = joinpath(BIBLIO, "referencias.js")
    uso = Dict{String, Any}()
    if isfile(js)              # (el uso por página lo calcula actualizar_bibliografia.py)
        t = read(js, String)
        i = findfirst("window.LIBRO_REFERENCIAS = ", t)
        i === nothing || (uso = get(JSON.parse(String(rstrip(t[last(i)+1:end], ['\n', ';']))), "uso", uso))
    end
    return Dict("referencias" => reg["referencias"], "verificacion" => ver, "uso" => uso)
end
function resumen_referencias()
    d = datos_referencias()
    Dict("total" => length(d["referencias"]), "revisadas" => count(r -> get(r, "revisado", false) === true, d["referencias"]),
         "discrepancias" => count(v -> get(v, "estado", "") != "coincide", values(d["verificacion"])))
end
editar_referencia(orden) = herramienta(() -> EditarReferencias.editar(RAIZ, orden))   # (bibliografia/editar.jl)

# ── Las preguntas de autoevaluación (herramientas/asistente/preguntas/<carpeta>.json; preguntas.jl, en este proceso) ──
estado_preguntas() = herramienta(() -> Preguntas.estado(RAIZ))
pendientes_preguntas() = herramienta(() -> Preguntas.pendientes(RAIZ))
function registro_preguntas(carpeta)
    occursin(r"^[A-Za-z0-9_]+$", carpeta) || error(ta("capítulo no válido"))
    herramienta(() -> Preguntas.registro(RAIZ, carpeta))
end
editar_pregunta(orden) = herramienta(() -> Preguntas.editar(RAIZ, orden))
function verificar_referencia(id, completar)
    occursin(r"^[a-z][a-z0-9_-]*$", id) || error(ta("id no válido"))
    # (bibliografia/verificar.jl y actualizar_bibliografia.jl, en este proceso; lo que cuentan, para la página)
    salida = IOBuffer()
    herramienta(() -> Verificar.verificar_todas(RAIZ, completar ? ["--completar", id] : [id]; io = salida))
    informe = String(take!(salida))
    completar && try ActualizarBibliografia.actualizar(RAIZ; io = devnull) catch end     # (sus errores ya los muestra la página)
    d = datos_referencias()
    k = findfirst(r -> r["id"] == id, d["referencias"])
    Dict("informe" => strip(informe), "verificacion" => get(d["verificacion"], id, nothing),
         "entrada" => k === nothing ? nothing : d["referencias"][k])
end

# ── Los itinerarios: catálogo (Mapa/itinerarios.json) y pegamento (Mapa/pegamentos.json) ──
const CATALOGO_IT = joinpath(RAIZ, "Mapa", "itinerarios.json")
const PEGAMENTOS_IT = joinpath(RAIZ, "Mapa", "pegamentos.json")

# La clave de un itinerario (como Itinerario.enlace con las listas ordenadas: la que usa pegamentos.json)
function clave_itinerario(enlace)
    partes = Dict{String, String}()
    for trozo in split(enlace, '&')
        k, _, v = partition_igual(trozo)
        partes[k] = v
    end
    lista(k) = join(sort(filter(!isempty, split(get(partes, k, ""), ','))), ',')
    c = "o=" * lista("o")
    get(partes, "r", "") == "1" && (c *= "&r=1")          # (por defecto, sin los requisitos recomendables)
    isempty(lista("c")) || (c *= "&c=" * lista("c"))
    isempty(lista("s")) || (c *= "&s=" * lista("s"))
    return c
end
function partition_igual(s)
    i = findfirst('=', s)
    i === nothing ? (String(s), "", "") : (String(s[1:i-1]), "=", String(s[i+1:end]))
end

function datos_itinerarios()
    cat = isfile(CATALOGO_IT) ? JSON.parsefile(CATALOGO_IT)["itinerarios"] : Any[]
    peg = isfile(PEGAMENTOS_IT) ? JSON.parsefile(PEGAMENTOS_IT) : Dict{String, Any}()
    nombres = Dict(c["id"] => c["nombre"] for c in JSON.parsefile(joinpath(RAIZ, "Mapa", "conceptos.json"))["conceptos"])
    lista = map(cat) do it
        clave = clave_itinerario(it["enlace"])
        objetivos = filter(!isempty, split(first(split(replace(it["enlace"], r"^o=" => ""), '&')), ','))
        Dict("entrada" => it, "clave" => clave,
             "objetivos" => [get(nombres, o, ta("{id} (¿no existe?)"; id = o)) for o in objetivos],
             "pegamento" => get(peg, clave, nothing))
    end
    sueltos = [k for k in keys(peg) if !any(x -> x["clave"] == k, lista)]
    return Dict("itinerarios" => lista, "pegamentos_fuera_del_catalogo" => sueltos)
end

function resumen_itinerarios()
    try
        d = datos_itinerarios()["itinerarios"]
        con = count(x -> x["pegamento"] !== nothing, d)
        rev = count(x -> x["pegamento"] !== nothing && get(x["pegamento"], "revisado", false) === true, d)
        Dict("total" => length(d), "con_texto" => con, "revisados" => rev)
    catch e
        Dict("total" => 0, "con_texto" => 0, "revisados" => 0, "error" => sprint(showerror, e))
    end
end

# Lo escribe herramientas/mapa/editar_itinerarios.jl, en este proceso (conserva el orden y el formato de los ficheros)
function editar_itinerarios(orden)
    get(orden, "objeto", "") in ("catalogo", "pegamento", "resumen") || error(ta("orden no válida"))
    return herramienta(() -> EditarItinerarios.editar(RAIZ, orden))
end

# Los RESÚMENES DE NIVEL 2 de los conceptos (Mapa/resumenes.json, de herramientas/mapa/resumenes.jl): para revisarlos.
# «desfasado» = el texto de la sección de la que salió ha cambiado desde que se generó (huella distinta).
function datos_resumenes()
    ruta = joinpath(RAIZ, "Mapa", "resumenes.json")
    res = isfile(ruta) ? JSON.parsefile(ruta) : Dict{String, Any}()
    mapa = JSON.parsefile(joinpath(RAIZ, "Mapa", "conceptos.json"))
    secciones = JSON.parsefile(joinpath(RAIZ, "Mapa", "secciones.json"))
    unidad = Dict(u["id"] => u for u in mapa["unidades"])
    por_id = Dict(c["id"] => c for c in mapa["conceptos"])
    function huella_y_enlace(c)
        d = get(c, "definido_en", nothing)
        (d === nothing || !haskey(unidad, get(d, "unidad", ""))) && return ("", "")
        pagina = unidad[d["unidad"]]["pagina"]
        lista = get(secciones, pagina, nothing)
        lista === nothing && return ("", "")
        k = findfirst(s -> s["ancla"] !== nothing && s["ancla"] == get(d, "ancla", nothing), lista)
        k === nothing && (k = findfirst(s -> s["titulo"] == get(d, "seccion", ""), lista))
        k === nothing && return ("", "")
        h = [lista[k]["huella"]]
        j = k + 1
        while j <= length(lista) && lista[j]["nivel"] > lista[k]["nivel"]
            push!(h, lista[j]["huella"]); j += 1
        end
        return (join(h, ""), "Temas/" * pagina * (lista[k]["ancla"] === nothing ? "" : "#" * lista[k]["ancla"]))
    end
    necesarios = try
        JSON.parse(read(Cmd(`node $(joinpath(RAIZ, "herramientas", "mapa", "plan_curso.mjs")) --resumidos-catalogo`; dir = RAIZ), String))
    catch
        String[]
    end
    lista = map(collect(keys(res))) do id
        c = get(por_id, id, Dict("nombre" => id, "unidad" => ""))
        huella, enlace = huella_y_enlace(c)
        e = res[id]
        u = get(unidad, get(c, "unidad", ""), nothing)
        Dict("id" => id, "nombre" => c["nombre"], "descripcion" => get(c, "descripcion", ""),
             "capitulo" => u === nothing ? "" : (isempty(u["numero"]) ? "" : u["numero"] * " · ") * u["titulo"],
             "orden" => u === nothing ? 999 : u["orden"], "seccion" => get(get(c, "definido_en", Dict()), "seccion", ""),
             "enlace" => enlace, "texto" => e["texto"], "modelo" => get(e, "modelo", ""), "fecha" => get(e, "fecha", ""),
             "editado" => get(e, "editado", ""), "revisado" => get(e, "revisado", false) === true,
             "desfasado" => !isempty(huella) && get(e, "huella", "") != huella)
    end
    sort!(lista; by = x -> (x["orden"], x["nombre"]))
    faltan = [Dict("id" => id, "nombre" => get(get(por_id, id, Dict()), "nombre", id)) for id in necesarios if !haskey(res, id)]
    return Dict("resumenes" => lista, "faltan" => faltan, "necesarios" => length(necesarios))
end

"""
    direccion_tutorial() -> String

La dirección del TUTORIAL del sistema (el códice de ejemplo de su repositorio, publicado): `[portal] tutorial` de
sistema.toml o, si no está, la carpeta `tutorial/` de la web del portal. Con «/» al final; sin portal, "". A ella llevan los enlaces
«Tutorial» del panel (`/tutorial`, `/tutorial/Temas/<Capítulo>/index.html`).
"""
function direccion_tutorial()
    f = joinpath(RAIZ, "sistema.toml")
    p = try isfile(f) ? get(TOML.parsefile(f), "portal", Dict()) : Dict() catch; Dict() end
    t = string(get(p, "tutorial", ""))
    if isempty(t)
        web = string(get(p, "web", ""))
        isempty(web) && return ""
        t = rstrip(web, '/') * "/tutorial/"
    end
    return endswith(t, "/") ? t : t * "/"
end

# El códice, en SOLO LECTURA, para abrir desde el panel el mapa y los cursos de los itinerarios
# (/libro/Mapa/curso.html#o=…). Solo ficheros web de la carpeta del códice; nunca llm.toml ni nada
# de fuera (la ruta se normaliza y tiene que quedar dentro).
const TIPOS_LIBRO = Dict(".html" => "text/html; charset=utf-8", ".js" => "text/javascript; charset=utf-8",
                         ".css" => "text/css; charset=utf-8", ".json" => "application/json; charset=utf-8",
                         ".svg" => "image/svg+xml", ".png" => "image/png", ".jpg" => "image/jpeg", ".jpeg" => "image/jpeg",
                         ".gif" => "image/gif", ".webp" => "image/webp", ".woff2" => "font/woff2", ".woff" => "font/woff")
function fichero_libro(ruta)
    rel_ = HTTP.URIs.unescapeuri(replace(ruta, r"^/libro/?" => ""))
    isempty(rel_) && (rel_ = "index.html")
    endswith(rel_, "/") && (rel_ *= "index.html")
    f = normpath(joinpath(RAIZ, rel_))
    ext = lowercase(splitext(f)[2])
    (startswith(f, RAIZ) && isfile(f) && haskey(TIPOS_LIBRO, ext) && !occursin("llm", lowercase(basename(f))) &&
     !any(x -> occursin(x, f), (".git", "archivar"))) || return HTTP.Response(404)
    return HTTP.Response(200, ["Content-Type" => TIPOS_LIBRO[ext], "Cache-Control" => "no-store"], read(f))
end

# ── Las herramientas del sistema ya escritas en Julia (PLAN_SISTEMA_JULIA.md): se cargan UNA vez y se llaman en este
# proceso, sin arrancar nada. Configuración (libro.toml y llm.toml, que NUNCA devuelve la clave), índice del códice y
# cursos. Un error de una herramienta llega a la página como su mensaje, igual que antes el de Python.
paso_arranque("Cargando las herramientas (configuración, mapa, cursos, imágenes, publicación…)…", "herramientas")
for f in ("comun/Comun.jl", "configuracion/aplicar.jl", "configuracion/editar.jl", "configuracion/llm.jl",
          "indice/indice.jl", "indice/capitulos.jl", "cursos/editar_curso.jl",
          # (F3: los registros que se editan desde el panel)
          "imagenes/editar.jl", "imagenes/subir.jl", "mapa/editar_itinerarios.jl", "mapa/conceptos_propuestos.jl", "asistente/preguntas.jl",
          "bibliografia/editar.jl",
          # (F4: la verificación de una referencia, desde la página Referencias)
          "bibliografia/actualizar_bibliografia.jl", "bibliografia/verificar.jl",
          # (fase 3 de PLAN.md: la página «Publicar», GitHub Pages; publicar es una tarea, aquí solo su estado)
          "publicacion/github_pages.jl", "publicacion/portal.jl", "edicion/edicion.jl",
          # (y la tarjeta «Primeros pasos» de la página «Estado»: el tutorial del primer día)
          "tutorial/primeros_pasos.jl",
# (el importador de LaTeX: «LaTeX…» en «Escribir» y «＋ Importar de LaTeX…» en «Contenido»; y la migración de un libro
#  entero, paso a paso: la página «Migración desde LaTeX»)
"importar/latex.jl", "importar/migracion.jl",
# (la pieza «Traducciones»: los catálogos de md/idiomas/ frente a los textos del sistema)
"idiomas/traducciones.jl",
# (y las traducciones que propone un modelo, que se revisan en la bandeja)
"idiomas/proponer_traducciones.jl",
# (y las diapositivas que propone un modelo, que se revisan en la bandeja y van a la presentación del capítulo)
"presentaciones/proponer_diapositivas.jl",
# (y las piezas interactivas que propone un modelo, que se ven funcionando en la bandeja y van a su sección)
"piezas/proponer_pieza.jl",
# (y los ejercicios que propone un modelo, ya comprobados, y las observaciones de la revisión crítica: en la bandeja)
"ejercicios/proponer_ejercicios.jl", "revision/revision_critica.jl",
# (y los docstrings que propone un modelo para lo que no lo tiene en las librerías, que van a su sitio en el fichero)
"ayuda/proponer_docstrings.jl",
# (y las prácticas montadas con los bloques de un capítulo, con las explicaciones de un modelo, que van a las prácticas)
"practicas/proponer_practica.jl",
# (y «Buscar en el códice»: conceptos, funciones y texto sin modelo; una pregunta libre, con el modelo del autor)
"buscar/buscar.jl")
    include(joinpath(RAIZ, "herramientas", f))
end
# (los mensajes al AUTOR —errores y avisos que llegan a la página, lo que se escribe en la consola—, en su idioma: ta y tna
#  de Comun. Lo que se ejecuta antes de esta línea —los pasos del arranque, la validación de tareas.json y piezas.json— no
#  los tiene, y sigue en español; las funciones definidas antes sí, porque se llaman después)
using .Comun: ta, tna, ta_luego, ruta_pagina, es_otra_pagina, otras_paginas
herramienta(f) = try f() catch e; error(sprint(showerror, e)) end
"«Migración desde LaTeX»: los pasos y su estado (con lo que solo sabe el panel: piezas desfasadas, bandeja y git)."
function estado_migracion()
    E = estado()
    piezas = try estado_piezas(E)["estados"] catch; nothing end
    desfasadas = piezas === nothing ? nothing : count(((k, v),) -> !(k in ("git", "web")) && !(v["estado"] in ("aldia", "fuente")), piezas)
    bandeja = try length(datos_bandeja()["elementos"]) catch; nothing end
    return herramienta(() -> MigracionLatex.estado(RAIZ; desfasadas, bandeja, git_cambios = get(E["git"], "cambios", nothing)))
end
"«Contenido → ＋ Importar de LaTeX…»: el fichero (.tex o .zip, en base64) a una carpeta temporal y, de él, capítulos nuevos."
function importar_latex(datos)
    nombre = basename(String(get(datos, "nombre", "documento.tex")))
    ext = lowercase(splitext(nombre)[2])
    ext in (".tex", ".zip") || error(ta("tiene que ser un .tex o un .zip con el proyecto"))
    dir = mktempdir()
    try
        f = joinpath(dir, ext == ".zip" ? "proyecto.zip" : nombre)
        write(f, base64decode(String(datos["datos"])))
        parte = get(datos, "parte", nothing)
        dividir = get(datos, "dividir", "capitulos")
        dividir = dividir isa Bool ? dividir : string(dividir)
        (dividir isa Bool || dividir in ("capitulos", "secciones", "no")) || error(ta("dividir: capitulos, secciones o no"))
        return ImportarLatex.importar(RAIZ, f; dividir, titulo = String(get(datos, "titulo", "")),
                                      prefijo = String(get(datos, "prefijo", "")),
                                      parte = parte isa Integer ? parte : nothing, segundo_plano = true)
    finally
        rm(dir; recursive = true, force = true)
    end
end
# (con las OTRAS páginas del códice, las que no son capítulos —la portada, las de «Recursos»…—: se editan igual)
function indice_del_libro()
    r = herramienta(() -> Indice.leer(RAIZ))
    r["otras"] = try otras_paginas(RAIZ) catch; Any[] end
    return r
end
guardar_indice(datos) = herramienta(() -> Indice.guardar(RAIZ, datos))
cursos_del_libro() = herramienta(() -> EditarCurso.leer(RAIZ))
guardar_curso(curso) = herramienta(() -> EditarCurso.guardar(RAIZ, curso))
# El repositorio (commit + push y «traer lo del otro ordenador»): herramientas/repositorio/repositorio.jl, en este proceso
include(joinpath(RAIZ, "herramientas", "repositorio", "repositorio.jl"))

# ── «ACERCA DE» (menú «Ayuda»): el sistema que mantiene el códice (su nombre, de sistema.toml), qué versión tiene este
#    libro (herramientas/sistema_instalado.json, que escriben nuevo_libro y actualizar_sistema), el códice y sus licencias ──
function acerca()
    conf = configuracion_libro(RAIZ)
    toml = joinpath(RAIZ, "sistema.toml")
    nombre = isfile(toml) ? string(get(get(TOML.parsefile(toml), "sistema", Dict()), "nombre", "")) : ""
    reg = joinpath(RAIZ, "herramientas", "sistema_instalado.json")
    instalado = isfile(reg) ? JSON.parsefile(reg) : Dict()
    commit = try strip(read(pipeline(`git -C $RAIZ rev-parse --short HEAD`; stderr = devnull), String)) catch; "" end
    d(s, k) = string(dato(conf, s, k, ""))
    return Dict("sistema" => nombre, "repositorio_del_sistema" => !isfile(reg),
                "version" => isfile(reg) ? string(get(instalado, "origen_commit", "")) : commit,
                "fecha" => isfile(reg) ? string(get(instalado, "fecha", "")) : "",
                "libro" => Dict("titulo" => d("libro", "titulo"), "autor" => d("libro", "autor"), "anio" => d("libro", "anio"),
                                "licencia_textos" => d("libro", "licencia_textos"), "licencia_codigo" => d("libro", "licencia_codigo"),
                                "web" => d("web", "url")),
                "julia" => string(VERSION), "puerto" => PUERTO, "carpeta" => RAIZ)
end

# ── EL EDITOR DE CAPÍTULOS (página «Escribir»; PLAN.md §3, fase 2): herramientas/editor/editor.jl, en este proceso ──
paso_arranque("Cargando el editor de capítulos…", "editor")
include(joinpath(RAIZ, "herramientas", "editor", "editor.jl"))
# (y su ASISTENTE: aclarar, un ejemplo, la redacción, la notación… de un trozo, con el modelo del autor; PLAN.md §10.13 c)
include(joinpath(RAIZ, "herramientas", "editor", "asistente_escribir.jl"))
# La VISTA PREVIA: un iframe con /vista/Temas/<capítulo>/index.html (o /vista/<ruta> de otra página del códice), que es
# la página del códice (markdeep la dibuja en el navegador) pero con el BORRADOR del editor en lugar del fichero; lo
# demás (md/, imágenes, salidas guardadas) se sirve del disco, como en /libro/. Los borradores viven en memoria: ruta →
# página entera (cabecera + texto).
const BORRADORES = Dict{String, String}()
capitulo_rel(carpeta) = try ruta_pagina(RAIZ, carpeta) catch; "" end     # (un capítulo u otra página: Comun/paginas.jl)
function vista(objetivo)
    ruta = String(first(split(objetivo, '?')))
    rel_ = HTTP.URIs.unescapeuri(replace(ruta, r"^/vista/?" => ""))
    html = get(BORRADORES, rel_, nothing)
    if html === nothing
        r = fichero_libro("/libro/" * rel_)
        (r.status == 200 && (occursin(r"^Temas/[^/]+/index\.html$", rel_) || es_otra_pagina(RAIZ, rel_))) || return r
        html = String(r.body)
    end
    # (?marcas=1: «Editar sobre la página», cada bloque con su marca invisible: Editor.marcar)
    if get(HTTP.URIs.queryparams(HTTP.URI(objetivo)), "marcas", "") == "1"
        cabecera, cuerpo = Editor.partir(replace(html, "\r\n" => "\n"))
        html = cabecera * Editor.marcar(cuerpo)
    end
    # (los bloques ejecutables buscan su servidor en el origen de la página si es local: aquí sería el panel. Se les
    # dice el del códice; si no está en marcha, enseñan los resultados guardados)
    p = puerto_libro()
    servidor = "<script>window.LIBRO_SERVIDOR = 'http://127.0.0.1:$(p === nothing ? 1 : p)';</script>"
    return HTTP.Response(200, ["Content-Type" => "text/html; charset=utf-8", "Cache-Control" => "no-store"], servidor * html)
end
function leer_capitulo(carpeta)
    r = herramienta(() -> Editor.leer(RAIZ, carpeta))
    r["ayudas"] = herramienta(() -> Editor.ayudas(RAIZ, r["texto"]))
    r["avisos"] = herramienta(() -> Editor.comprobar(RAIZ, r["texto"]))
    r["lenguaje"] = first(first(lenguajes_codigo(RAIZ)))     # (el principal: el del botón «Código ejecutable»)
    delete!(BORRADORES, capitulo_rel(carpeta))
    return r
end
function editar_capitulo(datos)
    accion, carpeta = String(get(datos, "accion", "")), String(get(datos, "carpeta", ""))
    texto = String(get(datos, "texto", ""))
    if accion == "borrador"                                  # la vista previa de lo que se está escribiendo
        BORRADORES[capitulo_rel(carpeta)] = herramienta(() -> Editor.documento(RAIZ, carpeta, texto))
        return Dict("ok" => true, "avisos" => herramienta(() -> Editor.comprobar(RAIZ, texto)),
                    "ayudas" => herramienta(() -> Editor.ayudas(RAIZ, texto)))
    elseif accion == "guardar"
        r = herramienta(() -> Editor.guardar(RAIZ, datos))
        delete!(BORRADORES, capitulo_rel(carpeta))
        return r
    end
    error(ta("acción desconocida: {accion}"; accion = accion))
end
function version_antigua(carpeta, commit)
    contenido = herramienta(() -> Repositorio.version(RAIZ, capitulo_rel(carpeta), commit))
    return Dict("texto" => herramienta(() -> Editor.partir(contenido)[2]))
end
# Las propuestas de conceptos del mapa (las propone un LLM; el autor las acepta): herramientas/mapa/conceptos_propuestos.jl
estado_conceptos() = herramienta(() -> ConceptosPropuestos.estado(RAIZ))
pendientes_conceptos() = herramienta(() -> ConceptosPropuestos.pendientes(RAIZ))
editar_conceptos(orden) = herramienta(() -> ConceptosPropuestos.editar(RAIZ, orden))

datos_configuracion() = Dict("libro" => herramienta(() -> EditarConfiguracion.leer(RAIZ)),
                             "llm" => herramienta(() -> ConfiguracionLLM.estado(RAIZ)))
function guardar_configuracion(datos)
    objeto = String(get(datos, "objeto", ""))
    objeto == "libro" ? herramienta(() -> EditarConfiguracion.guardar(RAIZ, datos["cambios"])) :
    objeto == "llm"   ? herramienta(() -> ConfiguracionLLM.guardar(RAIZ, datos["cambios"])) : error(ta("objeto desconocido: {objeto}"; objeto = objeto))
end

# ── El servidor ─────────────────────────────────────────────────────────────────
# Las páginas del panel (PLAN_PANEL.md, fase 7): la portada es «Estado»; las tareas sueltas, en «Herramientas».
# Todas llevan la misma barra de navegación (nav.js).
const PAGINAS_PANEL = Dict("/" => "estado.html", "/index.html" => "estado.html", "/estado" => "estado.html",
                           "/tareas" => "herramientas.html", "/revisiones" => "revisar.html", "/publicar" => "publicar.html",
                           "/cursos" => "cursos.html", "/contenido" => "indice.html", "/configuracion" => "configuracion.html",
                           "/itinerarios" => "itinerarios.html", "/autoevaluacion" => "autoevaluacion.html",
                           "/referencias" => "referencias.html", "/imagenes" => "imagenes.html",
                           "/presentacion" => "presentacion.html", "/escribir" => "escribir.html", "/acerca" => "acerca.html",
                           "/migracion" => "migracion.html", "/buscar" => "buscar.html",
                           # (los nombres de antes de reordenar la barra, 30-11-2026: siguen valiendo)
                           "/herramientas" => "herramientas.html", "/revisar" => "revisar.html", "/indice" => "indice.html")
# Los scripts comunes de las páginas (sin clave: no llevan datos)
const SCRIPTS_PANEL = Dict("/nav.js" => "nav.js", "/guia.js" => "guia.js")
json(x; estado = 200) = HTTP.Response(estado, ["Content-Type" => "application/json; charset=utf-8"], JSON.json(Comun.json_llano(x)))

function atender(req::HTTP.Request)
    HTTP.header(req, "Host", "") in ("127.0.0.1:$PUERTO", "localhost:$PUERTO") || return HTTP.Response(403, ta("Host no permitido"))
    ruta = String(first(split(req.target, '?')))
    # (la página de arranque pregunta esto hasta que el panel ha preparado su primera respuesta: entonces se va a él)
    ruta == "/arranque" && return json(Dict("listo" => PANEL_LISTO[]))
    if haskey(PAGINAS_PANEL, ruta)
        fichero = joinpath(@__DIR__, PAGINAS_PANEL[ruta])
        html = replace(read(fichero, String), "__CLAVE__" => CLAVE)
        # (en el idioma del AUTOR, su preferencia personal, que el Scriptorium puede cambiar con el panel abierto:
        #  md/idioma.js y el catálogo del panel, herramientas/idiomas/; diseno/PLAN_IDIOMAS.md, fase 2)
        Comun.Idioma.al_dia_autor!(RAIZ)
        html = Comun.Idioma.con_idioma_autor(html, "/libro/md/idioma.js", ["/libro/herramientas/idiomas/"])
        return HTTP.Response(200, ["Content-Type" => "text/html; charset=utf-8", "Cache-Control" => "no-store"], html)
    elseif haskey(SCRIPTS_PANEL, ruta)               # la barra de navegación y los pasos de «Cómo funciona»
        js = read(joinpath(@__DIR__, SCRIPTS_PANEL[ruta]), String)
        # (la barra lleva el título del códice, de libro.toml: con varios códices, se sabe en cuál está cada panel)
        if occursin("\"__LIBRO__\"", js)
            conf = configuracion_libro(RAIZ)
            # (y, si lo ha abierto el Scriptorium —biblioteca/biblioteca.jl, en el repositorio del sistema—, la vuelta a ella)
            biblioteca = get(ENV, "BIBLIOTECA_URL", "")
            occursin(r"^http://127\.0\.0\.1:\d+/$", biblioteca) || (biblioteca = "")
            js = replace(js, "\"__LIBRO__\"" => JSON.json(Dict("titulo" => string(dato(conf, "libro", "titulo")),
                                                                 "clave" => string(dato(conf, "libro", "nombre_clave", "")),
                                                                 "biblioteca" => biblioteca)))
        end
        return HTTP.Response(200, ["Content-Type" => "text/javascript; charset=utf-8", "Cache-Control" => "no-store"], js)
    elseif ruta == "/quien"                          # de qué libro es este panel (para que otro panel del mismo códice lo encuentre)
        # (y su proceso: el Scriptorium lo usa para CERRAR el panel, que no se para al cerrar su pestaña)
        return json(Dict("libro" => ID_LIBRO, "titulo" => string(dato(configuracion_libro(RAIZ), "libro", "titulo")),
                         "pid" => getpid()))
    elseif ruta == "/tutorial" || startswith(ruta, "/tutorial/")   # el tutorial del sistema, publicado ([portal] tutorial de sistema.toml)
        # (/tutorial/Temas/<Capítulo>/index.html#ancla lleva a esa página; el ancla la conserva el navegador)
        resto = ruta == "/tutorial" ? "" : ruta[length("/tutorial/")+1:end]
        occursin(r"^[A-Za-z0-9_./-]*$", resto) && !occursin("..", resto) || return HTTP.Response(404)
        base = direccion_tutorial()
        isempty(base) && return HTTP.Response(404)
        return HTTP.Response(302, ["Location" => base * resto])
    elseif startswith(ruta, "/libro")                # el códice, en solo lectura (mapa y cursos de los itinerarios)
        return fichero_libro(ruta)
    elseif startswith(ruta, "/vista/")               # la vista previa del editor (con el borrador)
        return vista(req.target)
    elseif ruta == "/descargar/publicar.zip"         # «Publicar»: el zip de la web, para subirlo a un servidor propio
        # (un enlace no puede llevar la cabecera de la clave: va en la dirección)
        get(HTTP.URIs.queryparams(HTTP.URI(req.target)), "clave", "") == CLAVE || return HTTP.Response(403, ta("Falta la clave del panel"))
        z = joinpath(RAIZ, "publicar.zip")
        isfile(z) || return HTTP.Response(404, ta("No hay publicar.zip: prepáralo antes"))
        nombre = string(dato(configuracion_libro(RAIZ), "libro", "nombre_clave", "libro")) * "-web.zip"
        return HTTP.Response(200, ["Content-Type" => "application/zip", "Content-Disposition" => "attachment; filename=\"$nombre\"",
                                   "Cache-Control" => "no-store"], read(z))
    elseif ruta == "/imagen"                         # las miniaturas (solo imágenes del registro)
        return imagen(get(HTTP.URIs.queryparams(HTTP.URI(req.target)), "ruta", ""))
    end
    startswith(ruta, "/api/") || return HTTP.Response(404)
    HTTP.header(req, "X-Panel-Clave", "") == CLAVE || return HTTP.Response(403, ta("Falta la clave del panel"))
    try
        if ruta == "/api/estado"
            return json(estado())
        elseif ruta == "/api/tareas"
            # (los textos de tareas.json y piezas.json, en el idioma del autor: Traducciones.traducir_definiciones)
            return json(Traducciones.traducir_definiciones([Dict("id" => t.id, "seccion" => t.seccion, "titulo" => t.titulo, "cuando" => t.cuando,
                              "duracion" => t.duracion, "parametros" => t.parametros) for t in TAREAS]))
        elseif ruta == "/api/imagenes"
            return json(leer_creditos())
        elseif ruta == "/api/itinerarios" && req.method == "GET"    # (POST, más abajo: editar)
            return json(datos_itinerarios())
        elseif ruta == "/api/resumenes"
            return json(datos_resumenes())
        elseif ruta == "/api/referencias"
            return json(datos_referencias())
        elseif ruta == "/api/piezas_estado"                       # las piezas y el estado de cada una (reglas.jl)
            r = estado_piezas()
            r["piezas"] = Traducciones.traducir_definiciones(r["piezas"])
            return json(r)
        elseif ruta == "/api/bandeja" && req.method == "GET"      # la bandeja de revisión (POST, más abajo: marcar)
            return json(datos_bandeja())
        elseif ruta == "/api/plan_al_dia"                         # «Poner al día»: las tareas que arreglan lo desfasado, en orden
            return json(Traducciones.traducir_definiciones(plan_al_dia()))
        elseif ruta == "/api/piezas"                              # las piezas del códice y sus dependencias (maqueta)
            return HTTP.Response(200, ["Content-Type" => "application/json; charset=utf-8"], JSON.json(Traducciones.traducir_definiciones(leer_piezas())))
        elseif ruta == "/api/preguntas" && req.method == "GET"      # (POST, más abajo: editar una)
            c = get(HTTP.URIs.queryparams(HTTP.URI(req.target)), "capitulo", "")
            return json(isempty(c) ? estado_preguntas() : registro_preguntas(c))
        elseif ruta == "/api/cursos" && req.method == "GET"         # los cursos, las unidades del códice y el catálogo
            return json(cursos_del_libro())
        elseif ruta == "/api/repositorio" && req.method == "GET"    # qué se guardaría (?red=1: antes pregunta a GitHub)
            red = get(HTTP.URIs.queryparams(HTTP.URI(req.target)), "red", "") == "1"
            return json(herramienta(() -> Repositorio.estado(RAIZ; red)))
        elseif ruta == "/api/indice" && req.method == "GET"         # el índice y las carpetas de Temas/ (indice.py leer)
            return json(indice_del_libro())
        elseif ruta == "/api/configuracion" && req.method == "GET"  # libro.toml y llm.toml (sin la clave)
            return json(datos_configuracion())
        elseif ruta == "/api/libro" && req.method == "GET"        # el servidor del códice: ¿en marcha?, su salida
            return json(estado_libro())
        elseif ruta == "/api/capitulo" && req.method == "GET"     # el editor: el texto de un capítulo (POST: borrador, guardar)
            return json(leer_capitulo(get(HTTP.URIs.queryparams(HTTP.URI(req.target)), "carpeta", "")))
        elseif ruta == "/api/primeros_pasos"                      # «Estado»: los primeros pasos, marcados por lo que ya tiene el códice
            r = herramienta(() -> PrimerosPasos.estado(RAIZ))
            r["libro"] = ID_LIBRO
            return json(r)
        elseif ruta == "/api/acerca"                              # «Acerca de»: el sistema, su versión en este códice, licencias
            return json(acerca())
        elseif ruta == "/api/portal"                              # «Publicar»: ¿tiene ficha publicada?, ¿está en el portal?
            return json(herramienta(() -> PortalLibros.estado(RAIZ)))
        elseif ruta == "/api/github_pages"                        # «Publicar»: el repositorio de GitHub y la dirección de su web
            return json(herramienta(() -> PaginasGitHub.estado(RAIZ)))
        elseif ruta == "/api/version_citable"                     # «Publicar»: la versión de GitHub que archiva Zenodo
            return json(herramienta(() -> PaginasGitHub.version(RAIZ)))
        elseif ruta == "/api/publicacion"                         # «Publicar»: ¿hay publicar/ y publicar.zip, y de cuándo?
            z, d = joinpath(RAIZ, "publicar.zip"), joinpath(RAIZ, "publicar", Publicar.MARCA)
            return json(Dict("carpeta" => isfile(d) ? fecha(mtime(d)) : nothing, "zip" => isfile(z) ? fecha(mtime(z)) : nothing,
                             "zip_mb" => isfile(z) ? round(filesize(z) / 1e6; digits = 1) : 0))
        elseif ruta == "/api/migracion" && req.method == "GET"    # «Migración desde LaTeX»: los pasos y su estado
            return json(estado_migracion())
        elseif ruta == "/api/migracion_resumen"                   # (la tarjeta de «Estado»: sin las piezas, que ya calcula ella)
            return json(herramienta(() -> MigracionLatex.estado(RAIZ)))
        elseif ruta == "/api/latex" && req.method == "GET"        # cómo va la conversión de dibujos TikZ de una importación
    return json(ImportarLatex.ESTADO)
elseif ruta == "/api/imagenes_capitulo"                   # las imágenes que ya tiene un capítulo (su img/)
            c = get(HTTP.URIs.queryparams(HTTP.URI(req.target)), "carpeta", "")
            return json(herramienta(() -> SubirImagen.del_capitulo(RAIZ, c)))
        elseif ruta == "/api/asistente" && req.method == "GET"    # el asistente de «Escribir»: ¿hay modelo?, o cómo va una petición
            id = get(HTTP.URIs.queryparams(HTTP.URI(req.target)), "id", "")
            return json(isempty(id) ? herramienta(() -> AsistenteEscribir.disponible(RAIZ)) : herramienta(() -> AsistenteEscribir.estado(id)))
        elseif ruta == "/api/buscar" && req.method == "GET"      # «Buscar»: lo encontrado (q), ¿hay modelo? (modelo), o cómo va una pregunta (id)
            q = HTTP.URIs.queryparams(HTTP.URI(req.target))
            return json(haskey(q, "id") ? herramienta(() -> BuscarCodice.estado(q["id"])) :
                        haskey(q, "modelo") ? herramienta(() -> BuscarCodice.disponible(RAIZ)) :
                        herramienta(() -> BuscarCodice.buscar(RAIZ, get(q, "q", ""))))
        elseif ruta == "/api/historial"                           # las versiones guardadas de un capítulo
            c = get(HTTP.URIs.queryparams(HTTP.URI(req.target)), "carpeta", "")
            return json(herramienta(() -> Repositorio.historial(RAIZ, capitulo_rel(c))))
        elseif ruta == "/api/version" && req.method == "GET"      # el texto de un capítulo en una versión guardada
            q = HTTP.URIs.queryparams(HTTP.URI(req.target))
            return json(version_antigua(get(q, "carpeta", ""), get(q, "commit", "")))
        elseif ruta == "/api/salida"
            q = HTTP.URIs.queryparams(HTTP.URI(req.target))
            return json(informe(parse(Int, get(q, "desde", "0"))))
        end
        req.method == "POST" || return HTTP.Response(405)
        datos = JSON.parse(String(req.body))
        if ruta == "/api/ejecutar"
            lanzar(String(datos["id"]), get(datos, "parametros", Dict{String, Any}()))
            return json(Dict("ok" => true))
        elseif ruta == "/api/detener"
            activa() && kill(ACTUAL[].proceso)
            return json(Dict("ok" => true))
        elseif ruta == "/api/imagen"
            return json(guardar_credito(String(datos["ruta"]), datos["cambios"]))
        elseif ruta == "/api/itinerarios"
            return json(editar_itinerarios(datos))
        elseif ruta == "/api/referencia"
            return json(editar_referencia(datos))
        elseif ruta == "/api/preguntas"
            return json(editar_pregunta(datos))
        elseif ruta == "/api/cursos"                              # guardar un curso.json (después, la tarea «cursos»)
            accion = String(get(datos, "accion", ""))
            accion == "comprobar" && return json(herramienta(() -> EditarCurso.comprobar(RAIZ, datos["curso"])))   # (lo que quita: avisos del mapa)
            accion == "guardar" || error(ta("acción desconocida"))
            return json(guardar_curso(datos["curso"]))
        elseif ruta == "/api/repositorio"                         # guardar (commit + push) o traer (git al-dia)
            activa() && error(ta("hay una tarea en marcha: espera a que termine antes de tocar el repositorio"))
            accion = String(get(datos, "accion", ""))
            return json(accion == "guardar" ? herramienta(() -> Repositorio.guardar(RAIZ, Dict("mensaje" => get(datos, "mensaje", ""), "huella" => get(datos, "huella", "")))) :
                        accion == "traer" ? herramienta(() -> Repositorio.traer(RAIZ)) : accion == "subir" ? herramienta(() -> Repositorio.subir(RAIZ)) :
                        accion == "conectar" ? herramienta(() -> Repositorio.conectar(RAIZ, get(datos, "url", ""))) :
                        error(ta("acción desconocida: {accion}"; accion = accion)))
        elseif ruta == "/api/capitulo"                            # el editor: vista previa del borrador o guardar
            return json(editar_capitulo(datos))
        elseif ruta == "/api/asistente"                           # el asistente de «Escribir»: pedir, el texto para un chat, comprobar…
            accion = String(get(datos, "accion", ""))
            return json(accion == "pedir" ? herramienta(() -> AsistenteEscribir.pedir!(RAIZ, datos["datos"])) :
                        accion == "peticion" ? herramienta(() -> AsistenteEscribir.peticion(RAIZ, datos["datos"])) :
                        accion == "respuesta" ? herramienta(() -> AsistenteEscribir.responder_a(RAIZ, datos["datos"])) :
                        accion == "comprobar" ? herramienta(() -> AsistenteEscribir.comprobar(RAIZ, datos["datos"])) :
                        accion == "cancelar" ? AsistenteEscribir.cancelar!(String(get(datos, "id", ""))) :
                        error(ta("acción desconocida: {accion}"; accion = accion)))
        elseif ruta == "/api/buscar"                              # «Buscar»: una pregunta al modelo, el texto para un chat, la respuesta pegada…
            accion, pregunta = String(get(datos, "accion", "")), String(get(datos, "pregunta", ""))
            return json(accion == "preguntar" ? herramienta(() -> BuscarCodice.preguntar!(RAIZ, pregunta)) :
                        accion == "peticion" ? herramienta(() -> BuscarCodice.peticion(RAIZ, pregunta)) :
                        accion == "respuesta" ? herramienta(() -> BuscarCodice.responder_a(RAIZ, pregunta, String(get(datos, "texto", "")))) :
                        accion == "cancelar" ? BuscarCodice.cancelar!(String(get(datos, "id", ""))) :
                        error(ta("acción desconocida: {accion}"; accion = accion)))
        elseif ruta == "/api/imagen_subir"                        # el editor: añadir una imagen al capítulo (y a los créditos)
            return json(herramienta(() -> SubirImagen.subir(RAIZ, datos)))
        elseif ruta == "/api/version"                             # «Guardar versión»: commit local (sin subir)
            activa() && error(ta("hay una tarea en marcha: espera a que termine antes de guardar una versión"))
            return json(herramienta(() -> Repositorio.guardar_version(RAIZ, get(datos, "mensaje", ""))))
        elseif ruta == "/api/capitulos"                           # «Contenido»: capítulo nuevo, renombrar su carpeta, retirarlo
            activa() && error(ta("hay una tarea en marcha: espera a que termine"))
            accion = String(get(datos, "accion", ""))
            return json(accion == "nuevo" ? herramienta(() -> Capitulos.nuevo(RAIZ, datos)) :
                        accion == "renombrar" ? herramienta(() -> Capitulos.renombrar(RAIZ, String(datos["carpeta"]), String(datos["nueva"]);
                                                                                     aplicar = get(datos, "aplicar", false) === true)) :
                        accion == "retirar" ? herramienta(() -> Capitulos.retirar(RAIZ, String(datos["carpeta"]))) :
                        error(ta("acción desconocida: {accion}"; accion = accion)))
        elseif ruta == "/api/migracion"                           # «Migración desde LaTeX»: confirmar un paso, probar, importar…
            accion = String(get(datos, "accion", ""))
            accion in ("probar", "importar", "regenerar") && activa() && error(ta("hay una tarea en marcha: espera a que termine"))
            return json(herramienta(() -> MigracionLatex.editar(RAIZ, datos)))
        elseif ruta == "/api/latex"                               # de LaTeX: un trozo (el editor) o un documento (capítulos nuevos)
    accion = String(get(datos, "accion", ""))
    accion == "convertir" && return json(herramienta(() -> ImportarLatex.fragmento(RAIZ, String(datos["carpeta"]), String(datos["tex"]))))
    accion == "importar" || error(ta("acción desconocida: {accion}"; accion = accion))
    activa() && error(ta("hay una tarea en marcha: espera a que termine"))
    return json(herramienta(() -> importar_latex(datos)))
elseif ruta == "/api/indice"                              # guardar el índice y reescribir la portada
            return json(guardar_indice(datos))
        elseif ruta == "/api/configuracion"                       # guardar libro.toml o llm.toml
            return json(guardar_configuracion(datos))
        elseif ruta == "/api/bandeja"                             # marcar como revisado, quitar o deshacer (bandeja.jl)
            return json(get(datos, "deshacer", false) === true ? desmarcar_bandeja(String(datos["tipo"]), String(datos["clave"]), String(get(datos, "accion", "revisado"))) : marcar_bandeja(datos))
        elseif ruta == "/api/huella"                              # «✓ Sigue valiendo» (huellas.jl)
            return json(confirmar_huella(String(datos["clave"])))
        elseif ruta == "/api/verificar_referencia"
            return json(verificar_referencia(String(datos["id"]), get(datos, "completar", false) === true))
        elseif ruta == "/api/libro"                               # arrancar, parar o reiniciar el servidor del códice
            accion = String(get(datos, "accion", ""))
            return json(accion == "arrancar" ? arrancar_libro() : accion == "parar" ? parar_libro() :
                        accion == "reiniciar" ? reiniciar_libro() : error(ta("acción desconocida: {accion}"; accion = accion)))
        elseif ruta == "/api/abrir"
            abrir(String(datos["ruta"]), String(get(datos, "con", "code")))
            return json(Dict("ok" => true))
        end
        return HTTP.Response(404)
    catch e
        return json(Dict("error" => sprint(showerror, e)); estado = 400)
    end
end

# ¿Ya hay algo en el puerto? Sin puerto pedido, solo pasa si es el panel de ESTE códice, abierto en otra ventana (el de
# otro códice se salta: este se abre en el siguiente libre). Se dice claro, en vez del error de HTTP
if Arranque.puerto() == 0 && !puerto_libre(PUERTO)     # (con la página de arranque, el puerto es suyo hasta ahora)
    mio = something(preguntar_puerto(PUERTO, "/quien"), Dict())
    println(get(mio, "libro", "") == ID_LIBRO ?
        ta("El panel de este códice ya está abierto en el puerto {puerto} (busca su ventana)."; puerto = PUERTO) * "\n" *
        "  · " * ta("Se abre ahora en el navegador: {url}"; url = "http://127.0.0.1:$PUERTO") * "\n" *
        "  · " * ta("Si has actualizado el panel y quieres la versión nueva, cierra esa ventana y vuelve a arrancarlo.") :
        ta("Ya hay un programa escuchando en el puerto {puerto} (¿el panel de otro códice, o uno anterior que no dice de qué\nlibro es?)."; puerto = PUERTO) * "\n" *
        "  · " * ta("Arranca este sin puerto (busca uno libre) o en otro:  panel.bat 8201   (julia herramientas/panel/panel.jl 8201)"))
    get(mio, "libro", "") == ID_LIBRO && get(ENV, "CODICE_NO_NAVEGADOR", "") in ("", "0") && Sys.iswindows() &&
        run(`cmd /c start "" http://127.0.0.1:$PUERTO/`; wait = false)
    exit(1)
end
let t = strip(replace(replace(string(dato(configuracion_libro(RAIZ), "libro", "titulo", "")), r"<[^>]*>" => " "), r"\s+" => " "))
    # (de qué códice es esta ventana, en su título: si hay varias abiertas, se sabe cuál cerrar)
    stdout isa Base.TTY && (Sys.iswindows() ? ccall((:SetConsoleTitleW, "kernel32"), stdcall, Cint, (Cwstring,), ta("Panel: {titulo}"; titulo = t)) :
                                              print(stdout, "\e]0;", ta("Panel: {titulo}"; titulo = t), "\a"))
    println(ta("Panel de mantenimiento del códice «{titulo}» en {url}  (Ctrl+C para cerrarlo)"; titulo = t, url = "http://127.0.0.1:$PUERTO"))
end
const PANEL_LISTO = Ref(false)
const PAGINA_ARRANQUE = Arranque.abierta()
# (la primera respuesta, aquí mismo: prepara lo que atiende una petición, y así no la paga
#  la primera página que se abre ni el Scriptorium, que pregunta /quien con poca paciencia y lo daría por no arrancado;
#  la página de arranque, que ya la ve como fase en curso, espera su respuesta mientras tanto)
paso_arranque("Preparando la primera respuesta del panel…", "primera")
Arranque.terminar()                  # (deja el puerto, en el que estaba la página de arranque, al panel de verdad)
servidor = HTTP.serve!(atender, "127.0.0.1", PUERTO)
try
    HTTP.get("http://127.0.0.1:$PUERTO/quien"; readtimeout = 300, retry = false)
    HTTP.get("http://127.0.0.1:$PUERTO/"; readtimeout = 300, retry = false)
catch
end
PANEL_LISTO[] = true
println("· Panel listo."); flush(stdout)
try
    # CODICE_NO_NAVEGADOR (como el servidor del códice): no abrir el navegador; ni si ya está la página de arranque, que se
    # va sola al panel
    get(ENV, "CODICE_NO_NAVEGADOR", "") in ("", "0") || error("sin navegador")
    PAGINA_ARRANQUE && error("ya está abierta")
    Sys.iswindows() ? run(`cmd /c start "" http://127.0.0.1:$PUERTO/`; wait = false) :
    Sys.isapple() ? run(`open http://127.0.0.1:$PUERTO/`; wait = false) : run(`xdg-open http://127.0.0.1:$PUERTO/`; wait = false)
catch
end
isinteractive() || wait(servidor)
