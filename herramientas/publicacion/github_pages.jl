#=
github_pages.jl — PUBLICAR EL LIBRO EN GITHUB PAGES, sin terminal (página «Publicar» del panel; PLAN.md §3, fase 3).

    julia --project=Julia/Servidor herramientas/publicacion/github_pages.jl            prepara publicar/ y la sube
    julia --project=Julia/Servidor herramientas/publicacion/github_pages.jl estado     JSON: repositorio, dirección…

GitHub Pages sirve gratis una web desde una rama de un repositorio de GitHub. Aquí, la rama `gh-pages` del repositorio
del códice (su `origin`), con el CONTENIDO de publicar/ (lo que prepara publicar.jl: solo lo que está en git y es para
la web, más el paquete de prácticas; nunca llm.toml). La web queda en https://<usuario>.github.io/<repositorio>/.

Cómo, sin tocar el repositorio del códice: un repositorio de git TEMPORAL cuyo árbol de trabajo es publicar/. Se trae la
última publicación (solo su último commit) y la nueva va encima, así que solo se sube lo que ha cambiado; si no se puede
(la primera vez, o la rama se ha rehecho), va como rama nueva. La rama gh-pages es solo para la web: su historia no
importa, y por eso, si GitHub rechaza la subida, se fuerza (es lo normal en una rama de publicación; main NUNCA).

La primera vez, GitHub Pages hay que ACTIVARLO en el repositorio (Settings → Pages → «Deploy from a branch» → gh-pages,
/ (root)): se dice al final, con el enlace. Un repositorio privado necesita un plan de pago para Pages.
Desde el panel: `PaginasGitHub.estado(raiz)`; publicar es una TAREA (tareas.json: «github_pages»), con su salida.
=#
isdefined(Main, :Comun) || Base.include(Main, joinpath(@__DIR__, "..", "comun", "Comun.jl"))
isdefined(Main, :Publicar) || Base.include(Main, joinpath(@__DIR__, "publicar.jl"))

module PaginasGitHub

using Main.Comun
import Main.Publicar
using Dates, Printf

struct Alto <: Exception
    mensaje::String
end
Base.showerror(io::IO, e::Alto) = print(io, e.mensaje)

const RAMA = "gh-pages"
const LIMITE = 95 * 1024 * 1024                    # (GitHub no admite ficheros de más de 100 MB)

"Una orden de git: (código, salida). `dir_git`: el repositorio temporal (con publicar/ como árbol de trabajo)."
function git(args...; raiz = nothing, dir_git = nothing, arbol = nothing, http1 = false)
    previo = String[]
    raiz === nothing || append!(previo, ["-C", raiz])
    dir_git === nothing || append!(previo, ["--git-dir=$dir_git", "--work-tree=$arbol"])
    http1 && append!(previo, ["-c", "http.version=HTTP/1.1"])
    salida = IOBuffer()
    cmd = Cmd(`git $previo $args`; ignorestatus = true, env = merge(Dict(ENV), Dict("GIT_TERMINAL_PROMPT" => "0")))
    p = run(pipeline(cmd; stdin = devnull, stdout = salida, stderr = salida))
    return p.exitcode, String(strip(String(take!(salida))))
end

"(usuario, repositorio) de una dirección de GitHub (https o ssh), o `nothing`."
function de_github(url)
    m = match(r"github\.com[:/]([^/]+)/([^/]+?)(?:\.git)?/?$", url)
    return m === nothing ? nothing : (String(m[1]), String(m[2]))
end

"La dirección de la web en GitHub Pages: https://usuario.github.io/repo/ (o, si el repositorio es usuario.github.io, la raíz)."
direccion(u, r) = lowercase(r) == lowercase("$u.github.io") ? "https://$(lowercase(u)).github.io/" : "https://$(lowercase(u)).github.io/$r/"

"¿Es el repositorio del SISTEMA (el que lleva el portal)? Su GitHub Pages es el portal: su códice de ejemplo no se publica."
es_sistema(raiz) = isfile(joinpath(raiz, "portal", "motor", "generar.jl"))

"""
Lo que la página «Publicar» enseña: {remoto, aparte, repo_libro, github, usuario, repositorio, web, ajustes, publicado,
web_libro}. `remoto` es el repositorio DONDE SE PUBLICA: el del códice (su `origin`) o, si libro.toml lo dice
(`[web] publicar_en`), otro repositorio PÚBLICO solo para la web (`aparte`): así un códice con repositorio privado se
publica gratis en GitHub Pages sin abrir sus fuentes.
"""
function estado(raiz = RAIZ_SISTEMA)
    es_sistema(raiz) && return objeto("es_sistema" => true, "remoto" => "", "github" => false, "web_libro" => "")
    c = configuracion_libro(raiz)
    web_libro = string(dato(c, "web", "url", ""))
    aparte = strip(string(dato(c, "web", "publicar_en", "")))
    codigo, origen = git("config", "--get", "remote.origin.url"; raiz)   # (tal como está escrita, sin reescrituras insteadOf)
    origen = codigo == 0 ? origen : ""
    url = isempty(aparte) ? origen : aparte
    isempty(url) && return objeto("remoto" => "", "aparte" => false, "repo_libro" => origen, "github" => false, "web_libro" => web_libro)
    g = de_github(url)
    g === nothing && return objeto("remoto" => url, "aparte" => !isempty(aparte), "repo_libro" => origen, "github" => false, "web_libro" => web_libro)
    u, r = g
    # (¿ya hay una publicación? pregunta a GitHub; sin red, no se sabe)
    c, s = git("ls-remote", "--heads", url, RAMA; raiz)
    return objeto("remoto" => url, "aparte" => !isempty(aparte), "repo_libro" => origen, "github" => true,
                  "usuario" => u, "repositorio" => r, "web" => direccion(u, r),
                  "ajustes" => "https://github.com/$u/$r/settings/pages",
                  "publicado" => c == 0 ? !isempty(s) : nothing, "web_libro" => web_libro)
