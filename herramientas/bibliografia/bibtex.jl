#=
bibtex.jl — convierte BibTeX (el que dan Google Scholar, DBLP, ACM, arXiv, las editoriales...) en entradas CSL-JSON del
registro (Bibliografia/referencias.json). Sin paquetes: un analizador sencillo que cubre lo habitual. (En Julia desde
PLAN_SISTEMA_JULIA.md, F3: hace lo mismo que bibtex.py.)

    Bibtex.bibtex_a_csl(texto) -> [entrada CSL-JSON, ...]      (cada una con "id" propuesto: apellido + año)

También se puede probar desde la terminal:
    julia --project=Julia/Servidor herramientas/bibliografia/bibtex.jl fichero.bib
=#
isdefined(Main, :Comun) || Base.include(Main, joinpath(@__DIR__, "..", "comun", "Comun.jl"))

module Bibtex

using Main.Comun
using Main.Comun.Idioma: t
using Unicode

export bibtex_a_csl

const TIPOS = Dict("article" => "article-journal", "inproceedings" => "paper-conference", "conference" => "paper-conference",
                   "proceedings" => "book", "incollection" => "chapter", "inbook" => "chapter", "book" => "book", "booklet" => "book",
                   "phdthesis" => "thesis", "mastersthesis" => "thesis", "techreport" => "report", "manual" => "report",
                   "unpublished" => "manuscript", "misc" => "article", "online" => "webpage", "electronic" => "webpage",
                   "software" => "software")
# (el género de las tesis: va a las referencias del códice y lo ve el lector, así que en el idioma del códice)
genero(tipo) = tipo == "phdthesis" ? t("Tesis doctoral") : tipo == "mastersthesis" ? t("Trabajo de fin de máster") : nothing
# Los acentos de LaTeX más habituales: \'e, \"o, \~n, \`a, \^o, \c{c}, \v{c}, {\i}, \ss, \o, \aa...
const ACENTOS = Dict("'" => "\u0301", "`" => "\u0300", "^" => "\u0302", "\"" => "\u0308", "~" => "\u0303", "=" => "\u0304",
                     "." => "\u0307", "u" => "\u0306", "v" => "\u030c", "H" => "\u030b", "c" => "\u0327", "k" => "\u0328", "r" => "\u030a")
const LETRAS = Dict("ss" => "ß", "o" => "ø", "O" => "Ø", "aa" => "å", "AA" => "Å", "ae" => "æ", "AE" => "Æ", "oe" => "œ",
                    "OE" => "Œ", "l" => "ł", "L" => "Ł", "i" => "ı", "j" => "ȷ")

struct ErrorBibtex <: Exception
    mensaje::String
end
Base.showerror(io::IO, e::ErrorBibtex) = print(io, e.mensaje)

function latex_a_texto(s)
    s = sustituir_con(m -> Unicode.normalize(m[2] * ACENTOS[m[1]], :NFC), r"\\(['`^\"~=.])\s*\{?\\?([A-Za-z])\}?", s)
    s = sustituir_con(m -> Unicode.normalize(m[2] * ACENTOS[m[1]], :NFC), r"\\([uvHckr])\s*\{\\?([A-Za-z])\}", s)
    s = sustituir_con(m -> LETRAS[m[1]], r"\\(ss|aa|AA|ae|AE|oe|OE|o|O|l|L|i|j)\b\s?", s)
    s = replace(s, "\\&" => "&", "\\%" => "%", "\\_" => "_")
    s = replace(replace(s, "~" => " "), "--" => "–")
    s = replace(s, r"\\(textit|textbf|emph|textrm|textsc|mathrm)\{([^{}]*)\}" => s"\2")
    s = replace(s, "{" => "", "}" => "")
    return String(strip(replace(s, r"\s+" => " ")))
end

# El texto como caracteres (los índices, desde 0, como en Python)
resto(t, i) = String(t[i+1:end])
"El valor de un campo desde la posición i: {…} (con llaves anidadas), \"…\" o una palabra; con # concatena."
function leer_valor(t, i)
    partes = String[]
    while true
        while i < length(t) && isspace(t[i+1]); i += 1; end
        i < length(t) || throw(ErrorBibtex(ta("BibTeX incompleto")))
        if t[i+1] == '{'
            nivel, j = 0, i
            while true
                j < length(t) || throw(ErrorBibtex(ta("BibTeX incompleto: falta cerrar una llave")))
                nivel += t[j+1] == '{' ? 1 : t[j+1] == '}' ? -1 : 0
                nivel == 0 && break
                j += 1
            end
            push!(partes, String(t[i+2:j])); i = j + 1
        elseif t[i+1] == '"'
            j = i + 1
            while j < length(t) && (t[j+1] != '"' || t[j] == '\\'); j += 1; end
            j < length(t) || throw(ErrorBibtex(ta("BibTeX incompleto: faltan unas comillas")))
            push!(partes, String(t[i+2:j])); i = j + 1
        else
            m = match(r"^[^,}\s#]+", resto(t, i))
            m === nothing && throw(ErrorBibtex(ta("BibTeX: valor no válido")))
            push!(partes, m.match); i += length(m.match)
        end
        while i < length(t) && isspace(t[i+1]); i += 1; end
        if i < length(t) && t[i+1] == '#'
            i += 1
            continue
        end
        return join(partes), i
    end
end

