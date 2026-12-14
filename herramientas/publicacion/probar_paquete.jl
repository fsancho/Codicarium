#=
probar_paquete.jl — PRUEBA EL PAQUETE DE PRÁCTICAS como lo usaría un alumno

    julia --project=Julia/Servidor herramientas/publicacion/probar_paquete.jl [<códice>] [opciones]

Descarga el paquete publicado (<web>/descargas/<clave>-practicas.zip), lo descomprime en una carpeta temporal, lo arranca
como el alumno (julia Julia/Servidor/arrancar.jl, sin navegador) y comprueba que:
  1. el servidor del paquete responde en su rango de puertos (8100–8119) con la versión de ESE paquete;
  2. admite peticiones desde la web del códice (como las del navegador del alumno: cabecera Origin);
  3. ejecuta código (un bloque de prueba);
  4. cada servidor acompañante que lleva el paquete ([[servidores]] con `paquete` en libro.toml) responde en su salud.
Después lo cierra todo y borra la carpeta. Dice cuánto ha tardado cada paso y, si algo falla, la salida del arranque.

Opciones:
    --local              el paquete de descargas/ (el último generado), no el publicado
    --julia=<canal>      con otra versión de Julia de juliaup (p. ej. --julia=1.10: `julia +1.10`; tiene que estar
                         instalada: juliaup add 1.10)
    --depot-limpio       con una carpeta de paquetes de Julia vacía (JULIA_DEPOT_PATH temporal): como un ordenador
                         donde nunca se ha usado Julia; descarga e instala todo (tarda mucho más y necesita red)
    --espera=<segundos>  cuánto esperar al servidor (por defecto 900; con --depot-limpio, 3600)

Para lo que no se puede imitar aquí (un proxy, un cortafuegos o los puertos que reserve Windows en otro ordenador), la
salida del arranque de ese ordenador.
=#
isdefined(Main, :Comun) || Base.include(Main, joinpath(@__DIR__, "..", "comun", "Comun.jl"))
using .Comun
using HTTP, JSON, Dates

const OPCIONES = Dict{String, String}()
const POSICIONALES = String[]
for a in ARGS
    if startswith(a, "--")
        k, v = occursin('=', a) ? split(a[3:end], '='; limit = 2) : (a[3:end], "")
        k in ("local", "julia", "depot-limpio", "espera") || (println(ta("Opción desconocida: {opcion}"; opcion = a)); exit(2))
        OPCIONES[k] = v
    else
        push!(POSICIONALES, a)
    end
end
const RAIZ = isempty(POSICIONALES) ? RAIZ_SISTEMA : abspath(POSICIONALES[1])
isfile(joinpath(RAIZ, "libro.toml")) || (println(ta("No es un códice (no tiene libro.toml): {ruta}"; ruta = RAIZ)); exit(2))
const CONF = configuracion_libro(RAIZ)
const TITULO = string(dato(CONF, "libro", "titulo"))
const CLAVE = string(dato(CONF, "libro", "nombre_clave", ""))
const WEB = string(dato(CONF, "web", "url", ""))
const LIMPIO = haskey(OPCIONES, "depot-limpio")
const ESPERA = parse(Int, get(OPCIONES, "espera", LIMPIO ? "3600" : "900"))
const PUERTOS_LIBRO = 8100:8119

function principal()
t_inicio = time()
seg(t) = string(round(Int, time() - t), " s")
fallos = String[]
paso(texto) = (println(texto); flush(stdout))
fallo(texto) = (push!(fallos, texto); paso("  ✗ " * texto))
bien(texto) = paso("  ✓ " * texto)

paso(ta("Prueba del paquete de prácticas de «{titulo}»"; titulo = TITULO) *
     (haskey(OPCIONES, "julia") ? ta(", con Julia {version}"; version = OPCIONES["julia"]) : "") * (LIMPIO ? ta(", sin paquetes de Julia instalados") : ""))
isempty(CLAVE) && (println(ta("libro.toml no tiene [libro] nombre_clave: no hay paquete")); exit(1))

# ── 1. El paquete ──
tmp = mktempdir(; cleanup = false)
zip = joinpath(tmp, "$CLAVE-practicas.zip")
if haskey(OPCIONES, "local")
    origen = joinpath(RAIZ, "descargas", "$CLAVE-practicas.zip")
    isfile(origen) || (println(ta("No hay paquete en descargas/ (genéralo: tarea «Generar el paquete de prácticas»)")); exit(1))
    cp(origen, zip)
    paso(ta("Paquete: {fichero} (local)"; fichero = "descargas/$CLAVE-practicas.zip"))
