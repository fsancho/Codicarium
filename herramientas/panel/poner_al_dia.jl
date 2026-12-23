#=
poner_al_dia.jl — «⟳ Poner al día» sin abrir el panel: rehace lo desfasado del códice, en orden

    julia --project=Julia/Servidor herramientas/panel/poner_al_dia.jl              (el códice de esta carpeta)
    julia --project=Julia/Servidor herramientas/panel/poner_al_dia.jl <códice>     (otro: su carpeta)
    … --ver        solo dice qué haría (el plan), sin ejecutar nada
    … --llm        también los pasos que usan un modelo de lenguaje (sin él, se dicen y se saltan, como en el panel,
                   que los propone desmarcados)
    … --json       el plan (con --ver) o lo que queda al acabar, en una línea «JSON: {…}» (pasos, a_mano,
                   para_el_autor), para otro programa (el Scriptorium)

No calcula nada por su cuenta: se lo pide al PANEL DEL CÓDICE (el que esté abierto o, si no hay ninguno, uno que arranca
sin navegador y cierra al acabar), que es quien sabe qué está desfasado (reglas.jl: /api/plan_al_dia) y quien ejecuta
cada tarea y apunta sus huellas al terminar (/api/ejecutar, /api/salida). Así hace exactamente lo mismo que el botón.
Tras ejecutar el plan, lo vuelve a pedir: un paso puede desfasar otra pieza (p. ej. el paquete regenera la ayuda y la
ayuda desfasa el índice del asistente). Para si una tarea falla o si el plan se repite igual.

Lo que no se rehace solo (guardar en el repositorio, publicar) y lo que espera al autor (revisar) se dice al final.
Desde el repositorio del sistema sirve para cualquier códice (se le da su carpeta): usa el panel de ESE códice.
=#
for (k, v) in collect(ENV); startswith(k, "IAJ_") && !haskey(ENV, "CODICE_" * k[5:end]) && (ENV["CODICE_" * k[5:end]] = v); end
using HTTP, JSON
# (los mensajes, en el idioma del AUTOR: ta de Julia/Servidor/src/idioma.jl, que no tiene dependencias. Las líneas que
#  enseña el Scriptorium —LINEAS_PONER, en biblioteca/biblioteca.jl, que las reconoce por cómo empiezan— siguen en español)
include(joinpath(@__DIR__, "..", "..", "Julia", "Servidor", "src", "idioma.jl"))
using .Idioma: ta
Idioma.cargar_autor!(normpath(joinpath(@__DIR__, "..", "..")))
const OPCIONES = filter(a -> startswith(a, "--"), ARGS)
const POSICIONALES = filter(a -> !startswith(a, "--"), ARGS)
for o in OPCIONES
    o in ("--ver", "--llm", "--json") || (println(ta("Opción desconocida: {opcion} (valen --ver, --llm y --json)"; opcion = o)); exit(2))
end
const SOLO_VER = "--ver" in OPCIONES
const CON_LLM = "--llm" in OPCIONES
const EN_JSON = "--json" in OPCIONES
const RAIZ = abspath(isempty(POSICIONALES) ? joinpath(@__DIR__, "..", "..") : POSICIONALES[1])
const PANEL_JL = joinpath(RAIZ, "herramientas", "panel", "panel.jl")
isfile(PANEL_JL) || (println(ta("No es un códice (no tiene herramientas/panel/panel.jl): {ruta}"; ruta = RAIZ)); exit(2))

# El identificador del códice (el mismo que da el panel en /quien): de su propia configuracion.jl
include(joinpath(RAIZ, "Julia", "Servidor", "src", "configuracion.jl"))
const ID = identificador_libro(RAIZ)
const TITULO = string(dato(configuracion_libro(RAIZ), "libro", "titulo"))
const PUERTOS_PANEL = 8200:8219

function pedir(p, ruta; clave = "", cuerpo = nothing, espera = 600)
    cab = isempty(clave) ? Pair{String, String}[] : ["X-Panel-Clave" => clave]
    r = cuerpo === nothing ?
        HTTP.get("http://127.0.0.1:$p$ruta", cab; readtimeout = espera, retry = false, status_exception = false) :
        HTTP.post("http://127.0.0.1:$p$ruta", vcat(cab, ["Content-Type" => "application/json"]), JSON.json(cuerpo);
                  readtimeout = espera, retry = false, status_exception = false)
    r.status == 200 || error(ta("el panel responde {estado} a {ruta}: {respuesta}"; estado = r.status, ruta = ruta, respuesta = String(r.body)))
    return String(r.body)
end

"El puerto del panel de ESTE códice que ya esté abierto, o `nothing`."
function panel_abierto()
    for p in PUERTOS_PANEL
        q = try JSON.parse(pedir(p, "/quien"; espera = 3)) catch; nothing end
        q isa AbstractDict && get(q, "libro", "") == ID && return p
    end
    return nothing
