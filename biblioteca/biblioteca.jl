#=
biblioteca.jl — EL SCRIPTORIUM: la puerta de entrada de la aplicación (PLAN.md §3, fase 1)

    el icono «Scriptorium» (se crea con un botón de la portada: ventana.jl)      o
    scriptorium.bat (doble clic, en la raíz del repositorio del sistema; scriptorium.sh en Mac y Linux)      o      julia biblioteca/biblioteca.jl

Una página local con los códices de este ordenador: abrir el panel de cada uno, ver el códice, crear uno nuevo con un
formulario (nuevo_libro.jl por dentro), añadir uno que ya existe y poner al día su sistema (actualizar_sistema.jl). Es
para quien no usa la terminal: todo lo que antes eran órdenes, aquí son botones. También pone al día la propia aplicación
y, si se descargó en un zip, la prepara la primera vez (aplicacion.jl).

No es parte del SISTEMA de un códice (no está en sistema.toml: no viaja a los códices). Es de la APLICACIÓN, que es este
repositorio instalado en el ordenador del autor: el sistema de donde salen los códices nuevos y las actualizaciones.

Cada códice sigue teniendo SU panel (herramientas/panel/panel.jl de su copia del sistema, en su puerto, 8200–8219): la
biblioteca solo lo arranca (sin abrir otra ventana del navegador) y lo encuentra preguntando a esos puertos de quién son
(/quien). Los paneles arrancados desde aquí se cierran al cerrar la biblioteca.

El registro de los códices (qué carpetas son códices de este autor) es PERSONAL: ~/.libros-vivos/biblioteca.json, fuera de
git. Quitar un códice de la lista no borra nada.

La página «Conceptos comunes» (/conceptos, conceptos.html) prepara el mapa de conceptos COMÚN a los códices:
incluir un códice, buscar los conceptos que coinciden con los de los demás, proponer con un modelo de lenguaje (el del
llm.toml del códice que se elija) y decidir. El motor y el registro están en portal/ (conceptos_comunes.jl y .json).

Seguridad, como el panel: solo escucha en 127.0.0.1, solo acepta peticiones dirigidas a esa dirección, cada petición a la
API lleva una clave aleatoria que solo conoce la página, y no ejecuta órdenes libres: solo las acciones de aquí.
=#

# (las variables de entorno se llamaban IAJ_*: las que haya se copian a CODICE_*, que es lo que se lee, si no está ya)
for (k, v) in collect(ENV); startswith(k, "IAJ_") && !haskey(ENV, "CODICE_" * k[5:end]) && (ENV["CODICE_" * k[5:end]] = v); end
# (es un guion: que Julia no compile por adelantado, en cada arranque, todo lo que PODRÍA hacer; como el panel, donde se explica)
Base.Experimental.@compiler_options compile=min optimize=0 infer=false
const RAIZ = rstrip(normpath(joinpath(@__DIR__, "..")), ['\\', '/'])
const PUERTOS = 8090:8099
# (lo PRIMERO, con lo que trae Julia de serie: la página de arranque en el navegador, que cuenta cada fase y se convierte
#  en el Scriptorium cuando está listo; Julia/Servidor/src/arranque.jl, la misma del panel y del servidor del códice)
include(joinpath(RAIZ, "Julia", "Servidor", "src", "arranque.jl"))
# (abierto con su icono: en una ventana propia y sin consola; si ya está en marcha, solo se abre otra vez su ventana)
include(joinpath(@__DIR__, "ventana.jl"))
abrir_ventana(url) = Ventana.abrir(url) || Arranque.abrir(url)
const PORTADA = Ventana.ACTIVA ? "ventana" : ""        # (en su ventana, la página de las pestañas: ventana.html)
if Ventana.ACTIVA
    let url = Ventana.en_marcha(RAIZ, PUERTOS, Arranque.puerto_libre)
        url === nothing || (abrir_ventana(url * PORTADA); exit(0))
    end
end
const PUERTO = Arranque.primero_libre(PUERTOS)
Arranque.destino!("/" * PORTADA)
Ventana.ACTIVA && Ventana.registro(PUERTO)
Arranque.empezar(RAIZ, PUERTO; perfil = :scriptorium, idioma_autor = true, ventana = Ventana.ACTIVA,
                 abridor = Ventana.ACTIVA ? abrir_ventana : Arranque.abrir)
try
    # (descargada en un zip, sin .git: la primera vez se convierte en un clon del repositorio, sin tocar sus ficheros)
    include(joinpath(@__DIR__, "aplicacion.jl"))
    if !isdir(joinpath(RAIZ, ".git"))
        Arranque.fase("aplicacion"; consola = true)
    end
    Aplicacion.preparar(RAIZ; io = Arranque.salida())
    Arranque.fase("entorno"; consola = true)
    import Pkg
    Pkg.activate(joinpath(RAIZ, "Julia", "Servidor"); io = Arranque.salida())
    Pkg.instantiate(; io = Arranque.salida())
    Arranque.fase("paquetes"; consola = true)
    using HTTP, JSON, Random, Dates, Sockets, Unicode, TOML
    Arranque.fase("herramientas"; consola = true)
    include(joinpath(RAIZ, "herramientas", "nuevo_libro", "nuevo_libro.jl"))           # (trae Comun y SistemaLibro)
    include(joinpath(RAIZ, "herramientas", "nuevo_libro", "actualizar_sistema.jl"))
    include(joinpath(RAIZ, "portal", "motor", "conceptos_comunes.jl"))                      # (el motor de «Conceptos comunes»)
    include(joinpath(RAIZ, "portal", "motor", "nueva_biblioteca.jl"))                       # (el esqueleto de una biblioteca)
    include(joinpath(RAIZ, "portal", "motor", "pruebalo.jl"))                               # (la colección «Pruébalo» de la portada)
catch e
    Arranque.fallo(e)
    rethrow()
end
using .Comun, .SistemaLibro
Arranque.fase("servidor"; consola = true)

const PUERTOS_PANEL = 8200:8219                       # (los del panel de cada códice: panel.jl)
const CLAVE = randstring(32)
const JULIA = Base.julia_cmd()
const PERSONAL = joinpath(homedir(), ".libros-vivos")
const REGISTRO_LIBROS = joinpath(PERSONAL, "biblioteca.json")

# ── El registro personal de los códices ──────────────────────────────────────────────────────────────────────────────
normalizar(r) = rstrip(normpath(abspath(r)), ['\\', '/'])
id_de(ruta) = Comun.identificador_libro(ruta)          # (el mismo que da el panel de ese libro en /quien)

function leer_registro()
    isfile(REGISTRO_LIBROS) || return Dict{String, Any}("libros" => Any[], "carpeta_libros" => joinpath(homedir(), "Libros"))
    r = JSON.parsefile(REGISTRO_LIBROS; dicttype = Dict{String, Any})
    get!(r, "libros", Any[]); get!(r, "carpeta_libros", joinpath(homedir(), "Libros"))
    return r
end
function guardar_registro(r)
    mkpath(PERSONAL)
    tmp = REGISTRO_LIBROS * ".tmp"
    write(tmp, JSON.json(r, 1))
    reemplazar_fichero(tmp, REGISTRO_LIBROS)
end
rutas_registradas() = [String(l["ruta"]) for l in leer_registro()["libros"]]
function registrar!(ruta)
    r = leer_registro()
    ruta = normalizar(ruta)
    any(l -> lowercase(normalizar(l["ruta"])) == lowercase(ruta), r["libros"]) ||
        push!(r["libros"], Dict("ruta" => ruta, "anadido" => Dates.format(now(), "yyyy-mm-dd")))
    guardar_registro(r)
end
function ruta_de(id)
    for r in rutas_registradas()
        id_de(r) == id && return r
    end
    error(ta("ese códice no está en la lista"))
end

# ── Los paneles ─────────────────────────────────────────────────────────────────────────────────────────────────────
function puerto_libre(p)
    try
        close(Sockets.listen(Sockets.ip"127.0.0.1", p)); return true
    catch
        return false
    end
end
function preguntar(p, ruta; espera = 2)
    try
        r = HTTP.get("http://127.0.0.1:$p$ruta"; readtimeout = espera, connect_timeout = 1, retry = false, status_exception = false)
        r.status == 200 ? JSON.parse(String(r.body)) : nothing
    catch
        nothing
    end
end
"Los paneles abiertos en este ordenador: id del códice → (puerto, pid; el pid, 0 si el panel es anterior a darlo)."
function paneles_abiertos()
    abiertos = Dict{String, NamedTuple{(:puerto, :pid), Tuple{Int, Int}}}()
    for p in PUERTOS_PANEL
        puerto_libre(p) && continue
        q = preguntar(p, "/quien")
        q isa AbstractDict && haskey(q, "libro") || continue
        pid = get(q, "pid", 0)
        abiertos[String(q["libro"])] = (puerto = p, pid = pid isa Integer ? Int(pid) : 0)
    end
    # (uno de los que ha arrancado el Scriptorium que ya respondió y sigue en marcha, pero ahora no contesta, está OCUPADO
    #  —compilando, en una tarea larga—: sigue abierto, no «arrancando»)
    lock(CERROJO) do
        for (id, a) in ARRANCADOS
            if haskey(abiertos, id)
                abiertos[id].puerto == a.puerto && (a.visto[] = true)
            elseif a.visto[] && process_running(a.proceso)
                abiertos[id] = (puerto = a.puerto, pid = Int(getpid(a.proceso)))
            end
        end
    end
    return abiertos
end

"¿Es `pid` un proceso de Julia? (antes de cerrarlo: el pid lo dice el propio panel)"
function es_julia(pid)
    pid > 0 || return false
    if Sys.iswindows()
        s = read(Cmd(`tasklist /FI "PID eq $pid" /FO CSV /NH`; ignorestatus = true), String)
        return occursin(r"^\"julia"i, strip(s))
    else
        s = read(Cmd(`ps -p $pid -o comm=`; ignorestatus = true), String)
        return occursin("julia", lowercase(s))
    end
end

"""
Cierra el panel de un códice (cerrar su pestaña no lo para: sigue en marcha hasta que se cierra aquí, en su ventana
o al cerrar la biblioteca, si lo abrió ella). Con él se cierra lo que haya lanzado (el servidor del códice, una tarea).
"""
function cerrar_panel(id)
    ruta_de(id)
    lock(CERROJO) do
        a = pop!(ARRANCADOS, id, nothing)
        a !== nothing && process_running(a.proceso) && matar(getpid(a.proceso))
    end
    for _ in 1:2                                       # (el que siga abierto: lo arrancara la biblioteca o no)
        p = get(paneles_abiertos(), id, nothing)
        p === nothing && return Dict("ok" => true)
        p.pid == 0 && error(ta("Este panel no se puede cerrar desde aquí (su sistema es anterior al Scriptorium: ponlo al día). Ciérralo en su ventana de la terminal."))
        es_julia(p.pid) || error(ta("El proceso de ese panel no es de Julia: no se cierra."))
        matar(p.pid)
        sleep(1)
    end
    get(paneles_abiertos(), id, nothing) === nothing || error(ta("El panel no se ha cerrado."))
    return Dict("ok" => true)
end
# (en Windows, con todo lo que cuelga de él: el servidor del códice y las tareas en marcha)
matar(pid) = Sys.iswindows() ? run(Cmd(`taskkill /PID $pid /T /F`; ignorestatus = true), devnull, devnull, devnull) :
                               run(Cmd(`kill $pid`; ignorestatus = true))

