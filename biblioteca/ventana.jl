#=
ventana.jl — EL SCRIPTORIUM COMO UN PROGRAMA MÁS: su icono, su ventana propia y sin ventana negra (ni terminal).

  · El ICONO: un acceso directo (en el escritorio y en el menú de inicio) que lanza `scriptorium.bat ventana` sin consola
    (`conhost --headless`) y con la carpeta de trabajo en la aplicación (la ruta no va en la orden: con espacios o acentos
    no arrancaba). Lo crea el botón «Crear el icono» de la portada: `crear_icono`. En LINUX, un `.desktop` (en el menú de
    aplicaciones y en el escritorio) y en MAC, una aplicación mínima (`Scriptorium.app`, en ~/Aplicaciones, con un enlace
    en el escritorio): los dos lanzan `scriptorium.sh ventana`; la imagen, la de icono.ico.
  · La VENTANA: Chrome, Edge o Brave en «modo aplicación» (`--app=`: sin pestañas ni barra de direcciones), con el perfil
    de siempre del autor. Sin ninguno de los tres, el navegador que tenga.
  · Las PESTAÑAS: esa ventana no las tiene; las pone `ventana.html` (una para el Scriptorium y una por panel abierto).
  · CERRARLO: sin ventana negra que cerrar, el programa acaba solo al cerrar su ventana. Cada página del Scriptorium
    mantiene una conexión con `escuchar` (navegacion.html): cuando se corta (el navegador la corta al cerrar la página,
    aunque esté parada en segundo plano: por eso no se cuentan preguntas periódicas), `vigilar` espera un poco (una
    recarga, un cambio de página) y termina; NUNCA si hay algo `ocupado` (un panel abierto desde aquí, un trabajo en
    marcha): cortarlo perdería lo que el autor tenga a medias. El icono, entonces, vuelve a abrir la ventana del que
    sigue en marcha. También hay un botón «Cerrar».

Con `scriptorium.bat` o `scriptorium.sh` a secas (la ventana negra), nada de esto actúa. Lo que se escribiría en la consola queda en
~/.libros-vivos/scriptorium-<puerto>.log. Solo usa lo que trae Julia de serie: se carga antes que los paquetes.
=#
module Ventana

using Sockets

"¿Se ha abierto con el icono? (scriptorium.bat ventana, o scriptorium.sh ventana)"
const ACTIVA = get(ENV, "SCRIPTORIUM_VENTANA", "") == "1"

# ── La ventana ──
const NAVEGADORES = [("Chrome", ["Google", "Chrome", "Application", "chrome.exe"]),
                     ("MSEdge", ["Microsoft", "Edge", "Application", "msedge.exe"]),
                     ("Brave", ["BraveSoftware", "Brave-Browser", "Application", "brave.exe"])]
# (en Mac, su programa dentro de la aplicación; en Linux, su orden)
const NAVEGADORES_MAC = [("Google Chrome.app", "Google Chrome"), ("Microsoft Edge.app", "Microsoft Edge"),
                         ("Brave Browser.app", "Brave Browser"), ("Chromium.app", "Chromium")]
const NAVEGADORES_LINUX = ["google-chrome", "google-chrome-stable", "chromium", "chromium-browser", "microsoft-edge",
                           "microsoft-edge-stable", "brave-browser", "brave"]
function navegador_mac()
    for d in ("/Applications", joinpath(homedir(), "Applications")), (app, exe) in NAVEGADORES_MAC
        p = joinpath(d, app, "Contents", "MacOS", exe)
        isfile(p) && return p
    end
    return nothing
end
function navegador_linux()
    hay = filter(n -> Sys.which(n) !== nothing, NAVEGADORES_LINUX)
    isempty(hay) && return nothing
    suyo = try read(pipeline(ignorestatus(`xdg-settings get default-web-browser`); stderr = devnull), String) catch; "" end
    i = findfirst(n -> startswith(suyo, n * "."), hay)         # («google-chrome.desktop»)
    return Sys.which(hay[something(i, 1)])
