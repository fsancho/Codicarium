#=
portal.jl — EL LIBRO Y LAS BIBLIOTECAS DE CÓDICES (página «Publicar» del panel; PLAN.md §3, fase 4, y §9).

    julia --project=Julia/Servidor herramientas/publicacion/portal.jl          JSON: el estado del códice en sus bibliotecas

Una biblioteca de códices (el portal del sistema, codicarium.eu, es una; cualquiera puede montar otra) es una web
estática que reúne códices. No tiene cuentas ni recibe ficheros: es una LISTA de las direcciones de las fichas de los
códices (el libro.json que cada códice publica con su web), que la biblioteca lee cada día. «Entrar en una biblioteca»
es, por tanto: 1) publicar el códice (GitHub Pages o un servidor propio), con lo que su ficha queda en internet; 2) pedir
una vez que se añada a la lista, con una solicitud en el repositorio de la biblioteca (un formulario de GitHub ya
relleno). Después, la ficha se pone al día sola cada vez que el códice se publica.

En qué bibliotecas quiere estar el códice: `[portal] bibliotecas` de su libro.toml (sus webs); sin ella (o vacía), la
del sistema, `[portal] web` de sistema.toml. De cada una se leen, de su web, biblioteca.json (título y repositorio,
donde se pide entrar; lo publica el motor, portal/motor/generar.jl) y libros.json (si el códice ya está). Una
biblioteca de antes, sin biblioteca.json, vale si es la del sistema (su repositorio, el de sistema.toml).
Desde el panel: `PortalLibros.estado(raiz)` → {web, ficha, ficha_ok, bibliotecas: [{web, titulo, repositorio, ok,
en_portal, pedir}], problema?}.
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

"Las webs de las bibliotecas en las que quiere estar el códice ([portal] bibliotecas; si no, la del sistema)."
function bibliotecas_del_libro(raiz)
    lista = dato(configuracion_libro(raiz), "portal", "bibliotecas", Any[])
    webs = String[strip(string(x)) for x in (lista isa AbstractVector ? lista : Any[lista]) if !isempty(strip(string(x)))]
    if isempty(webs)
        portal, _ = del_sistema(raiz)
        isempty(portal) || push!(webs, portal)
    end
    return unique(w -> normalizar(w), [endswith(w, "/") ? w : w * "/" for w in webs])
end

"Lo que se sabe de una biblioteca (su biblioteca.json y su libros.json) y si la ficha `ficha` está en ella."
function una_biblioteca(raiz, web, ficha, titulo_libro)
    portal, repo_sistema = del_sistema(raiz)
    b = objeto("web" => web)
    info = leer(web * "biblioteca.json")
    lista = leer(web * "libros.json")
    del_sistema_ = !isempty(portal) && normalizar(web) == normalizar(portal)
    b["titulo"] = info !== nothing ? string(get(info, "titulo", "")) : ""
    isempty(b["titulo"]) && (b["titulo"] = replace(normalizar(web), r"/.*$" => ""))
    repo = info !== nothing ? rstrip(string(get(info, "repositorio", "")), '/') : ""
    isempty(repo) && del_sistema_ && (repo = repo_sistema)
    b["repositorio"] = repo
    b["del_sistema"] = del_sistema_
    b["ok"] = lista !== nothing
    b["en_portal"] = lista === nothing || isempty(ficha) ? nothing :
                     any(l -> normalizar(get(l, "ficha", "")) == normalizar(ficha), get(lista, "libros", Any[]))
    if !isempty(repo) && !isempty(ficha)
        titulo = (del_sistema_ ? "Añadir al portal: " : "Añadir a la biblioteca: ") * titulo_libro
        q = HTTP.URIs.escapeuri(Dict("template" => "anadir-libro.yml", "title" => titulo, "ficha" => ficha,
                                     "web" => replace(ficha, r"libro\.json$" => "")))
        b["pedir"] = "$repo/issues/new?$q"
    end
    return b
end

function estado(raiz = RAIZ_SISTEMA)
    portal, repo = del_sistema(raiz)
    r = objeto("portal" => portal, "repositorio" => repo)
    PaginasGitHub.es_sistema(raiz) && return (r["problema"] = "es_sistema"; r)      # (su web ES el portal)
    webs = bibliotecas_del_libro(raiz)
    isempty(webs) && return (r["problema"] = "sin_portal"; r)
    r["bibliotecas"] = [objeto("web" => w) for w in webs]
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
    # Cada biblioteca, a la vez (cada una puede tardar hasta 10 s si no responde)
    titulo = string(dato(configuracion_libro(raiz), "libro", "titulo", ""))
    r["bibliotecas"] = asyncmap(w -> una_biblioteca(raiz, w, ficha, titulo), webs)
    # (lo de antes, de la primera: lo que miraban las páginas que aún no saben de varias bibliotecas)
    p = r["bibliotecas"][1]
    r["portal_ok"], r["en_portal"] = p["ok"], p["en_portal"]
    haskey(p, "pedir") && (r["pedir"] = p["pedir"])
    return r
end

end # module

if abspath(PROGRAM_FILE) == (@__FILE__)
    println(JSON.json(PortalLibros.estado(), 1))
end