else
    isempty(WEB) && (println(ta("El códice no tiene web ([web] url): usa --local")); exit(1))
    url = rstrip(WEB, '/') * "/descargas/$CLAVE-practicas.zip"
    t = time()
    r = HTTP.get(url; status_exception = false, readtimeout = 300, retry = false)
    r.status == 200 || (println(ta("No se puede descargar {url} ({estado})"; url = url, estado = r.status)); exit(1))
    write(zip, r.body)
    paso(ta("Paquete descargado de {url} ({mb} MB, {tiempo})"; url = url, mb = round(length(r.body) / 2^20; digits = 1), tiempo = seg(t)))
end
if Sys.iswindows()
    run(`$(joinpath(ENV["SystemRoot"], "System32", "tar.exe")) -xf $zip -C $tmp`)
else
    run(`unzip -q $zip -d $tmp`)
end
PAQUETE = joinpath(tmp, CLAVE)
isdir(PAQUETE) || (println(ta("El zip no tiene la carpeta {carpeta}/"; carpeta = CLAVE)); exit(1))
VERSION_ZIP = let f = joinpath(PAQUETE, "Julia", "Servidor", "VERSION"); isfile(f) ? strip(read(f, String)) : "" end
paso(ta("Versión del paquete: {version}"; version = isempty(VERSION_ZIP) ? ta("(sin fecha)") : VERSION_ZIP))

# ── 2. Arrancarlo como el alumno ──
julia = haskey(OPCIONES, "julia") && !isempty(OPCIONES["julia"]) ? `julia +$(OPCIONES["julia"])` : `julia`
entorno = Dict{String, String}(ENV)
entorno["CODICE_NO_NAVEGADOR"] = "1"
delete!(entorno, "JULIA_PROJECT"); delete!(entorno, "JULIA_LOAD_PATH")
if LIMPIO
    depot = joinpath(tmp, "depot")
    mkpath(depot)
    entorno["JULIA_DEPOT_PATH"] = depot
end
registro = joinpath(tmp, "arranque.log")
t_arranque = time()
proceso = run(pipeline(Cmd(Cmd(`$julia --startup-file=no Julia/Servidor/arrancar.jl`; dir = PAQUETE); env = entorno);
                       stdout = registro, stderr = registro); wait = false)
paso(ta("Arrancando su servidor (julia Julia/Servidor/arrancar.jl)…"))

"Mata el proceso y todos sus hijos (el trabajador, los acompañantes)."
function parar(p)
    process_running(p) || return
    if Sys.iswindows()
        run(pipeline(Cmd(`taskkill /PID $(getpid(p)) /T /F`; ignorestatus = true); stdout = devnull, stderr = devnull))
    else
        kill(p)
    end
end

function preguntar(url; cabeceras = Pair{String, String}[], cuerpo = nothing, espera = 5)
    try
        r = cuerpo === nothing ?
            HTTP.get(url, cabeceras; readtimeout = espera, connect_timeout = 2, retry = false, status_exception = false) :
            HTTP.post(url, vcat(cabeceras, ["Content-Type" => "application/json"]), JSON.json(cuerpo);
                      readtimeout = espera, connect_timeout = 2, retry = false, status_exception = false)
        return r
    catch
        return nothing
    end
end

# Su puerto: el del rango que dice ser este códice CON la versión de este paquete (no el servidor del autor)
puerto = nothing
while puerto === nothing && process_running(proceso) && time() - t_arranque < ESPERA
    for p in PUERTOS_LIBRO
        r = preguntar("http://127.0.0.1:$p/api/salud"; espera = 2)
        (r === nothing || r.status != 200) && continue
        s = try JSON.parse(String(r.body)) catch; nothing end
        if s isa AbstractDict && get(s, "clave", "") == CLAVE && get(s, "paquete", "") == VERSION_ZIP
            puerto = p
            break
        end
    end
    puerto === nothing && sleep(3)
end

salida_arranque() = isfile(registro) ? read(registro, String) : ""
if puerto === nothing
    fallo(process_running(proceso) ? ta("el servidor no responde tras {s} s"; s = ESPERA) : ta("el arranque se ha parado ({tiempo})"; tiempo = seg(t_arranque)))
