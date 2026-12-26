#=
publicar.jl — prepara la carpeta que se sube al servidor web para publicar el libro (en Julia desde
PLAN_SISTEMA_JULIA.md, F2: hace lo mismo que publicar.py)

    julia --project=Julia/Servidor herramientas/publicacion/publicar.jl           (desde la raíz del libro)
    julia --project=Julia/Servidor herramientas/publicacion/publicar.jl --zip     (además, publicar.zip con lo mismo)

Copia a publicar/ (en la raíz; está en .gitignore y en .sync-exclude.lst, para que Nextcloud no la sincronice, y se
rehace entera cada vez) SOLO lo que está en git, menos lo que no es para la web, y añade descargas/ (el paquete de
prácticas y, si libro.toml los pide, el PDF y el EPUB del códice, que no están en git; si están desfasados, los rehace:
herramientas/edicion/edicion.jl). Así no se puede subir por error nada que no esté en el repositorio: ni llm.toml (con la
clave del modelo de lenguaje), ni copias de conflicto, ni GIF y figuras que dejan los ejemplos.

Se queda FUERA (lista EXCLUIR, abajo): herramientas/, archivar/, examenes/, las carpetas _antiguos/, los documentos de
trabajo (CLAUDE.md, PLAN_*.md, PROPUESTA_*.md, REVISION_*.md, GIT_LEEME.md), el entorno y los ficheros del autor
(Project/Manifest de la raíz, empaquetar.jl, llm.toml.ejemplo, el .code-workspace, .gitignore, .sync-exclude.lst) y,
de Bibliografia/, el registro con las notas de revisión y la verificación (se publica referencias.js, que basta); y lo
que diga libro.toml ([web] excluir).

Avisa (sin detenerse) si hay cambios sin commit en lo que se publica (se copia lo que hay en disco). Si el paquete de
descargas/ falta o es anterior al último commit que tocó las librerías, las prácticas, el servidor o el entorno, lo
REHACE antes (empaquetar.jl; `rehacer_paquete = false`: se detiene en vez de rehacerlo). Se detiene si no puede
rehacerlo o si, por lo que sea, se fuera a publicar un llm.toml. El zip lo hace el tar de Windows (o zip en el resto),
como empaquetar.jl. Desde el panel: `Publicar.publicar(raiz; zip)`.
=#
isdefined(Main, :Comun) || Base.include(Main, joinpath(@__DIR__, "..", "comun", "Comun.jl"))
# (el PDF y el EPUB del códice: se cargan AQUÍ, antes que este módulo, no al publicar —Julia no deja llamar a lo que se
#  carga dentro de una función en marcha—)
isdefined(Main, :Edicion) || Base.include(Main, joinpath(@__DIR__, "..", "edicion", "edicion.jl"))

module Publicar

using Main.Comun
using Dates, Printf

const MARCA = ".publicacion"                 # (solo se borra una carpeta publicar/ que tenga esta marca)
# Lo que NUNCA se publica (el sistema y el trabajo del autor); lo propio de cada libro, en libro.toml ([web] excluir)
const EXCLUIR_SIEMPRE = [
    "herramientas/*", "*/_antiguos/*", "_antiguos/*",
    ".claude/*", ".github/*",                   # (las skills y los ajustes de Claude Code; las acciones de GitHub)
    "CLAUDE.md", "LEEME.md", "sistema.toml", "PLAN_*.md", "PROPUESTA_*.md", "REVISION_*.md", "GIT_LEEME.md",
    "Project.toml", "Manifest.toml", "empaquetar.jl", "llm.toml.ejemplo", "*.code-workspace",
    ".gitignore", ".sync-exclude.lst",
    "Bibliografia/referencias.json", "Bibliografia/verificacion.json",
    "Mapa/terminos_importados.json"]          # (los \index de LaTeX: semilla del mapa, del autor)

struct Alto <: Exception
    mensaje::String
end
Base.showerror(io::IO, e::Alto) = print(io, e.mensaje)

function git(raiz, args...)
    salida, errores = IOBuffer(), IOBuffer()
    p = run(pipeline(Cmd(`git -C $raiz $args`; ignorestatus = true); stdout = salida, stderr = errores))
    p.exitcode == 0 || throw(Alto("git " * join(args, " ") * ": " * strip(String(take!(errores)))))
    return String(take!(salida))
