#=
verificar.jl — comprueba las referencias del libro contra fuentes externas, para que ninguna entre sin comprobar (una
referencia propuesta de memoria, por una persona o por un LLM, puede traer el año, un autor o el título mal, o no
existir). (En Julia desde PLAN_SISTEMA_JULIA.md, F4: hace lo mismo que verificar.py; la red, con Downloads, D4.)

    julia --project=Julia/Servidor herramientas/bibliografia/verificar.jl                 # todas
    julia --project=Julia/Servidor herramientas/bibliografia/verificar.jl id1 id2         # solo esas
    julia --project=Julia/Servidor herramientas/bibliografia/verificar.jl --completar     # además, rellena desde Crossref
                                                                  los campos que falten en las entradas con DOI

Para cada referencia, según lo que tenga:
  - DOI   → Crossref (api.crossref.org): título, autores, año, revista o editorial;
  - arXiv → la API de arXiv (campo "arxiv" o una URL arxiv.org/abs/…);
  - ISBN  → OpenLibrary (el libro de ese ISBN);
  - nada de eso → búsqueda por título y primer autor: en Crossref (artículos) o en OpenLibrary (libros y tesis);
  - si no la encuentra ninguna, en Semantic Scholar (que cubre artículos sin DOI, actas y preprints);
y anota SUGERENCIAS (de Semantic Scholar o de la búsqueda en Crossref): el DOI que falta, el arXiv, un PDF abierto; y
además comprueba que sus enlaces (URL, url_abierta) responden.

Escribe Bibliografia/verificacion.json: {id: {fecha, fuente, encontrado, comprobaciones, enlaces, estado}}, con estado
«coincide», «discrepancias», «no encontrada» o «error». Es una AYUDA: lo que decide es la revisión a mano en el panel
(página Referencias), que marca «revisado» en el registro. Clave opcional de Semantic Scholar: CODICE_S2_CLAVE.
=#
isdefined(Main, :Comun) || Base.include(Main, joinpath(@__DIR__, "..", "comun", "Comun.jl"))
isdefined(Main, :ComunBibliografia) || Base.include(Main, joinpath(@__DIR__, "comun.jl"))

module Verificar

using Main.Comun
using Main.ComunBibliografia
using Downloads, JSON, Dates

# Un identificador genérico (sin datos personales): Crossref pide identificarse, no exige un correo
const CABECERAS = ["User-Agent" => "libro-vivo-bibliografia/1.0 (verificador de referencias de un libro de texto)"]
const TIPOS_CROSSREF = Dict("journal-article" => "article-journal", "proceedings-article" => "paper-conference",
                            "book-chapter" => "chapter", "book" => "book", "monograph" => "book", "edited-book" => "book",
                            "reference-book" => "book", "report" => "report", "dissertation" => "thesis", "posted-content" => "article")
const S2 = "https://api.semanticscholar.org/graph/v1/paper/"
const S2_CAMPOS = "title,authors,year,venue,publicationVenue,externalIds,openAccessPdf,url"

struct ErrorHTTP <: Exception
    codigo::Int
end
Base.showerror(io::IO, e::ErrorHTTP) = print(io, "HTTP Error $(e.codigo)")

"Una petición: (código, cuerpo). Un error de red (sin respuesta) se lanza."
function peticion(url; metodo = "GET", cabeceras = CABECERAS)
    salida = IOBuffer()
    r = Downloads.request(url; method = metodo, output = salida, headers = cabeceras, timeout = 30, throw = true)
    return r.status, take!(salida)
end

"GET con reintentos: el JSON (o los bytes), nothing si no existe (404)."
function pedir(url; como_json = true, intentos = 3)
    for k in 0:intentos-1
        try
            codigo, datos = peticion(url)
            codigo == 404 && return nothing
            if codigo >= 400
                k == intentos - 1 && throw(ErrorHTTP(codigo))
            else
                return como_json ? JSON.parse(String(datos)) : datos
            end
        catch e
            e isa ErrorHTTP && rethrow()
            e isa Downloads.RequestError || rethrow()
            k == intentos - 1 && rethrow()
        end
        sleep(2 * (k + 1))
    end
