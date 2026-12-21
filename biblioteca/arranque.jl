#=
arranque.jl — LA PÁGINA DE ARRANQUE DEL SCRIPTORIUM (arrancando.html): lo que ve el autor desde que abre scriptorium.bat
(o .sh) hasta que la aplicación está lista, en vez de una ventana negra y nada en el navegador durante segundos (y, la
primera vez, minutos: descarga y compila los paquetes).

biblioteca.jl lo carga lo PRIMERO, porque solo usa lo que trae Julia de serie (Sockets y el módulo de idiomas, que no
depende de nada), y llama a `empezar`: elige el puerto del Scriptorium, sirve en él esta página y su estado y abre el
navegador. Después anuncia cada fase con `fase` (también en la consola) y pasa la salida de Pkg por `salida()`, que la
guarda para los detalles de la página. Justo antes de arrancar el servidor de verdad en el MISMO puerto, `terminar`
cierra este; la página, que pregunta por /arranque cada poco, recibe entonces la respuesta del Scriptorium
({"listo": true}) y se va a la portada.

Si el Scriptorium ya estaba abierto, `ir_a(url)` hace que la página se vaya a él; si algo falla, `fallo(e)` lo muestra
en ella. Seguridad, como el Scriptorium: solo escucha en 127.0.0.1, solo atiende peticiones dirigidas a esa dirección y
no hace nada: solo enseña el estado del arranque.
=#
module Arranque

using Sockets

include(joinpath(@__DIR__, "..", "Julia", "Servidor", "src", "idioma.jl"))
using .Idioma: ta

const RAIZ = Ref("")
const PUERTO = Ref(0)
const SERVIDOR = Ref{Union{Nothing, Sockets.TCPServer}}(nothing)
const INICIO = time()
# (las fases, con su clave —la que entiende la página— y cuándo empezaron)
const FASES = Tuple{String, Float64}[("julia", 0.0)]
const LINEAS = String[]                 # (la salida de Pkg y lo que se anuncia, para los detalles)
const ULTIMA = Ref("")
const IR = Ref("")                      # (si el Scriptorium ya estaba abierto: a dónde se va la página)
const ERROR = Ref("")
const PREGUNTADO = Ref(0.0)             # (la última vez que la página preguntó)
const NAVEGADOR = Ref(false)            # (si se abrió el navegador en ella)

"Una línea para los detalles de la página (sin los códigos de color de la consola)."
function anotar(s)
    s = strip(replace(s, r"\e\[[0-9;?]*[A-Za-z]" => ""))
    isempty(s) && return
    push!(LINEAS, s)
    length(LINEAS) > 400 && deleteat!(LINEAS, 1:length(LINEAS) - 400)
    ULTIMA[] = s
end

# (lo que se escribe en la consola al empezar cada fase; la página tiene sus rótulos, con las mismas claves)
function texto_fase(clave)
    clave == "aplicacion" ? ta("Registrando la versión de la aplicación (solo la primera vez)…") :
    clave == "entorno" ? ta("Preparando los paquetes de Julia (la primera vez los descarga y compila: unos minutos)…") :
    clave == "paquetes" ? ta("Cargando los paquetes (HTTP, JSON…)…") :
    clave == "herramientas" ? ta("Cargando las herramientas del sistema…") :
    clave == "servidor" ? ta("Abriendo el Scriptorium…") : clave
end

"Empieza una fase del arranque (una clave de `texto_fase`): la anuncia en la consola y en la página."
function fase(clave)
    texto = texto_fase(clave)
    push!(FASES, (clave, time() - INICIO))
    println("· ", texto); flush(stdout)
    anotar(texto)
    # (la fase que viene suele dejar a Julia sin poder contestar un rato: se espera a que la página la vea, como mucho
    #  un momento, para que diga en qué está mientras tanto)
    if SERVIDOR[] !== nothing && PREGUNTADO[] > 0
        t = time()
        while PREGUNTADO[] < t && time() - t < 0.8
            sleep(0.05)
        end
    end
end

# ── La salida de Pkg (lo que hace la primera vez: descargar, compilar): a los detalles de la página, no a la consola ──
struct Salida <: IO
    resto::IOBuffer
end
function lineas_hechas!(io::Salida)
    s = String(take!(io.resto))
    partes = split(s, r"\r\n|\n|\r")
    foreach(anotar, partes[1:end-1])
    write(io.resto, partes[end])
end
Base.unsafe_write(io::Salida, p::Ptr{UInt8}, n::UInt) = (unsafe_write(io.resto, p, n); lineas_hechas!(io); n)
Base.write(io::Salida, b::UInt8) = (write(io.resto, b); b in (0x0a, 0x0d) && lineas_hechas!(io); 1)
Base.isopen(::Salida) = true
salida() = Salida(IOBuffer())

# ── El servidor mínimo: la página, su estado y los ficheros de los idiomas ──
function json(d::Dict)
    esc(s) = replace(string(s), '\\' => "\\\\", '"' => "\\\"", '\n' => "\\n", '\r' => "", '\t' => " ",
                     r"[\x00-\x1f]" => "")
    valor(v) = v isa Bool ? string(v) : v isa Number ? string(v) :
               v isa AbstractVector ? "[" * join(valor.(v), ",") * "]" :
               v isa Dict ? json(v) : "\"" * esc(v) * "\""
    return "{" * join(["\"$k\":" * valor(v) for (k, v) in d], ",") * "}"
end

function estado()
    PREGUNTADO[] = time()
    Dict("fases" => [Dict("clave" => c, "desde" => round(s; digits = 1)) for (c, s) in FASES],
         "segundos" => round(Int, time() - INICIO), "ultima" => ULTIMA[], "salida" => join(LINEAS[max(1, end-150):end], "\n"),
         "ir" => IR[], "error" => ERROR[])