"Los paneles que ha arrancado la biblioteca: id → (proceso, salida, desde, puerto, visto: si ya ha respondido)."
const ARRANCADOS = Dict{String, Any}()
const CERROJO = ReentrantLock()

function abrir_panel(id)
    ruta = ruta_de(id)
    p = get(paneles_abiertos(), id, nothing)
    p === nothing || return Dict("url" => "http://127.0.0.1:$(p.puerto)/")
    lock(CERROJO) do
        a = get(ARRANCADOS, id, nothing)
        a !== nothing && process_running(a.proceso) && return Dict("arrancando" => true)
        panel = joinpath(ruta, "herramientas", "panel", "panel.jl")
        isfile(panel) || error(ta("ese códice no tiene panel (herramientas/panel/panel.jl)"))
        # (su puerto se lo da el Scriptorium: dos que arrancaran a la vez y lo buscaran ellos elegían el mismo)
        dados = [a.puerto for a in values(ARRANCADOS) if process_running(a.proceso)]
        libres = filter(p -> !(p in dados) && puerto_libre(p), collect(PUERTOS_PANEL))
        isempty(libres) && error(ta("No queda ningún puerto libre para el panel: cierra alguno."))
        puerto = first(libres)
        salida = IOBuffer()
        entorno = merge(Dict(ENV), Dict("CODICE_NO_NAVEGADOR" => "1", "BIBLIOTECA_URL" => "http://127.0.0.1:$PUERTO/"))
        # Antes que el panel, en el mismo proceso, el ENTORNO DE JULIA DEL LIBRO (su Project.toml: lo que usan sus bloques,
        # sus prácticas y varias tareas): la primera vez descarga los paquetes (minutos); luego, un par de segundos. Así
        # nadie tiene que escribir Pkg.instantiate() en una terminal.
        codigo = """
            println("· Julia en marcha."); flush(stdout)
            import Pkg
            if isfile(joinpath($(repr(ruta)), "Project.toml"))
                println("· Preparando el entorno de Julia del códice (la primera vez descarga paquetes: puede tardar unos minutos)…")
                flush(stdout)
                Pkg.activate($(repr(ruta))); Pkg.instantiate()
            end
            include($(repr(panel)))
            """
        proceso = run(pipeline(Cmd(`$JULIA -O1 --startup-file=no -e $codigo $puerto`; dir = ruta, env = entorno, ignorestatus = true);
                               stdout = salida, stderr = salida); wait = false)
        Arranque.velocidad_normal(getpid(proceso))
        ARRANCADOS[id] = (proceso = proceso, salida = salida, desde = time(), puerto = puerto, visto = Ref(false))
        return Dict("arrancando" => true, "nuevo" => true)
    end
end

"El estado del panel de un códice: abierto (con su dirección), arrancando, parado o con error (con su salida)."
function estado_panel(id, abiertos)
    haskey(abiertos, id) && return Dict("estado" => "abierto", "url" => "http://127.0.0.1:$(abiertos[id].puerto)/")
    a = get(ARRANCADOS, id, nothing)
    a === nothing && return Dict("estado" => "parado")
    texto = String(copy(a.salida.data[1:a.salida.size]))
    ultimas = join(last(split(rstrip(texto), '\n'), 12), "\n")
    process_running(a.proceso) && return Dict("estado" => "arrancando", "segundos" => round(Int, time() - a.desde), "salida" => ultimas)
    return Dict("estado" => a.proceso.exitcode == 0 ? "parado" : "error", "salida" => ultimas)
end

"""
Qué está haciendo, DENTRO del paso en curso, el gestor de paquetes de Julia (Pkg), contado por las líneas que escribe
desde el último paso anunciado: actualizar la lista de paquetes, descargar paquetes y bibliotecas, compilarlos. La
primera vez en un ordenador (o con un entorno nuevo) son minutos, y así se ve que avanza.
"""
function detalle_paso(lineas)
    i = findlast(l -> startswith(l, "· "), lineas)
    i === nothing && return ""
    resto = lineas[i+1:end]
    startswith(lineas[i], "· Panel listo") && return ta("esperando a que responda")
    que, paquetes, artefactos, compilados = "", 0, 0, 0
    for l in resto
        if occursin(r"^Updating registry|^Cloning registry|^Installing known registries", l)
            que = "registro"
        elseif startswith(l, "Installed artifact")
            artefactos += 1; que = "artefactos"
        elseif occursin(r"^Installing \d+ artifacts", l)
            que = "artefactos"
        elseif startswith(l, "Installed ")
            paquetes += 1; que = "paquetes"
        elseif occursin(r"^Precompiling", l)
            que = "compilar"
        elseif que == "compilar" && occursin("✓", l)
            compilados += 1
        end
    end
    que == "registro" && return ta("actualizando la lista de paquetes de Julia")
    que == "paquetes" && return ta("descargando paquetes: {n}"; n = paquetes)
    que == "artefactos" && return (artefactos > 0 ? ta("descargando bibliotecas: {n}"; n = artefactos) : ta("descargando bibliotecas")) *
                                   (paquetes > 0 ? ta(" (paquetes ya descargados: {n})"; n = paquetes) : "")
    que == "compilar" && return ta("compilando paquetes: {n} listos (los grandes, como Plots, tardan sin decir nada)"; n = compilados)
    return ""
end

"""
Lo que lleva hecho el panel de un códice mientras arranca, para la página de espera (esperando.html): su estado, los
segundos, los PASOS que el panel anuncia en su salida (las líneas «· …» de paso_arranque, en panel.jl), la última línea
que ha escrito (la de Julia o de Pkg, sin colores) y las últimas líneas, limpias.
"""
function progreso_panel(id)
    ruta = ruta_de(id)
    titulo = strip(replace(string(dato(configuracion_libro(ruta), "libro", "titulo", "")), r"<[^>]*>" => " "))
    r = Dict{String, Any}("titulo" => titulo)
    merge!(r, estado_panel(id, paneles_abiertos()))
    a = get(ARRANCADOS, id, nothing)
    if a !== nothing
        bruto = String(copy(a.salida.data[1:a.salida.size]))
        # (sin los códigos de color ni de cursor; de cada línea que se reescribe con \r, lo último)
        limpio = replace(bruto, r"\e\[[0-9;?]*[A-Za-z]" => "", "\r\n" => "\n")
        lineas = [strip(last(split(l, '\r'))) for l in split(limpio, '\n')]
        filter!(!isempty, lineas)
        r["pasos"] = [String(l[nextind(l, 1, 2):end]) for l in lineas if startswith(l, "· ")]
        r["ultima"] = isempty(lineas) ? "" : String(last(lineas))
        r["detalle"] = detalle_paso(lineas)
        r["salida"] = join(last(lineas, 15), "\n")
        r["segundos"] = round(Int, time() - a.desde)
    end
    return r
end

# ── Los códices ──────────────────────────────────────────────────────────────────────────────────────────────────────
function git_cambios(ruta)
    salida = IOBuffer()
    p = run(pipeline(Cmd(`git -C $ruta status --porcelain`; ignorestatus = true); stdout = salida, stderr = devnull))
    p.exitcode == 0 || return nothing                  # (sin git)
    return count(!isempty, split(String(take!(salida)), '\n'))
end

function ficha(ruta, abiertos)
    id = id_de(ruta)
    f = Dict{String, Any}("id" => id, "ruta" => ruta, "existe" => isfile(joinpath(ruta, "libro.toml")),
                          "es_sistema" => lowercase(ruta) == lowercase(RAIZ))
    f["existe"] || return f
    c = configuracion_libro(ruta)
    for (k, s, n) in (("titulo", "libro", "titulo"), ("subtitulo", "libro", "subtitulo"), ("autor", "libro", "autor"))
        # sin etiquetas HTML (un subtítulo puede llevar <br> para la portada) ni espacios dobles
        f[k] = strip(replace(replace(string(dato(c, s, n, "")), r"<[^>]*>" => " "), r"\s+" => " "))
    end
    # accesos directos (PLAN.md, §3, fase 5, punto 8): su web, el repositorio de sus fuentes y el de la web publicada
    f["web"] = string(dato(c, "web", "url", ""))
    f["repositorio"] = repositorio_web(ruta)
    f["publicar_en"] = string(dato(c, "web", "publicar_en", ""))
    f["panel"] = estado_panel(id, abiertos)
    f["cambios"] = git_cambios(ruta)
    reg = joinpath(ruta, REGISTRO)
    f["sistema_fecha"] = isfile(reg) ? string(get(leer_json(reg), "fecha", "")) : ""
    return f
end

function libros()
    abiertos = paneles_abiertos()
    r = leer_registro()
    return Dict("libros" => [ficha(String(l["ruta"]), abiertos) for l in r["libros"]],
                "carpeta_libros" => r["carpeta_libros"], "sistema" => nombre_sistema(RAIZ), "commit" => commit_de(RAIZ),
                # (los idiomas en que puede estar un códice nuevo: el español y los que tienen catálogo del lector, md/idiomas/)
                "idiomas_codice" => vcat(["es"], sort([f[1:end-3] for f in readdir(joinpath(RAIZ, "md", "idiomas")) if occursin(r"^[a-z]{2,3}\.js$", f)])),
                "idioma_autor" => Comun.Idioma.idioma_autor())
end

"Qué cambiaría al poner al día el sistema de un códice (la lista de actualizar_sistema.jl, contada)."
function estado_sistema(id)
    ruta = ruta_de(id)
    lowercase(ruta) == lowercase(RAIZ) && return Dict("es_sistema" => true)
    isfile(joinpath(ruta, REGISTRO)) || return Dict("sin_registro" => true)
    p, _, _ = ActualizarSistema.plan(ruta)
    n = Dict(k => length(p[k]) for k in ("anadir", "actualizar", "borrar", "conflicto", "local"))
    return Dict("pendientes" => n["anadir"] + n["actualizar"] + n["borrar"] + n["conflicto"], "detalle" => n,
                "conflictos" => p["conflicto"], "propios" => p["local"])
end

"La identidad para un commit (la de git si la hay; si no, el autor del códice: así funciona sin configurar git)."
function identidad(ruta)
    tiene(k) = success(pipeline(`git -C $ruta config $k`; stdout = devnull, stderr = devnull))
    tiene("user.email") && tiene("user.name") && return String[]
    autor = string(dato(configuracion_libro(ruta), "libro", "autor", "Autor"))
    return ["-c", "user.name=$(isempty(autor) ? "Autor" : autor)", "-c", "user.email=autor@libro.local"]
end
function guardar_version(ruta, mensaje)
    run(pipeline(`git -C $ruta add -A`; stdout = devnull, stderr = devnull))
    run(pipeline(`git -C $ruta $(identidad(ruta)) commit -q -m $mensaje`; stdout = devnull, stderr = devnull))
end

