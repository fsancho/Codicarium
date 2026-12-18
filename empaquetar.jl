#=
empaquetar.jl — genera el paquete de prácticas que se descargan los alumnos

    julia empaquetar.jl               (desde la raíz del libro)

Escribe, en la carpeta descargas/ (que se publica con la web):
  · <clave>-practicas.zip  el paquete (<clave> = nombre_clave de libro.toml) (siempre con este nombre: el enlace de la web no cambia)
  · version.json         {"paquete": "AAAA-MM-DDTHH:MM"}: la fecha del paquete publicado

El zip contiene una carpeta <clave>/ con:
  · Project.toml y Manifest.toml (el entorno del libro) y llm.toml.ejemplo (la plantilla de
    la configuración del modelo de lenguaje; el llm.toml de cada uno, con su clave, nunca)
  · arrancar.bat / arrancar.sh (arrancan el servidor), LEEME.txt y mis_practicas/
  · Julia/, salvo: las carpetas _antiguos, las páginas .html (están en la web), los .zip de
    las carpetas datasets (van sus CSV, que el zip ya comprime), el Manifest del servidor (se genera al arrancar)
    y guardar_resultados.jl (solo lo usa el profesor)
  · las librerías, prácticas y proyectos de Python y de JavaScript, si el códice los tiene ([codigo.python] y
    [codigo.javascript] de libro.toml), con el mismo filtro
  · Julia/Servidor/VERSION, con la fecha del paquete: el servidor la comunica a las páginas,
    que avisan al alumno si en la web hay un paquete más nuevo (md/ejecutable.js)

Y la carpeta de cada SERVIDOR ACOMPAÑANTE de libro.toml que diga qué lleva el paquete (`paquete` en su [[servidores]]):
con `orden`, lo prepara él mismo (se ejecuta en su carpeta; {destino} = su carpeta dentro del paquete); con `copiar`, se
copian esas rutas de su carpeta (sin .git, _antiguos ni _to_delete). arrancar.jl lo lanza igual que en el libro.

No se incluye nada más de la raíz (Temas, notas de trabajo...).
Repetirlo cada vez que cambie una librería, un ejemplo o un dataset, y publicar descargas/.
=#

using Dates

const RAIZ = @__DIR__
const DESCARGAS = joinpath(RAIZ, "descargas")
const VERSION_PAQUETE = Dates.format(now(), "yyyy-mm-ddTHH:MM")

# La configuración del libro (libro.toml): la web (la misma que abre arrancar.jl), el título y el nombre en clave,
# que da nombre a la carpeta y al .zip del paquete (PLAN_PANEL.md, fase 6 bis)
include(joinpath(RAIZ, "Julia", "Servidor", "src", "configuracion.jl"))
const CONFIGURACION = configuracion_libro(RAIZ)
const WEB_CURSO = dato(CONFIGURACION, "web", "url")
const TITULO = dato(CONFIGURACION, "libro", "titulo")
const CLAVE = dato(CONFIGURACION, "libro", "nombre_clave")
# Para el LEEME del paquete: las carpetas del código (libro.toml), una librería de ejemplo, dónde están las instrucciones
# completas (la página «Empieza aquí», si el libro la tiene) y si el libro usa un modelo de lenguaje (si trae LLM.jl)
const LIBRERIAS = relpath(carpeta_codigo(RAIZ, "librerias"), RAIZ) |> x -> replace(x, '\\' => '/')
const PRACTICAS = relpath(carpeta_codigo(RAIZ, "practicas"), RAIZ) |> x -> replace(x, '\\' => '/')
const LIBRERIA_EJEMPLO = let libs = isdir(carpeta_codigo(RAIZ)) ? sort(filter(f -> endswith(f, ".jl"), readdir(carpeta_codigo(RAIZ)))) : String[]
    isempty(libs) ? "Libreria.jl" : first(libs)
end
const INSTRUCCIONES = isfile(joinpath(RAIZ, "Julia", "empieza.html")) ? WEB_CURSO * "Julia/empieza.html" : WEB_CURSO
const USA_LLM = isfile(joinpath(carpeta_codigo(RAIZ), "LLM.jl"))
# Los servidores acompañantes que van en el paquete (libro.toml, [[servidores]] con `paquete`; ver Julia/Servidor/src/acompanantes.jl)
const ACOMPANANTES = [s for s in get(CONFIGURACION, "servidores", Any[]) if s isa AbstractDict && haskey(s, "paquete")]