else
    bien(ta("servidor en el puerto {puerto}, con la versión del paquete ({tiempo})"; puerto = puerto, tiempo = seg(t_arranque)))
    base = "http://127.0.0.1:$puerto"
    # Como el navegador del alumno desde la web del códice
    if !isempty(WEB)
        m = match(r"^(https?://[^/]+)", WEB)
        origen = m === nothing ? WEB : m.captures[1]
        r = preguntar("$base/api/salud"; cabeceras = ["Origin" => origen])
        if r !== nothing && r.status == 200 && HTTP.header(r, "Access-Control-Allow-Origin", "") == origen
            bien(ta("admite las peticiones de la web ({origen})"; origen = origen))
        else
            fallo(ta("no admite las peticiones de la web ({origen}): {respuesta}"; origen = origen, respuesta = r === nothing ? ta("sin respuesta") : r.status))
        end
    end
    # Un bloque de prueba
    t = time()
    # (en la carpeta de las librerías, como los bloques de las páginas; si el paquete no la trae —un códice sin código
    #  propio—, en Julia/: un servidor anterior al 10-12-2026 no ejecuta nada si falta la carpeta que se le pide)
    libs = replace(carpeta_relativa(RAIZ, "librerias"), '\\' => '/')
    carpeta = isdir(joinpath(PAQUETE, libs)) ? libs : "Julia"
    r = preguntar("$base/api/ejecutar"; cuerpo = Dict("pagina" => "prueba-del-paquete", "codigo" => "sum(1:10)",
                                                      "carpeta" => carpeta), espera = 120)
    res = r === nothing ? nothing : try JSON.parse(String(r.body)) catch; nothing end
    if res isa AbstractDict && string(get(res, "valor", "")) == "55" && get(res, "error", nothing) in (nothing, "")
        bien(ta("ejecuta código: sum(1:10) = 55 ({tiempo})"; tiempo = seg(t)))
    else
        fallo(ta("no ejecuta el bloque de prueba: {respuesta}"; respuesta = res === nothing ? ta("sin respuesta") : first(JSON.json(res), 300)))
    end
end

# ── 3. Los acompañantes que lleva el paquete ──
for s in get(CONF, "servidores", Any[])
    (s isa AbstractDict && haskey(s, "paquete")) || continue
    nombre = string(get(s, "nombre", "acompañante"))
    salud = string(get(s, "salud", ""))
    isempty(salud) && continue
    rango = haskey(s, "puertos") ? (s["puertos"][1]:s["puertos"][2]) : nothing
    reconocer = string(get(s, "reconocer", ""))
    espera = Float64(get(s, "espera", 120))
    t = time()
    hallado = nothing
    while hallado === nothing && process_running(proceso) && time() - t < espera
        for p in something(rango, [0])
            u = rango === nothing ? salud : replace(salud, "{puerto}" => string(p))
            r = preguntar(u; espera = 2)
            cuerpo = r === nothing ? "" : String(copy(r.body))
            if r !== nothing && r.status == 200 && occursin(reconocer, cuerpo)
                hallado = (u, cuerpo)
                break
            end
        end
        hallado === nothing && sleep(3)
    end
    if hallado === nothing
        fallo(ta("{nombre} no responde ({donde}, tras {tiempo})"; nombre = nombre,
                 donde = rango === nothing ? salud : ta("puertos {primero}–{ultimo}"; primero = first(rango), ultimo = last(rango)), tiempo = seg(t)))
    else
        bien(ta("{nombre} responde en {url}: {respuesta}"; nombre = nombre, url = hallado[1], respuesta = first(hallado[2], 120)))
    end
end

# ── 4. Cerrar y recoger ──
parar(proceso)
sleep(2)
println()
if isempty(fallos)
    println(ta("PAQUETE BIEN: arranca y responde ({tiempo} en total)."; tiempo = seg(t_inicio)))
else
    println(ta("PAQUETE CON PROBLEMAS ({n}): {fallos}"; n = length(fallos), fallos = join(fallos, "; ")))
    println("\n── ", ta("Salida del arranque (lo que vería el alumno en la ventana de arrancar.bat)"), " ──")
    println(salida_arranque())
end
# (la carpeta temporal: a veces Windows tarda en soltar los ficheros de los procesos recién cerrados)
for _ in 1:5
    try
        rm(tmp; recursive = true, force = true)
        break
    catch
        sleep(2)
    end
end
isdir(tmp) && println(ta("(no se ha podido borrar la carpeta de la prueba: {carpeta})"; carpeta = tmp))
return isempty(fallos) ? 0 : 1
end

exit(principal())