end
"El navegador para el modo aplicación: el del autor, si es uno de ellos; si no, el primero que haya. O nothing."
function navegador()
    Sys.isapple() && return navegador_mac()
    Sys.iswindows() || return navegador_linux()
    bases = [ENV[v] for v in ("ProgramFiles", "ProgramFiles(x86)", "LOCALAPPDATA") if haskey(ENV, v)]
    hay = [(n, joinpath(b, r...)) for (n, r) in NAVEGADORES for b in bases if isfile(joinpath(b, r...))]
    isempty(hay) && return nothing
    clave = raw"HKCU\Software\Microsoft\Windows\Shell\Associations\UrlAssociations\https\UserChoice"
    suyo = try read(pipeline(Cmd(`reg query $clave /v ProgId`; ignorestatus = true); stderr = devnull), String) catch; "" end
    i = findfirst(h -> occursin(h[1], suyo), hay)
    return hay[something(i, 1)][2]
end
"Abre `url` en una ventana propia. `false` si no se puede (y entonces, el navegador de siempre)."
function abrir(url)
    exe = navegador()
    exe === nothing && return false
    try
        # (SCRIPTORIUM_NAVEGADOR_OPCIONES: para probar, p. ej. con un perfil aparte)
        opciones = split(get(ENV, "SCRIPTORIUM_NAVEGADOR_OPCIONES", ""), '|'; keepempty = false)
        run(Cmd(`$exe --app=$url $opciones`; detach = true); wait = false)
        return true
    catch
        return false
    end
end

"Lo que iría a la consola, a un fichero (uno por puerto: el de otro Scriptorium abierto no se puede escribir)."
function registro(puerto)
    try
        f = joinpath(mkpath(joinpath(homedir(), ".libros-vivos")), "scriptorium-$puerto.log")
        io = open(f, "w")
        redirect_stdout(io); redirect_stderr(io)
        @async while true
            sleep(2)
            flush(io)
        end
        atexit(() -> flush(io))
    catch
    end
end

"""
La dirección del Scriptorium de esta misma aplicación que ya esté en marcha, o `nothing`. Antes de cargar nada: así el
icono abre su ventana en un segundo. Se lo pregunta con `?abrir`, que además le dice que no termine: viene una ventana.
"""
function en_marcha(raiz, puertos, libre)
    buscado = "\"biblioteca\":\"" * replace(raiz, "\\" => "\\\\") * "\""
    for p in puertos
        libre(p) && continue
        respuesta = Ref("")
        sock = try connect(ip"127.0.0.1", p) catch; continue end
        plazo = Timer(_ -> close(sock), 4)
        try
            write(sock, "GET /quien?abrir HTTP/1.1\r\nHost: 127.0.0.1:$p\r\nConnection: close\r\n\r\n")
            respuesta[] = read(sock, String)
        catch
        finally
            close(plazo); close(sock)
        end
        occursin(buscado, respuesta[]) && return "http://127.0.0.1:$p/"
    end
    return nothing
end

# ── Saber si la ventana sigue abierta ──
const PUERTO = Ref(0)                   # (el de las conexiones; 0: sin ventana propia, las páginas no se conectan)
const ABIERTAS = Ref(0)
const DESDE = Ref(Inf)                  # (desde cuándo no hay ninguna, más la espera que haga falta)
const ESPERA = 20.0

"Escucha las conexiones de las páginas, en un puerto propio: cada una dura lo que dure su página."
function escuchar(puerto_scriptorium)
    puerto, srv = listenany(ip"127.0.0.1", 18090)
    PUERTO[] = puerto
    DESDE[] = time() + 60               # (la primera vez, con tiempo para que el navegador arranque)
    @async while isopen(srv)
        sock = try accept(srv) catch; break end
        @async try
            while !isempty(readline(sock)) end
            write(sock, "HTTP/1.1 200 OK\r\nContent-Type: text/event-stream\r\nCache-Control: no-store\r\n" *
                        "Access-Control-Allow-Origin: http://127.0.0.1:$puerto_scriptorium\r\n\r\n: aquí\n\n")
            ABIERTAS[] += 1
            try
                while !eof(sock) readavailable(sock) end
            finally
                ABIERTAS[] -= 1
                ABIERTAS[] == 0 && (DESDE[] = max(DESDE[], time()))
            end
        catch
        finally
            close(sock)
        end
    end