"¿Se deja fuera este fichero de Julia/ (o de las carpetas del código de Python y JavaScript)? (`rel`: ruta desde la raíz del libro)"
function excluir(rel)
    partes = splitpath(rel)
    return "_antiguos" in partes ||
           (endswith(rel, ".html") && !startswith(rel, joinpath("Julia", "Servidor", "paginas"))) ||   # las páginas están en la web
           endswith(rel, ".salidas.js") ||                                  # (salvo las del servidor: /configurar-modelo)
           ("datasets" in partes && endswith(rel, ".zip")) ||               # van los CSV (el zip ya los comprime)
           rel == joinpath("Julia", "Servidor", "Manifest.toml") ||
           rel == joinpath("Julia", "Servidor", "guardar_resultados.jl") ||
           basename(rel) in ("desktop.ini", ".DS_Store", "Thumbs.db") ||
           occursin("conflicted copy", rel) || occursin("(conflicto", rel)  # copias de Nextcloud
end

# Para el LEEME: qué más lanza arrancar.bat
const TEXTO_ACOMPANANTES = isempty(ACOMPANANTES) ? "" : "\n   El servidor lanza también " *
    join([string(s["nombre"]) * (haskey(s, "descripcion") ? " (" * string(s["descripcion"]) * ")" : "") for s in ACOMPANANTES], ", ", " y ") *
    ",\n   en segundo plano (la primera vez tarda unos minutos más)."

"""
    empaquetar_acompanante(s, dest)

Pone en el paquete (`dest`) la carpeta del servidor acompañante `s` (una tabla [[servidores]] de libro.toml), según su
`paquete`: `orden` (se ejecuta en la carpeta del acompañante, con {destino} = su carpeta dentro del paquete; «julia» es
este Julia) o `copiar` (esas rutas de su carpeta, sin .git, _antiguos ni _to_delete).
"""
function empaquetar_acompanante(s, dest)
    nombre, carpeta, p = string(s["nombre"]), string(get(s, "carpeta", "")), s["paquete"]
    (isempty(carpeta) || occursin("..", carpeta) || isabspath(carpeta)) &&
        error("libro.toml, servidor «$nombre»: «carpeta» debe ser una carpeta dentro del libro")
    origen = joinpath(RAIZ, carpeta)
    isdir(origen) || error("libro.toml, servidor «$nombre»: no está su carpeta ($carpeta): no se puede empaquetar")
    destino = joinpath(dest, carpeta)
    fuera = (".git", "_antiguos", "_to_delete")
    if p isa AbstractDict && haskey(p, "orden")
        orden = [replace(string(x), "{destino}" => destino) for x in p["orden"]]
        cmd = Cmd(vcat(orden[1] == "julia" ? collect(Base.julia_cmd()) : [orden[1]], orden[2:end]))
        println("$nombre: preparando su parte del paquete (", join(p["orden"], " "), ")…")
        run(Cmd(cmd; dir = origen))
        isdir(destino) || error("$nombre: su orden para el paquete no ha dejado nada en {destino}")
    elseif p isa AbstractDict && haskey(p, "copiar")
        for r in p["copiar"]
            (occursin("..", r) || isabspath(r)) && error("libro.toml, servidor «$nombre»: «$r» debe estar dentro de su carpeta")
            o = joinpath(origen, r)
            ispath(o) || error("libro.toml, servidor «$nombre»: no existe $carpeta/$r")
            ficheros = isfile(o) ? [o] : [joinpath(d, x) for (d, _, fs) in walkdir(o) for x in fs]
            for f in ficheros
                rel = relpath(f, origen)
                any(x -> x in fuera, splitpath(rel)) && continue
                mkpath(dirname(joinpath(destino, rel)))
                cp(f, joinpath(destino, rel))
            end
        end
    else
        error("libro.toml, servidor «$nombre»: «paquete» necesita «orden» o «copiar»")
    end
    n = sum(length(fs) for (_, _, fs) in walkdir(destino); init = 0)
    println("$nombre: $n ficheros en $carpeta/ del paquete")
end

"Escribe un fichero de texto con saltos de línea de Windows (para el .bat y el LEEME)."
escribir_crlf(ruta, texto) = write(ruta, replace(texto, "\r\n" => "\n", "\n" => "\r\n"))