"Pone al día el sistema de un códice; con `guardar_antes`, guarda antes una versión de lo que tenga a medias."
function actualizar(id, guardar_antes::Bool)
    ruta = ruta_de(id)
    cambios = git_cambios(ruta)
    cambios === nothing && error(ta("Ese códice no tiene git: sin él, la actualización no se podría deshacer."))
    if cambios > 0
        guardar_antes || return Dict("a_medias" => cambios)
        guardar_version(ruta, "Versión guardada antes de poner al día el sistema")
    end
    salida = IOBuffer()
    p = ActualizarSistema.actualizar(ruta; aplicar = true, io = salida)
    conflictos = p["conflicto"]
    # (con conflictos no se guarda la versión: hay que juntar a mano los *.sistema-nuevo)
    llegado = sum(length(p[k]) for k in ("anadir", "actualizar", "borrar"))
    isempty(conflictos) && llegado > 0 && git_cambios(ruta) > 0 &&
        guardar_version(ruta, "Sistema al día ($(nombre_sistema(RAIZ)) $(commit_de(RAIZ)))")
    return Dict("ok" => true, "salida" => String(take!(salida)), "conflictos" => conflictos,
                "panel_abierto" => haskey(paneles_abiertos(), id))
end

"Una carpeta para un título: «Lógica Informática» → LogicaInformatica."
function carpeta_para(titulo)
    s = Unicode.normalize(titulo; stripmark = true)
    s = join(uppercasefirst.(split(replace(s, r"[^A-Za-z0-9 ]" => " "))))
    return isempty(s) ? ta("MiLibro") : s
end

function crear(datos)
    titulo, autor = strip(string(get(datos, "titulo", ""))), strip(string(get(datos, "autor", "")))
    (isempty(titulo) || isempty(autor)) && error(ta("Hace falta el título y el autor."))
    carpeta = strip(string(get(datos, "carpeta", "")))
    isempty(carpeta) && (carpeta = joinpath(leer_registro()["carpeta_libros"], carpeta_para(titulo)))
    isabspath(carpeta) || error(ta("La carpeta tiene que ser una ruta completa (p. ej. {ejemplo})."; ejemplo = joinpath(homedir(), "Libros", ta("MiLibro"))))
    o = Dict{String, Any}("carpeta" => carpeta, "titulo" => titulo, "autor" => autor,
                          "subtitulo" => strip(string(get(datos, "subtitulo", ""))), "autor-url" => "", "afiliacion" => "",
                          "anio" => string(year(today())), "idioma" => strip(string(get(datos, "idioma", "es"))), "clave" => "", "web" => "", "librerias" => "Julia/Librerias",
                          "practicas" => "Julia/Practicas", "proyectos" => "Julia/Proyectos", "ignorar" => "",
                          "lenguaje" => string(get(datos, "lenguaje", "julia")),
                          "git" => true, "ejemplo" => get(datos, "ejemplo", false) === true, "carpeta-existente" => false,
                          "sin-ejemplos" => false)
    # «A partir de un libro en LaTeX»: sin ejemplos, y sus fuentes COPIADAS a LaTeX/ (herramientas/importar/migracion.jl)
    latex = strip(string(get(datos, "latex", "")), [' ', '"', '\''])
    if !isempty(latex)
        (isabspath(latex) && isdir(latex)) ||
            error(ta("La carpeta de las fuentes en LaTeX tiene que existir y escribirse completa (p. ej. {ejemplo})."; ejemplo = joinpath(homedir(), "Libros", ta("MiLibro") * "LaTeX")))
        any(f -> endswith(lowercase(f), ".tex"), (f for (_, _, fs) in walkdir(latex) for f in fs)) ||
            error(ta("En la carpeta de las fuentes no hay ningún .tex."))
        lowercase(normalizar(latex)) == lowercase(normalizar(carpeta)) &&
            error(ta("El códice va en una carpeta NUEVA: las fuentes se copian a su LaTeX/, nunca se mueven."))
        o["ejemplo"], o["sin-ejemplos"] = false, true
    end
    salida = IOBuffer()
    destino = NuevoLibro.crear(o; io = salida)
    if !isempty(latex)
        # (el módulo de la migración, solo cuando hace falta: trae el importador)
        isdefined(Main, :MigracionLatex) || Base.include(Main, joinpath(RAIZ, "herramientas", "importar", "migracion.jl"))
        doc = Base.invokelatest(Main.MigracionLatex.preparar, destino, latex)
        guardar_version(destino, "Las fuentes en LaTeX, tal cual (LaTeX/)")
        println(salida, ta("5. Las fuentes en LaTeX, copiadas a LaTeX/ y guardadas en git (documento principal: {doc}). Sigue en el panel: «Herramientas» → «Migración desde LaTeX»."; doc = doc))
    end
    registrar!(destino)
    # (la carpeta de los códices nuevos: la última usada)
    r = leer_registro(); r["carpeta_libros"] = dirname(normalizar(destino)); guardar_registro(r)
    id = id_de(normalizar(destino))
    abrir_panel(id)
    return Dict("ok" => true, "id" => id, "salida" => String(take!(salida)))
end

function anadir(datos)
    texto = strip(string(get(datos, "ruta", "")), [' ', '"', '\''])         # (con o sin comillas, como la copia el explorador)
    (isempty(texto) || !isabspath(texto)) && error(ta("Escribe la carpeta completa del códice (p. ej. {ejemplo})."; ejemplo = joinpath(homedir(), "Libros", ta("MiLibro"))))
    ruta = normalizar(texto)
    isfile(joinpath(ruta, "libro.toml")) || error(ta("En esa carpeta no hay un códice (falta libro.toml)."))
    registrar!(ruta)
    return Dict("ok" => true, "id" => id_de(ruta))
end

function quitar(id)
    ruta = ruta_de(id)
    r = leer_registro()
    filter!(l -> lowercase(normalizar(l["ruta"])) != lowercase(ruta), r["libros"])
    guardar_registro(r)
    return Dict("ok" => true)
end

function abrir_carpeta(id)
    ruta = ruta_de(id)
    Sys.iswindows() ? run(`explorer $ruta`; wait = false) : Sys.isapple() ? run(`open $ruta`; wait = false) :
                      run(`xdg-open $ruta`; wait = false)
    return Dict("ok" => true)
end

"La dirección web del remoto `origin` de un repositorio (git@github.com:a/b.git → https://github.com/a/b), o \"\"."
function repositorio_web(ruta)
    salida = IOBuffer()
    p = run(pipeline(Cmd(`git -C $ruta remote get-url origin`; ignorestatus = true); stdout = salida, stderr = devnull))
    p.exitcode == 0 || return ""
    u = strip(String(take!(salida)))
    m = match(r"^git@([^:]+):(.+)$", u)
    m === nothing || (u = "https://$(m[1])/$(m[2])")
    u = replace(u, r"\.git$" => "", r"^https?://[^@/]+@" => "https://")   # (nunca un usuario o una clave en la dirección)
    return startswith(u, "http") ? u : ""
end

"Abrir un códice en VS Code (si está instalado: la orden `code`)."
function abrir_vscode(id)
    ruta = ruta_de(id)
    code = Sys.which(Sys.iswindows() ? "code.cmd" : "code")
    code === nothing && error(ta("No encuentro VS Code (la orden «code»). Instálalo o, en VS Code, «Shell Command: Install 'code' command in PATH»."))
    run(Cmd(`$code $ruta`; detach = true); wait = false)
    return Dict("ok" => true)
end

"Arrancar el códice como un lector (el servidor que ejecuta los bloques, en su propia ventana; se para al cerrarla)."
function arrancar_codice(id)
    ruta = ruta_de(id)
    if Sys.iswindows()
        bat = joinpath(ruta, "Julia", "Servidor", "arrancar.bat")
        isfile(bat) || error(ta("Este códice no tiene Julia/Servidor/arrancar.bat: pon al día su sistema."))
        run(Cmd(`cmd /c start "" cmd /c $bat`; dir = ruta, detach = true); wait = false)   # (/c: la ventana se cierra al acabar)
    else
        sh = joinpath(ruta, "Julia", "Servidor", "arrancar.sh")
        isfile(sh) || error(ta("Este códice no tiene Julia/Servidor/arrancar.sh: pon al día su sistema."))
        terminal = Sys.isapple() ? `open -a Terminal $sh` :
                   something(Sys.which("x-terminal-emulator"), Sys.which("gnome-terminal"), Sys.which("xterm"), Some(nothing))
        terminal === nothing && error(ta("No encuentro una terminal para abrirlo: ejecuta {fichero} desde una."; fichero = sh))
        run(Cmd(terminal isa Cmd ? terminal : `$terminal -e bash $sh`; dir = ruta, detach = true); wait = false)
    end
    return Dict("ok" => true)
end

# ── Ver un códice (sus ficheros, en solo lectura; nunca llm.toml ni .git) ────────────────────────────────────────────
const TIPOS = Dict(".html" => "text/html; charset=utf-8", ".js" => "text/javascript; charset=utf-8", ".css" => "text/css; charset=utf-8",
                   ".json" => "application/json; charset=utf-8", ".png" => "image/png", ".jpg" => "image/jpeg",
                   ".jpeg" => "image/jpeg", ".gif" => "image/gif", ".svg" => "image/svg+xml", ".webp" => "image/webp",
                   ".woff" => "font/woff", ".woff2" => "font/woff2", ".ttf" => "font/ttf", ".pdf" => "application/pdf",
                   ".md" => "text/plain; charset=utf-8", ".jl" => "text/plain; charset=utf-8", ".txt" => "text/plain; charset=utf-8")
function ver(ruta_peticion)
    partes = split(ruta_peticion, '/'; limit = 4)               # "", "ver", id, resto
    length(partes) >= 3 || return HTTP.Response(404)
    raiz = try ruta_de(String(partes[3])) catch; return HTTP.Response(404) end
    resto = length(partes) == 4 ? HTTP.URIs.unescapeuri(String(partes[4])) : ""
    (isempty(resto) || endswith(resto, "/")) && (resto *= "index.html")
    f = normpath(joinpath(raiz, resto))
    ext = lowercase(splitext(f)[2])
    (startswith(lowercase(f), lowercase(raiz) * (Sys.iswindows() ? "\\" : "/")) && isfile(f) && haskey(TIPOS, ext) &&
     !occursin("llm", lowercase(basename(f))) && !occursin(r"[\\/]\.git[\\/]", f)) || return HTTP.Response(404)
    return HTTP.Response(200, ["Content-Type" => TIPOS[ext], "Cache-Control" => "no-store"], read(f))
end

# ── Conceptos comunes (conceptos.html; el motor, portal/motor/conceptos_comunes.jl) ─────────────────────────────────
const CC = ConceptosComunes
const PROPUESTA = Dict{String, Any}("activa" => false, "lineas" => String[], "error" => "", "parar" => Ref(false))

"Los códices de la lista con su título, web y mapa (los que se pueden leer)."
function codices_con_mapa()
    r = Dict{String, Any}[]
    for ruta in rutas_registradas()
        isfile(joinpath(ruta, "libro.toml")) || continue
        d = Dict{String, Any}("id" => id_de(ruta), "ruta" => ruta, "llm" => isfile(joinpath(ruta, "llm.toml")))
        try
            d["titulo"], d["web"], mapa = CC.mapa_de_carpeta(ruta)
            d["conceptos"] = length(get(mapa, "conceptos", Any[]))
            d["huella"] = CC.huella(mapa)
            d["mapa"] = mapa
        catch e
            d["titulo"] = basename(ruta); d["error"] = sprint(showerror, e)
        end
        push!(r, d)
    end
    return r
end

