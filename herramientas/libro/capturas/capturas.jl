# capturas.jl — las CAPTURAS de pantalla del tutorial (el códice de ejemplo, «Cómo se hace un códice»)
#
#   julia --project=Julia/Servidor herramientas/libro/capturas/capturas.jl [nombre…]
#
# Sin nombres, las hace todas; con nombres (p. ej. `estado mapa`), solo esas. Cada una se guarda en
# Temas/<Capítulo>/img/<nombre>.png, que está en el registro de créditos como figura propia con esta fuente: si cambia
# el aspecto del panel o de las páginas, se vuelven a sacar con esta orden y quedan iguales.
#
# Arranca, en puertos propios, el servidor del códice (8117: ejecuta los bloques y sirve las páginas) y el panel
# (8217), SIN MODELO DE LENGUAJE (pruebas/sin_modelo.toml: nunca el llm.toml de quien lo ejecuta, que saldría en la
# página Configuración) ni servidores acompañantes, y los cierra al acabar. Cada captura es una ACCIÓN de acciones/
# (JavaScript que se ejecuta en la página con pruebas/navegador.mjs: espera a que se dibuje, pulsa lo que haga falta
# y marca el recuadro que se captura) más ayudas.js. Necesita Node 22+ y Chrome o Edge.
#
# El SCRIPTORIUM se captura de uno APARTE (el de quien ejecuta esto, con su lista personal de códices, no se toca): una
# copia de este repositorio en una carpeta temporal (otra raíz: no se confunde con el que esté abierto), con una carpeta
# personal temporal (HOME y USERPROFILE; los paquetes de Julia, los de siempre) cuyo registro lleva un solo códice: el de
# IA, si está al lado de este repositorio (../InteligenciaArtificial), o si no el de ejemplo de la copia. Su puerto, el
# primero libre entre el 8090 y el 8099. Lo arranca solo si se pide una captura suya, y lo cierra al acabar.
#
# Las capturas que enseñan una RESPUESTA DEL ASISTENTE (dirección :servidor_modelo) usan otro servidor del códice (8118)
# cuyo modelo es el falso de pruebas/modelo_falso.jl (18779) con las respuestas GRABADAS de grabadas/ (de un modelo de
# verdad, una vez: cada fichero dice cómo se graba): salen iguales sin modelo, sin gastar y sin la configuración de
# nadie. La página dice el nombre del modelo que la grabó (el `modelo` de las grabadas) y lo que tardó.
#
# Para probar una acción nueva sin arrancar cada vez el servidor y el panel: arrancarlos a mano en el 8117 y el 8217
# (con las mismas variables de entorno de arrancar(), abajo) y ejecutar esto con CAPTURAS_REUSAR=1. Para recortar
# algo que se mueve al cambiar lo de encima (un bloque que ejecuta antes los anteriores), marcoDentro de ayudas.js.
#
# Ojo: el repositorio es PÚBLICO. Antes de guardar una captura nueva, mírala: ni rutas de tu ordenador, ni
# direcciones, ni claves.
#
# Es una herramienta PROPIA de este códice (herramientas/libro/: no viaja a otros códices).

const RAIZ = normpath(joinpath(@__DIR__, "..", "..", ".."))
const ACCIONES = joinpath(@__DIR__, "acciones")
const SERVIDOR = 8117
const PANEL = 8217
const SERVIDOR_MODELO = 8118                           # (el del modelo falso con respuestas grabadas)
const MODELO_FALSO = 18779
const GRABADAS = joinpath(@__DIR__, "grabadas")
const SCRIPTORIUM = Ref(0)                             # (su puerto, cuando está en marcha)