end

nombre_error(e) = e isa Downloads.RequestError ? (occursin(r"(?i)time", sprint(showerror, e)) ? "TimeoutError" : "URLError") : string(nameof(typeof(e)))

"El código HTTP de un enlace (HEAD y, si no lo admite, GET), o el error."
function responde(url)
    for metodo in ("HEAD", "GET")
        try
            codigo, _ = peticion(url; metodo)
            codigo < 400 && return codigo
            metodo == "HEAD" && codigo in (403, 405, 501) && continue
            return codigo
        catch e
            metodo == "GET" && return "error: " * nombre_error(e)
        end
    end
    return "error"
end

# ── Las fuentes ──
"Los títulos de Crossref: sin etiquetas HTML, sin el número romano de algunas revistas antiguas y con espacios normales."
function limpiar_titulo(s)
    s = replace(s === nothing ? "" : s, r"<[^>]+>" => "")
    s = replace(s, r"^\s*[IVXLC]+\.\s+" => "")
    return String(strip(replace(s, r"\s+" => " ")))
end

o_vacio(x) = verdadero(x) ? x : nothing
function de_crossref(doi)
    m = pedir("https://api.crossref.org/works/" * codificar_url(doi))
    m === nothing && return nothing
    m = m["message"]
    # El año que se cita es el de la edición impresa (el volumen); «issued» suele ser el de la publicación en línea
    f = something(o_vacio(get(m, "published-print", nothing)), o_vacio(get(m, "issued", nothing)), o_vacio(get(m, "published-online", nothing)), Objeto())
    fecha = get(f, "date-parts", [[nothing]])
    autores = get(m, "author", [])
    return objeto(
        "fuente" => "crossref",
        "tipo" => get(TIPOS_CROSSREF, get(m, "type", nothing), get(m, "type", nothing)),
        "titulo" => limpiar_titulo(join(something(o_vacio(get(m, "title", nothing)), []), " ")),
        "autores" => [something(o_vacio(get(a, "family", nothing)), o_vacio(get(a, "name", nothing)), "") for a in autores],
        "autores_csl" => [objeto([k => v for (k, v) in ("family" => get(a, "family", nothing), "given" => get(a, "given", nothing),
                                                         "literal" => get(a, "name", nothing)) if verdadero(v)]...) for a in autores],
        "anio" => (verdadero(fecha) && verdadero(fecha[1])) ? fecha[1][1] : nothing,
        "contenedor" => join(something(o_vacio(get(m, "container-title", nothing)), []), " "),
        "editorial" => get(m, "publisher", ""),
        "volumen" => get(m, "volume", ""), "numero" => get(m, "issue", ""), "paginas" => get(m, "page", ""))
end

desescapar_xml(s) = desescapar_html(replace(s, "&apos;" => "'"))
function de_arxiv(ident)
    datos = pedir("https://export.arxiv.org/api/query?id_list=" * codificar_url(ident); como_json = false)
    datos === nothing && return nothing
    xml = String(datos)
    e = match(r"(?s)<entry\b[^>]*>(.*?)</entry>", xml)
    e === nothing && return nothing
    t = match(r"(?s)<title\b[^>]*>(.*?)</title>", e[1])
    t === nothing && return nothing
    autores = [split(desescapar_xml(a[1]))[end] for a in eachmatch(r"(?s)<author\b[^>]*>.*?<name\b[^>]*>(.*?)</name>", e[1])]
    pub = match(r"<published\b[^>]*>(.*?)</published>", e[1])
    return objeto("fuente" => "arxiv", "titulo" => join(split(desescapar_xml(t[1])), " "), "autores" => autores,
                  "anio" => parse(Int, first(pub[1], 4)), "contenedor" => "arXiv", "editorial" => "")
end

