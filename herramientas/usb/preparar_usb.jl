#=
preparar_usb.jl — EL LIBRO EN UN USB: el paquete de prácticas con un Julia portable y todos sus paquetes ya instalados y
compilados, para usar el códice (bloques ejecutables, servidores acompañantes…) en un ordenador ajeno —el de
una sala de clase— sin instalar nada en él.

    julia --project=Julia/Servidor herramientas/usb/preparar_usb.jl <carpeta> [--paginas]

  <carpeta>   donde se prepara (que no exista, o vacía): el propio USB (E:\Libro) o una carpeta que después se copia a
              él. Mejor FUERA de Nextcloud (ocupa unos gigas).
  --paginas   lleva también las páginas del códice (lo mismo que se publica en la web): entonces arrancar.bat abre el
              códice desde el USB y no hace falta internet. Sin ella, abre la web del códice ([web] url de libro.toml).

Qué deja en <carpeta>:
  · el paquete de prácticas (empaquetar.jl, preparar_carpeta: Julia/, el entorno, mis_practicas/, los servidores
    acompañantes…) y, con --paginas, las páginas;
  · julia-portable/  una copia del Julia con el que se ejecuta esta herramienta (la misma versión de los Manifest; no
                 «julia/»: en Windows sería la misma carpeta que Julia/, la del código del códice);
  · depot/       los paquetes de los entornos (el del códice, Julia/Servidor y el de cada acompañante que tenga
                 Project.toml), instalados y PRECOMPILADOS para un procesador genérico (JULIA_CPU_TARGET de las versiones
                 oficiales de Julia), para que en otro ordenador no se recompile nada;
  · arrancar.bat el lanzador del USB (sustituye al del paquete): Julia y los paquetes del USB (rutas relativas: vale con
                 cualquier letra de unidad), sin conexión (JULIA_PKG_OFFLINE), sin tocar el ordenador;
  · julia.bat    una consola de Julia con ese mismo entorno (para las prácticas);
  · LEEME_USB.txt.

Solo para el sistema operativo en el que se prepara (Windows: julia-portable/ y depot/ son de Windows). Necesita internet (los
paquetes se descargan) y tarda unos minutos (la precompilación). Lo que no se puede asegurar desde aquí: que el
ordenador de la sala deje ejecutar programas desde un USB (AppLocker, antivirus).
=#

# empaquetar.jl (en la raíz del códice): preparar_carpeta, la configuración (CONFIGURACION, CLAVE, TITULO, WEB_CURSO…)
include(joinpath(@__DIR__, "..", "..", "empaquetar.jl"))
# lo que se publica (las páginas, con --paginas): la misma selección que publicar.jl
include(joinpath(@__DIR__, "..", "publicacion", "publicar.jl"))
# (los mensajes, en el idioma del autor: ta de Comun, que ha cargado publicar.jl)
using Main.Comun: ta

# El procesador objetivo de las versiones oficiales de Julia para x86-64 (código para varias generaciones de procesador:
# el compilado sirve en cualquier PC y aprovecha los modernos)
const CPU_GENERICO = "generic;sandybridge,-xsaveopt,clone_all;haswell,-rdrnd,base(1);x86-64-v4,-rdrnd,base(1)"

"Las páginas del códice: lo que está en git menos lo que no se publica (como publicar.jl)."
function paginas()
    c = CONFIGURACION
    excluir = vcat(Main.Publicar.EXCLUIR_SIEMPRE, String[string(x) for x in dato(c, "web", "excluir", String[])])
    ficheros = [String(f) for f in split(Main.Publicar.git(RAIZ, "ls-files", "-z"), '\0') if !isempty(f)]
    lista = [f for f in ficheros if !Main.Comun.casa_algun_comodin(f, excluir) && isfile(joinpath(RAIZ, f))]
    any(f -> basename(f) == "llm.toml", lista) && error(ta("se iba a copiar un llm.toml (con la clave): no se sigue"))
    return lista
end

tamano(d) = sum((filesize(joinpath(r, f)) for (r, _, fs) in walkdir(d) for f in fs); init = 0)
mb(b) = string(round(b / 2^20; digits = 0)) |> x -> replace(x, ".0" => "") * " MB"

