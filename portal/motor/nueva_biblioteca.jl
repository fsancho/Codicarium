#=
portal/motor/nueva_biblioteca.jl — UNA BIBLIOTECA DE CÓDICES NUEVA (PLAN.md §9): copia el esqueleto
(portal/motor/esqueleto/) en una carpeta nueva, con su título, su web y su repositorio, y la deja lista para subirla a
GitHub. La web la hace el motor (generar.jl), que la acción de la biblioteca se trae del repositorio del sistema.

    julia --project=Julia/Servidor portal/motor/nueva_biblioteca.jl <carpeta> --titulo="Mi biblioteca"
          [--repositorio=https://github.com/usuario/repo] [--web=https://usuario.github.io/repo/] [--sin-git]

Sin --web, la de GitHub Pages del repositorio. La carpeta no puede existir o tiene que estar vacía. Hace `git init`
(salvo con --sin-git), pero ningún commit: eso, y subirla, es cosa del bibliotecario (LEEME.md de la biblioteca). Lo
usa también el Scriptorium («＋ Nueva biblioteca», en «Portal y referencias»), con NuevaBiblioteca.crear.
=#
module NuevaBiblioteca

using TOML

const MOTOR = @__DIR__
const RAIZ = normpath(joinpath(@__DIR__, "..", ".."))
const ESQUELETO = joinpath(@__DIR__, "esqueleto")

texto_toml(s) = replace(string(s), "\\" => "\\\\", "\"" => "\\\"")
texto_yaml(s) = replace(string(s), "\\" => "", "\"" => "'")

"La web de GitHub Pages de un repositorio de GitHub (https://github.com/u/r → https://u.github.io/r/), o «»."
function web_de(repo)
    m = match(r"^https://github\.com/([^/]+)/([^/]+?)/?$", string(repo))
    m === nothing && return ""
    u, r = lowercase(m[1]), m[2]
    return lowercase(r) == "$u.github.io" ? "https://$u.github.io/" : "https://$u.github.io/$r/"
end

"El repositorio del sistema ([portal] repositorio de sistema.toml): (dirección, «usuario/repo»)."
function repositorio_sistema()
    p = get(TOML.parsefile(joinpath(RAIZ, "sistema.toml")), "portal", Dict())
    url = rstrip(string(get(p, "repositorio", "")), '/')
    m = match(r"github\.com/([^/]+/[^/]+)$", url)
    return url, m === nothing ? "" : String(m[1])
end

"""
    crear(carpeta; titulo, repositorio = "", web = "", git = true) -> String

Crea la biblioteca en `carpeta` (que no existe o está vacía) y devuelve su ruta.
"""
function crear(carpeta; titulo, repositorio = "", web = "", git = true)
    titulo = strip(string(titulo))
    isempty(titulo) && error("falta el título de la biblioteca")
    carpeta = normpath(abspath(carpeta))
    isdir(carpeta) && !isempty(readdir(carpeta)) && error("la carpeta ya existe y no está vacía: $carpeta")
    repositorio = rstrip(strip(string(repositorio)), '/')
    isempty(repositorio) || occursin(r"^https://", repositorio) || error("el repositorio tiene que ser una dirección https: $repositorio")
    web = strip(string(web))
    isempty(web) && (web = web_de(repositorio))
    !isempty(web) && !endswith(web, "/") && (web *= "/")
    url_sistema, corto_sistema = repositorio_sistema()
    sistema = string(get(get(TOML.parsefile(joinpath(RAIZ, "sistema.toml")), "sistema", Dict()), "nombre", "el sistema"))
    huecos = Dict("titulo" => titulo, "titulo_toml" => texto_toml(titulo), "titulo_yaml" => texto_yaml(titulo),
                  "web" => texto_toml(web), "repositorio" => texto_toml(repositorio), "sistema" => sistema,
                  "repositorio_sistema" => corto_sistema, "repositorio_sistema_web" => url_sistema)
    mkpath(carpeta)
    for (dir, _, ficheros) in walkdir(ESQUELETO), f in ficheros
        origen = joinpath(dir, f)
        destino = joinpath(carpeta, relpath(origen, ESQUELETO))
        mkpath(dirname(destino))
        t = read(origen, String)
        t = replace(t, r"\{\{nueva:(\w+)\}\}" => m -> get(huecos, m[9:end-2], m))
        write(destino, t)
    end
    if git && Sys.which("git") !== nothing
        try
            run(pipeline(`git -C $carpeta init -b main`; stdout = devnull, stderr = devnull))
        catch
        end
    end
    return carpeta
end

function main(args)
    valor(k) = (a = filter(x -> startswith(x, "--$k="), args); isempty(a) ? "" : a[1][length(k) + 4:end])
    carpetas = filter(a -> !startswith(a, "--"), args)
    length(carpetas) == 1 || (println(stderr, "uso: nueva_biblioteca.jl <carpeta> --titulo=\"…\" [--repositorio=…] [--web=…] [--sin-git]"); exit(1))
    c = crear(carpetas[1]; titulo = valor("titulo"), repositorio = valor("repositorio"), web = valor("web"),
              git = !("--sin-git" in args))
    println("Biblioteca creada en $c. Lo que sigue, en su LEEME.md.")
end

end # module

abspath(PROGRAM_FILE) == (@__FILE__) && NuevaBiblioteca.main(ARGS)