end

function pagina()
    html = read(joinpath(@__DIR__, "arrancando.html"), String)
    return Idioma.con_idioma_autor(html, "/sistema/md/idioma.js", ["/sistema/herramientas/idiomas/", "/sistema/biblioteca/idiomas/"])
end

function responder(sock, estado_http, tipo, cuerpo)
    datos = codeunits(cuerpo isa String ? cuerpo : String(cuerpo))
    write(sock, "HTTP/1.1 $estado_http\r\nContent-Type: $tipo\r\nContent-Length: $(length(datos))\r\n" *
                "Cache-Control: no-store\r\nConnection: close\r\n\r\n")
    write(sock, datos)
end

function atender(sock)
    try
        lineas = String[]
        while !eof(sock) && length(lineas) < 100
            l = readline(sock)                  # (sin el «\r\n»; la línea vacía acaba la cabecera)
            isempty(l) && break
            push!(lineas, l)
        end
        isempty(lineas) && return
        partes = split(first(lineas), ' ')
        length(partes) >= 2 || return
        ruta = String(first(split(partes[2], '?')))
        host = ""
        for l in lineas
            m = match(r"^host:\s*(\S+)"i, l)
            m === nothing || (host = m[1])
        end
        if !(host in ("127.0.0.1:$(PUERTO[])", "localhost:$(PUERTO[])"))
            responder(sock, "403 Forbidden", "text/plain; charset=utf-8", "Host")
        elseif ruta == "/arranque"
            responder(sock, "200 OK", "application/json; charset=utf-8", json(estado()))
        elseif startswith(ruta, "/sistema/")
            m = match(r"^/sistema/(md/idioma\.js|(?:herramientas|biblioteca)/idiomas/[a-z]{2,3}\.js)$", ruta)
            f = m === nothing ? "" : joinpath(RAIZ[], m[1])
            isfile(f) ? responder(sock, "200 OK", "text/javascript; charset=utf-8", read(f)) :
                        responder(sock, "404 Not Found", "text/plain", "")
        elseif ruta == "/quien"
            responder(sock, "200 OK", "application/json; charset=utf-8", "{}")
        else
            # (cualquier otra ruta, también la portada, mientras arranca: esta página, que se irá a ella al acabar)
            responder(sock, "200 OK", "text/html; charset=utf-8", pagina())
        end
    catch
    finally
        close(sock)
    end
end

function puerto_libre(p)
    try
        close(Sockets.listen(Sockets.ip"127.0.0.1", p)); return true
    catch
        return false
    end
end

"""
    empezar(raiz, puertos; navegador = true) -> puerto

Elige el primer puerto libre de `puertos`, sirve en él la página de arranque y abre el navegador (salvo
CODICE_NO_NAVEGADOR=1). Devuelve el puerto, que es el que usará después el Scriptorium.
"""
function empezar(raiz, puertos; navegador = get(ENV, "CODICE_NO_NAVEGADOR", "") in ("", "0"))
    RAIZ[] = raiz
    Idioma.cargar_autor!(raiz; catalogos = [joinpath("herramientas", "idiomas"), joinpath("biblioteca", "idiomas")])
    i = findfirst(puerto_libre, collect(puertos))
    PUERTO[] = i === nothing ? first(puertos) : puertos[i]
    try
        srv = Sockets.listen(Sockets.ip"127.0.0.1", PUERTO[])
        SERVIDOR[] = srv
        # (contesta cuando el hilo principal deja hueco: mientras carga y compila paquetes, no puede, y la página lo
        #  dice; un hilo aparte no lo arregla, porque la carga de código lo para también)
        @async while isopen(srv)
            sock = try accept(srv) catch; break end
            @async atender(sock)
        end
        navegador && (abrir("http://127.0.0.1:$(PUERTO[])/"); NAVEGADOR[] = true)
    catch
        # (sin la página, el arranque sigue como antes: solo en la consola)
    end
    return PUERTO[]
end

function abrir(url)
    try
        Sys.iswindows() ? run(`cmd /c start "" $url`; wait = false) : Sys.isapple() ? run(`open $url`; wait = false) :
                          run(`xdg-open $url`; wait = false)
    catch
    end
end

"¿Hay una página de arranque abierta (se abrió el navegador en ella, o ya ha preguntado)? Entonces el Scriptorium no
abre otra pestaña: es ella la que se va a él."
abierta() = SERVIDOR[] !== nothing && (NAVEGADOR[] || PREGUNTADO[] > 0)

"Cierra el servidor de la página, justo antes de que el Scriptorium arranque el suyo en el mismo puerto."
function terminar()
    srv = SERVIDOR[]
    srv === nothing && return
    SERVIDOR[] = nothing
    try close(srv) catch end
end

"""
Antes de terminar, se sigue sirviendo hasta que la página pregunte (lo que tiene que saber ya está en su estado), como
mucho `plazo` segundos: el navegador puede no haberla cargado todavía. Sin página abierta, no se espera.
"""
function esperar_a_la_pagina(plazo)
    abierta() || return
    t = time()
    while PREGUNTADO[] < t && time() - t < plazo
        sleep(0.2)
    end
    sleep(0.5)                          # (que le dé tiempo a llevarse la respuesta)
end

"El Scriptorium ya estaba abierto en `url`: la página se va a él."
ir_a(url) = (IR[] = url; esperar_a_la_pagina(15))

"Algo ha fallado al arrancar: se cuenta en la página (y en la consola, después, con el error completo)."
function fallo(e)
    ERROR[] = sprint(showerror, e)
    anotar(ERROR[])
    esperar_a_la_pagina(20)
end

end # module Arranque