"Trabajar con los conceptos comunes de la biblioteca `id` (cada una tiene su registro, conceptos_comunes.json)."
usar_biblioteca!(id) = (b = biblioteca_de(isempty(string(id)) ? "sistema" : id); CC.usar!(b["ruta"]); b)

function conceptos_estado(id = "sistema")
    b = usar_biblioteca!(id)
    locales = codices_con_mapa()
    r = lock(() -> CC.leer(), CC.CERROJO)
    incluidos = Set(l["titulo"] for l in r["libros"])
    libros = map(r["libros"]) do l
        loc = findfirst(c -> get(c, "titulo", "") == l["titulo"] && haskey(c, "mapa"), locales)
        Dict("titulo" => l["titulo"], "web" => get(l, "web", ""), "conceptos" => get(l, "conceptos", 0),
             "buscado" => get(l, "buscado", ""), "local" => loc === nothing ? nothing : locales[loc]["id"],
             "cambiado" => loc !== nothing && locales[loc]["huella"] != get(l, "huella", ""))
    end
    candidatos = [Dict(k => c[k] for k in ("id", "titulo", "web", "conceptos", "error") if haskey(c, k))
                  for c in locales if !(c["titulo"] in incluidos) && lowercase(c["ruta"]) != lowercase(RAIZ)]
    con_llm = [Dict("id" => c["id"], "titulo" => c["titulo"]) for c in locales if c["llm"]]
    parejas = [merge(Dict{String, Any}(p), Dict("clave" => CC.clave(p))) for p in r["coincidencias"]]
    return Dict("libros" => libros, "candidatos" => candidatos, "con_llm" => con_llm, "genericos" => r["genericos"],
                "coincidencias" => parejas, "propuesta" => propuesta_estado(),
                "biblioteca" => b["id"], "registro" => relpath(CC.REGISTRO[], dirname(b["ruta"])),
                "bibliotecas" => [Dict("id" => x["id"], "titulo" => x["titulo"]) for x in bibliotecas_locales()])
end
propuesta_estado() = Dict("activa" => PROPUESTA["activa"], "lineas" => last(PROPUESTA["lineas"], 6), "error" => PROPUESTA["error"])

function fuentes_locales()
    locales = codices_con_mapa()
    r = lock(() -> CC.leer(), CC.CERROJO)
    fuentes, errores = CC.fuentes_de(r, [c["ruta"] for c in locales])
    return fuentes, errores
end

function conceptos_accion(d)
    accion = String(d["accion"])
    accion == "parar" || usar_biblioteca!(string(get(d, "biblioteca", "sistema")))   # (una propuesta en marcha sigue con la suya)
    if accion == "incluir"
        ruta = ruta_de(String(d["id"]))
        titulo, web, mapa = CC.mapa_de_carpeta(ruta)
        fuentes, errores = fuentes_locales()
        fuentes[titulo] = (web, mapa)
        res = CC.cambiar(r -> CC.incluir!(r, titulo, fuentes))
        return Dict("nuevas" => res.nuevas, "errores" => errores)
    elseif accion == "buscar"
        fuentes, errores = fuentes_locales()
        res = CC.cambiar(r -> CC.buscar!(r, fuentes))
        return Dict("nuevas" => res.nuevas, "ya_no" => res.ya_no, "errores" => errores)
    elseif accion == "sacar"
        CC.cambiar(r -> CC.sacar!(r, String(d["titulo"])))
    elseif accion == "decidir"
        return Dict("n" => CC.cambiar(r -> CC.decidir!(r, String.(d["claves"]), String(d["decision"]))))
    elseif accion == "generico"
        CC.cambiar(r -> CC.generica!(r, String(d["forma"]), d["si"] === true))
    elseif accion == "quitar_ya_no"
        return Dict("n" => CC.cambiar(CC.quitar_ya_no!))
    elseif accion == "proponer"
        PROPUESTA["activa"] && error(ta("ya hay una propuesta en marcha"))
        modelo, nombre = CC.modelo_de(ruta_de(String(d["id"])); modelo = strip(String(get(d, "modelo", ""))))
        empty!(PROPUESTA["lineas"]); PROPUESTA["error"] = ""; PROPUESTA["parar"][] = false; PROPUESTA["activa"] = true
        @async try
            CC.proponer(modelo, nombre; parar = PROPUESTA["parar"], avisar = l -> push!(PROPUESTA["lineas"], l))
            push!(PROPUESTA["lineas"], PROPUESTA["parar"][] ? ta("Parada.") : ta("Terminada."))
        catch e
            PROPUESTA["error"] = sprint(showerror, e)
        finally
            PROPUESTA["activa"] = false
        end
        return Dict("modelo" => nombre)
    elseif accion == "parar"
        PROPUESTA["parar"][] = true
    else
        error(ta("acción desconocida: {accion}"; accion = accion))
    end
    return Dict("ok" => true)
end

# ── Mantenimiento (todos.html): el estado de cada uno y propagar el sistema a todos ─────────────────────────────
# Lo que recorre TODOS los códices de este ordenador vive aquí (PLAN.md, §3, fase 5); lo que hace en cada uno es de su
# sistema: actualizar_sistema.jl y, para sus piezas, herramientas/panel/poner_al_dia.jl (que le pregunta a SU panel).
# Un trabajo a la vez, en segundo plano; la página lee sus líneas.
const TRABAJO = Dict{String, Any}("activa" => false, "que" => "", "lineas" => String[], "parar" => Ref(false))
const PIEZAS = Dict{String, Any}()            # id del códice => el plan de su panel (pasos, a_mano, para_el_autor) y su fecha

"Su rama y su remoto: si tiene, y cuántos commits faltan por subir (y por traer, según lo último que se trajo)."
function git_remoto(ruta)
    salida = IOBuffer()
    p = run(pipeline(Cmd(`git -C $ruta status -sb --porcelain`; ignorestatus = true); stdout = salida, stderr = devnull))
    p.exitcode == 0 || return Dict("git" => false)
    l = first(split(String(take!(salida)), '\n'))
    n(r) = (m = match(r, l); m === nothing ? 0 : parse(Int, m.captures[1]))
    return Dict("git" => true, "remoto" => occursin("...", l), "sin_subir" => n(r"ahead (\d+)"), "por_traer" => n(r"behind (\d+)"))
end

"Los ficheros DEL SISTEMA (los de sistema.toml) con cambios sin commit en este repositorio: propagarlos llevaría a los
códices algo que no está en ninguna versión (y el registro de cada uno diría un commit que no es el suyo)."
function sistema_sin_guardar()
    salida = IOBuffer()
    run(pipeline(Cmd(`git -C $RAIZ status --porcelain -z --untracked-files=all`; ignorestatus = true); stdout = salida, stderr = devnull))
    cambiados = Set(String(x[4:end]) for x in split(String(take!(salida)), '\0') if length(x) > 3)
    return [f for f in ficheros_sistema(RAIZ) if f in cambiados]
end

function estado_todos()
    abiertos = paneles_abiertos()
    codices = Dict{String, Any}[]
    for ruta in rutas_registradas()
        lowercase(ruta) == lowercase(RAIZ) && continue
        id = id_de(ruta)
        d = Dict{String, Any}("id" => id, "ruta" => ruta, "existe" => isfile(joinpath(ruta, "libro.toml")))
        if d["existe"]
            d["titulo"] = strip(replace(string(dato(configuracion_libro(ruta), "libro", "titulo", basename(ruta))), r"<[^>]*>" => " "))
            d["cambios"] = git_cambios(ruta)
            merge!(d, git_remoto(ruta))
            d["sistema"] = try estado_sistema(id) catch e; Dict("error" => sprint(showerror, e)) end
            d["arreglos"] = try
                p, _ = DevolverAlSistema.plan(ruta; raiz = RAIZ)
                Dict(k => p[k] for k in ("traer", "conflicto", "nuevos"))
            catch e
                Dict("error" => sprint(showerror, e))
            end
            d["panel"] = haskey(abiertos, id)
            d["piezas"] = get(PIEZAS, id, nothing)
        else
            d["titulo"] = basename(ruta)
        end
        push!(codices, d)
    end
    return Dict("codices" => codices, "sistema" => nombre_sistema(RAIZ), "commit" => commit_de(RAIZ),
                "sin_guardar" => sistema_sin_guardar(), "del_libro" => del_libro_pendientes(), "trabajo" => trabajo_estado())
end
trabajo_estado() = Dict("activa" => TRABAJO["activa"], "que" => TRABAJO["que"], "lineas" => TRABAJO["lineas"])

"Lanza `f(avisar)` como el trabajo en segundo plano (uno a la vez)."
function trabajo!(f, que)
    TRABAJO["activa"] && error(ta("ya hay un trabajo en marcha: {que}"; que = TRABAJO["que"]))
    empty!(TRABAJO["lineas"]); TRABAJO["que"] = que; TRABAJO["parar"][] = false; TRABAJO["activa"] = true
    @async try
        f(l -> push!(TRABAJO["lineas"], l))
        push!(TRABAJO["lineas"], TRABAJO["parar"][] ? ta("Parado.") : ta("Terminado."))
    catch e
        push!(TRABAJO["lineas"], ta("ERROR: {error}"; error = sprint(showerror, e)))
    finally
        TRABAJO["activa"] = false
    end
    return Dict("ok" => true)
end

"Los códices de la lista que existen (sin el repositorio del sistema), con su título."
codices_de_trabajo() = [(id_de(r), r, string(dato(configuracion_libro(r), "libro", "titulo", basename(r))))
                        for r in rutas_registradas() if lowercase(r) != lowercase(RAIZ) && isfile(joinpath(r, "libro.toml"))]

"Una orden con su salida (stdout y stderr juntos) y si ha ido bien."
function salida_de(cmd)
    buf = IOBuffer()
    p = run(pipeline(Cmd(cmd; ignorestatus = true); stdout = buf, stderr = buf))
    return p.exitcode == 0, String(take!(buf))
end

"Pregunta a cada códice (a su panel, con poner_al_dia.jl --ver) qué tiene desfasado."
function comprobar_piezas(avisar, lista = codices_de_trabajo())
    herramienta = joinpath(RAIZ, "herramientas", "panel", "poner_al_dia.jl")
    for (id, ruta, titulo) in lista
        TRABAJO["parar"][] && break
        avisar(ta("{titulo}: preguntando a su panel…"; titulo = titulo))
        t0 = time()
        _, texto = salida_de(`$JULIA --startup-file=no --project=$(joinpath(RAIZ, "Julia", "Servidor")) $herramienta $ruta --ver --json`)
        m = match(r"(?m)^JSON: (.*)$", texto)
        if m === nothing
            PIEZAS[id] = Dict("error" => strip(last(texto, 400)), "fecha" => Dates.format(now(), "HH:MM"))
            avisar(ta("{titulo}: no se ha podido saber ({s} s)"; titulo = titulo, s = round(Int, time() - t0)))
        else
            plan = JSON.parse(String(m.captures[1]))
            plan["fecha"] = Dates.format(now(), "HH:MM")
            PIEZAS[id] = plan
            avisar(ta("{titulo}: {pasos} paso(s) para ponerlo al día, {a_mano} a mano, {revisar} para revisar ({s} s)";
                      titulo = titulo, pasos = length(plan["pasos"]), a_mano = length(plan["a_mano"]),
                      revisar = plan["para_el_autor"], s = round(Int, time() - t0)))
        end
    end
end