# nombre => (capítulo donde va, dirección —:servidor, :panel, :scriptorium o :servidor_modelo— y ruta, ancho y alto de la ventana)
const CAPTURAS = [
    "scriptorium"        => ("Crear_un_Codice",        :scriptorium, "/", 1100, 700),
    "portada"            => ("Leer_un_Codice",         :servidor, "/index.html", 1200, 3200),
    "mapa"               => ("Leer_un_Codice",         :servidor, "/Mapa/index.html#c=librerias_y_practicas.media", 1200, 640),
    "cascada"            => ("Ejecutar_el_Codigo",     :servidor, "/Temas/Ejecutar_el_Codigo/index.html", 1100, 3200),
    "panel_configuracion"=> ("Crear_un_Codice",        :panel,    "/configuracion", 1200, 3200),
    "panel_contenido"    => ("Escribir_un_Capitulo",   :panel,    "/contenido", 1200, 3200),
    "panel_escribir"     => ("Escribir_un_Capitulo",   :panel,    "/escribir?capitulo=Leer_un_Codice", 1300, 800),
    "panel_escribir_pagina" => ("Escribir_un_Capitulo", :panel,    "/escribir?capitulo=Leer_un_Codice", 1300, 800),
    "ayuda"              => ("Librerias_y_Practicas",  :servidor, "/Temas/Librerias_y_Practicas/index.html", 1200, 3200),
    "itinerario"         => ("Mapa_de_Conceptos",      :servidor, "/Mapa/curso.html#o=librerias_y_practicas.media", 1200, 3200),
    "panel_cursos"       => ("Cursos_de_un_Codice",    :panel,    "/cursos", 1200, 3200),
    "curso"              => ("Cursos_de_un_Codice",    :servidor, "/Cursos/taller-autores/index.html", 1200, 3200),
    "panel_referencias"  => ("Referencias_e_Imagenes", :panel,    "/referencias", 1200, 3200),
    "panel_imagenes"     => ("Referencias_e_Imagenes", :panel,    "/imagenes", 1200, 3200),
    "panel_estado"       => ("Panel_y_Mantenimiento",  :panel,    "/", 1200, 3200),
    "panel_publicar"     => ("Publicar",               :panel,    "/publicar", 1200, 3200),
    "mapa_itinerario"    => ("Leer_un_Codice",         :servidor, "/Mapa/index.html#c=librerias_y_practicas.mediana", 1200, 700),
    "asistente"          => ("Leer_un_Codice",         :servidor, "/Temas/Mapa_de_Conceptos/index.html", 1200, 800),
    "asistente_explica"  => ("Leer_un_Codice",         :servidor_modelo, "/Temas/Librerias_y_Practicas/index.html", 1200, 1060),
    "empieza"            => ("Ejecutar_el_Codigo",     :servidor, "/Julia/empieza.html", 1100, 800),
    "lienzo_3d"          => ("Ejecutar_el_Codigo",      :servidor, "/Temas/Codigo_Ejecutable/index.html", 1100, 1400),
    "atractor"           => ("Codigo_Ejecutable",      :servidor, "/Temas/Codigo_Ejecutable/index.html", 1100, 1400),
    "panel_itinerarios"  => ("Mapa_de_Conceptos",      :panel,    "/itinerarios", 1200, 800),
    "panel_revisiones"   => ("Modelos_de_Lenguaje",    :panel,    "/revisiones", 1200, 800),
    "panel_modelos"      => ("Modelos_de_Lenguaje",    :panel,    "/configuracion", 1200, 3200),
    "panel_tareas"       => ("Panel_y_Mantenimiento",  :panel,    "/tareas", 1200, 800),
    "panel_guardar"      => ("Publicar",               :panel,    "/publicar", 1200, 3200),
    "scriptorium_nuevo"  => ("Crear_un_Codice",        :scriptorium, "/", 1000, 1400),
    "scriptorium_mantenimiento" => ("Crear_un_Codice", :scriptorium, "/todos", 1200, 900),
    "scriptorium_portal" => ("Biblioteca_de_Codices",  :scriptorium, "/comun", 1200, 900),
    "portal"             => ("Biblioteca_de_Codices",  :servidor, "/portal/web/index.html", 1200, 800),
    "itinera"            => ("Leer_un_Codice",         :servidor, "/portal/web/itinera-sudokus-y-reinas.html", 1200, 800),
]

using Sockets, JSON, TOML
libre(p) = try close(Sockets.connect("127.0.0.1", p)); false catch; true end

