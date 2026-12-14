#=
comun.jl — lo que comparten las herramientas de la bibliografía (herramientas/bibliografia/): leer y escribir
Bibliografia/referencias.json y verificacion.json, y comparar textos. (En Julia desde PLAN_SISTEMA_JULIA.md, F3: hace lo
mismo que comun.py, incluido el parecido de dos títulos con el algoritmo de difflib.SequenceMatcher de Python, D5.)

El registro es CSL-JSON (el formato de Zotero, Pandoc y Quarto) dentro de {"descripcion", "referencias": [...]}, con
campos propios: acceso, url_abierta, nota, revisado, nota_revision.
=#
isdefined(Main, :Comun) || Base.include(Main, joinpath(@__DIR__, "..", "comun", "Comun.jl"))

module ComunBibliografia

using Main.Comun
using Main.Comun.Idioma: t
using Unicode

export TIPOS, EDITABLES, registro_bib, verificacion_bib, leer_registro, leer_verificacion, bonito, escribir_json_bib,
       anio, apellidos, normalizar, parecido, autor_corto, ratio_secuencias

const TIPOS = Set(["book", "chapter", "article-journal", "paper-conference", "thesis", "report", "webpage", "software",
                   "article", "manuscript", "dataset", "speech", "motion_picture"])
# Campos que se pueden editar desde el panel (los propios y los de CSL más habituales)
const EDITABLES = Set(["type", "author", "editor", "title", "container-title", "publisher", "issued", "edition", "volume",
                       "issue", "page", "DOI", "ISBN", "URL", "genre", "collection-title", "acceso", "url_abierta", "nota",
                       "revisado", "nota_revision", "arxiv", "notas_por_capitulo"])

registro_bib(raiz) = joinpath(raiz, "Bibliografia", "referencias.json")
verificacion_bib(raiz) = joinpath(raiz, "Bibliografia", "verificacion.json")
leer_registro(raiz) = leer_json(registro_bib(raiz))
leer_verificacion(raiz) = isfile(verificacion_bib(raiz)) ? leer_json(verificacion_bib(raiz)) : Objeto()

"""
    bonito(x, nivel = 0, ancho = 110) -> String

JSON legible y compacto: lo que cabe en una línea (un autor, una fecha, una lista corta) va en una línea; lo demás, con
sangría de 1. Así una referencia ocupa pocas líneas y los cambios se ven limpios en git.
"""
function bonito(x, nivel = 0, ancho = 110)
    linea = json_texto(x)
    (!(x isa AbstractDict || x isa AbstractVector) || length(linea) + nivel <= ancho || isempty(x)) && return linea
    sangria = " "^(nivel + 1)
    partes = x isa AbstractDict ? [sangria * json_texto(string(k)) * ": " * bonito(v, nivel + 1, ancho) for (k, v) in x] :
                                  [sangria * bonito(v, nivel + 1, ancho) for v in x]
    return (x isa AbstractDict ? "{\n" : "[\n") * join(partes, ",\n") * "\n" * " "^nivel * (x isa AbstractDict ? "}" : "]")
end

"""
    escribir_json_bib(ruta, datos; io = stdout)

JSON (formato de `bonito`), sin escapar los acentos, LF y salto final; a un temporal y después se renombra. Si otro
programa tiene el fichero abierto (Nextcloud, un editor), se reintenta con esperas crecientes (unos 4 minutos).
"""
function escribir_json_bib(ruta, datos; io = stdout)
    tmp = ruta * ".tmp"
    escribir_texto(tmp, bonito(datos) * "\n")
    reemplazar_fichero(tmp, ruta; espera_max = 240, io)
end

function anio(ref)
    try
        v = ref["issued"]["date-parts"][1][1]
        return v isa Integer ? Int(v) : v isa AbstractFloat ? trunc(Int, v) : parse(Int, strip(string(v)))
    catch
        return nothing
    end
end

function apellidos(ref)
    personas = verdadero(get(ref, "author", nothing)) ? ref["author"] : get(ref, "editor", [])
    personas === nothing && (personas = [])
    return [verdadero(get(a, "family", nothing)) ? a["family"] : verdadero(get(a, "literal", nothing)) ? a["literal"] : "" for a in personas]