"Pone al día el sistema de todos los códices que no tengan trabajo a medias; con `subir`, sube cada uno a su remoto."
function propagar_todos(avisar, subir::Bool)
    pendiente = sistema_sin_guardar()
    isempty(pendiente) || error(ta("el sistema tiene cambios sin guardar ({ficheros}): guárdalos en su repositorio antes de propagarlos";
                                   ficheros = join(pendiente, ", ")))
    for (id, ruta, titulo) in codices_de_trabajo()
        TRABAJO["parar"][] && break
        cambios = git_cambios(ruta)
        if cambios === nothing
            avisar(ta("{titulo}: sin git; no se toca (la actualización no se podría deshacer)"; titulo = titulo)); continue
        elseif cambios > 0
            avisar(ta("{titulo}: tiene {n} cambio(s) sin guardar; se deja para cuando esté limpio"; titulo = titulo, n = cambios)); continue
        end
        pendientes = estado_sistema(id)
        if get(pendientes, "sin_registro", false)
            avisar(ta("{titulo}: no tiene registro de lo instalado (actualizar_sistema.jl --registrar, la primera vez)"; titulo = titulo)); continue
        elseif get(pendientes, "pendientes", 0) == 0
            avisar(ta("{titulo}: ya está al día"; titulo = titulo))
        else
            r = actualizar(id, false)
            if !isempty(r["conflictos"])
                avisar(ta("{titulo}: CONFLICTOS en {ficheros} (junta a mano los *.sistema-nuevo; no se ha guardado)";
                          titulo = titulo, ficheros = join(r["conflictos"], ", ")))
                continue
            end
            avisar(r["panel_abierto"] ?
                   ta("{titulo}: sistema al día ({n} fichero(s)); su panel está abierto: reinícialo"; titulo = titulo, n = pendientes["pendientes"]) :
                   ta("{titulo}: sistema al día ({n} fichero(s))"; titulo = titulo, n = pendientes["pendientes"]))
        end
        if subir
            g = git_remoto(ruta)
            if !get(g, "remoto", false)
                avisar(ta("{titulo}: sin repositorio remoto; no se sube"; titulo = titulo))
            elseif g["sin_subir"] > 0
                ok, texto = salida_de(`git -C $ruta push -q`)
                avisar(ok ? ta("{titulo}: subido ({n} commit(s))"; titulo = titulo, n = g["sin_subir"]) :
                            ta("{titulo}: NO se ha podido subir: {error}"; titulo = titulo, error = strip(texto)))
            end
        end
    end
    empty!(PIEZAS)                             # (lo que se sabía de sus piezas ya no vale)
end

"Una orden larga con su salida línea a línea (las que pasan `filtro`, sangradas); devuelve (ok, todas las líneas)."
function correr(cmd, avisar; filtro = l -> true, dir = nothing)
    lineas = String[]
    c = Cmd(cmd; ignorestatus = true, dir = something(dir, pwd()), env = merge(Dict(ENV), Dict("GKSwstype" => "nul")))
    p = open(pipeline(c; stderr = stdout))
    for l in eachline(p)
        push!(lineas, l)
        filtro(l) && avisar("    " * l)
    end
    wait(p)
    return p.exitcode == 0, lineas
end

"Los códices elegidos en la página (sus ids; vacío o ausente: todos)."
function elegidos(d)
    ids = get(d, "ids", nothing)
    lista = codices_de_trabajo()
    (ids === nothing || isempty(ids)) && return lista
    return [c for c in lista if c[1] in ids]
end

# (de lo que escribe poner_al_dia.jl, lo que se enseña: cada paso, cómo acaba y lo que queda)
const LINEAS_PONER = r"^(▶|\s+→ |Hecho|Parado|A mano|Para revisar|Con un modelo|  · |El plan se repite|Nada desfasado|Arrancando|Usando)"

"3. Pone al día cada códice elegido (poner_al_dia.jl, que usa su panel); con `llm`, también lo que usa un modelo."
function poner_al_dia_todos(avisar, lista, llm::Bool)
    herramienta = joinpath(RAIZ, "herramientas", "panel", "poner_al_dia.jl")
    for (id, ruta, titulo) in lista
        TRABAJO["parar"][] && break
        avisar("── $titulo")
        args = llm ? ["--json", "--llm"] : ["--json"]
        ok, lineas = correr(`$JULIA --startup-file=no --project=$(joinpath(RAIZ, "Julia", "Servidor")) $herramienta $ruta $args`,
                            avisar; filtro = l -> occursin(LINEAS_PONER, l))
        i = findlast(l -> startswith(l, "JSON: "), lineas)
        if i !== nothing
            plan = JSON.parse(lineas[i][7:end]); plan["fecha"] = Dates.format(now(), "HH:MM"); PIEZAS[id] = plan
        else
            delete!(PIEZAS, id)
        end
        ok || avisar(ta("    (no ha terminado bien: mira su panel)"))
    end
end

isdefined(@__MODULE__, :Repositorio) || include(joinpath(RAIZ, "herramientas", "repositorio", "repositorio.jl"))

"4. Guarda (commit) y sube lo que tenga cada códice elegido, con las comprobaciones del panel (secretos, tamaño, lo del
otro ordenador sin traer: herramientas/repositorio/repositorio.jl); si solo tiene commits sin subir, los sube."
function guardar_todos(avisar, lista, mensaje)
    for (id, ruta, titulo) in lista
        TRABAJO["parar"][] && break
        try
            e = Repositorio.estado(ruta; red = false)
            if !isempty(e["ficheros"])
                r = Repositorio.guardar(ruta, Dict("mensaje" => mensaje, "huella" => e["huella"]))
                avisar("$titulo: " * join(r["pasos"], "; "))
            elseif e["remoto"] && e["por_subir"] > 0
                r = Repositorio.subir(ruta)
                avisar("$titulo: " * join(r["pasos"], "; "))
            else
                avisar(ta("{titulo}: nada que guardar ni que subir"; titulo = titulo))
                continue
            end
            delete!(PIEZAS, id)                    # (lo que quedaba a mano ha cambiado)
        catch err
            avisar(ta("{titulo}: NO se ha guardado: {error}"; titulo = titulo,
                      error = err isa Repositorio.ErrorRepositorio ? err.mensaje : sprint(showerror, err)))
        end
    end
end

"4. Publica la web de cada códice elegido que tenga una (su github_pages.jl: prepara publicar/ y lo sube a GitHub Pages)."
function publicar_todos(avisar, lista)
    for (id, ruta, titulo) in lista
        TRABAJO["parar"][] && break
        if isempty(strip(string(dato(configuracion_libro(ruta), "web", "url", ""))))
            avisar(ta("{titulo}: no tiene web ([web] url en libro.toml): no se publica"; titulo = titulo)); continue
        end
        cambios = git_cambios(ruta)
        if cambios !== nothing && cambios > 0
            avisar(ta("{titulo}: tiene {n} cambio(s) sin guardar: guárdalos antes de publicar"; titulo = titulo, n = cambios)); continue
        end
        avisar("── $titulo")
        ok, _ = correr(`$JULIA --startup-file=no --project=$(joinpath(ruta, "Julia", "Servidor")) $(joinpath(ruta, "herramientas", "publicacion", "github_pages.jl"))`,
                       avisar; dir = ruta)
        avisar(ok ? ta("    → publicada") : ta("    → NO se ha podido publicar"))
        delete!(PIEZAS, id)
    end
end

"5. Prueba el paquete de prácticas de cada códice elegido como un alumno (probar_paquete.jl: descargarlo, arrancarlo,
comprobar que responde, ejecuta código y sus acompañantes también)."
function probar_paquetes(avisar, lista, local_::Bool, julia::AbstractString, limpio::Bool)
    herramienta = joinpath(RAIZ, "herramientas", "publicacion", "probar_paquete.jl")
    args = String[]
    local_ && push!(args, "--local")
    isempty(julia) || push!(args, "--julia=$julia")
    limpio && push!(args, "--depot-limpio")
    resumen = String[]
    for (id, ruta, titulo) in lista
        TRABAJO["parar"][] && break
        if isempty(strip(string(dato(configuracion_libro(ruta), "libro", "nombre_clave", ""))))
            avisar(ta("{titulo}: no tiene paquete de prácticas"; titulo = titulo)); continue
        end
        if solo_navegador(ruta)
            avisar(ta("{titulo}: no necesita paquete de prácticas (su código se ejecuta en el navegador)"; titulo = titulo)); continue
        end
        if !local_ && isempty(strip(string(dato(configuracion_libro(ruta), "web", "url", ""))))
            avisar(ta("{titulo}: no tiene web, así que no hay paquete publicado (para el de descargas/, marca esa casilla)"; titulo = titulo)); continue
        end
        avisar("── $titulo")
        ok, lineas = correr(`$JULIA --startup-file=no --project=$(joinpath(RAIZ, "Julia", "Servidor")) $herramienta $ruta $args`, avisar)
        push!(resumen, ok ? ta("{titulo}: bien"; titulo = titulo) : ta("{titulo}: CON PROBLEMAS"; titulo = titulo))
    end
    isempty(resumen) || avisar(ta("Resumen: {lista}"; lista = join(resumen, " · ")))
end

isdefined(@__MODULE__, :DevolverAlSistema) || include(joinpath(RAIZ, "herramientas", "nuevo_libro", "devolver_al_sistema.jl"))

"Las versiones de un códice que esperan a juntarse a mano con las del sistema (los *.del-libro que deja devolver)."
function del_libro_pendientes()
    salida = IOBuffer()
    run(pipeline(Cmd(`git -C $RAIZ ls-files --others --exclude-standard`; ignorestatus = true); stdout = salida, stderr = devnull))
    return [String(l) for l in split(String(take!(salida)), '\n') if endswith(strip(l), ".del-libro")]
end

"6. Trae al sistema los arreglos hechos en cada códice elegido (devolver_al_sistema.jl --aplicar)."
function devolver_todos(avisar, lista)
    for (id, ruta, titulo) in lista
        TRABAJO["parar"][] && break
        p, _ = DevolverAlSistema.plan(ruta; raiz = RAIZ)
        if isempty(p["traer"]) && isempty(p["conflicto"])
            avisar(isempty(p["nuevos"]) ? ta("{titulo}: ningún arreglo que traer"; titulo = titulo) :
                   ta("{titulo}: ningún arreglo que traer (tiene {n} fichero(s) nuevo(s) en carpetas del sistema: si son del sistema, a mano)";
                      titulo = titulo, n = length(p["nuevos"])))
            continue
        end
        avisar("── $titulo")
        io = IOBuffer()
        try
            DevolverAlSistema.devolver(ruta; aplicar = true, io, raiz = RAIZ)
        catch e
            e isa ErrorLibro || rethrow()
            print(io, e.mensaje)
        end
        foreach(l -> avisar("    " * l), filter(!isempty, split(String(take!(io)), '\n')))
    end
    cambiados = sistema_sin_guardar()
    isempty(cambiados) && return
    ok, texto = salida_de(`git -C $RAIZ diff --stat -- $cambiados`)
    texto = join(filter(l -> !startswith(l, "warning:"), split(texto, '\n')), '\n')
    ok && !isempty(strip(texto)) && (avisar(ta("Cambios en el sistema (revísalos antes de guardarlos: git diff, o en VS Code):"));
                                     foreach(l -> avisar("    " * l), split(rstrip(texto), '\n')))
