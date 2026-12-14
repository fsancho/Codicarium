#=
capitulos.jl — CREAR, RENOMBRAR Y RETIRAR CAPÍTULOS desde la página «Contenido» del panel (PLAN.md §3, fase 2), para quien
no maneja carpetas a mano. Un capítulo es una carpeta de Temas/ con su index.html (y, si las tiene, sus prácticas en la
carpeta del MISMO nombre dentro de la de prácticas de libro.toml).

  · NUEVO: la carpeta (un nombre sin espacios ni tildes, propuesto desde el título), su index.html con la cabecera de los
    demás capítulos del códice, el título y un esqueleto (y «## Referencias»), y su sitio al final de una parte del índice.
  · RENOMBRAR LA CARPETA (el título se cambia en el índice y en el propio capítulo; la carpeta es la dirección de la
    página): primero un PLAN (qué ficheros cambian y cuántas veces) y, con `aplicar`, se hace: en todos los ficheros de
    texto del códice, las rutas con la carpeta (Temas/<a>/, ../<a>/, <prácticas>/<a>/ y «"carpeta": "<a>"» del índice) y
    después se mueven las carpetas del capítulo y de sus prácticas. Los títulos y el texto no se tocan.
  · RETIRAR: lo saca del índice y mueve su carpeta (y la de sus prácticas) a _antiguos/ (CONVENCIONES §8: no se borra
    nada); dice qué capítulos lo enlazan, para arreglarlos.
Después, el panel valida el mapa y pone al día los cursos (lo que hace la página «Contenido» tras guardar).

Desde el panel: `Capitulos.nuevo(raiz, datos)`, `Capitulos.renombrar(raiz, a, b; aplicar)`, `Capitulos.retirar(raiz, c)`.
=#
isdefined(Main, :Comun) || Base.include(Main, joinpath(@__DIR__, "..", "comun", "Comun.jl"))
isdefined(Main, :Indice) || Base.include(Main, joinpath(@__DIR__, "indice.jl"))

module Capitulos

using Main.Comun
using Main.Comun.Idioma: t
import Main.Comun.Idioma
import Main.Indice
using JSON, Dates, Unicode, TOML

struct ErrorCapitulo <: Exception
    mensaje::String
end
Base.showerror(io::IO, e::ErrorCapitulo) = print(io, e.mensaje)

const NOMBRE = r"^[A-Za-z][A-Za-z0-9_]*$"
temas(raiz, c = "") = joinpath(raiz, "Temas", c)
"El registro de los conceptos propuestos del capítulo (herramientas/mapa/propuestas/<carpeta>.json), que va con él."
propuestas(raiz, c) = joinpath(raiz, "herramientas", "mapa", "propuestas", c * ".json")
practicas(raiz) = carpeta_relativa(raiz, "practicas")

function comprobar_nombre(c)
    occursin(NOMBRE, c) && length(c) <= 60 ||
        throw(ErrorCapitulo(ta("«{carpeta}» no vale como carpeta: solo letras sin tilde, números y «_», empezando por una letra"; carpeta = c)))
    return c
end
function existente(raiz, c)
    comprobar_nombre(c)
    isfile(joinpath(temas(raiz, c), "index.html")) || throw(ErrorCapitulo(ta("no existe el capítulo {carpeta}"; carpeta = c)))
    return c
end

"La carpeta que se propone para un título: «Árboles de decisión» → «Arboles_de_Decision»."
function carpeta_para(titulo)
    t = Unicode.normalize(String(titulo); stripmark = true)
    palabras = split(replace(t, r"[^A-Za-z0-9]+" => " "))
    isempty(palabras) && return "Capitulo"
    c = join([i == 1 || length(p) > 3 ? uppercasefirst(lowercase(p)) : lowercase(p) for (i, p) in enumerate(palabras)], "_")
    return rstrip(occursin(r"^[A-Za-z]", c) ? first(c, 60) : "Cap_" * first(c, 56), '_')   # (sin «_» al final, si se corta ahí)
end

"La cabecera técnica de un capítulo de este códice: la de uno que ya exista o, si no hay, la de libro.toml."
function cabecera(raiz)
    for c in sort(readdir(temas(raiz)))
        p = joinpath(temas(raiz, c), "index.html")
        isfile(p) || continue
        m = match(r"^(.*?<plaintext>)"is, read(p, String))
        m === nothing || return String(m[1])
    end
    lib = carpeta_relativa(raiz, "librerias")
    return "<meta charset=\"utf-8\" lang=\"$(Idioma.idioma_del_libro(raiz))\"><script>libroLive = {folder: '$lib'};</script>" *
           "<script src=\"../../md/tema.js\" markdeep=\"2\"></script><plaintext>"
end

# ── NUEVO ─────────────────────────────────────────────────────────────────────────────────────────────────────────────
"""
Crea un capítulo: {titulo, carpeta (opcional: se propone), descripcion, parte (su número en el índice, desde 0),
numerado (opcional: false, sin número en el índice, como un prólogo), letra (opcional: "A", un apéndice)}. Devuelve
{carpeta}.
"""
function nuevo(raiz, datos)
    titulo = String(strip(texto_python(get(datos, "titulo", ""))))
    isempty(titulo) && throw(ErrorCapitulo(ta("falta el título del capítulo")))
    c = String(strip(string(get(datos, "carpeta", ""))))
    isempty(c) && (c = carpeta_para(titulo))
    comprobar_nombre(c)
    ispath(temas(raiz, c)) && throw(ErrorCapitulo(ta("ya hay una carpeta Temas/{carpeta}: elige otro nombre"; carpeta = c)))
    indice = Indice.leer_indice(raiz)
    partes = indice["partes"]
    isempty(partes) && throw(ErrorCapitulo(ta("el índice no tiene partes: crea antes una en la página «Contenido»")))
    i = get(datos, "parte", length(partes) - 1)
    (i isa Integer && 0 <= i < length(partes)) || throw(ErrorCapitulo(ta("parte no válida")))
    Idioma.cargar!(raiz)                # (el texto de muestra, en el idioma del códice)
    texto = cabecera(raiz) * "\n# $titulo\n\n" *
            t("Escribe aquí la introducción del capítulo: de qué trata y qué se aprenderá en él.") * "\n\n" *
            "## " * t("Primera sección") * "\n\n" * t("El texto de la primera sección.") * "\n\n" *
            "## " * t("Referencias") * "\n\n<div class=\"referencias\" data-lecturas=\"\"></div>\n"
    mkpath(temas(raiz, c))
    escribir_texto(joinpath(temas(raiz, c), "index.html"), texto)
    cap = objeto("carpeta" => c, "titulo" => titulo,
                 "descripcion" => String(strip(texto_python(get(datos, "descripcion", "")))),
                 "numerado" => get(datos, "numerado", true) != false)
    letra = String(strip(texto_python(something(get(datos, "letra", ""), ""))))
    isempty(letra) || (cap["letra"] = letra)
    push!(partes[i + 1]["capitulos"], cap)
    Indice.guardar(raiz, indice)
    return objeto("ok" => true, "carpeta" => c)
end

# ── RENOMBRAR LA CARPETA ──────────────────────────────────────────────────────────────────────────────────────────────
const TEXTO = Set([".html", ".htm", ".md", ".json", ".js", ".jl", ".toml", ".css", ".txt", ".csv", ".mjs", ".py", ".bib"])
const FUERA = ("_antiguos", ".git", "publicar", "node_modules", "descargas", "archivar")

"""
Los ficheros de texto del CONTENIDO del códice donde buscar las rutas: ni _antiguos, .git, publicar…, ni los del SISTEMA
(sistema.toml: incluir menos excluir; p. ej. el códice de ejemplo de herramientas/nuevo_libro/ o el registro de lo
instalado, que no son de este códice y no se tocan).
"""
function ficheros_texto(raiz)
    st = joinpath(raiz, "sistema.toml")
    s = isfile(st) ? get(TOML.parsefile(st), "sistema", Dict()) : Dict()
    incluir, excluir = String.(get(s, "incluir", String[])), String.(get(s, "excluir", String[]))
    es_sistema(rel) = casa_algun_comodin(rel, incluir) && !casa_algun_comodin(rel, excluir)
    res = String[]
    for (d, dirs, fs) in walkdir(raiz)
        filter!(x -> !(x in FUERA) && !startswith(x, "."), dirs)
        for f in fs
            p = joinpath(d, f)
            rel = replace(relpath(p, raiz), '\\' => '/')
            (lowercase(splitext(f)[2]) in TEXTO && filesize(p) < 20_000_000 && !occursin("llm", lowercase(f)) &&
             !es_sistema(rel) && rel != "herramientas/sistema_instalado.json") && push!(res, p)
        end
    end
    return res
end

"""
Los cambios de `a` a `b`: [(patrón, sustitución)]. Las rutas con la carpeta (delante, Temas/, ../ o la carpeta de
prácticas; detrás, «/») y la carpeta en el índice («"carpeta": "a"»). (`a` y `b` son nombres simples: letras, números, _)
"""
function patrones(raiz, a, b)
    pr = replace(practicas(raiz), r"([\\.^$|?*+()\[\]{}])" => s"\\\1")
    # (y las cadenas que EMPIEZAN por la carpeta: «"pagina": "a/index.html"» del mapa, relativas a Temas/. El
    # identificador del capítulo en el mapa no cambia: lo llevan delante sus conceptos, y estos se citan en todas partes)
    return [(Regex("(Temas/|\\.\\./|$pr/)$a(?=/)"), SubstitutionString("\\1$b")),
            (Regex("(\"carpeta\":\\s*\")$a(\")"), SubstitutionString("\\1$b\\2")),
            (Regex("(\")$a(?=/)"), SubstitutionString("\\1$b"))]
end
veces(texto, ps) = sum(count(_ -> true, eachmatch(re, texto)) for (re, _) in ps)
sustituir(texto, ps) = foldl((t, (re, s)) -> replace(t, re => s), ps; init = texto)

"""
Renombra la carpeta de un capítulo de `a` a `b`. Sin `aplicar`, solo el PLAN: {cambios: [{fichero, veces}], carpetas}.
Con `aplicar`, lo hace y devuelve lo mismo.
"""
function renombrar(raiz, a, b; aplicar::Bool = false)
    existente(raiz, a)
    comprobar_nombre(b)
    a == b && throw(ErrorCapitulo(ta("es el mismo nombre")))
    ispath(temas(raiz, b)) && throw(ErrorCapitulo(ta("ya hay una carpeta Temas/{carpeta}"; carpeta = b)))
    pa, pb = joinpath(raiz, practicas(raiz), a), joinpath(raiz, practicas(raiz), b)
    isdir(pa) && ispath(pb) && throw(ErrorCapitulo(ta("ya hay una carpeta {practicas}/{carpeta}"; practicas = practicas(raiz), carpeta = b)))
    ps = patrones(raiz, a, b)
    cambios = Any[]
    nuevos = Dict{String, Tuple{String, String}}()
    for f in ficheros_texto(raiz)
        texto = try read(f, String) catch; continue end
        isvalid(texto) || continue
        n = veces(texto, ps)
        n == 0 && continue
        push!(cambios, objeto("fichero" => replace(relpath(f, raiz), '\\' => '/'), "veces" => n))
        nuevos[f] = (texto, sustituir(texto, ps))
    end
    carpetas = ["Temas/$a → Temas/$b"]
    isdir(pa) && push!(carpetas, "$(practicas(raiz))/$a → $(practicas(raiz))/$b")
    qa, qb = propuestas(raiz, a), propuestas(raiz, b)
    isfile(qa) && !ispath(qb) && push!(carpetas, "herramientas/mapa/propuestas/$a.json → $b.json")
    res = objeto("cambios" => sort(cambios; by = x -> x["fichero"]), "carpetas" => carpetas)
    aplicar || return res
    # (primero las carpetas: si una no se puede mover —un programa la tiene abierta—, no se ha tocado ningún fichero)
    mv(temas(raiz, a), temas(raiz, b))
    isdir(pa) && mv(pa, pb)
    movido = isfile(qa) && !ispath(qb)
    movido && mv(qa, qb)
    for (f, (_, t)) in nuevos
        g = startswith(f, temas(raiz, a) * Base.Filesystem.path_separator) ? temas(raiz, b) * f[ncodeunits(temas(raiz, a)) + 1:end] :
            isdir(pb) && startswith(f, pa * Base.Filesystem.path_separator) ? pb * f[ncodeunits(pa) + 1:end] :
            movido && f == qa ? qb : f
        write(g * ".tmp", t)
        reemplazar_fichero(g * ".tmp", g)
    end
    Indice.escribir_portada(raiz)
    res["ok"] = true
    return res
end

# ── RETIRAR ───────────────────────────────────────────────────────────────────────────────────────────────────────────
"Un sitio libre en _antiguos/ para `rel` (con la fecha si ya hay algo con ese nombre)."
function en_antiguos(raiz, rel)
    d = joinpath(raiz, "_antiguos", rel)
    ispath(d) && (d *= "_" * Dates.format(now(), "yyyy-mm-dd_HHMM"))
    mkpath(dirname(d))
    return d
end

"Saca el capítulo del índice y mueve sus carpetas a _antiguos/. Devuelve {movidas, enlazado_desde}."
function retirar(raiz, c)
    existente(raiz, c)
    indice = Indice.leer_indice(raiz)
    for p in indice["partes"]
        filter!(x -> x["carpeta"] != c, p["capitulos"])
    end
    movidas = String[]
    destino = en_antiguos(raiz, joinpath("Temas", c))
    mv(temas(raiz, c), destino)
    push!(movidas, "Temas/$c → " * replace(relpath(destino, raiz), '\\' => '/'))
    Indice.guardar(raiz, indice)
    pa = joinpath(raiz, practicas(raiz), c)
    if isdir(pa)
        d = en_antiguos(raiz, joinpath(practicas(raiz), c))
        mv(pa, d)
        push!(movidas, "$(practicas(raiz))/$c → " * replace(relpath(d, raiz), '\\' => '/'))
    end
    q = propuestas(raiz, c)
    if isfile(q)
        d = en_antiguos(raiz, relpath(q, raiz))
        mv(q, d)
        push!(movidas, "herramientas/mapa/propuestas/$c.json → " * replace(relpath(d, raiz), '\\' => '/'))
    end
    # quién lo enlazaba (esos enlaces ya no llevan a ninguna parte)
    enlazan = String[]
    for d in readdir(temas(raiz))
        p = joinpath(temas(raiz, d), "index.html")
        isfile(p) && occursin("../$c/", read(p, String)) && push!(enlazan, d)
    end
    return objeto("ok" => true, "movidas" => movidas, "enlazado_desde" => enlazan, "conceptos" => quitar_del_mapa(raiz, c),
                  "imagenes" => quitar_creditos(raiz, c))
end

"Las imágenes del capítulo, fuera del registro de créditos (se fueron con él a _antiguos/). Devuelve cuántas."
function quitar_creditos(raiz, c)
    f = joinpath(raiz, "img", "creditos.json")
    isfile(f) || return 0
    registro = leer_json(f)
    suyas = [k for k in keys(registro) if startswith(k, "Temas/$c/")]
    isempty(suyas) && return 0
    foreach(k -> delete!(registro, k), suyas)
    escribir_texto(f * ".tmp", json_texto(registro; sangria = 1) * "\n")
    reemplazar_fichero(f * ".tmp", f)
    return length(suyas)
end

"""
El capítulo, fuera del mapa de conceptos: su unidad se quita si no tiene conceptos. Si los tiene, se dejan (decidir si se
quitan o pasan a otro capítulo es del autor; la validación del mapa los señala). Devuelve cuántos tiene.
"""
function quitar_del_mapa(raiz, c)
    f = joinpath(raiz, "Mapa", "conceptos.json")
    isfile(f) || return 0
    mapa = leer_json(f)
    u = findfirst(x -> get(x, "pagina", "") == "$c/index.html", get(mapa, "unidades", Any[]))
    u === nothing && return 0
    id = mapa["unidades"][u]["id"]
    n = count(x -> get(x, "unidad", "") == id, get(mapa, "conceptos", Any[]))
    if n == 0
        deleteat!(mapa["unidades"], u)
        escribir_texto(f * ".tmp", json_texto(mapa; sangria = 1) * "\n")
        reemplazar_fichero(f * ".tmp", f)
    end
    return n
end

end # module