function de_isbn(isbn)
    libro = pedir("https://openlibrary.org/isbn/$(replace(isbn, r"[^0-9Xx]" => "")).json")
    libro === nothing && return nothing
    autores = String[]
    for a in first(get(libro, "authors", []), 6)
        p = pedir("https://openlibrary.org$(a["key"]).json")
        p !== nothing && verdadero(get(p, "name", nothing)) && push!(autores, split(p["name"])[end])
    end
    m = match(r"(\d{4})", get(libro, "publish_date", ""))
    titulo = get(libro, "title", "") * (verdadero(get(libro, "subtitle", nothing)) ? ": " * libro["subtitle"] : "")
    return objeto("fuente" => "openlibrary (ISBN)", "titulo" => titulo, "autores" => autores,
                  "anio" => m === nothing ? nothing : parse(Int, m[1]), "contenedor" => "",
                  "editorial" => join(get(libro, "publishers", []), ", "))
end

consulta(pares) = join([codificar_url(k; seguros = "", mas = true) * "=" * codificar_url(v; seguros = "", mas = true) for (k, v) in pares], "&")

function por_titulo(ref)
    q = ["title" => get(ref, "title", ""), "limit" => "5"]
    isempty(apellidos(ref)) || push!(q, "author" => apellidos(ref)[1])
    r = pedir("https://openlibrary.org/search.json?" * consulta(q))
    docs = r === nothing ? [] : get(r, "docs", [])
    isempty(docs) && return nothing
    d = docs[argmax([parecido(get(d, "title", ""), get(ref, "title", "")) for d in docs])]   # (el primero de los máximos)
    return objeto("fuente" => "openlibrary (búsqueda)", "titulo" => get(d, "title", ""),
                  "autores" => [split(n)[end] for n in get(d, "author_name", [])],
                  "anio" => get(d, "first_publish_year", nothing), "contenedor" => "",
                  "editorial" => join(first(get(d, "publisher", []), 3), ", "))
end

anio_crossref(m) = (f = something(o_vacio(get(m, "published-print", nothing)), o_vacio(get(m, "issued", nothing)), Objeto());
                    dp = something(o_vacio(get(f, "date-parts", nothing)), [[nothing]]); dp[1][1])

"Un artículo sin DOI: búsqueda bibliográfica en Crossref (título y primer autor), si el resultado se parece bastante."
function busqueda_crossref(ref)
    q = get(ref, "title", "") * " " * (isempty(apellidos(ref)) ? "" : apellidos(ref)[1])
    r = pedir("https://api.crossref.org/works?rows=5&query.bibliographic=" * codificar_url(q))
    items = r === nothing ? [] : get(get(r, "message", Objeto()), "items", [])
    isempty(items) && return nothing
    # El título parecido no basta: también el primer autor y el año (±1)
    primero = isempty(apellidos(ref)) ? nothing : normalizar(apellidos(ref)[1])
    function vale(m)
        parecido(join(something(o_vacio(get(m, "title", nothing)), []), " "), get(ref, "title", "")) < 0.85 && return false
        autores = first(something(o_vacio(get(m, "author", nothing)), []), 1)
        primero !== nothing && !any(a -> normalizar(get(a, "family", "")) == primero, autores) && return false
        suyo = anio_crossref(m)
        return anio(ref) === nothing || (suyo !== nothing && abs(suyo - anio(ref)) <= 1)
    end
    validos = [m for m in items if vale(m)]
    isempty(validos) && return nothing
    mejor = validos[argmax([parecido(join(something(o_vacio(get(m, "title", nothing)), []), " "), get(ref, "title", "")) for m in validos])]
    f = de_crossref(mejor["DOI"])
    if f !== nothing
        f["fuente"] = "crossref (búsqueda)"
        f["doi_encontrado"] = mejor["DOI"]
    end
    return f
end

function de_s2(datos)
    (datos === nothing || !verdadero(get(datos, "title", nothing))) && return nothing
    ext = something(o_vacio(get(datos, "externalIds", nothing)), Objeto())
    pdf = something(o_vacio(get(something(o_vacio(get(datos, "openAccessPdf", nothing)), Objeto()), "url", nothing)), "")
    sug = objeto([k => v for (k, v) in ("DOI" => get(ext, "DOI", nothing), "arxiv" => get(ext, "ArXiv", nothing),
                                         "pdf_abierto" => pdf, "semantic_scholar" => get(datos, "url", nothing)) if verdadero(v)]...)
    return objeto("fuente" => "semantic scholar", "titulo" => datos["title"],
                  "autores" => [split(a["name"])[end] for a in get(datos, "authors", []) if verdadero(get(a, "name", nothing))],
                  "anio" => get(datos, "year", nothing), "contenedor" => something(o_vacio(get(datos, "venue", nothing)), ""),
                  "editorial" => "", "sugerencias" => sug)