end

"""
    version_propuesta(edicion, etiquetas) -> String

La etiqueta de la próxima versión: la edición de libro.toml («2026», «2026-27 (…)» → «2026-27») o, si ya existe, con un
número detrás: 2026.2, 2026.3…
"""
function version_propuesta(edicion, etiquetas)
    m = match(r"[A-Za-z0-9][A-Za-z0-9._-]*", string(edicion))
    base = m === nothing ? string(year(today())) : String(rstrip(m.match, ['.', '-', '_']))
    base in etiquetas || return base
    n = 2
    while "$base.$n" in etiquetas; n += 1; end
    return "$base.$n"
end

"""
    version(raiz) -> Objeto

UNA VERSIÓN PARA CITAR (página «Publicar»; PLAN.md §10.10): Zenodo archiva cada versión (*release*) del repositorio
público de GitHub y le da un DOI. Aquí, lo que hace falta para crearla: {posible, repositorio, etiquetas (las que ya
hay), propuesta, nueva (la página de GitHub que la crea, YA RELLENA), activar (dónde se activa en Zenodo), doi}. La crea
el autor allí, con su último clic: un DOI no se puede borrar. Del repositorio donde se publica la web (`publicar_en`),
su rama gh-pages; si no hay otro, del códice, su rama principal.
"""
function version(raiz = RAIZ_SISTEMA)
    e = estado(raiz)
    (get(e, "es_sistema", false) || !get(e, "github", false)) && return objeto("posible" => false)
    c, s = git("ls-remote", "--tags", "--refs", e["remoto"]; raiz)
    c == 0 || return objeto("posible" => false, "sin_conexion" => true)
    etiquetas = String[m[1] for m in eachmatch(r"refs/tags/(\S+)", s)]
    conf = configuracion_libro(raiz)
    rama = RAMA
    if !e["aparte"]
        r, sal = git("ls-remote", "--symref", e["remoto"], "HEAD"; raiz)
        m = match(r"ref: refs/heads/(\S+)", sal)
        rama = m === nothing ? "main" : String(m[1])
    end
    etiqueta = version_propuesta(dato(conf, "libro", "edicion", ""), etiquetas)
    titulo = string(dato(conf, "libro", "titulo", ""))
    codificar(x) = join(c in UInt8('A'):UInt8('Z') || c in UInt8('a'):UInt8('z') || c in UInt8('0'):UInt8('9') || c in codeunits("-_.~") ?
                        string(Char(c)) : "%" * uppercase(string(c; base = 16, pad = 2)) for c in codeunits(x))
    repo = "https://github.com/$(e["usuario"])/$(e["repositorio"])"
    return objeto("posible" => true, "repositorio" => "$(e["usuario"])/$(e["repositorio"])", "publicado" => e["publicado"], "aparte" => e["aparte"],
                  "etiquetas" => etiquetas, "propuesta" => etiqueta,
                  "nueva" => "$repo/releases/new?tag=$(codificar(etiqueta))&target=$(codificar(rama))&title=$(codificar("$titulo ($etiqueta)"))",
                  "versiones" => "$repo/releases", "activar" => "https://zenodo.org/account/settings/github/",
                  "doi" => strip(string(dato(conf, "cita", "doi", ""))))
end

"Si git no sabe quién es el autor, los del códice (libro.toml), para que el commit no falle."
function identidad(raiz)
    tiene(clave) = git("config", clave; raiz)[1] == 0
    tiene("user.name") && tiene("user.email") && return String[]
    autor = string(dato(configuracion_libro(raiz), "libro", "autor", ""))
    return ["-c", "user.name=$(isempty(strip(autor)) ? "Autor del códice" : autor)", "-c", "user.email=autor@libro.local"]
end