end

"Guarda (commit) y sube SOLO los ficheros del sistema que han cambiado (no lo demás del repositorio)."
function guardar_sistema(avisar, mensaje)
    pendientes = del_libro_pendientes()
    isempty(pendientes) || error(ta("quedan versiones por juntar a mano ({ficheros}): júntalas y bórralas antes";
                                    ficheros = join(pendientes, ", ")))
    ficheros = sistema_sin_guardar()
    isempty(ficheros) && (avisar(ta("El sistema no tiene cambios sin guardar.")); return)
    ok, texto = salida_de(`git -C $RAIZ add -- $ficheros`)
    ok || error("git add: $texto")
    buf = IOBuffer()
    p = run(pipeline(Cmd(`git -C $RAIZ commit -q -F -`; ignorestatus = true); stdin = IOBuffer(mensaje), stdout = buf, stderr = buf))
    p.exitcode == 0 || error("git commit: " * String(take!(buf)))
    avisar(ta("Guardado en el sistema ({commit}): {ficheros}"; commit = commit_de(RAIZ), ficheros = join(ficheros, ", ")))
    ok, texto = salida_de(`git -C $RAIZ push -q`)
    avisar(ok ? ta("Subido a su repositorio. Ahora ya se puede propagar a todos.") : ta("NO se ha podido subir: {error}"; error = strip(texto)))
end

function todos_accion(d)
    accion = String(d["accion"])
    accion == "comprobar" && return trabajo!(a -> comprobar_piezas(a, elegidos(d)), ta("Comprobando las piezas de cada códice"))
    accion == "poner_al_dia" && return trabajo!(a -> poner_al_dia_todos(a, elegidos(d), get(d, "llm", false) === true),
                                                ta("Poniendo al día los códices"))
    if accion == "guardar"
        mensaje = strip(string(get(d, "mensaje", "")))
        isempty(mensaje) && error(ta("falta el mensaje de la versión"))
        return trabajo!(a -> guardar_todos(a, elegidos(d), mensaje), ta("Guardando y subiendo los códices"))
    end
    accion == "publicar" && return trabajo!(a -> publicar_todos(a, elegidos(d)), ta("Publicando las webs"))
    accion == "devolver" && return trabajo!(a -> devolver_todos(a, elegidos(d)), ta("Trayendo al sistema los arreglos de los códices"))
    if accion == "guardar_sistema"
        mensaje = strip(string(get(d, "mensaje", "")))
        isempty(mensaje) && error(ta("falta el mensaje de la versión"))
        return trabajo!(a -> guardar_sistema(a, mensaje), ta("Guardando y subiendo el sistema"))
    end
    if accion == "probar_paquete"
        julia = strip(string(get(d, "julia", "")))
        isempty(julia) || occursin(r"^[0-9][0-9a-z.+~-]*$", julia) || error(ta("versión de Julia no válida (p. ej. 1.10)"))
        return trabajo!(a -> probar_paquetes(a, elegidos(d), get(d, "local", false) === true, julia, get(d, "limpio", false) === true),
                        ta("Probando los paquetes de prácticas"))
    end
    accion == "propagar" && return trabajo!(a -> propagar_todos(a, get(d, "subir", false) === true),
                                            ta("Poniendo al día el sistema de todos los códices"))
    accion == "parar" && (TRABAJO["parar"][] = true; return Dict("ok" => true))
    error(ta("acción desconocida: {accion}"; accion = accion))
end

# ── Portal y referencias (comun.html): las bibliotecas de códices, los enlaces a otros códices y las referencias ──────
# Las BIBLIOTECAS DE CÓDICES (PLAN.md §9) de este ordenador: la del sistema, portal/ (codicarium.eu), y las que se crean
# o se añaden aquí, registradas en ~/.libros-vivos/biblioteca.json («bibliotecas»). Cada una es una carpeta (su
# repositorio) con su contenido; su web la hace el motor, portal/motor/generar.jl, en <carpeta>/web/.
const PORTAL = joinpath(RAIZ, "portal")

id_biblioteca(ruta) = lowercase(normalizar(ruta)) == lowercase(normalizar(PORTAL)) ? "sistema" :
                      string(hash(lowercase(normalizar(ruta))); base = 16)

"Los datos de una biblioteca (de su biblioteca.toml; lo que falte, de [portal] de sistema.toml, como hace el motor)."
function datos_biblioteca(ruta)
    f = joinpath(ruta, "biblioteca.toml")
    b = isfile(f) ? get(TOML.parsefile(f), "biblioteca", Dict()) : Dict()
    p = get(TOML.parsefile(joinpath(RAIZ, "sistema.toml")), "portal", Dict())
    repo = rstrip(string(get(b, "repositorio", get(p, "repositorio", ""))), '/')
    return Dict{String, Any}("id" => id_biblioteca(ruta), "ruta" => ruta, "del_sistema" => id_biblioteca(ruta) == "sistema",
                             "titulo" => string(get(b, "titulo", nombre_sistema(RAIZ))),
                             "web" => string(get(b, "web", get(p, "web", ""))), "repositorio" => repo)
end

"Las bibliotecas de este ordenador: la del sistema y las registradas que siguen existiendo."
function bibliotecas_locales()
    rutas = [normalizar(PORTAL); [normalizar(String(b["ruta"])) for b in get(leer_registro(), "bibliotecas", Any[])]]
    rutas = unique(lowercase, filter(r -> isfile(joinpath(r, "libros.toml")) || isfile(joinpath(r, "biblioteca.toml")), rutas))
    return [datos_biblioteca(r) for r in rutas]
end
function biblioteca_de(id)
    i = findfirst(b -> b["id"] == string(id), bibliotecas_locales())
    i === nothing && error(ta("no se conoce esa biblioteca"))
    return bibliotecas_locales()[i]
end

"De una biblioteca: sus fichas (libros.toml), qué códices de este ordenador están, cuándo se generó aquí."
function una_biblioteca_estado(b)
    f = joinpath(b["ruta"], "libros.toml")
    lista = isfile(f) ? TOML.parsefile(f) : Dict()
    fichas = [string(get(l, "ficha", get(l, "carpeta", ""))) for l in get(lista, "libro", Any[])]
    codices = map(codices_de_trabajo()) do (id, ruta, titulo)
        web = strip(string(dato(configuracion_libro(ruta), "web", "url", "")))
        ficha = isempty(web) ? "" : rstrip(web, '/') * "/libro.json"
        Dict("id" => id, "titulo" => titulo, "web" => web, "en_portal" => !isempty(ficha) && ficha in fichas)
    end
    indice = joinpath(b["ruta"], "web", "index.html")
    generado = isfile(indice) ? Dates.format(unix2datetime(mtime(indice)) + (now() - now(UTC)), "dd-mm-yyyy HH:MM") : ""
    return merge(b, Dict("fichas" => fichas, "codices" => codices, "generado" => generado, "gh" => gh() !== nothing, "pruebalo" => pruebalo_estado(b["ruta"])))
end

"La colección «Pruébalo» de una biblioteca (portal/motor/pruebalo.jl), para la página: cada pieza y si está activa."
function pruebalo_estado(ruta)
    try
        c = Pruebalo.leer(ruta)
        return Dict("cuantas" => get(c, "cuantas", 3), "piezas" => [Dict("id" => p["id"], "tipo" => get(p, "tipo", ""), "activa" => get(p, "activa", true) === true,
            "titulo" => get(p, "pestana", p["id"]), "texto" => get(p, "texto", ""), "destinos" => get(p, "destinos", Any[])) for p in get(c, "pieza", Any[])])
    catch e
        return Dict("error" => sprint(showerror, e), "piezas" => Any[])
    end
end

"Las ideas a las que puede llevar un camino: las del índice de la biblioteca generada aquí ([códice, id, nombre])."
function pruebalo_ideas(ruta)
    f = joinpath(ruta, "web", "conceptos.json")
    isfile(f) || error(ta("Para elegir una idea, primero genera la biblioteca aquí."))
    d = JSON.parsefile(f)
    return Dict("ideas" => [[d["libros"][c["l"] + 1]["titulo"], c["id"], c["n"]] for c in d["conceptos"]])
end
const AVISOS_PRUEBALO = [ta_luego("tiene que quedar alguna activa"), ta_luego("tiene que quedar algún destino"), ta_luego("ese destino ya está"),
                         ta_luego("ese destino no está"), ta_luego("falta el códice, la idea o su texto")]
"Cambia la colección «Pruébalo» de una biblioteca (su pruebalo.toml)."
function pruebalo_accion(d)
    ruta, id, que = biblioteca_de(d["biblioteca"])["ruta"], String(get(d, "pieza", "")), String(d["que"])
    que == "ideas" && return pruebalo_ideas(ruta)
    try
        que == "activar" ? Pruebalo.activar!(ruta, id, d["si"] === true) :
        que == "anadir" ? Pruebalo.anadir_destino!(ruta, id, d["codice"], d["concepto"], d["texto"]) :
        que == "quitar" ? Pruebalo.quitar_destino!(ruta, id, d["codice"], d["concepto"]) : error(que)
    catch e
        error(e isa ErrorException ? ta_dato(e.msg) : sprint(showerror, e))
    end
    return Dict("ok" => true)
end
portal_estado() = [una_biblioteca_estado(b) for b in bibliotecas_locales()]

"El programa gh de GitHub, si está (para lanzar la publicación de una biblioteca)."
function gh()
    g = Sys.which("gh")
    g !== nothing && return g
    for c in ("C:/Program Files/GitHub CLI/gh.exe",)
        isfile(c) && return c
    end
    return nothing
end

"Un fichero de la web generada aquí de una biblioteca (/portal/<id>/…), para verla antes de publicarla."
function ver_portal(ruta_peticion)
    m = match(r"^/portal/([0-9a-z]+)(?:/(.*))?$", ruta_peticion)
    m === nothing && return HTTP.Response(404)
    web = try joinpath(biblioteca_de(m[1])["ruta"], "web") catch; return HTTP.Response(404) end
    resto = HTTP.URIs.unescapeuri(something(m[2], ""))
    (isempty(resto) || endswith(resto, "/")) && (resto *= "index.html")
    f = normpath(joinpath(web, resto))
    ext = lowercase(splitext(f)[2])
    tipos = merge(TIPOS, Dict(".json" => "application/json; charset=utf-8", ".webp" => "image/webp"))
    (startswith(lowercase(f), lowercase(web) * (Sys.iswindows() ? "\\" : "/")) && isfile(f) && haskey(tipos, ext)) ||
        return HTTP.Response(404)
    return HTTP.Response(200, ["Content-Type" => tipos[ext], "Cache-Control" => "no-store"], read(f))
end

"Registrar una biblioteca de este ordenador (la que se crea aquí o una que ya existe)."
function registrar_biblioteca!(ruta)
    r = leer_registro()
    lista = get!(r, "bibliotecas", Any[])
    any(b -> lowercase(normalizar(b["ruta"])) == lowercase(normalizar(ruta)), lista) ||
        push!(lista, Dict("ruta" => normalizar(ruta), "anadido" => Dates.format(now(), "yyyy-mm-dd")))
    guardar_registro(r)
end