end

"""
    juntar_scripts(destino)

En la copia que se publica, los scripts del sistema en DOS ficheros, md/sistema.js y md/lector.js (las listas
SCRIPTS_SISTEMA y SCRIPTS_LECTOR de md/tema.js; con el catálogo del idioma del códice delante), y su versión en JUNTOS de
md/tema.js, para que las páginas los pidan: por la red, 26 ficheros sueltos tardan mucho más que dos. Los sueltos se
quedan (los usan otras páginas: el mapa, un curso).
"""
function juntar_scripts(destino)
    md = joinpath(destino, "md")
    tema = read(joinpath(md, "tema.js"), String)
    lista(n) = [string(m[1]) for m in eachmatch(r"'([^']+)'", match(Regex("var $n = \\[(.*?)\\];"), tema)[1])]
    # (cada uno en su «try»: si uno falla, los demás siguen, como cuando van sueltos)
    juntos(fs) = join(["/* $f */\ntry {\n" * read(joinpath(md, f), String) * "\n} catch (e) { console.error(e); }\n" for f in fs])
    sistema = lista("SCRIPTS_SISTEMA")
    idioma = match(r"^var LIBRO = .*?\bidioma: '([a-z]+)"m, tema)
    catalogo = idioma === nothing ? "" : "idiomas/$(idioma[1]).js"
    isfile(joinpath(md, catalogo)) && pushfirst!(sistema, catalogo)
    sistema = "if (!window.libroSistemaCargado) { window.libroSistemaCargado = true;\n" * juntos(sistema) * "}\n"
    lector = juntos(lista("SCRIPTS_LECTOR"))
    write(joinpath(md, "sistema.js"), sistema)
    write(joinpath(md, "lector.js"), lector)
    nuevo = replace(tema, "var JUNTOS = '';" => "var JUNTOS = '$(string(hash(sistema * lector); base = 16))';")
    nuevo == tema && throw(Alto(ta("ALTO: md/tema.js no tiene la línea de JUNTOS: no se han podido juntar los scripts.")))
    write(joinpath(md, "tema.js"), nuevo)
end