function esperar_a(url; segundos = 240)
    for _ in 1:segundos
        try
            success(pipeline(`curl -s -f $url`; stdout = devnull, stderr = devnull)) && return true
        catch
        end
        sleep(1)
    end
    error("No responde $url")
end

function arrancar()
    # CAPTURAS_REUSAR=1: el servidor y el panel ya están en marcha en sus puertos (para probar acciones una a una)
    get(ENV, "CAPTURAS_REUSAR", "") == "1" && return Base.Process[]
    for p in (SERVIDOR, PANEL)
        libre(p) || error("El puerto $p está ocupado: cierra lo que lo use (o cambia SERVIDOR y PANEL en capturas.jl)")
    end
    entorno = ["CODICE_LLM_CONFIG" => joinpath(RAIZ, "pruebas", "sin_modelo.toml"), "CODICE_NO_NAVEGADOR" => "1",
               "CODICE_SIN_ACOMPANANTES" => "1",
               # (un cuaderno del lector vacío: las capturas enseñan a un lector nuevo, sin el avance de quien las saca)
               "CODICE_CUADERNO" => mktempdir()]
    jl = Base.julia_cmd()
    servidor = run(pipeline(addenv(Cmd(`$jl --startup-file=no Julia/Servidor/arrancar.jl $SERVIDOR`; dir = RAIZ), entorno...);
                            stdout = devnull, stderr = devnull); wait = false)
    panel = run(pipeline(addenv(Cmd(`$jl --startup-file=no --project=Julia/Servidor herramientas/panel/panel.jl $PANEL`; dir = RAIZ),
                                entorno...); stdout = devnull, stderr = devnull); wait = false)
    esperar_a("http://127.0.0.1:$SERVIDOR/api/salud")
    esperar_a("http://127.0.0.1:$PANEL/")
    return [servidor, panel]
end

# El servidor del códice de las capturas con respuestas grabadas (:servidor_modelo): su modelo es el falso, que responde
# lo grabado en grabadas/, con el nombre del modelo que lo grabó
function arrancar_con_modelo()
    get(ENV, "CAPTURAS_REUSAR", "") == "1" && return Base.Process[]
    for p in (SERVIDOR_MODELO, MODELO_FALSO)
        libre(p) || error("El puerto $p está ocupado: cierra lo que lo use (o cambia SERVIDOR_MODELO y MODELO_FALSO en capturas.jl)")
    end
    modelos = unique(TOML.parsefile(f)["modelo"] for f in readdir(GRABADAS; join = true) if endswith(f, ".toml"))
    length(modelos) == 1 || error("Las respuestas de grabadas/ tienen que ser de un mismo modelo (hay: $(join(modelos, ", ")))")
    tmp = mktempdir()
    config = joinpath(tmp, "llm.toml")
    write(config, "url = \"http://127.0.0.1:$MODELO_FALSO/v1\"\nclave = \"falsa\"\nmodelo = \"$(only(modelos))\"\n")
    jl = Base.julia_cmd()
    falso = run(pipeline(Cmd(`$jl --startup-file=no --project=Julia/Servidor pruebas/modelo_falso.jl $(joinpath(tmp, "eco")) $MODELO_FALSO $GRABADAS`;
                             dir = RAIZ); stdout = devnull, stderr = devnull); wait = false)
    entorno = ["CODICE_LLM_CONFIG" => config, "CODICE_NO_NAVEGADOR" => "1", "CODICE_SIN_ACOMPANANTES" => "1",
               "CODICE_CUADERNO" => joinpath(tmp, "cuaderno")]
    servidor = run(pipeline(addenv(Cmd(`$jl --startup-file=no Julia/Servidor/arrancar.jl $SERVIDOR_MODELO`; dir = RAIZ), entorno...);
                            stdout = devnull, stderr = devnull); wait = false)
    esperar_a("http://127.0.0.1:$SERVIDOR_MODELO/api/salud")
    return [falso, servidor]
end

