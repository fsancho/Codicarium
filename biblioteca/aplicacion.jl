#=
aplicacion.jl — LA APLICACIÓN DESCARGADA EN UN ZIP Y SU PUESTA AL DÍA (el Scriptorium; PLAN.md §3, fase 3)

Un autor no tiene por qué saber clonar un repositorio: descarga la aplicación en un zip (el portal enlaza el de la rama
principal, <repositorio>/archive/refs/heads/main.zip), lo descomprime y abre scriptorium.bat (o .sh). Pero la aplicación
necesita git (qué ficheros son del sistema, `git ls-files`; las versiones de cada códice) y el zip no trae la carpeta .git.
Así que, la primera vez, `preparar` convierte la carpeta descomprimida en un clon del repositorio, SIN TOCAR sus ficheros:

  · biblioteca/version_descargada.txt lleva «$Format:%H$», que GitHub, al hacer el zip, cambia por el commit
    (export-subst en .gitattributes): así se sabe de qué versión es lo descomprimido;
  · git init, el remoto (`repositorio` de [portal] en sistema.toml), se trae ese commit (y la rama principal) y se pone la
    rama en él con `git reset` (mixto: los ficheros no se tocan, solo se registra que son esa versión);
  · sin conexión, la versión descargada se guarda como un commit local; la primera puesta al día la cambia por la de GitHub.

Después, `estado` dice si hay una versión nueva (git fetch) y `poner_al_dia` la trae (git merge --ff-only), solo si no se
pierde nada: ni cambios en los ficheros de la aplicación ni commits propios (los del repositorio de desarrollo del sistema).
Los códices no se tocan: cada uno se pone al día con su botón, como siempre.
=#
module Aplicacion

import TOML

const FICHERO_VERSION = joinpath("biblioteca", "version_descargada.txt")

# (los mensajes, en el idioma del autor: el `ta` de Comun, que biblioteca.jl carga DESPUÉS de `preparar`; hasta
#  entonces —la primera vez, al convertir el zip en un clon—, en español, con sus huecos rellenos)
ta(texto::AbstractString; datos...) = isdefined(Main, :Comun) ? Base.invokelatest(Main.Comun.ta, texto; datos...) :
    foldl((s, (k, v)) -> replace(s, "{$k}" => string(v)), pairs(datos); init = String(texto))

function git(raiz, args...; salida = false)
    b = IOBuffer()
    p = run(pipeline(Cmd(`git -C $raiz $(collect(args))`; ignorestatus = true); stdout = b, stderr = salida ? b : devnull))
    return p.exitcode == 0, strip(String(take!(b)))
end
const IDENTIDAD = ["-c", "user.name=Scriptorium", "-c", "user.email=aplicacion@codice.local"]

repositorio(raiz) = try
    string(get(get(TOML.parsefile(joinpath(raiz, "sistema.toml")), "portal", Dict()), "repositorio", ""))
catch
    ""
end

"El commit del que salió el zip (biblioteca/version_descargada.txt), o nothing si no es un zip de GitHub."
function commit_descargado(raiz)
    f = joinpath(raiz, FICHERO_VERSION)
    isfile(f) || return nothing
    c = strip(read(f, String))
    return occursin(r"^[0-9a-f]{40}$", c) ? c : nothing
end

"""
    preparar(raiz; io = stdout) -> Symbol

Si la aplicación no es un repositorio de git (se descargó en un zip), la convierte en un clon sin tocar sus ficheros.
Devuelve :ya (ya lo era), :clon (convertida en clon de GitHub), :local (sin conexión: un commit local) o :sin_git.
"""
function preparar(raiz; io = stdout)
    isdir(joinpath(raiz, ".git")) && return :ya
    Sys.which("git") === nothing && return :sin_git
    println(io, ta("Preparando la aplicación la primera vez (se descargó en un zip: se registra su versión con git)…"))
    git(raiz, "init", "-q")
    git(raiz, "symbolic-ref", "HEAD", "refs/heads/main")
    url = repositorio(raiz)
    commit = commit_descargado(raiz)
    traida = false
    if !isempty(url)
        git(raiz, "remote", "add", "origin", url)
        if git(raiz, "fetch", "-q", "--depth=1", "origin", "main")[1]
            destino = "origin/main"
            if commit !== nothing && git(raiz, "rev-parse", "origin/main")[2] != commit
                # (el zip es de una versión anterior a la de ahora: se trae esa, y la nueva queda para «Poner al día»)
                git(raiz, "fetch", "-q", "--depth=1", "origin", commit)[1] && (destino = commit)
            end
            traida = git(raiz, "reset", "-q", destino)[1]
            # (el fichero de la versión, con el commit escrito por GitHub, vuelve a ser el del repositorio: ya no hace falta)
            traida && git(raiz, "checkout", "-q", "--", replace(FICHERO_VERSION, '\\' => '/'))
            traida && git(raiz, "branch", "-q", "--set-upstream-to=origin/main", "main")
        end
    end
    if !traida
        git(raiz, "add", "-A")
        git(raiz, IDENTIDAD..., "commit", "-q", "-m", "La aplicación tal como se descargó" *
            (commit === nothing ? "" : " (versión $(commit[1:7]))"))
        println(io, ta("  (sin conexión con GitHub: se guarda como está; «Poner al día la aplicación» la enlazará después)"))
        return :local
    end
    ok, cambios = git(raiz, "status", "--porcelain", "--untracked-files=no")
    println(io, ok && !isempty(cambios) ? ta("  Hecho (hay ficheros distintos de los de esa versión: se respetan).") : ta("  Hecho."))
    return :clon