function nueva_biblioteca(d)
    titulo = strip(string(get(d, "titulo", "")))
    isempty(titulo) && error(ta("Hace falta el título de la biblioteca."))
    carpeta = strip(string(get(d, "carpeta", "")), [' ', '"', '\''])
    isempty(carpeta) && (carpeta = joinpath(homedir(), "Bibliotecas", carpeta_para(titulo)))
    isabspath(carpeta) || error(ta("La carpeta tiene que ser una ruta completa (p. ej. {ejemplo})."; ejemplo = joinpath(homedir(), "Bibliotecas", "MiBiblioteca")))
    ruta = NuevaBiblioteca.crear(carpeta; titulo = titulo, repositorio = strip(string(get(d, "repositorio", ""))),
                                 web = strip(string(get(d, "web", ""))))
    registrar_biblioteca!(ruta)
    return Dict("ok" => true, "id" => id_biblioteca(ruta), "ruta" => ruta)
end

function anadir_biblioteca(d)
    texto = strip(string(get(d, "ruta", "")), [' ', '"', '\''])
    (isempty(texto) || !isabspath(texto)) && error(ta("Escribe la carpeta completa de la biblioteca (p. ej. {ejemplo})."; ejemplo = joinpath(homedir(), "Bibliotecas", "MiBiblioteca")))
    ruta = normalizar(texto)
    isfile(joinpath(ruta, "biblioteca.toml")) || error(ta("En esa carpeta no hay una biblioteca de códices (falta biblioteca.toml)."))
    registrar_biblioteca!(ruta)
    return Dict("ok" => true, "id" => id_biblioteca(ruta))
end

function quitar_biblioteca(id)
    b = biblioteca_de(id)
    b["del_sistema"] && error(ta("La biblioteca del sistema no se quita."))
    r = leer_registro()
    filter!(x -> lowercase(normalizar(x["ruta"])) != lowercase(b["ruta"]), get!(r, "bibliotecas", Any[]))
    guardar_registro(r)
    return Dict("ok" => true)
end

"7. Trae a cada códice los enlaces a otros códices del índice del portal (su otros_codices.jl)."
function enlaces_todos(avisar, lista)
    for (id, ruta, titulo) in lista
        TRABAJO["parar"][] && break
        herramienta = joinpath(ruta, "herramientas", "mapa", "otros_codices.jl")
        isfile(herramienta) || (avisar(ta("{titulo}: no tiene la herramienta (pon al día su sistema)"; titulo = titulo)); continue)
        antes = git_cambios(ruta)
        ok, lineas = salida_de(`$JULIA --startup-file=no --project=$(joinpath(ruta, "Julia", "Servidor")) $herramienta`)
        ultima = something(findlast(l -> !isempty(strip(l)), split(lineas, '\n')), 0)
        texto = ultima == 0 ? "" : strip(split(lineas, '\n')[ultima])
        despues = git_cambios(ruta)
        cambio = antes !== nothing && despues !== nothing && despues > antes
        avisar("$titulo: " * (ok ? texto : ta("NO ha ido bien: {texto}"; texto = texto)) *
               (cambio ? ta(" (con cambios: guárdalos y publica su web)") : ""))
    end
end

"Normaliza un texto para comparar títulos (sin acentos, minúsculas, solo letras y números)."
normalizar_texto(t) = strip(replace(lowercase(Unicode.normalize(string(t); stripmark = true)), r"[^a-z0-9]+" => " "))

const CAMPOS_REF = ("DOI", "ISBN", "URL", "title", "año", "autores", "revisado", "acceso")

"7. Las referencias que están en varios códices (por DOI, ISBN o título y año) y en qué se diferencian."
function referencias_compartidas()
    entradas = Dict{String, Any}[]
    for (id, ruta, titulo) in codices_de_trabajo()
        f = joinpath(ruta, "Bibliografia", "referencias.json")
        isfile(f) || continue
        for r in get(JSON.parsefile(f), "referencias", Any[])
            r isa AbstractDict || continue
            año = try string(r["issued"]["date-parts"][1][1]) catch; "" end
            autores = join([string(get(a, "family", get(a, "literal", ""))) for a in get(r, "author", Any[]) if a isa AbstractDict], ", ")
            claves = String[]
            isempty(string(get(r, "DOI", ""))) || push!(claves, "doi:" * lowercase(string(r["DOI"])))
            isempty(string(get(r, "ISBN", ""))) || push!(claves, "isbn:" * replace(uppercase(string(r["ISBN"])), r"[^0-9X]" => ""))
            t = normalizar_texto(get(r, "title", ""))
            isempty(t) || push!(claves, "t:" * first(t, 60) * "|" * año)
            push!(entradas, Dict("codice" => titulo, "id" => string(get(r, "id", "")), "claves" => claves,
                                 "DOI" => string(get(r, "DOI", "")), "ISBN" => string(get(r, "ISBN", "")),
                                 "URL" => string(get(r, "URL", "")), "title" => string(get(r, "title", "")), "año" => año,
                                 "autores" => autores, "revisado" => get(r, "revisado", false) === true,
                                 "acceso" => string(get(r, "acceso", ""))))
        end
    end
    # grupos: entradas unidas por alguna clave común (unión de conjuntos)
    padre = collect(1:length(entradas))
    raiz(i) = padre[i] == i ? i : (padre[i] = raiz(padre[i]))
    primera = Dict{String, Int}()
    for (i, e) in enumerate(entradas), k in e["claves"]
        j = get!(primera, k, i)
        padre[raiz(i)] = raiz(j)
    end
    grupos = Dict{Int, Vector{Int}}()
    for i in eachindex(entradas)
        push!(get!(grupos, raiz(i), Int[]), i)
    end
    r = Any[]
    for (_, is) in grupos
        es = entradas[is]
        length(unique(e["codice"] for e in es)) > 1 || continue
        # por campo: CHOCAN si hay dos valores no vacíos distintos (los títulos, sin mirar mayúsculas ni acentos);
        # FALTA si alguno lo tiene y otro no (sin verificar cuenta como vacío): basta copiarlo del otro códice
        valor(e, c) = c == "revisado" ? (e[c] ? "sí" : "") : c == "title" ? normalizar(e[c]) : lowercase(strip(string(e[c])))
        distintos, faltan = String[], String[]
        for c in CAMPOS_REF
            vs = [valor(e, c) for e in es]
            llenos = unique(filter(!isempty, vs))
            length(llenos) > 1 ? push!(distintos, c) : (length(llenos) == 1 && any(isempty, vs) && push!(faltan, c))
        end
        push!(r, Dict("titulo" => es[1]["title"], "año" => es[1]["año"], "distintos" => distintos, "faltan" => faltan,
                      "entradas" => [Dict(k => e[k] for k in vcat(["codice", "id"], collect(CAMPOS_REF))) for e in es]))
    end
    sort!(r; by = g -> (isempty(g["distintos"]), isempty(g["faltan"]), normalizar(g["titulo"])))
    return r
end

function comun_estado()
    return Dict("bibliotecas" => portal_estado(), "referencias" => referencias_compartidas(), "trabajo" => trabajo_estado())
end

function comun_accion(d)
    accion = String(d["accion"])
    if accion == "generar_portal"
        b = biblioteca_de(get(d, "biblioteca", "sistema"))
        return trabajo!(ta("Generando aquí «{titulo}»"; titulo = b["titulo"])) do avisar
            ok, _ = correr(`$JULIA --startup-file=no --project=$(joinpath(RAIZ, "Julia", "Servidor")) $(joinpath(RAIZ, "portal", "motor", "generar.jl")) $(b["ruta"])`,
                           avisar; dir = RAIZ)
            avisar(ok ? ta("Generada: ábrela con «Ver la generada».") : ta("NO se ha podido generar."))
        end
    elseif accion == "publicar_portal"
        b = biblioteca_de(get(d, "biblioteca", "sistema"))
        g = gh()
        g === nothing && error(ta("no está el programa gh de GitHub: publícala desde GitHub (Actions → Run workflow)"))
        m = match(r"github\.com/([^/]+/[^/]+)$", b["repositorio"])
        m === nothing && error(ta("la biblioteca no dice su repositorio de GitHub (repositorio, en su biblioteca.toml)"))
        flujo = b["del_sistema"] ? "portal.yml" : "biblioteca.yml"
        return trabajo!(ta("Publicando «{titulo}»"; titulo = b["titulo"])) do avisar
            ok, texto = salida_de(`$g workflow run $flujo -R $(m[1])`)
            avisar(ok ? ta("Lanzada la acción de GitHub: la web publicada se rehace en unos minutos.") :
                        ta("NO se ha podido lanzar: {error}"; error = strip(texto)))
        end
    elseif accion == "nueva_biblioteca"
        return nueva_biblioteca(d)
    elseif accion == "anadir_biblioteca"
        return anadir_biblioteca(d)
    elseif accion == "quitar_biblioteca"
        return quitar_biblioteca(String(d["biblioteca"]))
    elseif accion == "pruebalo"
        return pruebalo_accion(d)
    elseif accion == "enlaces"
        return trabajo!(a -> enlaces_todos(a, elegidos(d)), ta("Trayendo los enlaces a otros códices"))
    elseif accion == "parar"
        TRABAJO["parar"][] = true
        return Dict("ok" => true)
    end
    error(ta("acción desconocida: {accion}"; accion = accion))
end

# ── Su icono, su ventana y cerrarlo (ventana.jl) ───────────────────────────────────────────────────────────────────────
"Lo que se cortaría al cerrar el Scriptorium: los paneles arrancados desde aquí (sus títulos) y el trabajo en marcha."
function en_curso()
    ids = lock(() -> [id for (id, a) in ARRANCADOS if process_running(a.proceso)], CERROJO)
    paneles = map(ids) do id
        try string(dato(configuracion_libro(ruta_de(id)), "libro", "titulo", id)) catch; id end
    end
    return Dict("paneles" => paneles, "trabajo" => TRABAJO["activa"] ? TRABAJO["que"] : PROPUESTA["activa"] ? ta("Conceptos comunes") : "")
end
ocupado() = (e = en_curso(); !isempty(e["paneles"]) || !isempty(e["trabajo"]))
"Cierra el Scriptorium; si hay algo en curso, antes lo dice, y solo sigue cuando se confirma (`seguro`)."
function salir(seguro)
    seguro || !ocupado() || return merge(en_curso(), Dict("preguntar" => true))
    @async (sleep(0.7); exit(0))         # (que la respuesta llegue antes)
    return Dict("ok" => true)
end
crear_icono() = Dict("ok" => true, "sistema" => Ventana.crear_icono(RAIZ))

# ── El servidor ─────────────────────────────────────────────────────────────────────────────────────────────────────
json(x; estado = 200) = HTTP.Response(estado, ["Content-Type" => "application/json; charset=utf-8"], JSON.json(Comun.json_llano(x)))

"""La barra de navegación común (navegacion.html) en el sitio de la marca `<!--NAVEGACION:pagina-->` de una página, con
su pestaña marcada; las páginas sin marca (esperando.html) quedan como están."""
function navegacion(html)
    m = match(r"<!--NAVEGACION:(\w+)-->", html)
    m === nothing && return html
    nav = read(joinpath(@__DIR__, "navegacion.html"), String)
    nav = replace(nav, r"^<!--.*?-->\s*"s => "")                       # (su comentario de cabecera no viaja)
    nav = replace(nav, "data-pagina=\"$(m[1])\"" => "data-pagina=\"$(m[1])\" class=\"activa\" aria-current=\"page\"")
    # (el nombre del sistema, de sistema.toml: nunca escrito en las páginas)
    return replace(replace(html, m.match => nav), "{{sistema}}" => nombre_sistema(RAIZ), "{{commit}}" => commit_de(RAIZ))
