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
# Ojo: el repositorio es PÚBLICO. Antes de guardar una captura nueva, mírala: ni rutas de tu ordenador, ni
# direcciones, ni claves.
#
# Es una herramienta PROPIA de este códice (herramientas/libro/: no viaja a otros códices).

const RAIZ = normpath(joinpath(@__DIR__, "..", "..", ".."))
const ACCIONES = joinpath(@__DIR__, "acciones")
const SERVIDOR = 8117
const PANEL = 8217

# nombre => (capítulo donde va, dirección —:servidor o :panel— y ruta, ancho y alto de la ventana)
const CAPTURAS = [
    "portada"            => ("Leer_un_Codice",         :servidor, "/index.html", 1200, 3200),
    "mapa"               => ("Leer_un_Codice",         :servidor, "/Mapa/index.html#c=librerias_y_practicas.media", 1200, 640),
    "cascada"            => ("Ejecutar_el_Codigo",     :servidor, "/Temas/Ejecutar_el_Codigo/index.html", 1100, 3200),
    "panel_configuracion"=> ("Crear_un_Codice",        :panel,    "/configuracion", 1200, 3200),
    "panel_contenido"    => ("Escribir_un_Capitulo",   :panel,    "/contenido", 1200, 3200),
    "panel_escribir"     => ("Escribir_un_Capitulo",   :panel,    "/escribir?capitulo=Leer_un_Codice", 1300, 800),
    "ayuda"              => ("Librerias_y_Practicas",  :servidor, "/Temas/Librerias_y_Practicas/index.html", 1200, 3200),
    "itinerario"         => ("Mapa_de_Conceptos",      :servidor, "/Mapa/curso.html#o=librerias_y_practicas.media", 1200, 3200),
    "panel_cursos"       => ("Cursos_de_un_Codice",    :panel,    "/cursos", 1200, 3200),
    "curso"              => ("Cursos_de_un_Codice",    :servidor, "/Cursos/taller-autores/index.html", 1200, 3200),
    "panel_referencias"  => ("Referencias_e_Imagenes", :panel,    "/referencias", 1200, 3200),
    "panel_imagenes"     => ("Referencias_e_Imagenes", :panel,    "/imagenes", 1200, 3200),
    "panel_estado"       => ("Panel_y_Mantenimiento",  :panel,    "/", 1200, 3200),
    "panel_publicar"     => ("Publicar",               :panel,    "/publicar", 1200, 3200),
]

using Sockets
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
    for p in (SERVIDOR, PANEL)
        libre(p) || error("El puerto $p está ocupado: cierra lo que lo use (o cambia SERVIDOR y PANEL en capturas.jl)")
    end
    entorno = ["CODICE_LLM_CONFIG" => joinpath(RAIZ, "pruebas", "sin_modelo.toml"), "CODICE_NO_NAVEGADOR" => "1",
               "CODICE_SIN_ACOMPANANTES" => "1"]
    jl = Base.julia_cmd()
    servidor = run(pipeline(addenv(Cmd(`$jl --startup-file=no Julia/Servidor/arrancar.jl $SERVIDOR`; dir = RAIZ), entorno...);
                            stdout = devnull, stderr = devnull); wait = false)
    panel = run(pipeline(addenv(Cmd(`$jl --startup-file=no --project=Julia/Servidor herramientas/panel/panel.jl $PANEL`; dir = RAIZ),
                                entorno...); stdout = devnull, stderr = devnull); wait = false)
    esperar_a("http://127.0.0.1:$SERVIDOR/api/salud")
    esperar_a("http://127.0.0.1:$PANEL/")
    return [servidor, panel]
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
    url = "http://127.0.0.1:$(donde === :panel ? PANEL : SERVIDOR)$ruta"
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
    procesos = arrancar()
    fallos = 0
    try
        for (nombre, datos) in lista
            capturar(nombre, datos) || (fallos += 1)
        end
    finally
        foreach(kill, procesos)
    end
    fallos == 0 || (println("$fallos capturas fallaron"); exit(1))
end

main(ARGS)