"[(tipo, clave, {campo: valor})] de un texto BibTeX (se ignoran @comment, @preamble y @string)."
function entradas(texto)
    t = collect(texto)
    res = Any[]
    for m in eachmatch(r"@(\w+)\s*\{", texto)
        tipo = lowercase(m[1])
        tipo in ("comment", "preamble", "string") && continue
        i = length(texto[1:prevind(texto, m.offset)]) + length(m.match)          # (posición, en caracteres, tras la llave)
        j = findnext(==(','), t, i + 1)
        j === nothing && throw(ErrorBibtex(ta("BibTeX: falta la coma tras la clave")))
        j -= 1
        clave, i = String(strip(String(t[i+1:j]))), j + 1
        campos = Objeto()
        while true
            mm = match(r"^\s*([A-Za-z][\w-]*)\s*=\s*", resto(t, i))
            mm === nothing && break
            nombre = lowercase(mm[1])
            valor, i = leer_valor(t, i + length(mm.match))
            campos[nombre] = valor
            mm2 = match(r"^\s*,?", resto(t, i))
            i += length(mm2.match)
        end
        push!(res, (tipo, clave, campos))
    end
    return res
end

"«Apellido, Nombre and Nombre Apellido and {Nombre de grupo}» → [{family, given} | {literal}]."
function personas(s)
    lista = Any[]
    for p in split(strip(s), r"\s+and\s+")
        p = strip(p)
        (isempty(p) || lowercase(p) == "others") && continue
        if startswith(p, "{") && endswith(p, "}")
            push!(lista, objeto("literal" => latex_a_texto(p)))
            continue
        end
        if occursin(',', p)
            fam, giv = split(p, ','; limit = 2)
        else
            trozos = split(latex_a_texto(p))
            # partículas en minúscula (van der, de la...) forman parte del apellido
            k = length(trozos) - 1
            while k > 0 && !isempty(trozos[k]) && islowercase(first(trozos[k]))
                k -= 1
            end
            fam, giv = join(trozos[k+1:end], " "), join(trozos[1:k], " ")
        end
        push!(lista, objeto([k => v for (k, v) in ("family" => latex_a_texto(fam), "given" => latex_a_texto(giv)) if !isempty(v)]...))
    end
    return lista
end

function id_propuesto(csl)
    ps = verdadero(get(csl, "author", nothing)) ? csl["author"] : verdadero(get(csl, "editor", nothing)) ? csl["editor"] : [Objeto()]
    p = ps[1]
    apellido = verdadero(get(p, "family", nothing)) ? p["family"] : verdadero(get(p, "literal", nothing)) ? p["literal"] : "ref"
    base = lowercase(String(filter(isascii, Unicode.normalize(String(split(apellido)[end]), :NFKD))))
    base = replace(base, r"[^a-z0-9]" => "")
    isempty(base) && (base = "ref")
    emitido = verdadero(get(csl, "issued", nothing)) ? csl["issued"] : Objeto()
    a = get(emitido, "date-parts", [[""]])[1][1]
    return "$base$a"
end

function a_csl(tipo, clave, c)
    csl = objeto("type" => get(TIPOS, tipo, "article"))
    genero(tipo) === nothing || (csl["genre"] = genero(tipo))
    haskey(c, "author") && (csl["author"] = personas(c["author"]))
    haskey(c, "editor") && (csl["editor"] = personas(c["editor"]))
    haskey(c, "title") && (csl["title"] = latex_a_texto(c["title"]))
    primero(ks...) = (i = findfirst(k -> verdadero(get(c, k, nothing)), ks); i === nothing ? nothing : c[ks[i]])
    cont = primero("journal", "journaltitle", "booktitle")
    cont === nothing || (csl["container-title"] = latex_a_texto(cont))
    edit = primero("publisher", "school", "institution", "organization")
    edit === nothing || (csl["publisher"] = latex_a_texto(edit))
    haskey(c, "series") && (csl["collection-title"] = latex_a_texto(c["series"]))
    m = match(r"\d{4}", something(primero("year", "date"), ""))
    m === nothing || (csl["issued"] = objeto("date-parts" => [[parse(Int, m.match)]]))
    for (b, k) in (("volume", "volume"), ("number", "issue"), ("edition", "edition"), ("isbn", "ISBN"))
        haskey(c, b) && (csl[k] = latex_a_texto(c[b]))
    end
    haskey(c, "pages") && (csl["page"] = replace(latex_a_texto(c["pages"]), r"\s*[-–]+\s*" => "-"))
    haskey(c, "doi") && (csl["DOI"] = replace(strip(c["doi"]), r"^https?://(dx\.)?doi\.org/" => ""))
    haskey(c, "url") && (csl["URL"] = String(strip(c["url"])))
    eprint = get(c, "eprint", "")
    archivo = lowercase(something(primero("archiveprefix", "eprinttype"), ""))
    if !isempty(eprint) && (archivo == "arxiv" || occursin(r"^\d{4}\.\d{4,5}", eprint))
        csl["arxiv"] = String(strip(eprint))
        haskey(csl, "URL") || (csl["URL"] = "https://arxiv.org/abs/" * strip(eprint))
    end
    csl["type"] == "article" && haskey(csl, "arxiv") && !haskey(csl, "container-title") && (csl["container-title"] = "arXiv")
    if haskey(csl, "edition")                    # «Second», «2nd» → «2»
        n = get(Dict("first" => "1", "second" => "2", "third" => "3", "fourth" => "4", "fifth" => "5"), lowercase(csl["edition"]), nothing)
        cifras = replace(csl["edition"], r"\D" => "")
        csl["edition"] = n !== nothing ? n : !isempty(cifras) ? cifras : csl["edition"]
    end
    csl["id"] = id_propuesto(csl)
    return csl
end

bibtex_a_csl(texto) = [a_csl(e...) for e in entradas(texto)]

main(args) = (println(json_texto(bibtex_a_csl(read(args[1], String)); sangria = 1)); 0)

end # module Bibtex

abspath(PROGRAM_FILE) == (@__FILE__) && exit(Bibtex.main(ARGS))