end

"Como normalizar de comun.py: sin acentos ni signos, en minúsculas, sin etiquetas ni paréntesis."
function normalizar(s)
    s = (s === nothing || s === false) ? "" : texto_python(s)
    s = lowercase(String(filter(isascii, Unicode.normalize(s, :NFKD))))
    s = replace(s, r"<[^>]+>" => " ")                       # (Crossref a veces trae etiquetas en los títulos)
    s = replace(s, r"\([^)]*\)" => " ")                     # (los catálogos añaden la colección entre paréntesis)
    return String(strip(replace(s, r"[^a-z0-9]+" => " ")))
end

# ── difflib.SequenceMatcher(None, a, b).ratio(), el mismo algoritmo (con la regla de los elementos «populares») ──
function ratio_secuencias(a::AbstractString, b::AbstractString)
    A, B = collect(a), collect(b)
    la, lb = length(A), length(B)
    la + lb == 0 && return 1.0
    b2j = Dict{Char, Vector{Int}}()                         # (posiciones desde 0, como en Python)
    for (i, c) in enumerate(B)
        push!(get!(b2j, c, Int[]), i - 1)
    end
    if lb >= 200                                            # autojunk: los muy frecuentes no sirven de ancla
        ntest = lb ÷ 100 + 1
        for (c, idx) in collect(b2j)
            length(idx) > ntest && delete!(b2j, c)
        end
    end
    function mas_largo(alo, ahi, blo, bhi)
        besti, bestj, bestsize = alo, blo, 0
        j2len = Dict{Int, Int}()
        for i in alo:ahi-1
            nuevo = Dict{Int, Int}()
            for j in get(b2j, A[i+1], Int[])
                j < blo && continue
                j >= bhi && break
                k = nuevo[j] = get(j2len, j - 1, 0) + 1
                k > bestsize && ((besti, bestj, bestsize) = (i - k + 1, j - k + 1, k))
            end
            j2len = nuevo
        end
        # (sin basura —isjunk es None—, se extiende con lo que coincide a los dos lados)
        while besti > alo && bestj > blo && A[besti] == B[bestj]
            besti -= 1; bestj -= 1; bestsize += 1
        end
        while besti + bestsize < ahi && bestj + bestsize < bhi && A[besti+bestsize+1] == B[bestj+bestsize+1]
            bestsize += 1
        end
        return besti, bestj, bestsize
    end
    cola, total = [(0, la, 0, lb)], 0
    while !isempty(cola)
        alo, ahi, blo, bhi = pop!(cola)
        i, j, k = mas_largo(alo, ahi, blo, bhi)
        if k > 0
            total += k
            alo < i && blo < j && push!(cola, (alo, i, blo, j))
            i + k < ahi && j + k < bhi && push!(cola, (i + k, ahi, j + k, bhi))
        end
    end
    return 2.0 * total / (la + lb)
end

"1 si coinciden, o si uno contiene al otro (subtítulos); si no, la proporción de SequenceMatcher."
function parecido(a, b)
    a, b = normalizar(a), normalizar(b)
    (isempty(a) || isempty(b)) && return 0.0
    corto, largo = length(b) < length(a) ? (b, a) : (a, b)          # (sorted por longitud, estable)
    # (que uno contenga al otro solo cuenta si el corto es casi todo el largo: el título sin el subtítulo)
    (a == b || (length(corto) > 12 && occursin(corto, largo) && length(corto) >= 0.6 * length(largo))) && return 1.0
    return ratio_secuencias(a, b)
end

"Como en las citas autor-año: «Sutton», «Sutton y Barto», «Russell et al.» (en el idioma del códice, que carga quien la usa: Idioma.cargar!)."
function autor_corto(ref)
    ap = apellidos(ref)
    isempty(ap) && return verdadero(get(ref, "publisher", nothing)) ? ref["publisher"] : get(ref, "title", "¿?")
    length(ap) == 1 && return ap[1]
    length(ap) == 2 && return t("{a} y {b}"; a = ap[1], b = ap[2])
    return ap[1] * " et al."
end

end # module ComunBibliografia