end

"Una petición a Semantic Scholar (con CODICE_S2_CLAVE, si la hay): nothing si no existe o si sigue saturada."
function s2_pedir(ruta)
    sleep(1.2)
    cab = copy(CABECERAS)
    isempty(get(ENV, "CODICE_S2_CLAVE", "")) || push!(cab, "x-api-key" => ENV["CODICE_S2_CLAVE"])
    for k in 0:2
        codigo, datos = peticion(S2 * ruta; cabeceras = cab)
        codigo == 404 && return nothing
        codigo < 400 && return JSON.parse(String(datos))
        codigo != 429 && throw(ErrorHTTP(codigo))
        sleep(5 * (k + 1))                                   # demasiadas peticiones: se espera y se repite
    end
    return nothing
end

function arxiv_de(ref)
    verdadero(get(ref, "arxiv", nothing)) && return ref["arxiv"]
    m = match(r"arxiv\.org/(?:abs|pdf)/([0-9]{4}\.[0-9]{4,5})", get(ref, "URL", "") * " " * get(ref, "url_abierta", ""))
    return m === nothing ? nothing : String(m[1])
end

function s2_por_id(ref)
    ident = verdadero(get(ref, "DOI", nothing)) ? "DOI:" * ref["DOI"] : arxiv_de(ref) !== nothing ? "ARXIV:" * arxiv_de(ref) : nothing
    ident === nothing && return nothing
    return de_s2(s2_pedir(codificar_url(ident; seguros = ":/") * "?fields=" * S2_CAMPOS))
end

function s2_busqueda(ref)
    r = s2_pedir("search/match?fields=" * S2_CAMPOS * "&query=" * codificar_url(get(ref, "title", "")))
    datos = something(o_vacio(get(something(r, Objeto()), "data", nothing)), [])
    if isempty(datos)
        q = get(ref, "title", "") * " " * (isempty(apellidos(ref)) ? "" : apellidos(ref)[1])
        r = s2_pedir("search?limit=5&fields=" * S2_CAMPOS * "&query=" * codificar_url(q))
        datos = something(o_vacio(get(something(r, Objeto()), "data", nothing)), [])
    end
    isempty(datos) && return nothing
    primero = isempty(apellidos(ref)) ? nothing : normalizar(apellidos(ref)[1])
    function vale(d)
        parecido(get(d, "title", ""), get(ref, "title", "")) < 0.85 && return false
        nombres = [normalizar(a["name"]) for a in something(o_vacio(get(d, "authors", nothing)), []) if verdadero(get(a, "name", nothing))]
        if primero !== nothing && !isempty(nombres) && !(occursin(primero, nombres[1]) || split(primero)[end] in split(nombres[1]))
            return false
        end
        return anio(ref) === nothing || get(d, "year", nothing) === nothing || abs(d["year"] - anio(ref)) <= 1
    end
    validos = [d for d in datos if vale(d)]
    isempty(validos) && return nothing
    return de_s2(validos[argmax([parecido(get(d, "title", ""), get(ref, "title", "")) for d in validos])])
end

# ── La comparación ──
function comparar(ref, f)
    c = Objeto()
    if verdadero(get(ref, "title", nothing))
        p = parecido(ref["title"], get(f, "titulo", nothing))
        c["titulo"] = p >= 0.9 ? "coincide" : p >= 0.7 ? "parecido" : "difiere"
    end
    a = anio(ref)
    if verdadero(a) && verdadero(get(f, "anio", nothing))
        # (un preprint de arXiv suele ser del año anterior a su publicación en un congreso o una revista)
        c["anio"] = a == f["anio"] ? "coincide" : (get(f, "fuente", nothing) == "arxiv" && 0 < a - f["anio"] <= 4) ? "parecido" : "difiere"
    end
    if !isempty(apellidos(ref)) && verdadero(get(f, "autores", nothing))
        nuestros = [normalizar(x) for x in apellidos(ref) if normalizar(x) != "et al"]   # («et al.» explícito)
        suyos = [normalizar(x) for x in f["autores"]]
        c["autores"] = (nuestros[1] in first(suyos, 1) && all(x -> x in suyos, nuestros)) ? "coincide" :
                       nuestros[1] in suyos ? "parecido" : "difiere"
    end
    return c