end
"Que no termine todavía: viene una ventana nueva."
esperar_ventana() = (DESDE[] = max(DESDE[] == Inf ? 0.0 : DESDE[], time() + 20))

"Termina el programa cuando su ventana lleva un rato cerrada y no hay nada `ocupado()`."
function vigilar(ocupado)
    @async while true
        sleep(2)
        (ABIERTAS[] > 0 || time() < DESDE[] + ESPERA) && continue
        try ocupado() catch; true end && continue
        println("· La ventana se ha cerrado y no hay nada en marcha: fin.")
        exit(0)
    end
end

# ── El icono ──
"Las carpetas donde va: el escritorio y el menú de inicio. (SCRIPTORIUM_ICONOS: otra, para probar)"
function carpetas_icono()
    haskey(ENV, "SCRIPTORIUM_ICONOS") && return [ENV["SCRIPTORIUM_ICONOS"]]
    orden = "[Console]::OutputEncoding=[Text.Encoding]::UTF8; [Environment]::GetFolderPath('Desktop'); [Environment]::GetFolderPath('Programs')"
    return filter(isdir, strip.(split(read(`powershell -NoProfile -Command $orden`, String), '\n'; keepempty = false)))
end
"Crea (o rehace, si la aplicación ha cambiado de carpeta) el icono en este sistema. Devuelve cuál es: windows, mac o linux."
function crear_icono(raiz)
    Sys.iswindows() && (icono_windows(raiz); return "windows")
    Sys.isapple() && (icono_mac(raiz, haskey(ENV, "SCRIPTORIUM_ICONOS") ? ENV["SCRIPTORIUM_ICONOS"] : joinpath(homedir(), "Applications"),
                                joinpath(homedir(), "Desktop")); return "mac")
    datos = get(ENV, "XDG_DATA_HOME", "")
    icono_linux(raiz, haskey(ENV, "SCRIPTORIUM_ICONOS") ? ENV["SCRIPTORIUM_ICONOS"] :
                      joinpath(isempty(datos) ? joinpath(homedir(), ".local", "share") : datos, "applications"), escritorio_linux())
    return "linux"
end

"Las imágenes PNG de un .ico: ancho → bytes."
function imagenes_ico(fichero)
    b = read(fichero)
    entero(i, n) = sum(Int(b[i + k]) << 8k for k in 0:n-1)
    sale = Dict{Int, Vector{UInt8}}()
    for k in 0:entero(5, 2)-1
        e = 7 + 16k
        ancho = b[e] == 0 ? 256 : Int(b[e])
        ini = entero(e + 12, 4) + 1
        datos = b[ini:ini + entero(e + 8, 4) - 1]
        datos[1:4] == UInt8[0x89, 0x50, 0x4e, 0x47] && (sale[ancho] = datos)
    end
    return sale
end

"El escritorio en Linux (en el idioma del sistema), o nothing."
function escritorio_linux()
    d = try strip(read(pipeline(`xdg-user-dir DESKTOP`; stderr = devnull), String)) catch; joinpath(homedir(), "Desktop") end
    return isdir(d) && rstrip(d, '/') != rstrip(homedir(), '/') ? String(d) : nothing     # (sin escritorio, xdg-user-dir da la carpeta personal)
end
"""
En Linux: `Scriptorium.desktop` en `menu` (las aplicaciones del usuario) y, si hay `escritorio`, también en él.
"""
function icono_linux(raiz, menu, escritorio)
    imagen = joinpath(mkpath(joinpath(homedir(), ".libros-vivos")), "scriptorium.png")
    pngs = imagenes_ico(joinpath(raiz, "biblioteca", "icono.ico"))
    write(imagen, pngs[maximum(keys(pngs))])
    # (en Exec, entre comillas y con lo especial escapado; la barra, dos veces: el valor es además una cadena; un % se dobla)
    entre_comillas(s) = "\"" * replace(replace(s, r"([\"`$\\])" => s"\\\1"), "\\" => "\\\\", "%" => "%%") * "\""
    texto = """
        [Desktop Entry]
        Type=Application
        Name=Scriptorium
        Exec=/bin/sh $(entre_comillas(joinpath(raiz, "scriptorium.sh"))) ventana
        Icon=$imagen
        Terminal=false
        Categories=Office;Education;
        """
    for d in (menu, escritorio)
        d === nothing && continue
        f = joinpath(mkpath(d), "Scriptorium.desktop")
        write(f, texto)
        chmod(f, 0o755)
        # (GNOME no deja abrir uno del escritorio sin marcarlo como de confianza; donde no exista `gio`, no hace falta)
        d === escritorio && try run(pipeline(`gio set $f metadata::trusted true`; stdout = devnull, stderr = devnull)) catch end
    end
