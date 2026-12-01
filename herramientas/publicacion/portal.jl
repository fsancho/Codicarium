#=
portal.jl — EL LIBRO Y EL PORTAL DE LIBROS (página «Publicar» del panel; PLAN.md §3, fase 4).

    julia --project=Julia/Servidor herramientas/publicacion/portal.jl          JSON: el estado del códice respecto al portal

El portal es una web estática que reúne los códices hechos con el sistema (la genera portal/generar.jl, en el
repositorio del sistema). No tiene cuentas ni recibe ficheros: es una LISTA de las direcciones de las fichas de los
códices (el libro.json que cada códice publica con su web), que el portal lee cada día. «Publicar en el portal» es, por
tanto: 1) publicar el códice (GitHub Pages o un servidor propio), con lo que su ficha queda en internet; 2) pedir una
vez que se añada a la lista, con una solicitud en el repositorio del sistema (un formulario de GitHub ya relleno).
Después, la ficha se pone al día sola cada vez que el códice se publica.

Dónde están el portal y su repositorio: en `sistema.toml`, sección [portal] (`web`, `repositorio`), que viaja con el
sistema. Desde el panel: `PortalLibros.estado(raiz)` → {portal, repositorio, web, ficha, ficha_ok, en_portal, pedir, …}.
=#
isdefined(Main, :Comun) || Base.include(Main, joinpath(@__DIR__, "..", "comun", "Comun.jl"))
isdefined(Main, :PaginasGitHub) || Base.include(Main, joinpath(@__DIR__, "github_pages.jl"))

module PortalLibros

using Main.Comun
import Main.PaginasGitHub
using HTTP, JSON, TOML

"El portal y su repositorio ([portal] de sistema.toml): (web, repositorio), con «/» al final de la web."
function del_sistema(raiz)
    f = joinpath(raiz, "sistema.toml")
    p = isfile(f) ? get(TOML.parsefile(f), "portal", Dict()) : Dict()
    web, repo = string(get(p, "web", "")), rstrip(string(get(p, "repositorio", "")), '/')
    !isempty(web) && !endswith(web, "/") && (web *= "/")
    return web, repo
end

"Un JSON de internet, o nothing (sin red, o no está). Con poca paciencia: el panel no debe quedarse esperando."
function leer(url)
    try
        r = HTTP.get(url; readtimeout = 10, connect_timeout = 5, retry = false, status_exception = false)
        r.status == 200 ? JSON.parse(String(r.body)) : nothing
    catch
        nothing
    end
end

normalizar(u) = lowercase(rstrip(replace(string(u), r"^https?://" => ""), '/'))

function estado(raiz = RAIZ_SISTEMA)
    portal, repo = del_sistema(raiz)
    r = objeto("portal" => portal, "repositorio" => repo)
    isempty(portal) && return (r["problema"] = "sin_portal"; r)
    PaginasGitHub.es_sistema(raiz) && return (r["problema"] = "es_sistema"; r)      # (su web ES el portal)
    # La web del códice: la de libro.toml o, si no la dice, la de GitHub Pages si ya se ha publicado allí
    web = string(dato(configuracion_libro(raiz), "web", "url", ""))
    if isempty(web)
        g = try PaginasGitHub.estado(raiz) catch; Dict() end
        get(g, "publicado", false) === true && (web = string(get(g, "web", "")))
    end
    !isempty(web) && !endswith(web, "/") && (web *= "/")
    r["web"] = web
    if isempty(web)
        r["problema"] = "sin_web"
        return r
    end
    ficha = web * "libro.json"
    r["ficha"] = ficha
    f = leer(ficha)
    r["ficha_ok"] = f !== nothing
    f === nothing || (r["titulo_ficha"] = string(get(f, "titulo", "")))
    # ¿Ya está en el portal? (la lista que publica el portal con su web: libros.json)
    lista = leer(portal * "libros.json")
    r["portal_ok"] = lista !== nothing
    r["en_portal"] = lista === nothing ? nothing :
                     any(l -> normalizar(get(l, "ficha", "")) == normalizar(ficha), get(lista, "libros", Any[]))
    # La solicitud, ya rellena (formulario .github/ISSUE_TEMPLATE/anadir-libro.yml del repositorio del sistema)
    titulo = string(dato(configuracion_libro(raiz), "libro", "titulo", ""))
    if !isempty(repo)
        q = HTTP.URIs.escapeuri(Dict("template" => "anadir-libro.yml", "title" => "Añadir al portal: $titulo",
                                     "ficha" => ficha, "web" => web))
        r["pedir"] = "$repo/issues/new?$q"
    end
    return r
end

end # module

if abspath(PROGRAM_FILE) == (@__FILE__)
    println(JSON.json(PortalLibros.estado(), 1))
end