end

es_mayusculas(s) = any(isletter, s) && all(c -> !isletter(c) || !islowercase(c), s) && any(isuppercase, s)
"Como str.title() de Python: mayúscula tras lo que no es letra; el resto, minúsculas."
function titulo_python(s)
    io, antes = IOBuffer(), false
    for c in s
        print(io, isletter(c) ? (antes ? lowercase(c) : uppercase(c)) : c)
        antes = isletter(c)
    end
    return String(take!(io))
end

"Rellena (sin pisar nada) los campos que faltan con lo que da Crossref. Devuelve los campos añadidos."
function completar(ref, f)
    nuevos = objeto("title" => get(f, "titulo", nothing), "author" => get(f, "autores_csl", nothing),
                    "container-title" => get(f, "contenedor", nothing), "publisher" => get(f, "editorial", nothing),
                    "volume" => get(f, "volumen", nothing), "issue" => get(f, "numero", nothing), "page" => get(f, "paginas", nothing),
                    "issued" => verdadero(get(f, "anio", nothing)) ? objeto("date-parts" => [[f["anio"]]]) : nothing)
    get(ref, "type", nothing) in ("article-journal", "paper-conference", "chapter") && delete!(nuevos, "publisher")
    if get(ref, "type", nothing) in ("book", "thesis", "report")      # (en un libro, Crossref llama así a la colección)
        v = nuevos["container-title"]; delete!(nuevos, "container-title"); nuevos["collection-title"] = v
    end
    # (Crossref trae a veces los apellidos en mayúsculas, «TURING»: se escriben como nombre propio)
    for p in something(o_vacio(get(nuevos, "author", nothing)), []), campo in ("family", "given")
        v = get(p, campo, "")
        es_mayusculas(v) && length(v) > 2 && (p[campo] = titulo_python(v))
    end
    puestos = String[]
    for (k, v) in nuevos
        if verdadero(v) && !verdadero(get(ref, k, nothing))
            ref[k] = v
            push!(puestos, k)
        end
    end
    return puestos
end

ahora() = Dates.format(now(), "yyyy-mm-dd HH:MM")