end

"""
En Mac: una aplicación mínima en `carpeta` (la de aplicaciones del usuario) y, si se puede, un enlace en `escritorio`.
Su programa lanza `scriptorium.sh ventana` y termina: así otra pulsación lo vuelve a lanzar, y abre la ventana del que
esté en marcha.
"""
function icono_mac(raiz, carpeta, escritorio)
    app = joinpath(carpeta, "Scriptorium.app")
    mkpath(joinpath(app, "Contents", "MacOS")); mkpath(joinpath(app, "Contents", "Resources"))
    # el .icns: cada imagen PNG con su tipo (los tamaños que admite)
    pngs = imagenes_ico(joinpath(raiz, "biblioteca", "icono.ico"))
    trozos = [(tipo, pngs[n]) for (tipo, n) in (("ic07", 128), ("ic08", 256), ("ic09", 512)) if haskey(pngs, n)]
    open(joinpath(app, "Contents", "Resources", "icono.icns"), "w") do io
        write(io, "icns", hton(UInt32(8 + sum(8 + length(d) for (_, d) in trozos))))
        for (tipo, d) in trozos
            write(io, tipo, hton(UInt32(8 + length(d))), d)
        end
    end
    write(joinpath(app, "Contents", "Info.plist"), """
        <?xml version="1.0" encoding="UTF-8"?>
        <!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
        <plist version="1.0"><dict>
        <key>CFBundleName</key><string>Scriptorium</string>
        <key>CFBundleIdentifier</key><string>local.scriptorium</string>
        <key>CFBundleExecutable</key><string>Scriptorium</string>
        <key>CFBundleIconFile</key><string>icono</string>
        <key>CFBundlePackageType</key><string>APPL</string>
        <key>CFBundleShortVersionString</key><string>1.0</string>
        <key>LSUIElement</key><true/>
        </dict></plist>
        """)
    programa = joinpath(app, "Contents", "MacOS", "Scriptorium")
    write(programa, "#!/bin/sh\nnohup /bin/sh '" * replace(joinpath(raiz, "scriptorium.sh"), "'" => "'\\''") * "' ventana >/dev/null 2>&1 &\n")
    chmod(programa, 0o755)
    enlace = joinpath(escritorio, "Scriptorium.app")
    try
        islink(enlace) && rm(enlace)
        ispath(enlace) || symlink(app, enlace)
    catch                         # (sin permiso para el escritorio: queda el de las aplicaciones)
    end
end

"En Windows: los accesos directos."
function icono_windows(raiz)
    orden = raw"""
        $ErrorActionPreference = 'Stop'
        $s = (New-Object -ComObject WScript.Shell).CreateShortcut($env:ICONO_LNK)
        $s.TargetPath = "$env:SystemRoot\System32\conhost.exe"
        $s.Arguments = '--headless cmd.exe /c .\scriptorium.bat ventana'
        $s.WorkingDirectory = $env:ICONO_RAIZ
        $s.IconLocation = "$env:ICONO_RAIZ\biblioteca\icono.ico"
        $s.Description = 'Scriptorium'
        $s.Save()"""
    carpetas = carpetas_icono()
    for c in carpetas
        entorno = merge(Dict(ENV), Dict("ICONO_LNK" => joinpath(c, "Scriptorium.lnk"), "ICONO_RAIZ" => String(raiz)))
        run(pipeline(Cmd(`powershell -NoProfile -Command $orden`; env = entorno); stdout = devnull, stderr = devnull))
    end
    return length(carpetas)
end

end # module