end

"""
    estado(raiz) -> Dict

La versión de la aplicación y si hay una nueva en GitHub (con git fetch: necesita conexión).
"""
function estado(raiz)
    r = Dict{String, Any}("commit" => git(raiz, "rev-parse", "--short", "HEAD")[2],
                          "fecha" => git(raiz, "log", "-1", "--format=%cs")[2])
    isdir(joinpath(raiz, ".git")) || return merge(r, Dict("sin_git" => true))
    ok, url = git(raiz, "remote", "get-url", "origin")
    if !ok
        url = repositorio(raiz)
        isempty(url) && return merge(r, Dict("sin_remoto" => true))
        git(raiz, "remote", "add", "origin", url)
    end
    git(raiz, "fetch", "-q", "origin", "main")[1] || return merge(r, Dict("sin_conexion" => true))
    r["nueva"] = git(raiz, "rev-parse", "--short", "origin/main")[2]
    r["nueva_fecha"] = git(raiz, "log", "-1", "--format=%cs", "origin/main")[2]
    relacionadas = git(raiz, "merge-base", "HEAD", "origin/main")[1]
    r["por_traer"] = relacionadas ? parse(Int, git(raiz, "rev-list", "--count", "HEAD..origin/main")[2]) : -1
    r["propios"] = relacionadas ? parse(Int, git(raiz, "rev-list", "--count", "origin/main..HEAD")[2]) : 0
    r["cambios"] = count(!isempty, split(git(raiz, "status", "--porcelain", "--untracked-files=no")[2], '\n'))
    # (sin historia común —la versión guardada sin conexión, o un clon de profundidad 1 que no llega a la nueva—:
    # por_traer = -1, y poner_al_dia usa `reset --keep`, que no pierde cambios)
    r["al_dia"] = r["por_traer"] == 0 || (!relacionadas && git(raiz, "rev-parse", "HEAD")[2] == git(raiz, "rev-parse", "origin/main")[2])
    return r
end

"""
    poner_al_dia(raiz) -> Dict

Trae la versión nueva de la aplicación, solo si no se pierde nada. Un ErrorException con la razón si no se puede.
"""
function poner_al_dia(raiz)
    e = estado(raiz)
    get(e, "sin_conexion", false) && error(ta("No hay conexión con GitHub: inténtalo más tarde."))
    (get(e, "sin_git", false) || get(e, "sin_remoto", false)) && error(ta("Esta aplicación no sabe de dónde ponerse al día."))
    e["al_dia"] && return Dict("ok" => true, "ya" => true, "commit" => e["commit"])
    e["cambios"] > 0 && error(ta("Has cambiado {n} fichero(s) de la propia aplicación: no se pone al día para no perderlos. (Si es el repositorio de desarrollo del sistema, hazlo con git.)";
                                 n = e["cambios"]))
    e["propios"] > 0 && error(ta("Esta copia de la aplicación tiene {n} cambio(s) guardado(s) que no están en GitHub: no se pone al día sola. (Si es el repositorio de desarrollo del sistema, hazlo con git.)";
                                 n = e["propios"]))
    ok, msg = e["por_traer"] < 0 ?
        git(raiz, "reset", "-q", "--keep", "origin/main"; salida = true) :      # (la guardada sin conexión, sin cambios)
        git(raiz, "merge", "-q", "--ff-only", "origin/main"; salida = true)
    ok || error(ta("No se pudo poner al día: {error}"; error = msg))
    git(raiz, "branch", "-q", "--set-upstream-to=origin/main", "main")
    return Dict("ok" => true, "commit" => git(raiz, "rev-parse", "--short", "HEAD")[2], "antes" => e["commit"])
end

end # module Aplicacion