"""
    preparar_carpeta(dest) -> (n, bytes)

Escribe en la carpeta `dest` (que ya existe) el contenido del paquete: el entorno del libro, Julia/ (sin lo que no es para
los alumnos), los servidores acompañantes, los lanzadores, el LEEME y mis_practicas/. Devuelve cuántos ficheros de Julia/
ha copiado y cuánto ocupan. La usan `empaquetar()` (que hace el .zip) y herramientas/usb/preparar_usb.jl (el libro en
un USB, con Julia portable).
"""
function preparar_carpeta(dest)
    # 1. El entorno del libro
    for f in ("Project.toml", "Manifest.toml", "llm.toml.ejemplo", "LICENSE", "LICENCIA.md", "libro.toml")   # (libro.toml: lo lee arrancar.jl)
        cp(joinpath(RAIZ, f), joinpath(dest, f))
    end
    # (las instrucciones del asistente: las lee el servidor, Julia/Servidor/src/asistente.jl; el resto de md/ es de la web)
    mkpath(joinpath(dest, "md"))
    cp(joinpath(RAIZ, "md", "asistente_instrucciones.js"), joinpath(dest, "md", "asistente_instrucciones.js"))
    # (y los textos en el idioma del códice: los catálogos los lee el servidor, Julia/Servidor/src/idioma.jl, y con
    #  md/idioma.js se traduce su página «Configurar el modelo de lenguaje»)
    cp(joinpath(RAIZ, "md", "idioma.js"), joinpath(dest, "md", "idioma.js"))
    isdir(joinpath(RAIZ, "md", "idiomas")) && cp(joinpath(RAIZ, "md", "idiomas"), joinpath(dest, "md", "idiomas"))
    # (y lo que Julia/Servidor/llm/LLM.jl le dice al modelo en el idioma del códice: las entradas «llm.…» de
    #  herramientas/idiomas/modelos_<código>.toml; el resto de herramientas/ no va en el paquete)
    idiomas_modelos = joinpath(RAIZ, "herramientas", "idiomas")
    if isdir(idiomas_modelos)
        for f in readdir(idiomas_modelos)
            occursin(r"^modelos_[a-z]+\.toml$", f) || continue
            mkpath(joinpath(dest, "herramientas", "idiomas"))
            cp(joinpath(idiomas_modelos, f), joinpath(dest, "herramientas", "idiomas", f))
        end
    end

    # 2. Julia/, sin lo que no es para los alumnos; y, si el códice tiene código de Python o de JavaScript, sus
    #    librerías, prácticas y proyectos (las carpetas de [codigo.python] y [codigo.javascript]), con el mismo filtro
    n, bytes = 0, 0
    otras = [c for k in ("librerias", "practicas", "proyectos") for (l, c) in carpetas_codigo(RAIZ, k)
             if l != "julia" && isdir(c) && !startswith(relpath(c, RAIZ), "..") &&
                !startswith(relpath(c, RAIZ), "Julia")]
    for (dir, _, ficheros) in Iterators.flatten(walkdir(c) for c in vcat([joinpath(RAIZ, "Julia")], unique(otras)))
        any(x -> x in ("__pycache__", "node_modules"), splitpath(dir)) && continue
        for f in ficheros
            origen = joinpath(dir, f)
            rel = relpath(origen, RAIZ)
            excluir(rel) && continue
            destino = joinpath(dest, rel)
            mkpath(dirname(destino))
            cp(origen, destino)
            n += 1
            bytes += filesize(origen)
        end
    end
    write(joinpath(dest, "Julia", "Servidor", "VERSION"), VERSION_PAQUETE * "\n")

    # 2 bis. Los servidores acompañantes (arrancar.jl los lanza también desde el paquete)
    foreach(s -> empaquetar_acompanante(s, dest), ACOMPANANTES)

    # 3. Lanzadores en la raíz del paquete, LEEME y la carpeta para el trabajo del alumno
    escribir_crlf(joinpath(dest, "arrancar.bat"), """
        @echo off
        rem Arranca el servidor del libro: los bloques de codigo de la web se ejecutan aqui.
        rem Para pararlo, cierra esta ventana o pulsa Ctrl+C.
        cd /d "%~dp0"
        julia Julia/Servidor/arrancar.jl %*
        pause
        """)
    write(joinpath(dest, "arrancar.sh"), """
        #!/bin/sh
        # Arranca el servidor del libro: los bloques de código de la web se ejecutan aquí.
        # Uso: sh arrancar.sh      Para pararlo, pulsa Ctrl+C.
        cd "\$(dirname "\$0")" || exit 1
        exec julia Julia/Servidor/arrancar.jl "\$@"
        """)
    escribir_crlf(joinpath(dest, "LEEME.txt"), """
        $CLAVE - Prácticas del libro $TITULO (paquete del $(replace(VERSION_PAQUETE, "T" => " a las ")))

        Instrucciones completas: $(INSTRUCCIONES)

        1. Instala Julia (con juliaup), como se explica en las instrucciones completas (enlace de arriba).
        2. Arranca el servidor del libro:
             - Windows: doble clic en arrancar.bat
             - macOS / Linux: en una terminal, dentro de esta carpeta, sh arrancar.sh
           La primera vez instala los paquetes de Julia (necesita internet y tarda varios minutos).
        3. Abre los temas en la web del libro: los botones "Ejecutar" de los bloques de código
           usan este servidor mientras su ventana esté abierta.$(TEXTO_ACOMPANANTES)
        4. Para trabajar con los ficheros de las prácticas ($(PRACTICAS)/...): VS Code con la extensión
           de Julia, abriendo esta carpeta $(CLAVE) (Archivo > Abrir carpeta).

        Guarda tu trabajo en la carpeta mis_practicas: cuando salga un paquete nuevo, se
        sustituye todo lo demás y tu trabajo no se pierde.

        Con un modelo de lenguaje tuyo, el asistente del libro redacta respuestas a tus dudas$(USA_LLM ?
        "\n   y los capítulos que usan un modelo pueden pedirle respuestas nuevas" : ""). Para configurarlo, con el
        servidor en marcha, abre la dirección que da su ventana («Tu modelo de lenguaje…», normalmente
        http://127.0.0.1:8100/configurar-modelo) o el enlace «configura el tuyo» del asistente: eliges el
        servicio, lo pruebas y lo guardas (también se puede a mano: llm.toml.ejemplo explica cómo).
        """)
    mkpath(joinpath(dest, "mis_practicas"))
    escribir_crlf(joinpath(dest, "mis_practicas", "LEEME.txt"), """
        Guarda aquí tu trabajo. Desde un fichero de esta carpeta, las librerías del libro se
        cargan así (por ejemplo):

            include("../$(LIBRERIAS)/$(LIBRERIA_EJEMPLO)")
        """)
    return n, bytes