function publicar(raiz = RAIZ_SISTEMA; io = stdout)
    e = estado(raiz)
    get(e, "es_sistema", false) && throw(Alto(ta("ALTO: este es el repositorio del sistema: su GitHub Pages es el portal de códices, y el códice de ejemplo no se publica en él.")))
    isempty(e["remoto"]) && throw(Alto(ta("ALTO: el códice no tiene repositorio remoto (origin) ni otro donde publicar ([web] publicar_en): para GitHub Pages hace falta un repositorio en GitHub.")))
    e["github"] || throw(Alto(ta("ALTO: el repositorio remoto no es de GitHub ({remoto}): GitHub Pages solo publica desde GitHub."; remoto = e["remoto"])))
    url = e["remoto"]
    # 1. publicar/, al día (lo mismo que «Preparar la publicación»)
    println(io, ta("1. Preparar publicar/"), "\n")
    try
        Publicar.publicar(raiz; io, subir_a_mano = false)
    catch err
        err isa Publicar.Alto && throw(Alto(err.mensaje))
        rethrow()
    end
    arbol = joinpath(raiz, "publicar")
    grandes = [replace(relpath(joinpath(d, f), arbol), '\\' => '/') for (d, _, fs) in walkdir(arbol) for f in fs if filesize(joinpath(d, f)) > LIMITE]
    isempty(grandes) || throw(Alto(ta("ALTO: GitHub no admite ficheros de más de 100 MB: {ficheros}. Quítalos de la publicación ([web] excluir, en la Configuración).";
                                      ficheros = join(grandes, ", "))))
    touch(joinpath(arbol, ".nojekyll"))           # (que GitHub sirva los ficheros tal cual, sin pasarlos por Jekyll)

    # 2. El repositorio temporal: la última publicación (si la hay) y la nueva encima
    println(io, "\n", ta("2. Subir a GitHub Pages ({repo}, rama {rama})"; repo = "$(e["usuario"])/$(e["repositorio"])", rama = RAMA), "\n")
    dir_git = mktempdir()
    G(args...; kw...) = git(args...; dir_git, arbol, kw...)
    try
        G("init", "-q")
        write(joinpath(dir_git, "info", "exclude"), Publicar.MARCA * "\n")
        G("symbolic-ref", "HEAD", "refs/heads/$RAMA")
        c, s = G("fetch", "-q", "--depth", "1", url, "$RAMA:refs/remotes/origen/$RAMA")
        anterior = c == 0
        anterior && G("update-ref", "refs/heads/$RAMA", "refs/remotes/origen/$RAMA")
        println(io, "  · ", anterior ? ta("traída la publicación anterior: solo se sube lo que ha cambiado") :
                                     ta("primera publicación (o la anterior no se ha podido traer): va entera"))
        G("add", "-A")
        if anterior && G("diff", "--cached", "--quiet")[1] == 0
            println(io, "  · ", ta("nada ha cambiado desde la última publicación: no hay nada que subir"))
        else
            fecha = Dates.format(now(), "yyyy-mm-dd HH:MM")
            c, s = G(identidad(raiz)..., "commit", "-q", "-m", "Publicación del códice ($fecha)")
            c == 0 || throw(Alto("git commit: " * first(s, 300)))
            subido = false
            for (intento, forzar) in ((false, false), (true, false), (true, true))
                args = forzar ? ("push", "-q", "--force", url, "$RAMA:$RAMA") : ("push", "-q", url, "$RAMA:$RAMA")
                c, s = G(args...; http1 = intento)
                if c == 0
                    subido = true
                    forzar && println(io, "  · ", ta("la rama {rama} se ha rehecho (la anterior no encajaba): es normal en una rama de publicación"; rama = RAMA))
                    break
                end
            end
            subido || throw(Alto(ta("ALTO: no se ha podido subir a GitHub: {error}\n(¿tienes permiso para subir a ese repositorio? Prueba antes «Guardar en el repositorio», que usa la misma cuenta)";
                                    error = first(s, 400))))
            println(io, "  · ", ta("subida la publicación del {fecha}"; fecha = fecha))
        end
    finally
        rm(dir_git; recursive = true, force = true)
    end

    # 3. Dónde queda y qué falta
    println(io, "\n", ta("3. La web: {web}  (tarda uno o dos minutos en estar al día)"; web = e["web"]))
    if e["publicado"] !== true
        println(io, "\n", ta("PRIMERA VEZ: activa GitHub Pages en el repositorio, una sola vez:\n  {ajustes}\n  → «Build and deployment»: Source «Deploy from a branch», rama «{rama}» y carpeta «/ (root)», y Save.\n  (Si el repositorio es privado, GitHub Pages necesita un plan de pago: publica en otro repositorio, público y solo para la web —«Repositorio de la web» en la Configuración— o hazlo público.)";
                             ajustes = e["ajustes"], rama = RAMA))
    end
    if rstrip(e["web_libro"], '/') != rstrip(e["web"], '/')
        println(io, "\n", ta("OJO: la web del códice en la Configuración es «{web}», no esta: si el códice se publica aquí, cámbiala (la abre el paquete de prácticas al arrancar).";
                             web = e["web_libro"]))
    end
    return e["web"]
end

function main(args)
    try
        if !isempty(args) && args[1] == "estado"
            println(json_texto(estado()))
        else
            publicar()
        end
    catch err
        err isa Alto || rethrow()
        println(stderr, err.mensaje)
        return 1
    end
    return 0
end

end # module

abspath(PROGRAM_FILE) == (@__FILE__) && exit(PaginasGitHub.main(ARGS))