function verificar(ref)
    f, fuente = nothing, nothing
    if verdadero(get(ref, "DOI", nothing))
        f = de_crossref(ref["DOI"]); fuente = "DOI"
    elseif arxiv_de(ref) !== nothing
        f = de_arxiv(arxiv_de(ref)); fuente = "arXiv"
    elseif verdadero(get(ref, "ISBN", nothing))
        f = de_isbn(ref["ISBN"]); fuente = "ISBN"
        f === nothing && (f = por_titulo(ref))
    elseif verdadero(get(ref, "title", nothing)) && get(ref, "type", nothing) in ("article-journal", "paper-conference", "chapter", "article")
        f = busqueda_crossref(ref); fuente = "título (Crossref)"
    elseif verdadero(get(ref, "title", nothing))
        f = por_titulo(ref); fuente = "título"
    end
    if f === nothing && verdadero(get(ref, "title", nothing))        # el respaldo: Semantic Scholar
        try
            f = s2_busqueda(ref); fuente = something(fuente, "título") * " → Semantic Scholar"
        catch
            f = nothing
        end
    end
    r = objeto("fecha" => ahora(), "por" => fuente)
    # Sugerencias de Semantic Scholar (un DOI que falta, un PDF abierto) para las encontradas en otra fuente
    sug = something(o_vacio(get(something(f, Objeto()), "sugerencias", nothing)), Objeto())
    if f !== nothing && !verdadero(sug) && (verdadero(get(ref, "DOI", nothing)) || arxiv_de(ref) !== nothing) && !verdadero(get(ref, "url_abierta", nothing))
        try
            s = s2_por_id(ref)
            sug = something(o_vacio(get(something(s, Objeto()), "sugerencias", nothing)), Objeto())
        catch
        end
    end
    sug = objeto([k => v for (k, v) in sug if !(k == "DOI" && verdadero(get(ref, "DOI", nothing))) && !(k == "arxiv" && arxiv_de(ref) !== nothing)]...)
    f !== nothing && verdadero(get(f, "doi_encontrado", nothing)) && !verdadero(get(ref, "DOI", nothing)) && (sug["DOI"] = f["doi_encontrado"])
    verdadero(sug) && (r["sugerencias"] = sug)
    enlaces = Objeto()
    for campo in ("URL", "url_abierta")
        verdadero(get(ref, campo, nothing)) && !haskey(enlaces, ref[campo]) && (enlaces[ref[campo]] = responde(ref[campo]))
    end
    r["enlaces"] = enlaces
    if f === nothing
        r["estado"] = "no encontrada"
        return r, nothing
    end
    r["encontrado"] = objeto([k => v for (k, v) in f if !(k in ("autores_csl", "sugerencias", "doi_encontrado"))]...)
    r["comprobaciones"] = comparar(ref, f)
    malos = [k for (k, v) in r["comprobaciones"] if v != "coincide"]
    rotos = [u for (u, c) in enlaces if !(c isa Integer && c < 400)]
    r["estado"] = !isempty(malos) || !isempty(rotos) ? "discrepancias" : "coincide"
    return r, f
end

function verificar_todas(raiz, args; io = stdout)
    completar_campos = "--completar" in args
    pedidos = [a for a in args if !startswith(a, "--")]
    registro = leer_registro(raiz)
    ver = leer_verificacion(raiz)
    cambiado = false
    for ref in registro["referencias"]
        !isempty(pedidos) && !(ref["id"] in pedidos) && continue
        r = try
            r, f = verificar(ref)
            if completar_campos && f !== nothing && get(f, "fuente", nothing) == "crossref"
                puestos = completar(ref, f)
                if !isempty(puestos)
                    cambiado = true
                    r["completado"] = puestos
                    r["comprobaciones"] = comparar(ref, f)          # (de nuevo, ya con los campos rellenos)
                    r["estado"] = all(v -> v == "coincide", values(r["comprobaciones"])) &&
                                  all(c -> c isa Integer && c < 400, values(r["enlaces"])) ? "coincide" : "discrepancias"
                end
            end
            r
        catch e
            objeto("fecha" => ahora(), "estado" => "error", "detalle" => first(sprint(showerror, e), 200))
        end
        ver[ref["id"]] = r
        extra = verdadero(get(r, "completado", nothing)) ? " · " * ta("completado: {campos}"; campos = join(r["completado"], ", ")) : ""
        comp = verdadero(get(r, "comprobaciones", nothing)) ?
               " · " * join(["$k $v" for (k, v) in r["comprobaciones"] if v != "coincide"], ", ") : ""
        println(io, "  ", rpad(ref["id"], 22), " ", rpad(r["estado"], 14), " ", something(get(r, "por", nothing), ""), comp, extra)
        flush(io)
        sleep(0.5)                                                 # (sin agobiar a los servicios)
    end
    cambiado && escribir_json_bib(registro_bib(raiz), registro; io)
    escribir_json_bib(verificacion_bib(raiz), ver; io)
    estados = [get(v, "estado", nothing) for v in values(ver)]
    println(io, "\n", join(["$e: $(count(==(e), estados))" for e in sort(unique(estados))], " · "))
    cambiado && println(io, ta("Registro completado desde Crossref: ejecuta actualizar_bibliografia para regenerar referencias.js"))
end

main(args) = (verificar_todas(RAIZ_SISTEMA, args); 0)

end # module Verificar

abspath(PROGRAM_FILE) == (@__FILE__) && exit(Verificar.main(ARGS))