end

function empaquetar()
    isempty(WEB_CURSO) && error("Falta la web del libro en libro.toml ([web] url): el paquete la necesita para abrirla al arrancar")
    tmp = mktempdir()
    dest = joinpath(tmp, CLAVE)
    mkpath(dest)
    n, bytes = preparar_carpeta(dest)

    # 4. El zip (en Windows, con el tar del sistema, que sabe crear .zip)
    mkpath(DESCARGAS)
    zip = joinpath(DESCARGAS, "$CLAVE-practicas.zip")
    isfile(zip) && rm(zip)
    if Sys.iswindows()
        tar = joinpath(ENV["SystemRoot"], "System32", "tar.exe")
        run(`$tar -a -c -f $zip -C $tmp $CLAVE`)
    else
        cd(() -> run(`zip -r -q $zip $CLAVE`), tmp)
    end
    write(joinpath(DESCARGAS, "version.json"), "{\"paquete\": \"$VERSION_PAQUETE\"}\n")
    rm(tmp; recursive = true)

    println("Paquete $VERSION_PAQUETE: $n ficheros de Julia/ (", round(bytes / 2^20, digits = 1),
            " MB sin comprimir) → descargas/$CLAVE-practicas.zip (", round(filesize(zip) / 2^20, digits = 1), " MB)")
    println("Publica la carpeta descargas/ junto con la web.")
end

# (Ejecutado como programa: el paquete. Incluido desde otro, como preparar_usb.jl, solo define las funciones)
if abspath(PROGRAM_FILE) == abspath(@__FILE__)
    # La ayuda emergente de las librerías (md/ayuda_julia.js, parte de la web): al día con ellas
    run(`$(Base.julia_cmd()) --project=$RAIZ $(joinpath(RAIZ, "herramientas", "ayuda", "generar_ayuda.jl")) --si-hace-falta`)
    empaquetar()
end