end

# ── El panel: el abierto o uno propio (sin navegador), que se cierra al acabar ──
proceso = nothing
puerto = panel_abierto()
if puerto === nothing
    println("Arrancando el panel de «$TITULO» (sin navegador; la primera vez tarda)…")
    registro = tempname() * "-panel.log"
    entorno = merge(Dict(ENV), Dict("CODICE_NO_NAVEGADOR" => "1"))
    global proceso = run(pipeline(Cmd(Cmd(`$(Base.julia_cmd()) -O1 --startup-file=no $PANEL_JL`; dir = RAIZ); env = entorno);
                                  stdout = registro, stderr = registro); wait = false)
    t0 = time()
    while puerto === nothing
        process_running(proceso) || (println(ta("El panel no ha arrancado. Su salida:"), "\n", read(registro, String)); exit(1))
        time() - t0 > 900 && (kill(proceso); println(ta("El panel no responde tras 15 minutos.")); exit(1))
        sleep(2)
        global puerto = panel_abierto()
    end
    atexit(() -> (process_running(proceso) && kill(proceso)))
else
    println("Usando el panel de «$TITULO» que ya está abierto (puerto $puerto).")
end
# La clave de su API: la lleva la página del panel (es lo que hace la propia página)
const CLAVE = let m = match(r"const CLAVE = '([^']+)'", pedir(puerto, "/"))
    m === nothing && error(ta("no encuentro la clave del panel en su página"))
    m.captures[1]
end
api(ruta; cuerpo = nothing) = JSON.parse(pedir(puerto, "/api/" * ruta; clave = CLAVE, cuerpo))

"Ejecuta un paso en el panel, enseñando su salida; devuelve su código de salida."
function ejecutar(paso)
    api("salida")["activa"] && error(ta("el panel ya está ejecutando una tarea: espera a que acabe"))
    api("ejecutar"; cuerpo = Dict("id" => paso["tarea"], "parametros" => paso["parametros"]))
    desde = 0
    while true
        sleep(1)
        s = api("salida?desde=$desde")
        texto = s["texto"]
        isempty(texto) || print(replace(texto, r"(?m)^" => "    "))
        desde = s["desde"]
        if !s["activa"] && s["codigo"] !== nothing
            endswith(texto, "\n") || isempty(texto) || println()
            println("    → ", s["codigo"] == 0 ? "hecho" : "ERROR (código $(s["codigo"]))", " en $(s["segundos"]) s")
            return s["codigo"]
        end
    end
end

resumen(p) = "$(p["nombre_pieza"]): $(p["titulo"])  [$(p["problema"])]"

hechos, saltados, fallo = String[], String[], false
plan = api("plan_al_dia")
if SOLO_VER && EN_JSON
    println("JSON: ", JSON.json(Dict(k => plan[k] for k in ("pasos", "a_mano", "para_el_autor"))))
    exit(0)
end
anteriores = Set{String}()
for ronda in 1:6
    pasos = [p for p in plan["pasos"] if CON_LLM || !p["llm"]]
    for p in plan["pasos"]
        p["llm"] && !CON_LLM && !(resumen(p) in saltados) && push!(saltados, resumen(p))
    end
    if isempty(pasos)
        ronda == 1 && println("Nada desfasado que se rehaga solo: «$TITULO» está al día.")
        break
    end
    if SOLO_VER
        println(ta("Plan para poner al día «{titulo}»:"; titulo = TITULO))
        foreach(p -> println("  · ", resumen(p)), pasos)
        break
    end
    claves = Set(p["tarea"] * JSON.json(p["parametros"]) for p in pasos)
    if claves == anteriores
        println("\nEl plan se repite igual tras ejecutarlo: algo no queda al día solo (mira el panel).")
        foreach(p -> println("  · ", resumen(p)), pasos)
        global fallo = true
        break
    end
    global anteriores = claves
    for p in pasos
        println("\n▶ ", resumen(p))
        if ejecutar(p) != 0
            global fallo = true
            break
        end
        push!(hechos, p["titulo"])
    end
    fallo && break
    global plan = api("plan_al_dia")
end

# ── Lo que queda para el autor ──
if !SOLO_VER
    println("\n", fallo ? "Parado: " : "Hecho: ", length(hechos), " paso(s) ejecutado(s).")
end
isempty(saltados) || (println("Con un modelo de lenguaje (no se han ejecutado; repítelo con --llm):");
                      foreach(s -> println("  · ", s), saltados))
for a in plan["a_mano"]
    println("A mano: ", a["nombre_pieza"], ": ", a["problema"])
end
plan["para_el_autor"] > 0 && println("Para revisar (en el panel, «Revisiones»): ", plan["para_el_autor"])
EN_JSON && println("JSON: ", JSON.json(Dict(k => plan[k] for k in ("pasos", "a_mano", "para_el_autor"))))
exit(fallo ? 1 : 0)