end

# ── El IDIOMA DEL AUTOR (diseno/PLAN_IDIOMAS.md, fase 2): una preferencia personal, ~/.libros-vivos/preferencias.toml
# (`idioma = "en"`), que se elige aquí y siguen los paneles de los códices (Julia/Servidor/src/idioma.jl). Las páginas
# del Scriptorium usan md/idioma.js con dos catálogos: el del panel y las herramientas y el suyo, biblioteca/idiomas/.
const CATALOGOS_AUTOR = [joinpath("herramientas", "idiomas"), joinpath("biblioteca", "idiomas")]
Comun.Idioma.cargar_autor!(RAIZ; catalogos = CATALOGOS_AUTOR)

"Los idiomas que se pueden elegir: el español y los que tienen catálogo del panel (herramientas/idiomas/<código>.js)."
function idiomas_autor()
    d = joinpath(RAIZ, "herramientas", "idiomas")
    otros = isdir(d) ? sort([f[1:end-3] for f in readdir(d) if occursin(r"^[a-z]{2,3}\.js$", f)]) : String[]
    return vcat(["es"], otros)
end
preferencias_estado() = Dict("idioma" => Comun.Idioma.idioma_autor(), "idiomas" => idiomas_autor())

"Cambia el idioma del autor: lo escribe en sus preferencias (respetando lo demás que haya en el fichero)."
function cambiar_idioma(codigo)
    codigo in idiomas_autor() || error(ta("Idioma desconocido: {codigo}"; codigo = codigo))
    f = Comun.Idioma.preferencias_autor()
    mkpath(dirname(f))
    lineas = isfile(f) ? readlines(f) : String[]
    i = findfirst(l -> occursin(r"^\s*idioma\s*=", l), lineas)
    nueva = "idioma = \"$codigo\""
    i === nothing ? pushfirst!(lineas, nueva) : (lineas[i] = nueva)
    tmp = f * ".tmp"
    write(tmp, join(lineas, "\n") * "\n")
    reemplazar_fichero(tmp, f)
    Comun.Idioma.cargar_autor!(RAIZ; codigo = codigo, catalogos = CATALOGOS_AUTOR)
    return preferencias_estado()
end

"md/idioma.js y los catálogos de los textos del autor (solo esos ficheros del sistema)."
function fichero_idioma(ruta)
    m = match(r"^/sistema/(md/idioma\.js|(?:herramientas|biblioteca)/idiomas/[a-z]{2,3}\.js)$", ruta)
    f = m === nothing ? "" : joinpath(RAIZ, m[1])
    isfile(f) || return HTTP.Response(404)
    return HTTP.Response(200, ["Content-Type" => "text/javascript; charset=utf-8", "Cache-Control" => "no-store"], read(f))
end

function atender(req::HTTP.Request)
    HTTP.header(req, "Host", "") in ("127.0.0.1:$PUERTO", "localhost:$PUERTO") || return HTTP.Response(403, ta("Host no permitido"))
    ruta = String(first(split(req.target, '?')))
    if ruta in ("/", "/index.html", "/esperando", "/conceptos", "/todos", "/comun", "/ventana")
        # (/esperando: la página que se ve mientras arranca el panel de un códice, en vez de una pestaña en blanco)
        pagina = ruta == "/esperando" ? "esperando.html" : ruta == "/conceptos" ? "conceptos.html" :
                 ruta == "/todos" ? "todos.html" : ruta == "/comun" ? "comun.html" :
                 ruta == "/ventana" ? "ventana.html" : "biblioteca.html"
        # (la clave, también en la barra: su selector de idioma la usa)
        html = replace(navegacion(read(joinpath(@__DIR__, pagina), String)), "__CLAVE__" => CLAVE,
                       "__VENTANA__" => string(Ventana.PUERTO[]), "__WINDOWS__" => string(Sys.iswindows()))
        html = replace(html, "</head>" => "<link rel=\"icon\" href=\"/icono.ico\"></head>"; count = 1)
        Comun.Idioma.al_dia_autor!(RAIZ; catalogos = CATALOGOS_AUTOR)
        html = Comun.Idioma.con_idioma_autor(html, "/sistema/md/idioma.js", ["/sistema/herramientas/idiomas/", "/sistema/biblioteca/idiomas/"])
        return HTTP.Response(200, ["Content-Type" => "text/html; charset=utf-8", "Cache-Control" => "no-store"], html)
    elseif ruta == "/icono.ico"
        return HTTP.Response(200, ["Content-Type" => "image/x-icon", "Cache-Control" => "max-age=86400"], read(joinpath(@__DIR__, "icono.ico")))
    elseif ruta == "/quien"
        endswith(req.target, "?abrir") && Ventana.esperar_ventana()
        return json(Dict("biblioteca" => RAIZ))
    elseif ruta == "/arranque"
        # (la página de arranque, arrancando.html, pregunta esto hasta que contesta el Scriptorium: entonces se va a la portada)
        return json(Dict("listo" => true))
    elseif startswith(ruta, "/sistema/")
        return fichero_idioma(ruta)
    elseif startswith(ruta, "/ver/")
        return ver(ruta)
    elseif ruta == "/portal" || startswith(ruta, "/portal/")
        return ver_portal(ruta)
    end
    startswith(ruta, "/api/") || return HTTP.Response(404)
    HTTP.header(req, "X-Biblioteca-Clave", "") == CLAVE || return HTTP.Response(403, ta("Falta la clave de la biblioteca"))
    try
        q = HTTP.URIs.queryparams(HTTP.URI(req.target))
        req.method == "GET" && ruta == "/api/libros" && return json(libros())
        req.method == "GET" && ruta == "/api/sistema" && return json(estado_sistema(get(q, "id", "")))
        req.method == "GET" && ruta == "/api/panel" && return json(progreso_panel(get(q, "id", "")))
        req.method == "GET" && ruta == "/api/aplicacion" && return json(Aplicacion.estado(RAIZ))
        req.method == "GET" && ruta == "/api/conceptos" && return json(conceptos_estado(get(q, "biblioteca", "sistema")))
        req.method == "GET" && ruta == "/api/conceptos/propuesta" && return json(propuesta_estado())
        req.method == "GET" && ruta == "/api/todos" && return json(estado_todos())
        req.method == "GET" && ruta == "/api/todos/trabajo" && return json(trabajo_estado())
        req.method == "GET" && ruta == "/api/comun" && return json(comun_estado())
        req.method == "GET" && ruta == "/api/preferencias" && return json(preferencias_estado())
        req.method == "POST" || return HTTP.Response(405)
        datos = JSON.parse(String(req.body))
        ruta == "/api/abrir" && return json(abrir_panel(String(datos["id"])))
        ruta == "/api/cerrar" && return json(cerrar_panel(String(datos["id"])))
        ruta == "/api/crear" && return json(crear(datos))
        ruta == "/api/anadir" && return json(anadir(datos))
        ruta == "/api/quitar" && return json(quitar(String(datos["id"])))
        ruta == "/api/carpeta" && return json(abrir_carpeta(String(datos["id"])))
        ruta == "/api/vscode" && return json(abrir_vscode(String(datos["id"])))
        ruta == "/api/arrancar" && return json(arrancar_codice(String(datos["id"])))
        ruta == "/api/actualizar" && return json(actualizar(String(datos["id"]), get(datos, "guardar_antes", false) === true))
        ruta == "/api/aplicacion" && return json(Aplicacion.poner_al_dia(RAIZ))
        ruta == "/api/salir" && return json(salir(get(datos, "seguro", false) === true))
        ruta == "/api/icono" && return json(crear_icono())
        ruta == "/api/conceptos" && return json(conceptos_accion(datos))
        ruta == "/api/todos" && return json(todos_accion(datos))
        ruta == "/api/comun" && return json(comun_accion(datos))
        ruta == "/api/preferencias" && return json(cambiar_idioma(String(datos["idioma"])))
        return HTTP.Response(404)
    catch e
        return json(Dict("error" => e isa ErrorLibro ? e.mensaje : sprint(showerror, e)); estado = 400)
    end
end

function abrir_navegador(url)
    get(ENV, "CODICE_NO_NAVEGADOR", "") in ("", "0") || return
    Ventana.ACTIVA && Ventana.abrir(url) && return
    try
        Sys.iswindows() ? run(`cmd /c start "" $url`; wait = false) : Sys.isapple() ? run(`open $url`; wait = false) :
                          run(`xdg-open $url`; wait = false)
    catch
    end
end

# ¿Ya está abierta? Entonces solo se abre en el navegador
# (con paciencia: si la máquina está ocupada, uno abierto puede tardar en contestar, y se abriría otro)
const YA = findfirst(p -> p != PUERTO && !puerto_libre(p) &&
                         get(something(preguntar(p, "/quien"; espera = 10), Dict()), "biblioteca", "") == RAIZ, collect(PUERTOS))
if YA !== nothing
    println(ta("El Scriptorium ya estaba abierto (en otra ventana, o arrancado sin ventana): lo abro en el navegador,"))
    println(ta("{url} . Para cerrarla, cierra la ventana donde se arrancó."; url = "http://127.0.0.1:$(PUERTOS[YA])/"))
    # (la página de arranque, si se abrió, se va a él; si no, se abre en el navegador)
    let url = "http://127.0.0.1:$(PUERTOS[YA])/" * PORTADA
        Arranque.abierta() ? Arranque.ir_a(url) : abrir_navegador(url)
    end
    isinteractive() || sleep(6)          # (que se pueda leer antes de que se cierre esta ventana)
    exit(0)
end

# (los paneles arrancados desde aquí se cierran con la biblioteca)
atexit(() -> foreach(a -> process_running(a.proceso) && matar(getpid(a.proceso)), values(ARRANCADOS)))

stdout isa Base.TTY && (Sys.iswindows() ? ccall((:SetConsoleTitleW, "kernel32"), stdcall, Cint, (Cwstring,), "Scriptorium") :
                                          print(stdout, "\e]0;Scriptorium\a"))      # (el título de la ventana: cuál cerrar si hay varias)
println(ta("Scriptorium en {url}   (para cerrarlo, cierra esta ventana o pulsa Ctrl+C)"; url = "http://127.0.0.1:$PUERTO/"))
const PAGINA_ARRANQUE = Arranque.abierta()
Arranque.terminar()                  # (deja el puerto, en el que estaba la página de arranque, al servidor de verdad)
Ventana.ACTIVA && Ventana.escuchar(PUERTO)
servidor = HTTP.serve!(atender, "127.0.0.1", PUERTO)
Ventana.ACTIVA && Ventana.vigilar(ocupado)      # (cerrada su ventana, termina: no hay otra que cerrar)
PAGINA_ARRANQUE || abrir_navegador("http://127.0.0.1:$PUERTO/" * PORTADA)   # (si no, la página de arranque se va a la portada)
# (y, mientras el autor mira la portada, se prepara «Conceptos comunes»: su primera llamada compilaba en ella ~2 s)
@async try conceptos_estado() catch end
if !isinteractive()
    try
        wait(servidor)
    catch e
        e isa InterruptException || rethrow()
    end
end