"""
    publicar(raiz = RAIZ_SISTEMA; zip = false, io = stdout)

Prepara publicar/ (y publicar.zip con `zip`) y cuenta en `io` lo copiado y los avisos; antes, rehace el paquete de
prácticas si falta o está desfasado (salvo con `rehacer_paquete = false`). Un `Alto` si no se puede.
"""
function publicar(raiz = RAIZ_SISTEMA; zip::Bool = false, io = stdout, subir_a_mano::Bool = true, rehacer_paquete::Bool = true)
    c = configuracion_libro(raiz)
    excluir = vcat(EXCLUIR_SIEMPRE, String[string(x) for x in dato(c, "web", "excluir", String[])])
    excluido(ruta) = casa_algun_comodin(ruta, excluir)
    zip_paquete = string(dato(c, "libro", "nombre_clave")) * "-practicas.zip"
    depende = [carpeta_relativa(raiz, "librerias"), carpeta_relativa(raiz, "practicas"), "Julia/Servidor", "Project.toml", "Manifest.toml"]
    destino_dir = joinpath(raiz, "publicar")
    avisos = String[]

    # 1. Lo que se publica: lo que está en git, menos lo excluido
    ficheros = [f for f in split(git(raiz, "ls-files", "-z"), '\0') if !isempty(f)]
    publica = [String(f) for f in ficheros if !excluido(f) && isfile(joinpath(raiz, f))]
    any(f -> occursin(r"^llm\.toml(\.(?!([a-z]{2,3}\.)?ejemplo$).+)?$", basename(f)), publica) &&   # (también sus copias, llm.toml.anterior…)
        throw(Alto(ta("ALTO: se iba a publicar un llm.toml (con la clave del modelo de lenguaje). No se ha copiado nada.")))

    # Cambios sin commit en lo que se publica (se copia lo que hay en disco, que puede no ser lo del repositorio)
    pendientes = [l[4:end] for l in split(git(raiz, "status", "--porcelain"), '\n'; keepempty = false) if l[1:2] != "??"]
    pendientes = [f for f in pendientes if !excluido(f)]
    isempty(pendientes) || push!(avisos, ta("{n} ficheros con cambios sin commit (se publican como están en disco): {lista}"; n = length(pendientes),
                                            lista = join(first(pendientes, 5), ", ") * (length(pendientes) > 5 ? " …" : "")))

    # 2. El paquete de prácticas (descargas/, fuera de git). Si falta o es anterior al último commit que tocó lo que lleva
    #    (las librerías, las prácticas, el servidor, el entorno), se REHACE antes de copiar: así nunca se publica un paquete
    #    viejo con una web nueva (pasó el 10-12-2026: la web se subió con los paquetes de antes de propagar el sistema)
    descargas = joinpath(raiz, "descargas")
    version = joinpath(descargas, "version.json")
    ultimo = strip(git(raiz, "log", "-1", "--format=%cI", "--", depende...))
    hay_paquete() = isfile(version) && isfile(joinpath(descargas, zip_paquete))
    fecha_paquete() = DateTime(leer_json(version)["paquete"], dateformat"yyyy-mm-ddTHH:MM")
    # (por minutos: la fecha del paquete no lleva segundos, y un commit de ese mismo minuto no lo hace más viejo)
    desfasado() = !isempty(ultimo) && floor(DateTime(ultimo[1:19], dateformat"yyyy-mm-ddTHH:MM:SS"), Minute) > fecha_paquete()
    # (un códice solo de JavaScript no lo necesita: ni se hace ni se publica, aunque haya uno de antes)
    con_paquete = !solo_navegador(raiz)
    motivo = !con_paquete ? "" :
             !hay_paquete() ? ta("no hay paquete de prácticas en descargas/") :
             desfasado() ? ta("el paquete de prácticas es del {fecha}, anterior al último cambio en las librerías, las prácticas o el servidor ({cambio})";
                              fecha = Dates.format(fecha_paquete(), "dd-mm-yyyy HH:MM"), cambio = replace(first(ultimo, 16), "T" => " ")) : ""
    if !isempty(motivo)
        rehacer_paquete || throw(Alto(ta("ALTO: {motivo}: genéralo antes con `julia empaquetar.jl`."; motivo = motivo)))
        isfile(joinpath(raiz, "empaquetar.jl")) || throw(Alto(ta("ALTO: {motivo}, y este códice no tiene empaquetar.jl (pon al día su sistema)."; motivo = motivo)))
        println(io, ta("Rehaciendo el paquete de prácticas ({motivo})…"; motivo = motivo))
        salida = IOBuffer()
        julia = joinpath(Sys.BINDIR, Base.julia_exename())
        p = run(pipeline(Cmd(`$julia --startup-file=no empaquetar.jl`; dir = raiz, ignorestatus = true,
                             env = filter(kv -> kv.first != "JULIA_PROJECT", ENV));     # (como el panel: el entorno del códice)
                         stdout = salida, stderr = salida))
        texto = first(split(String(take!(salida)), "Stacktrace:"))      # (el error, sin la traza de Julia)
        (p.exitcode == 0 && hay_paquete()) ||
            throw(Alto(ta("ALTO: no se ha podido rehacer el paquete de prácticas (no se ha publicado nada):") * "\n" * texto))
        println(io, "  ", ta("hecho: el paquete es del {fecha}"; fecha = Dates.format(fecha_paquete(), "dd-mm-yyyy HH:MM")), "\n")
        desfasado() && push!(avisos, ta("el paquete rehecho sigue siendo anterior al último commit de lo que lleva (¿la hora del ordenador?)"))
    end
    # 2b. El PDF y el EPUB del códice entero (descargas/, herramientas/edicion/edicion.jl), si libro.toml los pide: si
    #     faltan o alguna página es más reciente, se rehacen. Necesitan Node y Chrome: si no se puede, se avisa y se
    #     publica sin ellos (la web no depende de ellos). Los que ya no se piden no se publican.
    ed = Main.Edicion.situacion(raiz)
    if !isempty(ed["avisos"])
        println(io, ta("Rehaciendo el PDF y el EPUB del códice ({motivo})…"; motivo = join(ed["avisos"], "; ")))
        try
            Main.Edicion.preparar(raiz; formatos = ed["pedidos"], io)
            println(io)
        catch err
            push!(avisos, ta("no se han podido rehacer el PDF y el EPUB del códice: {error}"; error = sprint(showerror, err)))
        end
    end
    no_pedidos = [relpath(Main.Edicion.fichero_edicion(raiz, f), raiz) for f in Main.Edicion.FORMATOS if !(f in ed["pedidos"])]
    paquete = [replace(relpath(joinpath(d, f), raiz), '\\' => '/') for (d, _, fs) in recorrer(descargas) for f in fs
               if !(relpath(joinpath(d, f), raiz) in no_pedidos) && (con_paquete || !(f in (zip_paquete, "version.json")))]

    # 3. Copiar a publicar/ (rehecha entera: se VACÍA, no se borra, porque en Windows la carpeta puede estar abierta
    #    en el explorador o en la sincronización de Nextcloud)
    if ispath(destino_dir)
        !isempty(readdir(destino_dir)) && !isfile(joinpath(destino_dir, MARCA)) &&
            throw(Alto(ta("ALTO: {carpeta} existe y no lo ha creado este script (no tiene {marca}): no se borra."; carpeta = destino_dir, marca = MARCA)))
        foreach(e -> rm(joinpath(destino_dir, e); force = true, recursive = true), readdir(destino_dir))
    end
    mkpath(destino_dir)
    touch(joinpath(destino_dir, MARCA))
    por_carpeta, total = Dict{String, Tuple{Int, Int}}(), 0
    for f in vcat(publica, paquete)
        origen = joinpath(raiz, f)
        copiar_con_fecha(origen, joinpath(destino_dir, f))
        tam = filesize(origen)
        carpeta = occursin('/', f) ? split(f, '/')[1] : ta("(raíz)")
        n, t = get(por_carpeta, carpeta, (0, 0))
        por_carpeta[carpeta] = (n + 1, t + tam)
        total += tam
    end
    juntar_scripts(destino_dir)
    println(io, ta("Publicación preparada en publicar/: {n} ficheros, {mb} MB"; n = length(publica) + length(paquete), mb = @sprintf("%.1f", total / 1e6)))
    for carpeta in sort(collect(keys(por_carpeta)))
        n, t = por_carpeta[carpeta]
        println(io, "  ", rpad(carpeta, 14), " ", ta("{n} ficheros  {mb} MB"; n = lpad(string(n), 5), mb = @sprintf("%7.1f", t / 1e6)))
    end

    if zip
        z = joinpath(raiz, "publicar.zip")
        rm(z; force = true)
        entradas = [e for e in readdir(destino_dir) if e != MARCA]
        if Sys.iswindows()
            tar = joinpath(get(ENV, "SystemRoot", "C:\\Windows"), "System32", "tar.exe")   # (bsdtar: -a = por la extensión)
            run(pipeline(`$tar -a -c -f $z -C $destino_dir $entradas`; stdout = devnull))
        else
            cd(() -> run(pipeline(`zip -r -q $z $entradas`; stdout = devnull)), destino_dir)
        end
        println(io, "\n", ta("Y en publicar.zip ({mb} MB), con la misma estructura."; mb = @sprintf("%.1f", filesize(z) / 1e6)))
    end

    println(io, "\n", ta("AVISOS ({n})"; n = length(avisos)))
    foreach(a -> println(io, "  - ", a), avisos)
    web = dato(c, "web", "url", ta("(falta en libro.toml: [web] url)"))
    # (sin subir_a_mano: lo sube otra herramienta, p. ej. github_pages.jl)
    subir_a_mano && println(io, "\n", ta("Sube el CONTENIDO de publicar/ a la carpeta del libro en el servidor web ({web})."; web = web))
    return avisos
end

function main(args)
    try
        publicar(RAIZ_SISTEMA; zip = "--zip" in args)
    catch e
        e isa Alto || rethrow()
        println(stderr, e.mensaje)
        return 1
    end
    return 0
end

end # module Publicar

abspath(PROGRAM_FILE) == (@__FILE__) && exit(Publicar.main(ARGS))