function preparar_usb(destino; con_paginas = false)
    Sys.iswindows() || error(ta("de momento solo para Windows (el lanzador es un .bat)"))
    destino = abspath(destino)
    (isdir(destino) && !isempty(readdir(destino))) && error(ta("{carpeta} no está vacía: elige una carpeta nueva"; carpeta = destino))
    ispath(destino) && !isdir(destino) && error(ta("{carpeta} existe y no es una carpeta"; carpeta = destino))
    occursin(r"nextcloud"i, destino) && @warn ta("La carpeta está dentro de Nextcloud: se subirán varios gigas")
    mkpath(destino)
    t0 = time()

    # 1. El paquete de prácticas (y los servidores acompañantes)
    println("[1/5] ", ta("El paquete de prácticas…"))
    preparar_carpeta(destino)

    # 2. Las páginas (opcional): sin pisar lo del paquete (que es lo mismo)
    if con_paginas
        println("[2/5] ", ta("Las páginas del códice…"))
        n = 0
        for f in paginas()
            d = joinpath(destino, f)
            isfile(d) && continue
            mkpath(dirname(d))
            cp(joinpath(RAIZ, f), d)
            n += 1
        end
        println("      ", ta("{n} ficheros"; n = n))
    else
        println("[2/5] ", ta("Sin las páginas (arrancar.bat abrirá la web del códice: {web})"; web = isempty(WEB_CURSO) ? ta("¡libro.toml no tiene [web] url!") : WEB_CURSO))
        isempty(WEB_CURSO) && @warn ta("Sin --paginas y sin [web] url en libro.toml, el USB no sabrá qué abrir: usa --paginas")
    end

    # 3. Julia portable: una copia de este Julia (la misma versión de los Manifest)
    instalacion = dirname(Sys.BINDIR)
    println("[3/5] ", ta("Julia {version} portable (copia de {carpeta})…"; version = VERSION, carpeta = instalacion))
    cp(instalacion, joinpath(destino, "julia-portable"))
    julia_usb = joinpath(destino, "julia-portable", "bin", "julia.exe")

    # 4. Los paquetes de cada entorno, en depot/ y precompilados para un procesador genérico
    println("[4/5] ", ta("Los paquetes, instalados y precompilados para cualquier procesador (unos minutos; necesita internet)…"))
    entorno = merge(Dict{String, String}(ENV), Dict("JULIA_DEPOT_PATH" => joinpath(destino, "depot") * ";",
                                                    "JULIA_CPU_TARGET" => CPU_GENERICO))
    foreach(k -> delete!(entorno, k), ("JULIA_PROJECT", "JULIA_LOAD_PATH"))
    proyectos = [destino, joinpath(destino, "Julia", "Servidor")]
    for s in get(CONFIGURACION, "servidores", Any[])                  # los acompañantes con su propio entorno
        s isa AbstractDict && haskey(s, "paquete") || continue
        carpeta = joinpath(destino, string(s["carpeta"]))
        for (d, _, fs) in walkdir(carpeta)
            "Project.toml" in fs && isfile(joinpath(d, "Manifest.toml")) && push!(proyectos, d)
        end
    end
    for p in proyectos
        println("      ", relpath(p, destino) == "." ? ta("(el códice)") : relpath(p, destino))
        run(Cmd(`$julia_usb --startup-file=no --project=$p -e "import Pkg; Pkg.instantiate(); Pkg.precompile()"`;
                env = entorno))
    end

    # 5. Los lanzadores y el LEEME del USB
    println("[5/5] ", ta("Lanzadores…"))
    variables = """
        set "JULIA_DEPOT_PATH=%~dp0depot;"
        set "JULIA_CPU_TARGET=$CPU_GENERICO"
        set "JULIA_PKG_OFFLINE=true"
        set "JULIA_PROJECT="
        set "JULIA_LOAD_PATH="
        """
    escribir_crlf(joinpath(destino, "arrancar.bat"), """
        @echo off
        rem $TITULO en un USB: arranca el servidor del códice con el Julia del USB (julia-portable\\) y sus paquetes (depot\\),
        rem sin instalar nada en este ordenador. Para pararlo, cierra esta ventana o pulsa Ctrl+C.
        cd /d "%~dp0"
        $variables"%~dp0julia-portable\\bin\\julia.exe" --startup-file=no Julia\\Servidor\\arrancar.jl %*
        pause
        """)
    escribir_crlf(joinpath(destino, "julia.bat"), """
        @echo off
        rem Una consola de Julia con el Julia y los paquetes del USB (para las prácticas: include("Julia/...")).
        cd /d "%~dp0"
        $variables"%~dp0julia-portable\\bin\\julia.exe" --project="%~dp0." %*
        """)
    isfile(joinpath(destino, "arrancar.sh")) && rm(joinpath(destino, "arrancar.sh"))    # (este USB es solo para Windows)
    acompanantes = [string(s["nombre"]) for s in get(CONFIGURACION, "servidores", Any[]) if s isa AbstractDict && haskey(s, "paquete")]
    escribir_crlf(joinpath(destino, "LEEME_USB.txt"), """
        $TITULO en un USB (preparado el $(replace(VERSION_PAQUETE, "T" => " a las ")), con Julia $(VERSION))

        Para usar el códice en un ordenador con Windows en el que no está instalado Julia (por ejemplo, el de
        una sala de clase), sin instalar nada:

        1. Doble clic en arrancar.bat. Se abre una ventana: es el servidor del códice (no la cierres mientras
           lo uses). $(isempty(acompanantes) ? "" : "Lanza también " * join(acompanantes, ", ", " y ") * ", que tarda un poco más en estar listo. ")
        2. $(con_paginas ? "El navegador abre el códice desde el USB: todo funciona sin internet." :
                           "El navegador abre la web del códice ($WEB_CURSO): sus bloques de código usan este servidor.")
        3. Para trabajar con las prácticas desde una consola de Julia: julia.bat.

        Guarda tu trabajo en mis_practicas (en el propio USB).

        Si no arranca: puede que este ordenador no permita ejecutar programas desde un USB (pregunta a los
        técnicos de la sala). La primera vez en un ordenador puede tardar algo más (el antivirus revisa los
        ficheros del USB). Este USB es solo para Windows.
        """)

    total = tamano(destino)
    println("\n", ta("✓ Listo en {carpeta}: {total} (julia-portable/ {julia}, depot/ {depot}), en {min} min."; carpeta = destino, total = mb(total),
                     julia = mb(tamano(joinpath(destino, "julia-portable"))), depot = mb(tamano(joinpath(destino, "depot"))),
                     min = round(Int, (time() - t0) / 60)))
    println("  ", ta("Cópialo entero a un USB (mejor USB 3) y arranca con arrancar.bat."))
end

if abspath(PROGRAM_FILE) == abspath(@__FILE__)
    argumentos = filter(a -> !startswith(a, "--"), ARGS)
    length(argumentos) == 1 || (println("uso: julia --project=Julia/Servidor herramientas/usb/preparar_usb.jl <carpeta> [--paginas]"); exit(2))
    preparar_usb(argumentos[1]; con_paginas = "--paginas" in ARGS)
end