function arrancar_scriptorium()
    tmp = mktempdir()
    sistema, casa = joinpath(tmp, "sistema"), joinpath(tmp, "casa")
    run(`git clone -q $RAIZ $sistema`)
    ia = normpath(joinpath(RAIZ, "..", "InteligenciaArtificial"))
    codice = isfile(joinpath(ia, "libro.toml")) ? rstrip(ia, ['\\', '/']) : sistema
    mkpath(joinpath(casa, ".libros-vivos"))
    write(joinpath(casa, ".libros-vivos", "biblioteca.json"),
          JSON.json(Dict("libros" => [Dict("ruta" => codice, "anadido" => "2026-12-13")], "carpeta_libros" => casa), 1))
    jl = Base.julia_cmd()
    run(Cmd(`$jl --startup-file=no --project=Julia/Servidor -e "using Pkg; Pkg.instantiate()"`; dir = sistema))
    entorno = ["HOME" => casa, "USERPROFILE" => casa, "CODICE_NO_NAVEGADOR" => "1",
               "JULIA_DEPOT_PATH" => join(DEPOT_PATH, Sys.iswindows() ? ";" : ":")]
    proceso = run(pipeline(addenv(Cmd(`$jl --startup-file=no biblioteca/biblioteca.jl`; dir = sistema), entorno...);
                           stdout = devnull, stderr = devnull); wait = false)
    # (su puerto: el que dice ser el Scriptorium de la copia)
    for _ in 1:300
        for p in 8090:8099
            libre(p) && continue
            r = try read(pipeline(`curl -s -f http://127.0.0.1:$p/quien`; stderr = devnull), String) catch; "" end
            occursin("biblioteca", r) && try normpath(JSON.parse(r)["biblioteca"]) == normpath(sistema) catch; false end &&
                return proceso, p, tmp
        end
        sleep(1)
    end
    kill(proceso)
    error("El Scriptorium aparte no ha arrancado")
end

function capturar(nombre, (capitulo, donde, ruta, ancho, alto))
    accion = joinpath(ACCIONES, nombre * ".js")
    codigo = "(async () => {\n" * read(joinpath(@__DIR__, "ayudas.js"), String) * "\n" * read(accion, String) *
             "\nreturn q('#__marco') ? 'ok' : 'sin marco';\n})()"
    tmp = tempname() * ".js"
    write(tmp, codigo)
    carpeta = joinpath(RAIZ, "Temas", capitulo, "img")
    mkpath(carpeta)
    foto = joinpath(carpeta, nombre * ".png")
    puerto = donde === :panel ? PANEL : donde === :scriptorium ? SCRIPTORIUM[] : donde === :servidor_modelo ? SERVIDOR_MODELO : SERVIDOR
    url = "http://127.0.0.1:$puerto$ruta"
    salida = read(Cmd(`node pruebas/navegador.mjs $url @$tmp --espera=1500 --ancho=$ancho --alto=$alto --foto=$foto '--elemento=#__marco'`;
                      dir = RAIZ), String)
    rm(tmp; force = true)
    ok = occursin("\"ok\"", salida) && occursin("captura:", salida)
    println(ok ? "✓ " : "✗ ", rpad(nombre, 22), relpath(foto, RAIZ), ok ? "" : "\n" * salida)
    return ok
end

function main(pedidas)
    desconocidas = setdiff(pedidas, first.(CAPTURAS))
    isempty(desconocidas) || error("No hay capturas con esos nombres: $(join(desconocidas, ", "))")
    lista = isempty(pedidas) ? CAPTURAS : filter(c -> first(c) in pedidas, CAPTURAS)
    procesos = any(c -> last(c)[2] in (:servidor, :panel), lista) ? arrancar() : Base.Process[]
    any(c -> last(c)[2] === :servidor_modelo, lista) && append!(procesos, arrancar_con_modelo())
    temporal = ""
    if any(c -> last(c)[2] === :scriptorium, lista)
        proceso, SCRIPTORIUM[], temporal = arrancar_scriptorium()
        push!(procesos, proceso)
    end
    fallos = 0
    try
        for (nombre, datos) in lista
            capturar(nombre, datos) || (fallos += 1)
        end
    finally
        foreach(kill, procesos)
        isempty(temporal) || (sleep(2); try rm(temporal; recursive = true, force = true) catch; end)
    end
    fallos == 0 || (println("$fallos capturas fallaron"); exit(1))
end

main(ARGS)
