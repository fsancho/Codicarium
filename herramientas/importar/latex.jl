#=
latex.jl — DE LaTeX A UN CÓDICE (herramienta de autor; panel: «LaTeX…» en «Escribir» y «＋ Importar de LaTeX…» en
«Contenido»). Convierte material hecho en LaTeX al markdeep ampliado de los códices: no tiene que quedar perfecto, sino
pasar lo gordo para retocarlo después en el editor. Lo que no sabe convertir lo deja tal cual y lo dice en un INFORME.

    julia --project=Julia/Servidor herramientas/importar/latex.jl documento.tex            (convierte: a la salida)
    julia --project=Julia/Servidor herramientas/importar/latex.jl documento.tex --importar <códice>  (capítulos nuevos)
    julia --project=Julia/Servidor herramientas/importar/latex.jl --tikz <códice> <capítulo> [bibliotecas] [preámbulo.tex]
        (vuelve a intentar los dibujos TikZ que quedaron sin convertir en un capítulo, tras corregir su img/tikz-N.tex)

Qué convierte:
  · \chapter (un capítulo cada uno, al importar), \section → ##, \subsection → ###, \subsubsection → ####;
  · los entornos de enunciados (theorem, lemma, proposition, corollary, definition, example, exercise, remark…, y los
    de \newtheorem, por su título) → bloques !!!teorema:#etiqueta, !!!lema, !!!def…; proof → !!!demo;
  · algorithm → !!!alg:# con su \caption por título; su pseudocódigo de algorithm2e (\KwIn, \ForEach, \If, \Repeat…),
    como texto con sangrías y en español («**para cada** … **hacer**»); algorithmic → bloque de código;
  · fórmulas ($…$, \[…\], equation, align, gather…): para MathJax; las que tienen \label se numeran (\tag) y \eqref
    las cita por su número;
  · \label/\ref/\eqref → etiquetas de los códices ([[##etiqueta]]) y enlaces a secciones;
  · itemize, enumerate y description → listas (anidadas); quote → cita; abstract → nota;
  · figure con \includegraphics, \caption y \label → ![Figura [etiqueta]: leyenda](img/…) (la imagen se copia al
    capítulo y se registra en sus créditos, pendiente de revisar); tikzpicture → SVG (tikz.mjs, con TikZJax en Chrome),
    con su fuente al lado; si no se puede, su código en un aviso; las subfiguras (subfigure, \subfloat, una minipage
    con su \caption o con una leyenda escrita a mano): sus imágenes, a la escala de su ancho, una al lado de otra, y
    sus leyendas, «(a) …; (b) …», delante de la de la figura; sus etiquetas citan la figura; el texto que una figura
    lleva además de sus imágenes (fórmulas en una minipage), delante de ellas;
  · table/tabular (booktabs, \hline, \multicolumn, \makecell, \parbox; la cabecera, las filas antes de la primera
    raya, y la alineación de cada columna) → tablas con su leyenda; verbatim, lstlisting y minted → bloques de código;
  · \footnote → nota al margen, y las de tufte-book (\marginnote, \sidenote, con sus [opcionales]) y \marginpar; una
    nota que lleva un recuadro deja el recuadro en el texto; marginfigure (tufte) → figura; fullwidth → su texto;
  · las imágenes sueltas (\includegraphics fuera de una figura, en \centerline{…} o \center{…}), sin extensión en el
    .tex: se busca la suya; width en cm, mm, in o pt → px; cada capítulo copia solo las suyas;
  · \cite, \citep, \citet → citas [@clave] y {@clave}; el .bib, al registro de referencias (pendiente de verificar);
  · las MACROS O ENTORNOS DE RECUADRO de cada libro → bloques: `--bloque act=actividad` o, en libro.toml,
    `[importar] bloques = { act = "actividad" }` (\act{…} → !!!actividad:#, «Actividad 3»; «note: Título», sin número);
  · \index → fuera del texto, y sus términos, por capítulo, a Mapa/terminos_importados.json (semilla del mapa de
    conceptos; no se publica);
  · \chapter* → capítulo sin número en el índice (como lo de antes del primer \chapter);
  · \part → una parte del índice con los capítulos que la siguen; tras \appendix, los capítulos son apéndices (A, B…);
  · \textbf, \emph, \texttt, \href, \url…, los acentos y las comillas de LaTeX, y las macros simples de \newcommand;
  · los .tex que no están en UTF-8 se leen como latin1 (o latin9, si lo declara su inputenc).

Desde el panel: ImportarLatex.fragmento(raiz, carpeta, tex) (para el editor: un trozo, al cursor) e
ImportarLatex.importar(raiz, fichero; dividir, parte) (un .tex o un .zip con el proyecto: capítulos nuevos).
=#
isdefined(Main, :Comun) || Base.include(Main, joinpath(@__DIR__, "..", "comun", "Comun.jl"))
isdefined(Main, :ComunBibliografia) || Base.include(Main, joinpath(@__DIR__, "..", "bibliografia", "comun.jl"))
isdefined(Main, :Capitulos) || Base.include(Main, joinpath(@__DIR__, "..", "indice", "capitulos.jl"))

module ImportarLatex

using Main.Comun
import Main.Capitulos
import Main.Indice                            # (lo carga capitulos.jl)
using JSON, Unicode

# ══ Utilidades de lectura: grupos {…} y […] ═══════════════════════════════════════════════════════════════════════════
"El grupo que empieza en `i` (que es `{`): (contenido, índice tras el `}`), con llaves anidadas y escapadas."
function grupo(c::Vector{Char}, i, abre = '{', cierra = '}')
    (i <= length(c) && c[i] == abre) || return nothing
    nivel, j = 0, i
    while j <= length(c)
        if c[j] == '\\' && j < length(c)
            j += 2; continue
        elseif c[j] == abre
            nivel += 1
        elseif c[j] == cierra
            nivel -= 1
            nivel == 0 && return (String(c[i+1:j-1]), j + 1)
        end
        j += 1
    end
    return nothing
end
saltar_espacios(c, i) = (while i <= length(c) && c[i] in (' ', '\t', '\n'); i += 1; end; i)

"""
Los argumentos de un comando desde `i`: [opcional] y n {obligatorios}: (opcional o nothing, [args], índice tras ellos).
Con `varios`, se saltan todos los [opcionales] seguidos (tufte: `\\footnote[][-1cm]{…}`, `\\sidenote[][2cm]{…}`) y
`opcional` es el último que no está vacío.
"""
function argumentos(c::Vector{Char}, i, n; opcional = true, varios = false)
    op = nothing
    j = i
    while opcional
        k = saltar_espacios(c, j)
        (k <= length(c) && c[k] == '[') || break
        g = grupo(c, k, '[', ']')
        g === nothing && break
        isempty(strip(g[1])) && op !== nothing || (op = g[1])
        j = g[2]
        varios || break
    end
    args = String[]
    for _ in 1:n
        k = saltar_espacios(c, j)
        g = grupo(c, k)
        g === nothing && return (op, args, j)
        push!(args, g[1]); j = g[2]
    end
    return (op, args, j)
end

"""
Cambia cada `\\nombre` (con su [opcional] y sus n {argumentos}) por lo que devuelva `f(opcional, args)`; `nothing`
lo deja tal cual.
"""
function cambiar_comando(s::AbstractString, nombre, n, f; opcional = true, varios = false)
    c = collect(s)
    pat = collect("\\" * nombre)
    out = IOBuffer(); i = 1
    while i <= length(c)
        if c[i] == '\\' && i + length(pat) - 1 <= length(c) && c[i:i+length(pat)-1] == pat &&
           (i + length(pat) > length(c) || !isletter(c[i+length(pat)]))
            op, args, j = argumentos(c, i + length(pat), n; opcional, varios)
            if length(args) == n
                r = f(op, args)
                if r !== nothing
                    print(out, r); i = j; continue
                end
            end
        end
        print(out, c[i]); i += 1
    end
    return String(take!(out))
end

"Un texto sin los entornos que lleva dentro (\\begin{…}…\\end{…}, enteros): lo que es suyo y no de ellos."
function sin_entornos(s)
    c = collect(s); out = IOBuffer(); i = 1
    while i <= length(c)
        if c[i] == '\\' && i + 6 <= length(c) && String(c[i:i+6]) == "\\begin{"
            e = entorno(c, i)
            if e !== nothing
                i = e[3]; continue
            end
        end
        print(out, c[i]); i += 1
    end
    return String(take!(out))
end

"El entorno \\begin{nombre}…\\end{nombre} que empieza en `i`: (nombre, cuerpo, índice tras \\end{…}), con anidados."
function entorno(c::Vector{Char}, i)
    m = match(r"^\\begin\{([^}]+)\}", String(c[i:min(end, i + 80)]))
    m === nothing && return nothing
    nombre = m[1]
    abre, cierra = collect("\\begin{$nombre}"), collect("\\end{$nombre}")
    nivel, j = 1, i + length(abre)
    inicio = j
    while j <= length(c)
        if c[j] == '\\'
            if j + length(abre) - 1 <= length(c) && c[j:j+length(abre)-1] == abre
                nivel += 1; j += length(abre); continue
            elseif j + length(cierra) - 1 <= length(c) && c[j:j+length(cierra)-1] == cierra
                nivel -= 1
                nivel == 0 && return (nombre, String(c[inicio:j-1]), j + length(cierra))
                j += length(cierra); continue
            end
            j += 2; continue
        end
        j += 1
    end
    return nothing
end

# ══ El contexto de una conversión ═════════════════════════════════════════════════════════════════════════════════════
mutable struct Contexto
    reservado::Vector{String}             # lo apartado (fórmulas, código…): ⟦n⟧ en el texto
    etiquetas::Dict{String, Any}          # etiqueta de LaTeX → (:bloque|:figura|:tabla, nombre) | (:ecuacion, n) | (:seccion, ancla, título)
    ecuaciones::Int
    tikz::Vector{Dict{String, String}}    # {codigo, nombre}
    figuras::Vector{Dict{String, String}} # {origen (ruta en el proyecto), nombre (en img/)}
    citas::Set{String}
    teoremas::Dict{String, Tuple{String, String}}   # entorno → (tipo de bloque, título si no es el del tipo)
    sinconvertir::Dict{String, Int}
    avisos::Vector{String}
    secciones::Vector{String}             # el camino de secciones abierto (para las anclas de las subsecciones)
    base::Union{Nothing, String}          # la carpeta del proyecto (para las imágenes)
    bibliotecas_tikz::String
    preambulo_tikz::String                # lo del preámbulo que necesitan los dibujos (\definecolor, \tikzset…)
    titulos::Dict{String, String}         # «pieza|ancla» de una sección → su título (para los enlaces de \ref)
    bibitems::Dict{String, String}        # clave de \bibitem → su texto (de thebibliography)
    desplazar::Int                        # niveles que suben las secciones (1 al dividir por secciones; -1, por capítulos en uno)
    pieza::Int                            # la pieza (el capítulo del códice) que se está convirtiendo
    donde::Dict{String, Int}              # etiqueta → la pieza en la que está (para las referencias entre capítulos)
    titulos_cap::Dict{Int, String}        # pieza → su título
    bloques::Dict{String, String}         # macro o entorno de recuadro → cabecera del bloque («act» → «actividad:#»)
    terminos::Vector{Tuple{Int, String}}  # los términos de \index, (pieza, término), en el orden del texto
end
Contexto(; base = nothing, bloques = Dict{String, String}()) =
    Contexto(String[], Dict(), 0, Dict{String, String}[], Dict{String, String}[], Set{String}(), Dict(), Dict(), String[],
             String[], base, "", "", Dict(), Dict(), 0, 1, Dict(), Dict(), Dict{String, String}(bloques), Tuple{Int, String}[])

"""
La cabecera de un bloque de recuadro (`--bloque nombre=cabecera`, o `[importar] bloques` en libro.toml): «actividad»
→ «actividad:#» (numerado, con su contador: «Actividad 3»); «note: Actividad», tal cual (sin número, con título).
"""
cabecera_bloque(spec) = occursin(':', spec) ? strip(spec) : strip(spec) * ":#"

const A0, A1 = '\ue000', '\ue001'                 # las marcas de lo apartado: ⟦n⟧
apartar!(ctx, s) = (push!(ctx.reservado, s); "$(A0)$(length(ctx.reservado))$(A1)")
function devolver(ctx, s)
    for _ in 1:20                                   # (lo apartado puede contener a su vez marcas)
        occursin(A0, s) || break
        # (una marca sangrada, al principio de su línea —un listado en un elemento de una lista o en un bloque !!!—:
        # TODAS las líneas de lo apartado, con su sangría, para que no se salgan de la lista o del bloque)
        s = replace(s, Regex("(?m)^([ \\t]+)$(A0)(\\d+)$(A1)") => m -> begin
                x = match(Regex("^([ \\t]+)$(A0)(\\d+)$(A1)"), m)
                x[1] * replace(ctx.reservado[parse(Int, x[2])], "\n" => "\n" * x[1])
            end)
        s = replace(s, Regex("$(A0)(\\d+)$(A1)") => m -> ctx.reservado[parse(Int, filter(isdigit, m))])
    end
    return s
end

"Una etiqueta de LaTeX como etiqueta de los códices (letras, cifras, - y _): «thm:main» → «thm-main»."
etiqueta(l) = replace(strip(l), r"[^A-Za-z0-9_-]+" => "-")

# ══ Los tipos de bloque ═══════════════════════════════════════════════════════════════════════════════════════════════
const TIPOS = Dict(
    "theorem" => "teorema", "teorema" => "teorema", "thm" => "teorema", "conjecture" => "teorema", "conjetura" => "teorema",
    "lemma" => "lema", "lema" => "lema", "lem" => "lema",
    "proposition" => "proposicion", "proposicion" => "proposicion", "prop" => "proposicion",
    "corollary" => "corolario", "corolario" => "corolario", "cor" => "corolario",
    "definition" => "def", "definicion" => "def", "defn" => "def", "def" => "def",
    "example" => "ejemplo", "ejemplo" => "ejemplo", "ex" => "ejemplo", "eg" => "ejemplo",
    "exercise" => "ejercicio", "ejercicio" => "ejercicio", "problem" => "ejercicio", "problema" => "ejercicio", "exer" => "ejercicio",
    "trabajo" => "ejercicio", "project" => "ejercicio", "notacion" => "note", "notation" => "note", "comentario" => "note",
    "nota" => "note", "note" => "note",
    "remark" => "observacion", "observacion" => "observacion", "rem" => "observacion", "obs" => "observacion",
    "principle" => "principio", "principio" => "principio",
    "algorithm" => "alg", "algoritmo" => "alg",
    "proof" => "demo", "demostracion" => "demo", "dem" => "demo", "prueba" => "demo")
"El tipo de bloque de un entorno (o de su título, en \\newtheorem)."
function tipo_de(nombre)
    n = lowercase(Unicode.normalize(replace(nombre, "*" => ""); stripmark = true))
    haskey(TIPOS, n) && return TIPOS[n]
    for (k, v) in TIPOS
        length(k) > 3 && startswith(n, k) && return v
    end
    return nothing
end

# ══ El preámbulo: macros y \newtheorem ═════════════════════════════════════════════════════════════════════════════════
"Las macros de \\newcommand, \\renewcommand, \\def y \\DeclareMathOperator: nombre → (número de argumentos, definición)."
function macros(texto; con_def = true)
    m = Dict{String, Tuple{Int, String}}()
    c = collect(texto)
    for (pat, conn) in ((r"\\(?:re)?newcommand\*?\s*\{?\\([A-Za-z]+)\}?", true), (r"\\providecommand\*?\s*\{?\\([A-Za-z]+)\}?", true))
        for x in eachmatch(pat, texto)
            i = length(collect(texto[1:prevind(texto, x.offset + ncodeunits(x.match))])) + 1
            op, args, _ = argumentos(c, i, 1)
            isempty(args) && continue
            n = op === nothing ? 0 : something(tryparse(Int, strip(op)), 0)
            m[x[1]] = (n, args[1])
        end
    end
    if con_def
        # (las macros que definen otras, \newcommand{\setTitle}[1]{\def\tfmTitle{#1}}: sus llamadas, \setTitle{…},
        # expandidas, dan los \def de verdad; el \def de su cuerpo, con #1, no es una macro)
        definidoras = Dict(k => v for (k, v) in m if occursin(r"\\[gex]?def\\[A-Za-z]", v[2]))
        texto_d = isempty(definidoras) ? texto : expandir(texto, definidoras)
        cd = collect(texto_d)
        for x in eachmatch(r"\\def\\([A-Za-z]+)\s*\{", texto_d)
            i = length(collect(texto_d[1:prevind(texto_d, x.offset + ncodeunits(x.match) - 1)])) + 1
            g = grupo(cd, i); g === nothing || occursin('#', g[1]) || (m[x[1]] = (0, g[1]))
        end
    end
    for x in eachmatch(r"\\DeclareMathOperator\*?\s*\{?\\([A-Za-z]+)\}?\s*\{([^}]*)\}", texto)
        m[x[1]] = (0, "\\operatorname{$(x[2])}")
    end
    return m
end

"Expande las macros del usuario (con sus argumentos #1…#9), varias pasadas por si se usan unas a otras."
function expandir(s, ms)
    isempty(ms) && return s
    for _ in 1:5
        antes = s
        for (nombre, (n, def)) in ms
            occursin("\\" * nombre, s) || continue
            s = cambiar_comando(s, nombre, n, (op, args) -> begin
                    r = def
                    for (k, a) in enumerate(args); r = replace(r, "#$k" => a); end
                    r
                end; opcional = false)
        end
        s == antes && break
    end
    return s
end

"""
\\newtheorem{entorno}{Título}: entorno → (tipo de bloque, título). Uno que no es de ningún tipo conocido (por su título ni
por su nombre), «\\newtheorem{hyp}{Hipótesis}», es un tipo de bloque PROPIO con el nombre de su título, sin tildes y en
minúsculas («!!!hipotesis:#», «Hipotesis 2»: markdeep-plus lo escribe con mayúscula; su nombre bien escrito y su
aspecto, con `nombres`/`formales` de markdeepPlusOptions y el estilo del códice).
"""
function teoremas(texto)
    t = Dict{String, Tuple{String, String}}()
    propio(titulo) = (n = lowercase(Unicode.normalize(acentos(titulo); stripmark = true)); n = replace(n, r"[^a-z]" => "");
                      isempty(n) ? "teorema" : n)
    for x in eachmatch(r"\\newtheorem\*?\{([^}]+)\}(?:\[[^\]]*\])?\{([^}]+)\}", texto)
        tipo = something(tipo_de(acentos(x[2])), tipo_de(x[1]), propio(x[2]))
        t[x[1]] = (tipo, strip(x[2]))
    end
    return t
end

# ══ Texto: acentos, comillas, comandos de una línea ══════════════════════════════════════════════════════════════════
const ACENTOS = Dict('\'' => '\u0301', '`' => '\u0300', '^' => '\u0302', '"' => '\u0308', '~' => '\u0303', 'c' => '\u0327',
                     '=' => '\u0304', '.' => '\u0307', 'u' => '\u0306', 'v' => '\u030c', 'H' => '\u030b')
"Los acentos de LaTeX (\\'a, \\'{a}, \\~n, \\c{c}…) como letras."
function acentos(s)
    s = replace(s, r"\\([`'^\"~=.])\s*\{?\\?([A-Za-z])\}?" => m -> begin
            x = match(r"\\([`'^\"~=.])\s*\{?\\?([A-Za-z])\}?", m)
            letra = x[2] == "i" && occursin("\\i", m) ? "i" : x[2]
            Unicode.normalize(letra * ACENTOS[x[1][1]]; compose = true)
        end)
    s = replace(s, r"\\([cuvH])\{([A-Za-z])\}" => m -> (x = match(r"\\([cuvH])\{([A-Za-z])\}", m);
                                                         Unicode.normalize(x[2] * ACENTOS[x[1][1]]; compose = true)))
    for (a, b) in ("\\ss" => "ß", "\\o" => "ø", "\\O" => "Ø", "\\ae" => "æ", "\\l" => "ł",
                   "\\textexclamdown" => "¡", "\\textquestiondown" => "¿")
        s = replace(s, Regex(escape_string(a, "\\?") * "(?![A-Za-z])") => b)
    end
    # (las ligaduras ?` y !` de TeX, también seguidas de una letra, «?`Qué»; pero NO tras una comilla de código —el
    # `?` de \texttt{?}, ya convertido— ni tras una letra o una cifra: el cierre de \texttt{visitado?}, ya convertido en
    # `visitado?`, no es una ligadura, y un ¿ de verdad nunca va pegado a la palabra anterior)
    s = replace(s, r"(?<![`\w])\?`" => "¿", r"(?<![`\w])!`" => "¡")
    return s
end

"Comillas, guiones, espacios y caracteres escapados de LaTeX, como texto."
function tipografia(s)
    s = replace(s, "``" => "“", "''" => "”", "---" => "—", "--" => "–", "<<" => "«", ">>" => "»")
    s = replace(s, r"(?<![\\\w])`([^`']{1,80})'" => s"‘\1’")
    s = replace(s, r"(?<!\\)~" => " ", "\\," => " ", "\\;" => " ", "\\:" => " ", "\\!" => "", "\\ " => " ", "\\@" => "")
    s = replace(s, "\\%" => "%", "\\&" => "&", "\\_" => "_", "\\#" => "#", "\\{" => "&#123;", "\\}" => "&#125;", "\\\$" => "&#36;")
    return s
end

# Comandos que se quitan (sin argumentos) y que se quitan con su argumento
const QUITAR = ["maketitle", "tableofcontents", "listoffigures", "listoftables", "newpage", "clearpage", "cleardoublepage",
                "noindent", "indent", "centering", "raggedright", "raggedleft", "medskip", "smallskip", "bigskip", "par",
                "small", "footnotesize", "scriptsize", "tiny", "normalsize", "large", "Large", "LARGE", "huge", "Huge",
                "bfseries", "itshape", "rmfamily", "sffamily", "ttfamily", "upshape", "mdseries", "normalfont",
                "protect", "relax", "hfill", "vfill", "linebreak", "pagebreak", "nopagebreak", "frontmatter", "mainmatter",
                "backmatter", "appendix", "printbibliography", "selectlanguage", "displaystyle", "nolinebreak", "sloppy",
                "printindex", "makeindex", "makeatletter", "makeatother", "leavevmode", "null", "begingroup", "endgroup",
                "selectfont"]
const QUITAR_CON_ARGUMENTO = ["vspace", "hspace", "vspace*", "hspace*", "index", "pagestyle", "thispagestyle",
                              "bibliographystyle", "bibliography", "addbibresource", "color",
                              "label", "pagenumbering", "newgeometry", "lstset", "hypersetup"]
# (con DOS argumentos: con uno solo, el segundo quedaba en el texto, «\setcounter{page}{1}» → «1»)
const QUITAR_CON_DOS = ["setlength", "addtolength", "setcounter", "addtocounter", "fontsize"]
# (los tamaños de letra como entornos, \begin{large}…\end{large}: su contenido, como el de center)
const ENTORNOS_FORMATO = ["center", "flushleft", "flushright", "minipage", "document", "small", "footnotesize", "fullwidth",
                          "scriptsize", "tiny", "normalsize", "large", "Large", "LARGE", "huge", "Huge"]
# (solo los espacios de detrás, no los saltos de línea: «texto \newpage⏎⏎\begin{lstlisting}» pegaba el listado al texto)
const RE_QUITAR = Regex(raw"\\(" * join(QUITAR, "|") * raw")(?![A-Za-z])[ \t]*")

# ══ La conversión ═════════════════════════════════════════════════════════════════════════════════════════════════════
"Quita los comentarios (% sin escapar hasta el fin de línea)."
sin_comentarios(s) = replace(s, r"(?<!\\)%[^\n]*" => "")

"""
Un código sin la sangría que comparten todas sus líneas (la del entorno en el .tex: un minted dentro de un ejemplo,
con cuatro espacios delante de cada línea) y sin las líneas en blanco del principio y del final.
"""
function sin_sangria(codigo)
    lineas = split(replace(codigo, "\r\n" => "\n"), '\n')
    while !isempty(lineas) && isempty(strip(first(lineas))); popfirst!(lineas); end
    while !isempty(lineas) && isempty(strip(last(lineas))); pop!(lineas); end
    isempty(lineas) && return ""
    n = minimum(length(l) - length(lstrip(l)) for l in lineas if !isempty(strip(l)))
    return join([isempty(strip(l)) ? "" : rstrip(l[nextind(l, 0, n + 1):end]) for l in lineas], "\n")
end

"Aparta el código literal (verbatim, lstlisting, minted, \\verb) antes de tocar nada más."
function apartar_codigo!(ctx, s)
    s = replace(s, r"\\begin\{(verbatim|Verbatim|lstlisting|minted)\}(\[[^\]]*\])?(\{[^}]*\})?(.*?)\\end\{\1\}"s => m -> begin
            x = match(r"\\begin\{(verbatim|Verbatim|lstlisting|minted)\}(\[[^\]]*\])?(\{[^}]*\})?(.*?)\\end\{\1\}"s, m)
            leng = x[3] !== nothing ? strip(x[3], ['{', '}']) :
                   x[2] !== nothing && occursin(r"language\s*=\s*(\w+)", x[2]) ? match(r"language\s*=\s*(\w+)", x[2])[1] : "none"
            leng = lowercase(leng) == "julia" ? "Julia" : lowercase(leng)
            "\n\n" * apartar!(ctx, "~~~~ $leng\n" * sin_sangria(x[4]) * "\n~~~~") * "\n\n"
        end)
    s = replace(s, r"\\verb\*?(.)(.*?)\1" => m -> (x = match(r"\\verb\*?(.)(.*?)\1", m); apartar!(ctx, "`" * x[2] * "`")))
    return s
end

"Aparta los dibujos TikZ (para hacerlos SVG) antes que las fórmulas: llevan sus propios \$…\$."
function apartar_tikz!(ctx, s)
    c = collect(s); out = IOBuffer(); i = 1
    while i <= length(c)
        if c[i] == '\\' && startswith(String(c[i:min(end, i + 25)]), "\\begin{tikzpicture}")
            e = entorno(c, i)
            if e !== nothing
                push!(ctx.tikz, Dict("codigo" => "\\begin{tikzpicture}" * e[2] * "\\end{tikzpicture}",
                                     "nombre" => "tikz-$(length(ctx.tikz) + 1)"))
                print(out, "\ue002TIKZ$(length(ctx.tikz))\ue003"); i = e[3]; continue
            end
        end
        print(out, c[i]); i += 1
    end
    return String(take!(out))
end

const ENTORNOS_MATES = ("equation", "equation*", "align", "align*", "gather", "gather*", "multline", "multline*",
                        "eqnarray", "eqnarray*", "displaymath", "flalign", "flalign*", "alignat", "alignat*")
"""
`<` y `>` con un espacio a cada lado: dentro de una fórmula, markdeep (y el navegador) toman «a<b» o «x>0»
como el principio de una etiqueta HTML y rompen la fórmula, y a veces el párrafo entero.
"""
espaciar_comparaciones(f) = replace(f, r"[ \t]*([<>])[ \t]*" => s" \1 ")

"MathJax no conoce `\\vspace` (en LaTeX, un espacio tras una tabla dentro de una fórmula): saldría en rojo. Se quita."
sin_vspace(f) = replace(f, r"[ \t]*\\vspace\*?\{[^}]*\}" => "")

"Aparta las fórmulas: las de línea, como \$…\$; las aparte, como \$\$…\$\$ (y si tienen \\label, numeradas con \\tag)."
function apartar_mates!(ctx, s)
    function aparte(cuerpo, entorno = "")
        etiquetas = [m[1] for m in eachmatch(r"\\label\{([^}]*)\}", cuerpo)]
        cuerpo = strip(sin_vspace(replace(cuerpo, r"\\label\{[^}]*\}" => "", r"\\nonumber|\\notag" => "")))
        base = replace(entorno, "*" => "")
        if base in ("align", "flalign", "eqnarray", "alignat")
            cuerpo = "\\begin{aligned}" * replace(cuerpo, "&=&" => "&=") * "\\end{aligned}"
        elseif base == "gather"
            cuerpo = "\\begin{gathered}" * cuerpo * "\\end{gathered}"
        elseif base == "multline"
            cuerpo = "\\begin{split}" * cuerpo * "\\end{split}"
        end
        if !isempty(etiquetas)
            ctx.ecuaciones += 1
            for l in etiquetas; ctx.etiquetas[l] = (:ecuacion, ctx.ecuaciones); end
            cuerpo *= " \\tag{$(ctx.ecuaciones)}"
        end
        return "\n\n" * apartar!(ctx, "\$\$ " * espaciar_comparaciones(cuerpo) * " \$\$") * "\n\n"
    end
    c = collect(s); out = IOBuffer(); i = 1
    while i <= length(c)
        if c[i] == '\\' && i < length(c) && c[i+1] == 'b'
            e = startswith(String(c[i:min(end, i + 30)]), "\\begin{") ? entorno(c, i) : nothing
            if e !== nothing && e[1] in ENTORNOS_MATES
                print(out, aparte(e[2], e[1])); i = e[3]; continue
            end
        end
        print(out, c[i]); i += 1
    end
    s = String(take!(out))
    s = replace(s, r"\$\$(.+?)\$\$"s => m -> aparte(m[3:end-2]))
    # (\[ y \( solo si su barra no va escapada: «\\[7pt]» es un salto de línea con espacio, y tomado por fórmula se tragaba
    # todo hasta el siguiente \], capítulos enteros incluidos; los \\ de delante, una cantidad par, se dejan donde estaban)
    s = replace(s, r"(?<!\\)((?:\\\\)*)\\\[(.+?)\\\]"s => m -> (x = match(r"^((?:\\\\)*)\\\[(.*)\\\]$"s, m); x[1] * aparte(x[2])))
    # las de línea, en UNA línea: partida en dos (como en el original) y dentro de una lista, markdeep no la reconoce
    en_linea(f) = apartar!(ctx, "\$" * espaciar_comparaciones(replace(strip(sin_vspace(f)),r"\s*\n\s*" => " ")) * "\$")
    s = replace(s, r"(?<!\\)((?:\\\\)*)\\\((.+?)\\\)"s => m -> (x = match(r"^((?:\\\\)*)\\\((.*)\\\)$"s, m); x[1] * en_linea(x[2])))
    # (una fórmula pegada a la letra que la sigue, «$10\,^{\circ}\mathrm{C}$más»: markdeep no la toma por fórmula y deja
    # los $ a la vista; con un espacio, sí)
    s = replace(s, r"(?<![\\$])\$([^$]+?)(?<!\\)\$(\p{L}?)" => m -> begin
            x = match(r"^\$(.+)\$(\p{L}?)$"s, m)
            en_linea(x[1]) * (isempty(x[2]) ? "" : " " * x[2])
        end)
    return s
end

sangrar(s, n = 4) = join([isempty(strip(l)) ? "" : " "^n * l for l in split(s, '\n')], "\n")
# (en dos pasadas: las líneas con solo espacios, vaciadas, también se juntan)
limpiar_blancos(s) = strip(replace(replace(s, r"[ \t]+\n" => "\n"), r"\n{3,}" => "\n\n"))

"Los \\item de una lista (al primer nivel): [(opcional, texto)]."
function items(cuerpo)
    c = collect(cuerpo); trozos = Tuple{Union{Nothing, String}, String}[]
    nivel, i, inicio, op = 0, 1, 0, nothing
    while i <= length(c)
        if c[i] == '\\'
            resto = String(c[i:min(end, i + 8)])
            if startswith(resto, "\\begin{"); nivel += 1
            elseif startswith(resto, "\\end{"); nivel -= 1
            elseif nivel == 0 && startswith(resto, "\\item") && (i + 5 > length(c) || !isletter(c[i+5]))
                inicio > 0 && push!(trozos, (op, String(c[inicio:i-1])))
                o, _, j = argumentos(c, i + 5, 0)
                op = o; inicio = j; i = j; continue
            end
            i += 2; continue
        end
        i += 1
    end
    inicio > 0 && push!(trozos, (op, String(c[inicio:end])))
    return trozos
end

"""
Las líneas de un texto, separadas en (las suyas, las de sus bloques !!!): un bloque empieza en una línea `!!!…` sin
sangría y sigue con sus líneas sangradas (y las vacías entre ellas).
"""
function bloques_fuera(texto)
    suyas, fuera = String[], String[]
    lineas = split(texto, '\n')
    i = 1
    while i <= length(lineas)
        if startswith(lineas[i], "!!!")
            j = i + 1
            while j <= length(lineas) && (isempty(strip(lineas[j])) ? j < length(lineas) && occursin(r"^[ \t]", lineas[j+1]) :
                                                                      occursin(r"^[ \t]", lineas[j]))
                j += 1
            end
            isempty(fuera) || push!(fuera, "")
            append!(fuera, lineas[i:j-1]); i = j
        else
            push!(suyas, lineas[i]); i += 1
        end
    end
    while length(suyas) > 1 && isempty(strip(suyas[end])); pop!(suyas); end
    isempty(suyas) && push!(suyas, "")
    return suyas, fuera
end

"Un entorno, convertido (su cuerpo, ya por dentro)."
# ── El pseudocódigo de algorithm2e ──
const SANGRIA_ALG = '\ue012'                  # (un nivel de sangría del pseudocódigo: al final, &emsp;)
const ALG2E_ENTRADAS = Dict("KwIn" => "Entrada", "KwOut" => "Salida", "KwData" => "Datos", "KwResult" => "Resultado")
# (las estructuras con condición y cuerpo: las palabras de antes y de después de la condición)
const ALG2E_BLOQUES = Dict("ForEach" => ("para cada", "hacer"), "For" => ("para", "hacer"), "ForAll" => ("para todo", "hacer"),
                           "While" => ("mientras", "hacer"), "If" => ("si", "entonces"), "uIf" => ("si", "entonces"),
                           "ElseIf" => ("si no, si", "entonces"), "uElseIf" => ("si no, si", "entonces"))

"""
    algoritmo2e(s, nivel = 0) -> String

El pseudocódigo de algorithm2e (\\KwIn, \\KwOut, \\ForEach, \\If, \\Else, \\eIf, \\While, \\Repeat, \\KwRet, \\tcp…, y sus
variantes de una línea, \\lIf…) como texto en LaTeX que `convertir` termina: «**Entrada:** …», «**para cada** … **hacer**»
con su cuerpo debajo, una instrucción por línea (las separa `\\\\` o `\\;`) y cada nivel sangrado con SANGRIA_ALG (que
el bloque cambia por &emsp;, porque una sangría de espacios sería código para markdeep). En español, como el códice; sin
las líneas «fin» (la sangría ya las dice). Los entornos de dentro (una lista, un algorithmic) quedan tal cual.
"""
function algoritmo2e(s, nivel = 0)
    c = collect(s); out = IOBuffer(); texto = IOBuffer(); i = 1
    sangria(n) = string(SANGRIA_ALG)^(2n)
    linea(n, t) = sangria(n) * t * "\\\\\n"
    # el texto suelto: arriba, tal cual (párrafos); dentro de una estructura, una instrucción por línea, con su sangría
    function volcar!()
        t = String(take!(texto))
        # (arriba, entre dos órdenes seguidas —\KwIn⏎\KwOut—, el salto de línea no es texto: van en el mismo párrafo)
        nivel == 0 && isempty(strip(t)) && !occursin(r"\n[ \t]*\n", t) && return
        nivel == 0 && return print(out, t)
        for l in split(t, r"\\\\(\[[^\]]*\])?|\\;|\n[ \t]*\n")
            l = strip(replace(l, r"\s+" => " "))
            isempty(l) || print(out, linea(nivel, l))
        end
    end
    function estructura(nombre, j)
        base = startswith(nombre, "l") && (haskey(ALG2E_BLOQUES, nombre[2:end]) || nombre[2:end] in ("Else", "eIf", "Repeat")) ?
               nombre[2:end] : nombre
        n = haskey(ALG2E_ENTRADAS, base) || base in ("KwRet", "Return", "tcp", "tcc", "Else") ? 1 :
            haskey(ALG2E_BLOQUES, base) || base == "Repeat" ? 2 : base == "eIf" ? 3 : 0
        n == 0 && return nothing
        _, a, k = argumentos(c, j, n)
        length(a) == n || return nothing
        cuerpo(x) = algoritmo2e(x, nivel + 1)
        r = haskey(ALG2E_ENTRADAS, base) ? linea(nivel, "\\textbf{$(ALG2E_ENTRADAS[base]):} " * strip(a[1])) :
            base in ("KwRet", "Return") ? linea(nivel, "\\textbf{devolver} " * strip(a[1])) :
            base in ("tcp", "tcc") ? linea(nivel, "▹ \\emph{" * strip(a[1]) * "}") :
            base == "Else" ? linea(nivel, "\\textbf{si no}") * cuerpo(a[1]) :
            base == "eIf" ? linea(nivel, "\\textbf{si} " * strip(a[1]) * " \\textbf{entonces}") * cuerpo(a[2]) *
                            linea(nivel, "\\textbf{si no}") * cuerpo(a[3]) :
            base == "Repeat" ? linea(nivel, "\\textbf{repetir}") * cuerpo(a[2]) * linea(nivel, "\\textbf{hasta que} " * strip(a[1])) :
            linea(nivel, "\\textbf{$(ALG2E_BLOQUES[base][1])} " * strip(a[1]) * " \\textbf{$(ALG2E_BLOQUES[base][2])}") * cuerpo(a[2])
        return (r, k)
    end
    while i <= length(c)
        if c[i] == '\\' && i < length(c) && isletter(c[i+1])
            j = i + 1
            while j <= length(c) && isletter(c[j]); j += 1; end
            nombre = String(c[i+1:j-1])
            if nombre == "begin"
                e = entorno(c, i)
                if e !== nothing
                    print(texto, String(c[i:e[3]-1])); i = e[3]; continue
                end
            end
            r = estructura(nombre, j)
            if r !== nothing
                volcar!(); print(out, r[1]); i = r[2]; continue
            end
            print(texto, String(c[i:j-1])); i = j; continue
        end
        print(texto, c[i]); i += 1
    end
    volcar!()
    # (sin el salto de la última línea antes de un párrafo nuevo: el «<br>» se comía la línea en blanco y lo pegaba)
    return replace(String(take!(out)), r"\\\\\n([ \t]*\n)" => s"\n\1")
end

function convertir_entorno(ctx, nombre, cuerpo)
    base = replace(nombre, "*" => "")
    numerado = !endswith(nombre, "*")
    if base in ("itemize", "enumerate", "description")
        lineas = String[]
        for (k, (op, t)) in enumerate(items(cuerpo))
            texto = limpiar_blancos(convertir(ctx, t))
            marca = base == "enumerate" ? "$k. " : "- "
            base == "description" && op !== nothing && (texto = "**" * convertir(ctx, op) * "**: " * texto)
            # (markdeep no admite un bloque !!! dentro de un elemento de lista —saldría «!!!actividad:#» como texto—:
            # sus bloques salen detrás del elemento, y la lista sigue después, con su número)
            partes, fuera = bloques_fuera(texto)
            push!(lineas, marca * partes[1])
            for p in partes[2:end]; push!(lineas, isempty(strip(p)) ? "" : " "^length(marca) * p); end
            isempty(fuera) || append!(lineas, ["", fuera..., ""])
        end
        return "\n\n" * join(lineas, "\n") * "\n\n"
    elseif haskey(ctx.bloques, base)
        # una macro o un entorno de recuadro (\act{…} de un libro → !!!actividad:#): las macros se pasan a entorno antes
        return "\n\n!!!" * cabecera_bloque(ctx.bloques[base]) * "\n" * sangrar(limpiar_blancos(convertir(ctx, cuerpo))) * "\n\n"
    elseif base in ENTORNOS_FORMATO
        return convertir(ctx, replace(cuerpo, r"^\s*\{[^}]*\}" => ""))
    elseif base in ("quote", "quotation", "verse")
        return "\n\n" * join(["> " * l for l in split(limpiar_blancos(convertir(ctx, cuerpo)), '\n')], "\n") * "\n\n"
    elseif base == "thebibliography"
        for (op, t) in items(replace(cuerpo, r"\\bibitem(?![A-Za-z])" => "\\item"))
            m = match(r"^\s*\{([^}]*)\}", t)
            m === nothing && continue
            ctx.bibitems[strip(m[1])] = strip(replace(convertir(ctx, t[nextind(t, 0, length(m.match) + 1):end]), r"\s+" => " "))
        end
        return ""
    elseif base == "abstract"
        return "\n\n!!!note: Resumen\n" * sangrar(limpiar_blancos(convertir(ctx, cuerpo))) * "\n\n"
    elseif base in ("figure", "wrapfigure", "subfigure")
        return figura(ctx, cuerpo)
    elseif base == "marginfigure"             # (la de tufte, al margen: su \linewidth, el del margen, 1.955in ≈ 188 px)
        return figura(ctx, cuerpo; linea_px = 188)
    elseif base == "margintable"
        return tabla(ctx, "table", cuerpo)
    elseif base in ("table", "tabular", "tabularx", "longtable")
        return tabla(ctx, base, cuerpo)
    elseif base in ("algorithmic", "algorithm2e")
        return "\n\n" * apartar!(ctx, "```none\n" * strip(replace(cuerpo, r"\\(State|STATE|Statex)\s*" => "", r"\\(If|IF|For|FOR|While|WHILE|Return|RETURN|EndIf|ENDIF|EndFor|ENDFOR|EndWhile|ENDWHILE|Else|ELSE|Require|Ensure|REQUIRE|ENSURE)\b" => s -> lowercase(s[2:end]))) * "\n```") * "\n\n"
    end
    # enunciados (los de \newtheorem primero) y demostraciones
    tipo, titulo_tipo = haskey(ctx.teoremas, base) ? ctx.teoremas[base] : (tipo_de(base), "")
    if tipo !== nothing
        c = collect(cuerpo)
        op, _, j = argumentos(c, 1, 0)
        resto = String(c[j:end])
        if tipo == "alg"
            # (un flotante algorithm: su [H] es su colocación, no un título; el título, su \caption; y su pseudocódigo
            # de algorithm2e, como texto con sangrías)
            op !== nothing && occursin(r"^\s*[htbpH!]*\s*$", op) && (op = nothing)
            leyenda = nothing
            resto = cambiar_comando(resto, "caption", 1, (o, a) -> (leyenda === nothing && (leyenda = a[1]); ""); opcional = false)
            op === nothing && leyenda !== nothing && (op = leyenda)
            resto = algoritmo2e(resto)
        end
        l = match(r"^\s*\\label\{([^}]*)\}", resto)
        etq = ""
        if l !== nothing
            etq = etiqueta(l[1]); ctx.etiquetas[l[1]] = (:bloque, etq)
            resto = resto[nextind(resto, 0, length(l.match) + 1):end]
        end
        # (un cuerpo entero entre llaves, \begin{defn}{…} o \begin{defn}\upshape{…}: sin ellas)
        resto = replace(resto, r"^\s*(\\(upshape|itshape|normalfont|rmfamily|slshape|em|it|rm|sl)(?![A-Za-z])\s*)+" => "")
        let cc = collect(resto), k = saltar_espacios(collect(resto), 1)
            g = grupo(cc, k)
            g !== nothing && isempty(strip(String(cc[g[2]:end]))) && (resto = g[1])
        end
        # (una etiqueta más adentro también es del bloque, pero no la de un entorno de dentro: la de una figura es de la
        # figura; si el bloque no tiene la suya, se quedaba con ella, «!!!ejemplo:#fig-…», y la etiqueta salía repetida)
        for x in eachmatch(r"\\label\{([^}]*)\}", sin_entornos(resto))
            isempty(etq) && (etq = etiqueta(x[1]))
            ctx.etiquetas[x[1]] = (:bloque, etq)
        end
        titulo = op === nothing ? "" : strip(convertir(ctx, op))
        # (un tipo propio de \newtheorem con otro nombre: el nombre, delante del título)
        if !isempty(titulo_tipo) && tipo_de(titulo_tipo) == tipo && lowercase(titulo_tipo) ∉ ("teorema", "theorem", "lema", "lemma", "definición", "definition", "ejemplo", "example", "ejercicio", "exercise", "proposición", "proposition", "corolario", "corollary", "nota", "remark", "observación", "principio", "principle")
            titulo = isempty(titulo) ? titulo_tipo : "$titulo_tipo: $titulo"
        end
        # (una observación con \label se numera, para que se pueda citar: «Nota 2»; sin él, no)
        if tipo == "note" && !isempty(etq)
            titulo = op === nothing ? "" : strip(convertir(ctx, op))
        end
        marca = tipo == "demo" ? "" : tipo == "note" ? (isempty(etq) ? "" : ":#$etq") : numerado ? ":#$etq" : ""
        cab = "!!!$tipo$marca" * (isempty(titulo) ? (marca == "" && tipo in ("note",) ? ": Observación" : "") : (marca == "" ? ": " : " ") * titulo)
        # (una cita, \begin{quote}, dentro del bloque: su texto, sin «> »; markdeep no hace citas dentro de un bloque !!!
        # y dejaba el «>» a la vista, y el bloque ya aparta el enunciado)
        texto = replace(limpiar_blancos(convertir(ctx, resto)), r"(?m)^> ?" => "", SANGRIA_ALG => "&emsp;")
        return "\n\n" * cab * "\n" * sangrar(texto) * "\n\n"
    end
    ctx.sinconvertir["\\begin{$nombre}"] = get(ctx.sinconvertir, "\\begin{$nombre}", 0) + 1
    return "\\begin{$nombre}" * convertir(ctx, cuerpo) * "\\end{$nombre}"
end

"""
La anchura de \\includegraphics[width=…] como porcentaje (0.5\\linewidth → 50%), o nada. Con `linea_px` (una figura al
margen, donde \\linewidth es el ancho del margen y no el del texto), \\linewidth en píxeles.
"""
function anchura(op; linea_px = nothing)
    op === nothing && return ""
    m = match(r"width\s*=\s*([0-9.]*)\s*\\(?:line|text|column)width", op)
    f = m === nothing ? 1.0 : something(tryparse(Float64, isempty(m[1]) ? "1" : m[1]), 1.0)
    m !== nothing && linea_px !== nothing && return " width=$(round(Int, f * linea_px))px"
    m !== nothing && return " width=$(round(Int, 100 * f))%"
    m = match(r"scale\s*=\s*([0-9.]+)", op)
    m !== nothing && return " width=$(min(100, round(Int, 100 * something(tryparse(Float64, m[1]), 1.0))))%"
    # (una medida física, width=4cm: en píxeles de pantalla, 96 por pulgada)
    m = match(r"width\s*=\s*([0-9]*\.?[0-9]+)\s*(cm|mm|in|pt|bp)", op)
    if m !== nothing
        px = something(tryparse(Float64, m[1]), 0.0) * Dict("cm" => 96 / 2.54, "mm" => 96 / 25.4, "in" => 96.0, "pt" => 96 / 72.27, "bp" => 96 / 72)[m[2]]
        px > 0 && return " width=$(round(Int, px))px"
    end
    return ""
end

"Una imagen de \\includegraphics: la copia que se hará al capítulo y su ruta en él."
function imagen!(ctx, fichero)
    nombre = basename(fichero)
    if ctx.base !== nothing
        candidatos = [joinpath(ctx.base, fichero); [joinpath(ctx.base, fichero * e) for e in (".png", ".jpg", ".jpeg", ".svg", ".pdf", ".gif", ".eps")]]
        i = findfirst(isfile, candidatos)
        if i === nothing
            push!(ctx.avisos, "No se encuentra la imagen «$fichero»: súbela al capítulo con el botón «Imagen».")
        else
            nombre = basename(candidatos[i])
            # (cada capítulo copia SOLO las suyas; si en él dos imágenes de carpetas distintas se llaman igual,
            # C2-imagenes/image1 y C3-imagenes/image1, la segunda lleva delante el nombre de su carpeta)
            pieza = string(ctx.pieza)
            otra = findfirst(f -> f["pieza"] == pieza && f["nombre"] == nombre && f["origen"] != candidatos[i], ctx.figuras)
            otra === nothing || (nombre = replace(basename(dirname(candidatos[i])), r"[^A-Za-z0-9_-]+" => "_") * "-" * nombre)
            push!(ctx.figuras, Dict("origen" => candidatos[i], "nombre" => nombre, "pieza" => pieza))
        end
    else
        push!(ctx.avisos, "La imagen «$fichero» no viene con el texto: súbela al capítulo con el botón «Imagen».")
    end
    ext = lowercase(splitext(nombre)[2])
    ext in (".pdf", ".eps") && push!(ctx.avisos, "La imagen «$nombre» es $(uppercase(ext[2:end])), que el navegador no muestra: conviértela a PNG o SVG.")
    isempty(ext) && (nombre *= ".png")
    return "img/" * nombre
end

const ENTORNOS_SUBFIGURA = ("subfigure", "subfigure*", "subtable", "subtable*", "minipage")

"""
El texto de una subfigura o una minipage que no es de maquetación ni una imagen (la leyenda escrita a mano debajo de un
dibujo, «\\small (a) …»), en LaTeX, o "".
"""
function texto_suelto(t)
    x = cambiar_comando(t, "includegraphics", 1, (op, args) -> "")
    x = cambiar_comando(x, "caption", 1, (op, args) -> "")
    x = replace(x, TIKZ_RESERVADO => "", r"^\s*(\[[^\]]*\]\s*)*\{[^}]*\}" => "", r"\\label\{[^}]*\}" => "",
                r"\\(vspace|hspace)\*?\{[^}]*\}" => "", r"\\\\(\[[^\]]*\])?" => " ",
                r"\\(centering|raggedright|raggedleft|hfill|vfill|noindent|par|tiny|scriptsize|footnotesize|small|normalsize|large|Large)(?![A-Za-z])" => "")
    x = strip(replace(x, r"\s+" => " "))
    return occursin(r"[\p{L}\p{N}\p{Co}]", replace(x, r"\\[A-Za-z]+\*?" => "")) ? String(x) : ""
end

"""
¿Es una subfigura? Un entorno subfigure, o una minipage con su \\caption o con una imagen y una leyenda escrita a mano.
"""
function es_subfigura(nombre, t)
    nombre in ENTORNOS_SUBFIGURA || return false
    nombre == "minipage" || return true
    occursin("\\caption", t) && return true
    imagen = occursin("\\includegraphics", t) || occursin(TIKZ_RESERVADO, t)
    return imagen && !isempty(texto_suelto(t))
end

"""
Las subfiguras de una figura, en orden: (leyenda, etiqueta) de cada una (ver `es_subfigura`) y de cada
\\subfloat[leyenda]{…}; las vacías, con "".
"""
function subfiguras(cuerpo)
    subs = Tuple{String,String}[]
    de(t) = (m = match(r"\\label\{([^}]*)\}", t); m === nothing ? "" : String(m[1]))
    function leyenda_de(t)
        k = findfirst("\\caption", t)
        k === nothing && return ""
        local ct = collect(t)
        local it = length(collect(t[1:prevind(t, first(k))])) + 1
        _, args, _ = argumentos(ct, it + 8, 1)
        return isempty(args) ? "" : String(args[1])
    end
    c = collect(cuerpo); i = 1
    while i <= length(c)
        if c[i] == '\\' && i + 6 <= length(c) && String(c[i:i+6]) == "\\begin{"
            e = entorno(c, i)
            if e !== nothing
                if es_subfigura(e[1], e[2])
                    l = leyenda_de(e[2])
                    push!(subs, (isempty(strip(l)) ? texto_suelto(e[2]) : l, de(e[2])))
                else
                    append!(subs, subfiguras(e[2]))   # (dentro de un center, un tabular de maquetación…)
                end
                i = e[3]; continue
            end
        end
        i += 1
    end
    cambiar_comando(cuerpo, "subfloat", 1, (op, args) -> (push!(subs, (something(op, ""), de(args[1]))); ""))
    return subs
end

"Una figura sin sus subfiguras (lo que es de ella: su \\caption y su \\label)."
function sin_subfiguras(cuerpo)
    s = cambiar_comando(cuerpo, "subfloat", 1, (op, args) -> "")
    c = collect(s); out = IOBuffer(); i = 1
    while i <= length(c)
        if c[i] == '\\' && i + 6 <= length(c) && String(c[i:i+6]) == "\\begin{"
            e = entorno(c, i)
            if e !== nothing
                if es_subfigura(e[1], e[2])
                    i = e[3]; continue
                end
                print(out, "\\begin{$(e[1])}", sin_subfiguras(e[2]), "\\end{$(e[1])}"); i = e[3]; continue
            end
        end
        print(out, c[i]); i += 1
    end
    return String(take!(out))
end

"Una figura: sus imágenes (o sus dibujos TikZ), su leyenda y su etiqueta (`linea_px`: ver `anchura`)."
function figura(ctx, cuerpo; linea_px = nothing)
    leyenda = ""
    # (las subfiguras —subfigure, \subfloat—: markdeep no las tiene. La leyenda y la etiqueta de la figura son las de
    # FUERA de ellas (antes se tomaban la primera \caption y la primera \label, las de la primera subfigura: la leyenda
    # se perdía); las leyendas de las subfiguras que las tienen van delante, «(a) …; (b) …», y sus etiquetas, a la figura)
    subs = subfiguras(cuerpo)
    propio = isempty(subs) ? cuerpo : sin_subfiguras(cuerpo)
    c = collect(propio)
    m = findfirst("\\caption", propio)
    if m !== nothing
        i = length(collect(propio[1:prevind(propio, first(m))])) + 1
        op, args, _ = argumentos(c, i + 8, 1)
        isempty(args) || (leyenda = strip(convertir(ctx, args[1])))
    end
    l = match(r"\\label\{([^}]*)\}", propio)
    etiquetas_sub = [s[2] for s in subs if !isempty(s[2])]
    nombre_etq = l !== nothing ? l[1] : isempty(etiquetas_sub) ? nothing : etiquetas_sub[1]
    etq = nombre_etq === nothing ? "" : etiqueta(nombre_etq)
    nombre_etq === nothing || (ctx.etiquetas[nombre_etq] = (:figura, etq))
    for s in etiquetas_sub; ctx.etiquetas[s] = (:figura, etq); end
    rutas = String[]
    cambiar_comando(a_escala(cuerpo), "includegraphics", 1, (op, args) -> (push!(rutas, imagen!(ctx, strip(args[1])) * anchura(op; linea_px)); ""))
    for x in eachmatch(TIKZ_NUMERO, cuerpo)
        push!(rutas, "img/" * ctx.tikz[parse(Int, x[1])]["nombre"] * ".svg")
    end
    isempty(rutas) && return convertir(ctx, cuerpo)
    # (lo que la figura lleva además de sus imágenes —unas fórmulas y una lista junto al dibujo, en una minipage o un
    # tabular de maquetación—: delante de ellas; antes se perdía. Un párrafo suelto que empieza por «(c) …», en una
    # figura de varias imágenes, es la leyenda de una de ellas escrita a mano)
    otro = cambiar_comando(sin_subfiguras(replace(cuerpo, r"^\s*\[[^\]]*\]" => "")), "includegraphics", 1, (op, args) -> "")
    otro = cambiar_comando(otro, "caption", 1, (op, args) -> "")
    otro = replace(otro, r"\\label\{[^}]*\}" => "", TIKZ_RESERVADO => "", r"\\makebox(\[[^\]]*\])*" => "",
                   r"\\(begin|end)\{(minipage|tabular\*?|tabularx|center)\}(\[[^\]]*\])*(\{[^}]*\})*" => "\n\n",
                   r"(?<!\\)&" => "\n\n", r"\\\\(\[[^\]]*\])?" => "\n\n")
    parrafos = [String(strip(p)) for p in split(limpiar_blancos(convertir(ctx, otro)), r"\n\s*\n") if occursin(r"[\p{L}\p{N}\p{Co}]", p)]
    sueltas = length(rutas) > 1 ? filter(p -> occursin(r"^\(\p{L}\)\s", p), parrafos) : String[]
    delante = join(filter(p -> p ∉ sueltas, parrafos), "\n\n")
    isempty(delante) || (delante *= "\n\n")
    # (la letra, si la leyenda no la lleva ya: «(a) …» escrita a mano; sin el punto final, que pone el «;»)
    con_letra(k, t) = occursin(r"^\(\p{L}\)", t) ? t : "($(Char('a' + k - 1))) " * t
    subleyendas = [con_letra(k, strip(replace(strip(convertir(ctx, s[1])), r"\s*<br>\s*|\s*\n\s*" => " ")))
                   for (k, s) in enumerate(subs) if !isempty(strip(s[1]))]
    append!(subleyendas, [replace(p, r"\s*\n\s*" => " ") for p in sueltas])
    subleyendas = [replace(t, r"[\s.;,]+$" => "") for t in subleyendas]
    isempty(subleyendas) || (leyenda = join(subleyendas, "; ") * (isempty(leyenda) ? "" : ". " * leyenda))
    # (una figura de subfiguras sin leyenda pero con etiqueta, para que se pueda citar: «Figura 3»)
    isempty(leyenda) && !isempty(subs) && !isempty(etq) && (leyenda = " ")
    pie = isempty(leyenda) ? "" : isempty(etq) ? leyenda : "Figura [$etq]: $leyenda"
    # (varias imágenes: una al lado de otra, y la leyenda en la última, que markdeep pone debajo)
    return "\n\n" * delante * join(["![$(k == length(rutas) ? pie : "")]($r)" for (k, r) in enumerate(rutas)], " ") * "\n\n"
end
const TIKZ_RESERVADO = Regex(string(Char(0xe002), "TIKZ\\d+", Char(0xe003)))
const TIKZ_NUMERO = Regex(string(Char(0xe002), "TIKZ(\\d+)", Char(0xe003)))

"""
Las imágenes de una subfigura o una minipage de ancho `f\\linewidth`, a esa escala: su `width=g\\linewidth` es, en la
figura, f·g (dos imágenes al 48 % una al lado de otra, no al 100 % una debajo de otra); sin anchura, la de la subfigura.
"""
function a_escala(s, f = 1.0)
    c = collect(s); out = IOBuffer(); i = 1
    while i <= length(c)
        if c[i] == '\\' && i + 6 <= length(c) && String(c[i:i+6]) == "\\begin{"
            e = entorno(c, i)
            if e !== nothing
                g = f; cuerpo = e[2]
                if e[1] in ENTORNOS_SUBFIGURA
                    m = match(r"^\s*(?:\[[^\]]*\]\s*)*\{\s*([0-9]*\.?[0-9]*)\s*\\(?:line|text|column)width\s*\}", cuerpo)
                    m === nothing || (g = f * something(tryparse(Float64, isempty(m[1]) ? "1" : m[1]), 1.0))
                end
                print(out, "\\begin{$(e[1])}", a_escala(cuerpo, g), "\\end{$(e[1])}"); i = e[3]; continue
            end
        end
        print(out, c[i]); i += 1
    end
    t = String(take!(out))
    f == 1.0 && return t
    redondo(x) = string(round(x; digits = 3))
    return cambiar_comando(t, "includegraphics", 1, (op, args) -> begin
        op === nothing && return "\\includegraphics[width=$(redondo(f))\\linewidth]{$(args[1])}"
        m = match(r"width\s*=\s*([0-9]*\.?[0-9]*)\s*\\(?:line|text|column)width", op)
        m === nothing && return nothing
        h = something(tryparse(Float64, isempty(m[1]) ? "1" : m[1]), 1.0)
        "\\includegraphics[" * replace(op, m.match => "width=$(redondo(f * h))\\linewidth") * "]{$(args[1])}"
    end)
end

"""
Un texto partido por `sep` (un carácter, `&`, o `\\\\`, con su [espacio] opcional, cuando `sep == '\\\\'`) solo donde no está
dentro de llaves: la `\\\\` de un \\makecell{a\\\\b} o un \\parbox{…}{…} no parte la fila, ni el `&` escapado la celda.
"""
function partir_fuera_de_llaves(s, sep)
    c = collect(s); trozos = String[]; actual = IOBuffer(); nivel = 0; i = 1
    while i <= length(c)
        if c[i] == '\\' && i < length(c)
            if sep == '\\' && c[i+1] == '\\' && nivel == 0
                push!(trozos, String(take!(actual))); i += 2
                k = saltar_espacios(c, i)
                if k <= length(c) && c[k] == '['
                    g = grupo(c, k, '[', ']'); g === nothing || (i = g[2])
                end
                continue
            end
            print(actual, c[i], c[i+1]); i += 2; continue
        end
        c[i] == '{' && (nivel += 1)
        c[i] == '}' && (nivel -= 1)
        if c[i] == sep && nivel == 0 && sep != '\\'
            push!(trozos, String(take!(actual))); i += 1; continue
        end
        print(actual, c[i]); i += 1
    end
    push!(trozos, String(take!(actual)))
    return trozos
end
"Las filas de una tabla (sin las vacías)."
filas_en(s) = [String(strip(f)) for f in partir_fuera_de_llaves(s, '\\') if !isempty(strip(f))]

"""
Las celdas de una fila, convertidas: \\multicolumn{n}{…}{x} → x y n-1 celdas vacías; \\makecell[…]{…}, \\parbox[…]{…}{…} y
\\shortstack[…]{…}, su texto (sus `\\\\`, saltos de línea, <br>); el `|` escapado (sería el borde de una celda).
"""
function celdas_de(ctx, fila)
    r = String[]
    for x in partir_fuera_de_llaves(fila, '&')
        n = 1
        x = cambiar_comando(x, "multicolumn", 3, (op, a) -> (n = something(tryparse(Int, strip(a[1])), 1); a[3]); opcional = false)
        x = cambiar_comando(x, "makecell", 1, (op, a) -> a[1])
        x = cambiar_comando(x, "shortstack", 1, (op, a) -> a[1])
        x = cambiar_comando(x, "parbox", 2, (op, a) -> a[2]; varios = true)
        push!(r, strip(replace(convertir(ctx, x), r"\s*\n\s*" => " ", "|" => "\\|")))
        append!(r, fill("", n - 1))
    end
    return r
end

"""
La alineación de cada columna de una especificación de tabular («lccc», «@{}lll@{}», «|l|p{3cm}|», «*{3}{c}», «X»):
"l", "c" o "r" (p, m, b y X, a la izquierda).
"""
function alineaciones(spec)
    s = spec
    for _ in 1:5                                  # (*{3}{c} → ccc, también anidados)
        s = replace(s, r"\*\{(\d+)\}\{([^{}]*)\}" => m -> (x = match(r"\*\{(\d+)\}\{([^{}]*)\}", m); repeat(x[2], parse(Int, x[1]))))
    end
    s = replace(s, r"[@!<>]\{(?:[^{}]|\{[^{}]*\})*\}" => "", r"[pmb]\{[^}]*\}" => "l", r"[|\s]" => "")
    return [ch == 'c' ? "c" : ch == 'r' ? "r" : "l" for ch in s if ch in ('l', 'c', 'r', 'X')]
end

"Una tabla (tabular): filas por \\\\, celdas por &, sin reglas; con su leyenda y su etiqueta."
function tabla(ctx, base, cuerpo)
    leyenda, etq = "", ""
    m = match(r"\\caption\{((?:[^{}]|\{[^{}]*\})*)\}", cuerpo)
    m === nothing || (leyenda = strip(convertir(ctx, m[1])))
    l = match(r"\\label\{([^}]*)\}", cuerpo)
    l === nothing || (etq = etiqueta(l[1]); ctx.etiquetas[l[1]] = (:tabla, etq))
    t = match(r"\\begin\{(tabular\*?|tabularx|longtable)\}(?:\{[^}]*\})?\{((?:[^{}]|\{[^{}]*\})*)\}(.*?)\\end\{\1\}"s, cuerpo)
    filas_txt = t !== nothing ? t[3] : base in ("tabular", "tabularx", "longtable") ? replace(cuerpo, r"^\s*(\{[^}]*\})?\{((?:[^{}]|\{[^{}]*\})*)\}" => "") : nothing
    filas_txt === nothing && return convertir(ctx, cuerpo)
    # (la cabecera: con booktabs, las filas de antes del primer \midrule —o \hline— que sigue a alguna fila; si no, la
    # primera)
    reglas = r"\\(hline|toprule|midrule|bottomrule|cline\{[^}]*\}|cmidrule(\([^)]*\))?\{[^}]*\})"
    # (sin ninguna raya y con la primera fila sin negrita, no tiene cabecera: la de markdeep, que la exige, vacía; no
    # se ve, markdeep-plus.js la esconde)
    sin_cabecera = !occursin(reglas, filas_txt) && !occursin(r"\\(textbf|bfseries|bf)(?![A-Za-z])", get(filas_en(filas_txt), 1, ""))
    filas_txt = replace(filas_txt, r"^\s*\\(toprule|hline)" => "")
    m_cab = match(r"\\(midrule|hline)", filas_txt)
    n_cab = 1
    if m_cab !== nothing
        antes = filas_en(filas_txt[1:prevind(filas_txt, m_cab.offset)])
        isempty(antes) || (n_cab = length(antes))
    end
    filas = filas_en(replace(filas_txt, reglas => ""))
    isempty(filas) && return ""
    celdas = [celdas_de(ctx, f) for f in filas]
    n = maximum(length.(celdas))
    completa(f) = [k <= length(f) ? f[k] : "" for k in 1:n]
    # (una cabecera de varias filas, una sola: sus líneas, con <br>)
    if 1 < n_cab < length(celdas)
        cab = [join(filter(!isempty, [completa(f)[k] for f in celdas[1:n_cab]]), "<br>") for k in 1:n]
        celdas = [[cab]; celdas[n_cab+1:end]]
    end
    linea(f) = "| " * join(completa(f), " | ") * " |"
    # la línea de la cabecera, con la alineación de cada columna (la de \begin{tabular}{lcr}); apartada: el texto de
    # alrededor pasa por `tipografia`, que hacía de «---» una raya, «|—|», y markdeep no veía la tabla
    spec = t !== nothing ? t[2] : let e = match(r"^\s*(?:\{[^}]*\})?\{((?:[^{}]|\{[^{}]*\})*)\}", cuerpo)
        e === nothing ? "" : e[1]                  # (un tabular suelto: su especificación, al principio del cuerpo)
    end
    alin = alineaciones(spec)
    marca_col(a) = a == "c" ? ":-:" : a == "r" ? "--:" : a == "l" ? ":--" : "---"
    sep = "|" * join([marca_col(get(alin, k, "")) * "|" for k in 1:n])
    out = sin_cabecera ? [linea(fill("", n)); apartar!(ctx, sep); linea.(celdas)] :
                         [linea(celdas[1]); apartar!(ctx, sep); linea.(celdas[2:end])]
    isempty(leyenda) || push!(out, isempty(etq) ? "[$leyenda]" : "[Tabla [$etq]: $leyenda]")
    return "\n\n" * join(out, "\n") * "\n\n"
end

"La conversión de un trozo de texto (sin preámbulo): entornos, secciones y comandos."
function convertir(ctx, s)
    # 1. los entornos, del primero al último (cada uno se convierte por dentro)
    c = collect(s); out = IOBuffer(); i = 1
    while i <= length(c)
        if c[i] == '\\' && i + 6 <= length(c) && String(c[i:i+6]) == "\\begin{"
            e = entorno(c, i)
            if e !== nothing
                print(out, convertir_entorno(ctx, e[1], e[2])); i = e[3]; continue
            end
        end
        print(out, c[i]); i += 1
    end
    s = String(take!(out))
    # 1b. las imágenes sueltas (fuera de una figura), y lo que solo las centra o las alinea: \centerline{…}, \center{…}
    # (el comando del entorno, usado con llaves) y \flushright{…}; cada una, en su párrafo
    for cmd in ("centerline", "center", "flushright", "flushleft")
        s = cambiar_comando(s, cmd, 1, (op, args) -> "\n\n" * strip(args[1]) * "\n\n"; opcional = false)
    end
    s = cambiar_comando(s, "includegraphics", 1, (op, args) -> "![](" * imagen!(ctx, strip(args[1])) * anchura(op) * ")")
    # las de un mismo párrafo en líneas seguidas (en LaTeX, una al lado de otra; a veces con «\ » entre ellas), en una
    # línea: markdeep hace de las líneas seguidas una rejilla de una imagen por fila, y de una línea, una fila
    s = replace(s, r"(!\[\]\([^)\n]*\))[ \t]*\\?[ \t]*\n[ \t]*(?=!\[\]\()" => s"\1 ")
    # 2. las secciones (\paragraph, en negrita)
    # (en el orden del documento, para llevar el camino de secciones de las anclas)
    c = collect(s); out = IOBuffer(); i = 1
    while i <= length(c)
        m = c[i] == '\\' ? match(r"^\\((?:sub){0,2})section(\*?)(?![A-Za-z])", String(c[i:min(end, i + 20)])) : nothing
        if m !== nothing
            _, args, j = argumentos(c, i + length(m.match), 1)
            if length(args) == 1
                nivel = max(1, div(length(m[1]), 3) + 1 - ctx.desplazar)    # (\section → ##, o → # si suben)
                # (en una línea: «\section{… frente a la geometría de⏎coordenadas}» cortaba el título en «de»)
                titulo = replace(sin_punto(strip(inline(ctx, args[1]))), r"\s*\n\s*" => " ")
                resize!(ctx.secciones, min(length(ctx.secciones), nivel - 1))
                push!(ctx.secciones, ancla(devolver(ctx, titulo)))    # (con sus fórmulas, no con su marca)
                ctx.titulos["$(ctx.pieza)|" * join(ctx.secciones, "/")] = titulo
                print(out, "\n\n", "#"^(nivel + 1), " ", titulo, "\n\n\ue004", join(ctx.secciones, "/"), "\ue005")
                i = j; continue
            end
        end
        print(out, c[i]); i += 1
    end
    s = String(take!(out))
    en_una_linea(t) = replace(t, r"\s*\n\s*" => " ")
    for estrella in ("", "*")              # (\paragraph*{…}, igual: en un códice no se numeran)
        s = cambiar_comando(s, "paragraph" * estrella, 1, (op, args) -> "\n\n**" * en_una_linea(sin_punto(strip(inline(ctx, args[1])))) * ".** ")
        s = cambiar_comando(s, "subparagraph" * estrella, 1, (op, args) -> "\n\n*" * en_una_linea(sin_punto(strip(inline(ctx, args[1])))) * ".* ")
    end
    # (un \label justo tras un título: la etiqueta de esa sección)
    s = replace(s, r"\ue004([^\ue005]*)\ue005\s*\\label\{([^}]*)\}" => m -> begin
            x = match(r"\ue004([^\ue005]*)\ue005\s*\\label\{([^}]*)\}", m)
            ctx.etiquetas[x[2]] = (:seccion, x[1]); ""
        end)
    # (un \label suelto m\u00e1s abajo \u2014delante de un enunciado, en mitad de un p\u00e1rrafo\u2014: en LaTeX es el de lo \u00faltimo que se
    # numer\u00f3, que aqu\u00ed, fuera de los entornos, ya convertidos con los suyos, es la secci\u00f3n en la que est\u00e1. Antes se perd\u00eda:
    # \u00abReferencia a una etiqueta que no est\u00e1 en el texto\u00bb)
    let ultima = nothing
        for m in eachmatch(r"\ue004([^\ue005]*)\ue005|\\label\{([^}]*)\}", s)
            if m[1] !== nothing
                ultima = String(m[1])
            elseif ultima !== nothing && !haskey(ctx.etiquetas, m[2])
                ctx.etiquetas[m[2]] = (:seccion, ultima)
            end
        end
        ultima === nothing || (s = replace(s, r"\\label\{([^}]*)\}[ \t]*\n?" => m -> (x = match(r"\\label\{([^}]*)\}", m);
                                           get(ctx.etiquetas, x[1], (:nada,))[1] == :seccion ? "" : m)))
    end
    s = replace(s, r"\ue004[^\ue005]*\ue005" => "")
    return inline(ctx, s)
end

"""
La negrita y la cursiva marcadas por `inline` (\\ue030…\\ue031, \\ue032…\\ue033), como markdown: `**…**` y `*…*`; pero
pegadas a una letra o una cifra («\\textbf{R}ed» → «<b>R</b>ed»), en HTML, porque markdeep no las reconoce en mitad de
una palabra y deja los asteriscos (y a veces estropea el resto de la línea).
"""
function estilos_en_palabra(s)
    for (a, b, md, html) in (('', '', "**", "b"), ('', '', "*", "i"))
        re = Regex("(?<=[\\p{L}\\p{N}])$(a)([^$(a)$(b)]*)$(b)|$(a)([^$(a)$(b)]*)$(b)(?=[\\p{L}\\p{N}])")
        s = replace(s, re => m -> "<$html>" * m[nextind(m, 1):prevind(m, lastindex(m))] * "</$html>")
        s = replace(s, Regex("$(a)([^$(a)$(b)]*)$(b)") => m -> md * m[nextind(m, 1):prevind(m, lastindex(m))] * md)
    end
    # (las que quedan sin pareja —una negrita partida entre dos trozos—, como markdown)
    return replace(s, '' => "**", '' => "**", '' => "*", '' => "*")
end

"""
Un término de \\index, apuntado en `ctx.terminos` para la pieza actual: sus niveles («random!random-poisson» →
«random › random-poisson»), con lo que se ve y no la clave de orden («Koch@\\emph{Koch}» → «Koch») y sin su formato de
página («…|textbf», «…|see{…}»); con las comillas de makeindex («"!» es un «!»).
"""
function termino!(ctx, t)
    t = replace(t, r"(?<!\")\|.*$"s => "")
    niveles = String[]
    for n in split(t, r"(?<!\")!")
        n = occursin(r"(?<!\")@", n) ? split(n, r"(?<!\")@"; limit = 2)[2] : n
        n = replace(n, r"\"([!@|\"])" => s"\1")
        n = strip(replace(inline(Contexto(), n), r"[`*]|</?[bi]>" => "", r"\s+" => " "))
        isempty(n) || push!(niveles, n)
    end
    isempty(niveles) || push!(ctx.terminos, (ctx.pieza, join(niveles, " › ")))
    return nothing
end

"Un título sin su punto final («Introducción.» → «Introducción»; los «?» y «!», sí)."
sin_punto(t) = replace(t, r"(?<!\.)\.\s*$" => "")

"""
    ancla(titulo) -> String

El ancla que markdeep da a un título (su función de las anclas, `F` en markdeep2.min.js): en minúsculas, sin lo que no
sea letra, cifra, `_` o espacio («:», «|», «\$», «\\», paréntesis…), sin las palabras «the», «an» y «a», `_` por los
espacios y los caracteres no ASCII codificados («Motivación: la curva de Koch» → «motivaci%C3%B3n_la_curva_de_koch»;
«Convergencia en \$\\mathcal M(X)\$» → «convergencia_en_mathcal_mx»). El título, con sus fórmulas ya devueltas.
"""
function ancla(titulo)
    t = replace(lowercase(titulo), r"[^\p{L}\p{N}_\s]" => "")
    sin = replace(t, r"(^|\s)(?:the|an|a)(?=\s|$)" => s"\1")
    isempty(strip(sin)) || (t = sin)
    t = replace(strip(t), r"\s+" => "_")
    return join([isascii(ch) ? string(ch) : join(["%" * uppercase(string(b; base = 16, pad = 2)) for b in codeunits(string(ch))]) for ch in t])
end

"""
Un \\texttt{…} como `código`. Dentro del código, markdeep no aplica la negrita ni la cursiva: la que envuelve TODO el
código (\\texttt{\\textbf{to}}, ya marcada por `inline`) sale fuera, **`to`** (y no `**to**`, con los asteriscos a la
vista); la que solo cubre una parte se pierde.
"""
const ESTILO_ENTERO = Regex("^([]+)([^]*)([]+)\$")
const MARCA_ESTILO = Regex("[]")
function codigo_en_linea(x)
    m = match(ESTILO_ENTERO, x)
    m !== nothing && length(m[1]) == length(m[3]) && return m[1] * "`" * m[2] * "`" * m[3]
    return "`" * replace(x, MARCA_ESTILO => "") * "`"
end

const LLAVE_ABRE, LLAVE_CIERRA = '\ue010', '\ue011'     # (las llaves de lo que queda sin convertir, a salvo)
"""
Las llaves de los argumentos de lo que queda sin convertir (`\\orden{…}[…]{…}`, también `\\begin{x}` y `\\end{x}` de un
entorno desconocido), cambiadas por LLAVE_ABRE y LLAVE_CIERRA: la limpieza final de `inline` quita las llaves que solo
agrupan, y sin esto dejaba «\\beginlarge» o «\\multicolumn1l». Lo desconocido queda tal cual, para arreglarlo a mano.
"""
function proteger_desconocidos(s)
    c = collect(s); out = IOBuffer(); i = 1
    while i <= length(c)
        if c[i] == '\\' && i < length(c) && isletter(c[i+1])
            j = i + 1
            while j <= length(c) && isletter(c[j]); j += 1; end
            j <= length(c) && c[j] == '*' && (j += 1)
            print(out, String(c[i:j-1]))
            # (sus argumentos, pegados a la orden: […] y {…}, con lo desconocido de dentro también a salvo)
            while j <= length(c) && c[j] in ('{', '[')
                g = c[j] == '{' ? grupo(c, j) : grupo(c, j, '[', ']')
                g === nothing && break
                dentro = proteger_desconocidos(g[1])
                print(out, c[j] == '{' ? LLAVE_ABRE * dentro * LLAVE_CIERRA : "[" * dentro * "]")
                j = g[2]
            end
            i = j; continue
        end
        print(out, c[i]); i += 1
    end
    return String(take!(out))
end

"Los comandos del texto corrido: estilo, enlaces, notas, citas, referencias…"
function inline(ctx, s)
    s = acentos(s)
    # (la negrita y la cursiva, marcadas: al final, ** y * o, pegadas a una letra —\textbf{R}ed—, <b> e <i>)
    for (cmd, a, b) in (("textbf", "", ""), ("textit", "", ""), ("emph", "", ""), ("textsl", "", ""),
                        ("texttt", "`", "`"), ("underline", "", ""), ("textsc", "", ""), ("textrm", "", ""),
                        ("textsf", "", ""), ("textnormal", "", ""), ("mbox", "", ""), ("text", "", ""), ("textup", "", ""))
        # (vacío, \textbf{ } —un espacio de maquetación—: nada; «** **» sería texto)
        s = cambiar_comando(s, cmd, 1, (op, args) -> isempty(strip(args[1])) ? args[1] :
                                                     cmd == "texttt" ? codigo_en_linea(args[1]) : a * args[1] * b; opcional = false)
    end
    s = cambiar_comando(s, "textsuperscript", 1, (op, args) -> "<sup>" * args[1] * "</sup>"; opcional = false)
    s = cambiar_comando(s, "textsubscript", 1, (op, args) -> "<sub>" * args[1] * "</sub>"; opcional = false)
    # (la barra invertida literal, apartada: si no, parecería un comando)
    s = replace(s, r"\\textbackslash(?![A-Za-z])(?:\{\}|[ \t]*)" => _ -> apartar!(ctx, "\\"))
    s = replace(s, r"\\lq\s*\\lq(?![A-Za-z])\s?" => "“", r"\\rq\s*\\rq(?![A-Za-z])\s?" => "”")
    s = replace(s, r"\\lq(?![A-Za-z])\s?" => "‘", r"\\rq(?![A-Za-z])\s?" => "’")
    s = replace(s, r"\\textquotedblleft(?![A-Za-z])(\{\})?\s?" => "“", r"\\textquotedblright(?![A-Za-z])(\{\})?\s?" => "”",
                r"\\textquotedbl(?![A-Za-z])(\{\})?\s?" => "\"")
    s = cambiar_comando(s, "textcolor", 2, (op, args) -> args[2])      # (\textcolor[rgb]{1,0,0}{…}, con su modelo)
    s = cambiar_comando(s, "colorbox", 2, (op, args) -> args[2]; opcional = false)
    s = cambiar_comando(s, "foreignlanguage", 2, (op, args) -> args[2]; opcional = false)
    s = cambiar_comando(s, "enquote", 1, (op, args) -> "«" * args[1] * "»"; opcional = false)
    s = cambiar_comando(s, "url", 1, (op, args) -> "[$(args[1])]($(args[1]))"; opcional = false)
    s = cambiar_comando(s, "href", 2, (op, args) -> "[$(args[2])]($(args[1]))"; opcional = false)
    # las notas: al pie, y las de tufte-book (\marginnote, \sidenote) y \marginpar, al margen; con todos sus
    # [opcionales] (\footnote[][-.5cm]{…}). Una nota que lleva un BLOQUE (un recuadro: \marginnote{\act{…}}) no puede
    # ser una nota en línea: el bloque sale al texto, en su sitio
    # \marginnote y \marginpar (las de tufte, SIN número) van marcadas: si la nota es un párrafo entero, es un bloque
    # !!!side: sin número ni llamada, al margen; si va dentro de una frase, una nota en línea más (con número)
    for cmd in ("footnote", "marginnote", "sidenote", "marginpar")
        sin_numero = cmd in ("marginnote", "marginpar")
        s = cambiar_comando(s, cmd, 1, (op, args) -> occursin(r"(^|\n)[ \t]*!!!", args[1]) ? "\n\n" * strip(args[1], '\n') * "\n\n" :
                                                     sin_numero ? "" * strip(replace(args[1], r"\s*\n\s*" => " ")) * "" :
                                                     " ^[" * strip(replace(args[1], r"\s*\n\s*" => " ")) * "]"; varios = true)
    end
    s = replace(s, r"(?:^|(?<=\n\n))[ \t]*([^]*)[ \t]*(?=\n\n|\n?$)" => m -> "!!!side:\n    " * strip(m, [' ', '\t', '', '']))
    s = replace(s, r"([^]*)" => m -> " ^[" * m[nextind(m, 1):prevind(m, lastindex(m))] * "]")
    # los términos del índice (\index{…}): fuera del texto, pero apuntados (semilla del mapa de conceptos)
    s = cambiar_comando(s, "index", 1, (op, args) -> (termino!(ctx, args[1]); ""); opcional = false)
    s = cambiar_comando(s, "lstdefinelanguage", 2, (op, args) -> "")
    s = replace(s, r"\\[vh]skip\s*[-+]?\d*\.?\d+\s*(cm|mm|pt|in|em|ex|bp|pc|sp)(\s*plus\s*[-+]?\d*\.?\d+\s*[a-z]+)?(\s*minus\s*[-+]?\d*\.?\d+\s*[a-z]+)?" => "",
                r"\\[vh](skip|space)\s*\\fill(?![A-Za-z])" => "")
    # las citas: \cite[p. 3]{a,b} → [@a; @b, p. 3]; \citet{a} → {@a}
    function cita(op, args, en_texto)
        claves = [strip(k) for k in split(args[1], ',') if !isempty(strip(k))]
        foreach(k -> push!(ctx.citas, k), claves)
        dentro = join(["@" * id_ref(k) for k in claves], "; ") * (op === nothing || isempty(strip(op)) ? "" : ", " * strip(op))
        en_texto ? apartar!(ctx, "{" * dentro * "}") : "[" * dentro * "]"
    end
    for cmd in ("citep", "parencite", "cite", "autocite", "Cite", "citealp")
        s = cambiar_comando(s, cmd, 1, (op, args) -> cita(op, args, false))
    end
    for cmd in ("citet", "textcite", "Citet", "citeauthor", "citeyear")
        s = cambiar_comando(s, cmd, 1, (op, args) -> cita(op, args, true))
    end
    # las referencias: se resuelven al final (pueden ir hacia delante)
    for cmd in ("eqref", "autoref", "cref", "Cref", "ref", "pageref", "vref")
        s = cambiar_comando(s, cmd, 1, (op, args) -> "\ue006$(cmd == "eqref" ? "(" : "")$(strip(args[1]))\ue007"; opcional = false)
    end
    s = cambiar_comando(s, "addcontentsline", 3, (op, args) -> ""; opcional = false)
    s = cambiar_comando(s, "rule", 2, (op, args) -> "")
    s = replace(s, r"\\q?quad(?![A-Za-z])\s*" => " ")
    for cmd in QUITAR_CON_DOS
        s = cambiar_comando(s, cmd, 2, (op, args) -> "")
    end
    for cmd in QUITAR_CON_ARGUMENTO
        s = cambiar_comando(s, cmd, 1, (op, args) -> "")
    end
    s = replace(s, RE_QUITAR => "")
    s = replace(s, r"\\(ldots|dots|textellipsis)(?![A-Za-z])(\{\})?" => "…", r"\\LaTeX(?![A-Za-z])(\{\})?" => "LaTeX",
                r"\\TeX(?![A-Za-z])(\{\})?" => "TeX", r"\\today(?![A-Za-z])" => "", r"\\(\\|newline)(\[[^\]]*\])?\s*" => "<br>\n")
    # {\bf …}, {\em …}…; y las llaves que solo agrupan (las de verdad, \{ \}, quedan como &#123; &#125;)
    s = replace(s, r"\{\\(bf|bfseries)\s+([^{}]*)\}" => s"**\2**", r"\{\\(em|it|itshape|sl)\s+([^{}]*)\}" => s"*\2*",
                r"\{\\tt\s+([^{}]*)\}" => s"`\1`")
    # (lo que queda sin convertir, con las llaves de sus argumentos: «\begin{large}», no «\beginlarge»)
    s = proteger_desconocidos(s)
    s = replace(s, r"(?<!\\)[{}]" => "")
    s = tipografia(s)
    s = estilos_en_palabra(s)
    s = replace(s, LLAVE_ABRE => "{", LLAVE_CIERRA => "}")
    # lo que queda con aspecto de comando: sin convertir (se dice en el informe)
    for m in eachmatch(r"\\([A-Za-z]+)", s)
        ctx.sinconvertir["\\" * m[1]] = get(ctx.sinconvertir, "\\" * m[1], 0) + 1
    end
    return s
end

"""
    resolver_referencias(ctx, s, k = ctx.pieza, numeros = Dict()) -> String

Las referencias (\\ref, \\eqref…) de la pieza `k`, ya con todas las etiquetas. En la misma pieza: `[[##etiqueta]]`
(markdeep-plus pone el número), (n) o el enlace a la sección. En OTRA pieza (al dividir el documento en capítulos), un
enlace a su página con el número que tendrá allí (`numeros`: pieza → `numeracion` de su texto); la carpeta de esa página
la pone `enlazar`, cuando se conoce. Una sección que es un capítulo entero: el enlace a su página, con su título.
"""
function resolver_referencias(ctx, s, k = ctx.pieza, numeros = Dict())
    replace(s, r"\ue006(\(?)([^\ue007]*)\ue007" => m -> begin
        x = match(r"\ue006(\(?)([^\ue007]*)\ue007", m)
        l = x[2]
        e = get(ctx.etiquetas, l, nothing)
        otra = get(ctx.donde, l, k)
        pagina = otra == k ? "" : "../" * MARCA_PIEZA[1] * string(otra) * MARCA_PIEZA[2] * "/index.html"
        if e === nothing
            push!(ctx.avisos, "Referencia a una etiqueta que no está en el texto: «$l».")
            return "[[##$(etiqueta(l))]]"
        elseif e[1] == :ecuacion
            return x[1] == "(" ? "($(e[2]))" : string(e[2])
        elseif e[1] == :capitulo
            t = get(ctx.titulos_cap, e[2], "§")
            return e[2] == k ? t : "[$t](../" * MARCA_PIEZA[1] * string(e[2]) * MARCA_PIEZA[2] * "/index.html)"
        elseif e[1] == :seccion
            return "[" * get(ctx.titulos, "$otra|$(e[2])", "§") * "]($pagina#$(e[2]))"
        elseif otra == k
            return "[[##$(e[2])]]"
        else
            n = get(get(numeros, otra, Dict()), e[2], nothing)
            n === nothing && return "[[##$(e[2])]]"
            # (el ancla: la de markdeep-plus para un bloque; la de markdeep para una figura o una tabla)
            a = n[3] ? n[1] * "_" * ancla(e[2]) : "mdp-" * e[2]
            return "[$(n[2])]($pagina#$a)"
        end
    end)
end

"""
    numeracion(md) -> Dict(etiqueta => (tipo, número, nativa))

Los números que markdeep-plus dará en una página a sus bloques numerados (`!!!tipo:#etiqueta`, un contador por tipo)
y markdeep a sus leyendas (`Figura [x]:`, `Tabla [x]:`…), en el orden en que aparecen.
"""
function numeracion(md)
    n = Dict{String, Tuple{String, Int, Bool}}(); cuenta = Dict{String, Int}()
    re = r"(?:^[ \t]*!!![ \t]*([A-Za-z][\w-]*)[ \t]*:[ \t]*#([\p{L}0-9_:\-]*))|(Figura|Tabla|Listado|Diagrama)\s+\[([^\]]+?)\]:"m
    for m in eachmatch(re, md)
        if m[1] !== nothing
            t = lowercase(m[1]); cuenta[t] = get(cuenta, t, 0) + 1
            isempty(m[2]) || (n[m[2]] = (t, cuenta[t], false))
        else
            t = lowercase(m[3]); cuenta["@" * t] = get(cuenta, "@" * t, 0) + 1
            n[m[4]] = (t, cuenta["@" * t], true)
        end
    end
    return n
end

"""
    refs_en_formulas(ctx, md, numeros) -> String

Las referencias que quedan DENTRO de una fórmula (`\$\$… \\text{(ejercicio~\\ref{x})}\$\$`), que no pueden ser un
enlace: su número, en texto (el de la ecuación, o el que markdeep-plus dará al bloque en su página); «?» si no se sabe.
"""
function refs_en_formulas(ctx, md, numeros)
    numero(l, paren) = begin
        e = get(ctx.etiquetas, l, nothing)
        n = e === nothing ? "?" :
            e[1] == :ecuacion ? string(e[2]) :
            e[1] == :bloque ? string(get(get(numeros, get(ctx.donde, l, 0), Dict()), e[2], ("", "?", false))[2]) : "?"
        n == "?" && push!(ctx.avisos, "Referencia dentro de una fórmula sin número: «$l».")
        paren ? "($n)" : n
    end
    replace(md, r"\$\$.*?\$\$|\$[^$\n]+\$"s => f -> replace(f, r"\\(eq)?ref\{([^}]*)\}" => r -> begin
        x = match(r"\\(eq)?ref\{([^}]*)\}", r); numero(strip(x[2]), x[1] !== nothing)
    end))
end

"La marca de la página de otra pieza en un enlace (`../⟨pieza⟩/index.html`), hasta que se conoce su carpeta."
const MARCA_PIEZA = ('', '')

"Las páginas de los enlaces entre capítulos, con su carpeta (`carpetas`: pieza → carpeta); sin ella, la misma página."
function enlazar(md, carpetas)
    re = Regex("\\.\\./" * MARCA_PIEZA[1] * "(\\d+)" * MARCA_PIEZA[2] * "/index\\.html")
    replace(md, re => m -> begin
        c = get(carpetas, parse(Int, match(r"\d+", m).match), "")
        isempty(c) ? "" : "../$c/index.html"
    end)
end

"Los dibujos TikZ que quedan: imágenes (los de las figuras ya se pusieron con su leyenda)."
tikz_sueltos(ctx, s) = replace(s, r"\ue002TIKZ(\d+)\ue003" => m -> "\n\n![](img/" * ctx.tikz[parse(Int, filter(isdigit, m))]["nombre"] * ".svg)\n\n")

"""
    convertir_documento(tex; base, dividir = "capitulos") -> (capitulos::Vector{(id, parte, titulo, texto)}, ctx)

Todo un documento (o un trozo): preámbulo (macros, \\newtheorem, título, librerías de TikZ) y cuerpo, partido en los
capítulos del códice según `dividir`:
  · "capitulos": uno por \\chapter (lo de antes del primero, otro, con el título del documento); \\section → ##.
  · "secciones": uno por \\section, y la jerarquía sube un nivel (\\subsection → ##); cada \\chapter es una PARTE (su
    `parte`), y lo que hay en él antes de su primera sección, un capítulo con su título.
  · "no": todo en uno; los \\chapter, secciones ##, y las \\section un nivel por debajo.
Las referencias de un capítulo a otro son enlaces a su página (con la marca de la pieza: `enlazar` pone su carpeta).
`base`: la carpeta del proyecto (para las imágenes); sin ella, las imágenes se avisan.
"""
function convertir_documento(tex; base = nothing, dividir::AbstractString = "capitulos", bloques = Dict{String, String}())
    dividir in ("capitulos", "secciones", "no") || throw(ArgumentError("dividir: capitulos, secciones o no"))
    ctx = Contexto(; base, bloques)
    tex = replace(tex, "\r\n" => "\n")
    tex = apartar_codigo!(ctx, tex)
    tex = sin_comentarios(tex)
    i = findfirst("\\begin{document}", tex)
    preambulo, cuerpo = i === nothing ? ("", tex) : (tex[1:prevind(tex, first(i))], tex[nextind(tex, last(i)):end])
    j = findfirst("\\end{document}", cuerpo)
    j === nothing || (cuerpo = cuerpo[1:prevind(cuerpo, first(j))])
    ms = merge(macros(cuerpo; con_def = false), macros(preambulo))   # (los def del cuerpo son locales: de un dibujo…)
    ctx.teoremas = teoremas(preambulo * "\n" * cuerpo)
    libs = [strip(x) for m in eachmatch(r"\\usetikzlibrary\{([^}]*)\}", preambulo) for x in split(m[1], ',')]
    ctx.bibliotecas_tikz = join(libs, ",")
    ctx.preambulo_tikz = preambulo_tikz(preambulo)
    # (las definiciones del cuerpo no se convierten: ya se han recogido)
    cuerpo = replace(cuerpo, r"\\(re)?newcommand\*?\s*\{?\\[A-Za-z]+\}?(\[\d\])?(\[[^\]]*\])?\{(?:[^{}]|\{(?:[^{}]|\{[^{}]*\})*\})*\}" => "",
                     r"\\newtheorem\*?\{[^}]+\}(\[[^\]]*\])?\{[^}]+\}(\[[^\]]*\])?" => "", r"\\DeclareMathOperator\*?\s*\{?\\[A-Za-z]+\}?\s*\{[^}]*\}" => "")
    # las macros de recuadro (`bloques`), antes de expandir las demás: \act{…} → \begin{act}…\end{act} (y ese entorno, un
    # bloque !!!); su definición no se usa
    for nombre in keys(ctx.bloques)
        delete!(ms, nombre)
        cuerpo = cambiar_comando(cuerpo, nombre, 1, (op, args) -> "\n\n\\begin{$nombre}" * args[1] * "\\end{$nombre}\n\n"; opcional = false)
    end
    cuerpo = expandir(cuerpo, ms)
    cuerpo = apartar_tikz!(ctx, cuerpo)
    cuerpo = apartar_mates!(ctx, cuerpo)
    titulo_doc = let m = match(r"\\title(\[[^\]]*\])?\{((?:[^{}]|\{[^{}]*\})*)\}", preambulo * cuerpo)
        # (en varias líneas, «Asignatura \ Tema 3. Título»: la última, sin «Tema 3.» ni el punto final)
m === nothing ? "" : sin_punto(replace(strip(last(filter(!isempty, strip.(split(inline(Contexto(), m[2]), r"<br>\n?"))))),
                                       r"^(Tema|Cap[ií]tulo|Chapter|Lecci[oó]n|Unidad)\s+\w+[.:]?\s+"i => ""))
    end
    cuerpo = replace(cuerpo, r"\\(title|author|date|thanks)(\[[^\]]*\])?\{(?:[^{}]|\{[^{}]*\})*\}" => "")
    # Las PIEZAS (cada una, un capítulo del códice): (parte, título, texto en LaTeX, etiqueta del título, camino de secciones)
    # (con sus fórmulas: en el texto ya están apartadas, ⟦n⟧, y un título de capítulo o de parte no pasa por `devolver`)
    titulo_de(t) = replace(devolver(ctx, sin_punto(strip(inline(ctx, t)))), r"\s+" => " ")
    # (las \part solo cuentan al partir por capítulos —cada una, una parte del índice—; si no, se quitan)
    dividir == "capitulos" || (cuerpo = cambiar_comando(cuerpo, "part", 1, (op, args) -> ""; opcional = true))
    capitulos_tex = partir_por(cuerpo, "chapter")
    # (y si el capítulo va numerado: no, el de \chapter* —un prólogo— ni lo de antes del primer \chapter, si los hay)
    piezas = Tuple{String, String, String, String, Vector{String}, Bool}[]
    letras = Dict{Int, String}()                   # los apéndices (los capítulos tras \appendix): pieza → su letra
    if dividir == "secciones"
        # cada \section, un capítulo; cada \chapter, una parte (lo de antes de su primera sección, un capítulo con su título)
        ctx.desplazar = 1
        for (tc, texto, etc, ec) in capitulos_tex
            parte = isempty(tc) ? "" : titulo_de(tc)
            for (k, (ts, ttexto, ets, es)) in enumerate(partir_por(texto, "section"))
                titulo = k > 1 ? titulo_de(ts) : isempty(parte) ? titulo_doc : parte
                push!(piezas, (parte, titulo, ttexto, k == 1 ? etc : ets, String[], !(k == 1 ? ec : es)))
            end
        end
    elseif dividir == "no"
        # todo en uno: los \chapter, secciones (##), y las \section un nivel por debajo
        ctx.desplazar = length(capitulos_tex) > 1 ? -1 : 0
        for (tc, texto, etc, _) in capitulos_tex
            t = isempty(tc) ? "" : titulo_de(tc)
            camino = isempty(t) ? String[] : [ancla(t)]
            isempty(t) || (ctx.titulos["1|" * ancla(t)] = t)
            isempty(etc) || (ctx.etiquetas[etc] = (:seccion, ancla(t)))
            push!(piezas, ("", t, texto, "", camino, true))
        end
    else
        # cada \part, una parte (la de sus capítulos; lo que lleva antes del primero, un capítulo sin número con su título);
        # tras \appendix, los capítulos son apéndices: A, B…
        partes_tex = partir_por(cuerpo, "part")
        apendice = false
        for (tp, ptexto, _, _) in partes_tex
            parte = isempty(tp) ? "" : titulo_de(tp)
            caps = partir_por(ptexto, "chapter")
            for (tc, texto, etc, ec) in caps
                numerado = !ec && !(isempty(tc) && (length(caps) > 1 || length(partes_tex) > 1))
                titulo = !isempty(tc) ? titulo_de(tc) : isempty(parte) ? titulo_doc : parte
                push!(piezas, (parte, titulo, texto, etc, String[], numerado))
                apendice && !isempty(tc) && !ec && (letras[length(piezas)] = string('A' + length(letras)))
                occursin(r"\\appendix(?![A-Za-z])", texto) && (apendice = true)
            end
        end
    end
    # convertir cada pieza (y apuntar en qué pieza está cada etiqueta)
    convertidas = NamedTuple{(:id, :parte, :titulo, :texto, :numerado), Tuple{Int, String, String, String, Bool}}[]
    for (k, (parte, titulo, texto, etq, camino, numerado)) in enumerate(piezas)
        id = dividir == "no" ? 1 : k
        ctx.pieza = id; ctx.titulos_cap[id] = titulo
        ctx.secciones = copy(camino)
        isempty(etq) || dividir == "no" || (ctx.etiquetas[etq] = (:capitulo, id))
        antes = Set(keys(ctx.etiquetas))
        md = convertir(ctx, texto)
        for l in setdiff(keys(ctx.etiquetas), antes); ctx.donde[l] = id; end
        dividir == "no" && !isempty(titulo) && (md = "## $titulo\n\n" * md)
        push!(convertidas, (id = id, parte = parte, titulo = titulo, texto = md, numerado = numerado))
    end
    if dividir == "no"
        t1 = isempty(convertidas) ? titulo_doc : (isempty(convertidas[1].titulo) || length(convertidas) > 1 ? titulo_doc : convertidas[1].titulo)
        convertidas = [(id = 1, parte = "", titulo = t1, texto = join([c.texto for c in convertidas], "\n\n"), numerado = true)]
    end
    # las piezas vacías (lo de antes de la primera sección, si no hay nada), fuera; quien enlazaba a una, a la siguiente
    vacia(c) = isempty(strip(replace(devolver(ctx, c.texto), r"\s|<br>|\\label\{[^}]*\}" => "")))
    vacias = Set(c.id for c in convertidas if vacia(c))
    convertidas = [c for c in convertidas if !(c.id in vacias)]
    for (l, e) in ctx.etiquetas
        if e[1] == :capitulo && e[2] in vacias
            siguiente = findfirst(c -> c.id > e[2], convertidas)
            siguiente === nothing || (ctx.etiquetas[l] = (:capitulo, convertidas[siguiente].id))
        end
    end
    # las referencias, ya con los números de cada pieza (para las que van de una a otra)
    numeros = Dict(c.id => numeracion(devolver(ctx, c.texto)) for c in convertidas)
    capitulos = [(id = c.id, parte = c.parte, titulo = c.titulo, numerado = c.numerado, letra = get(letras, c.id, ""),
                  texto = limpiar_blancos(refs_en_formulas(ctx, devolver(ctx, tikz_sueltos(ctx, resolver_referencias(ctx, c.texto, c.id, numeros))), numeros)))
                 for c in convertidas]
    return capitulos, ctx
end

"""
    partir_por(texto, comando) -> [(título, texto, etiqueta, estrella)]

Un texto en LaTeX partido por un comando de título (`chapter`, `section`; con estrella o título corto): cada trozo, con
el título de su comando, el `\\label` que lo sigue y si llevaba estrella (`\\chapter*{Prólogo}`: sin número). El
primero, sin título: lo de antes del primer comando.
"""
function partir_por(texto, comando)
    trozos = Tuple{String, String, String, Bool}[]
    c = collect(texto); actual = ""; etq = ""; ultimo = 1; i = 1; estrella = false
    cmd = collect("\\" * comando); n = length(cmd)
    while i <= length(c)
        if c[i] == '\\' && i + n - 1 <= length(c) && c[i:i+n-1] == cmd && (i + n > length(c) || !isletter(c[i+n]))
            k = i + n
            con_estrella = k <= length(c) && c[k] == '*'
            con_estrella && (k += 1)
            _, args, j = argumentos(c, k, 1)
            if length(args) == 1
                push!(trozos, (actual, String(c[ultimo:i-1]), etq, estrella))
                actual = String(strip(args[1])); etq = ""; estrella = con_estrella
                l = match(r"^\s*\\label\{([^}]*)\}", String(c[j:min(end, j + 120)]))
                if l !== nothing
                    etq = l[1]; j += length(l.match)
                end
                ultimo = j; i = j; continue
            end
        end
        i += 1
    end
    push!(trozos, (actual, String(c[ultimo:end]), etq, estrella))
    return trozos
end

"La clave de una cita como id del registro (minúsculas, cifras, _ y -; empieza por letra): «Hausdorff1919» → «hausdorff1919»."
function id_ref(k)
    i = replace(lowercase(Unicode.normalize(strip(k); stripmark = true)), r"[^a-z0-9_-]+" => "-")
    return occursin(r"^[a-z]", i) ? i : "r" * i
end

# ══ BibTeX → el registro de referencias (CSL-JSON) ═════════════════════════════════════════════════════════════════════
const TIPOS_BIB = Dict("article" => "article-journal", "book" => "book", "inproceedings" => "paper-conference",
                       "conference" => "paper-conference", "incollection" => "chapter", "inbook" => "chapter",
                       "phdthesis" => "thesis", "mastersthesis" => "thesis", "techreport" => "report", "misc" => "article",
                       "online" => "webpage", "manual" => "book", "unpublished" => "manuscript")
limpiar_bib(s) = strip(replace(tipografia(acentos(s)), r"[{}]" => "", r"\s+" => " "))
"Las entradas de un .bib: clave → (tipo, campos)."
function leer_bib(texto)
    entradas = Dict{String, Tuple{String, Dict{String, String}}}()
    c = collect(texto)
    for m in eachmatch(r"@(\w+)\s*\{\s*([^,\s]+)\s*,", texto)
        lowercase(m[1]) in ("comment", "string", "preamble") && continue
        i = length(collect(texto[1:prevind(texto, m.offset)])) + 1
        k = i + length(collect(m.match)) - 1
        while k > i && c[k] != '{'; k -= 1; end
        g = grupo(c, k); g === nothing && continue
        campos = Dict{String, String}()
        resto = collect(g[1]); j = findfirst(==(','), resto); j === nothing && continue
        j += 1
        while j <= length(resto)
            j = saltar_espacios(resto, j)
            mm = match(r"^([A-Za-z_-]+)\s*=\s*", String(resto[j:min(end, j + 40)]))
            mm === nothing && break
            j += length(mm.match)
            if resto[j] == '{'
                gg = grupo(resto, j); gg === nothing && break
                campos[lowercase(mm[1])] = gg[1]; j = gg[2]
            elseif resto[j] == '"'
                f = findnext(==('"'), resto, j + 1); f === nothing && break
                campos[lowercase(mm[1])] = String(resto[j+1:f-1]); j = f + 1
            else
                f = something(findnext(==(','), resto, j), length(resto) + 1)
                campos[lowercase(mm[1])] = strip(String(resto[j:f-1])); j = f
            end
            j = saltar_espacios(resto, j)
            j <= length(resto) && resto[j] == ',' && (j += 1)
        end
        entradas[m[2]] = (lowercase(m[1]), campos)
    end
    return entradas
end
"«Apellido, Nombre and Nombre Apellido» → [{family, given}]."
function autores(s)
    lista = Dict{String, String}[]
    for a in split(s, r"\s+and\s+")
        a = limpiar_bib(a)
        isempty(a) && continue
        if occursin(',', a)
            f, g = strip.(split(a, ','; limit = 2)); push!(lista, Dict("family" => f, "given" => g))
        else
            p = split(a); push!(lista, length(p) == 1 ? Dict("family" => p[1]) : Dict("family" => p[end], "given" => join(p[1:end-1], " ")))
        end
    end
    return lista
end
"Una entrada de BibTeX como referencia del registro (sin revisar: la verifica el autor en «Referencias»)."
function csl(clave, tipo, campos)
    r = objeto("id" => id_ref(clave), "type" => get(TIPOS_BIB, tipo, "article"))
    haskey(campos, "author") && (r["author"] = autores(campos["author"]))
    haskey(campos, "editor") && (r["editor"] = autores(campos["editor"]))
    haskey(campos, "title") && (r["title"] = limpiar_bib(campos["title"]))
    for (b, k) in (("journal", "container-title"), ("journaltitle", "container-title"), ("booktitle", "container-title"),
                   ("publisher", "publisher"), ("school", "publisher"), ("institution", "publisher"), ("volume", "volume"),
                   ("number", "issue"), ("edition", "edition"), ("doi", "DOI"), ("url", "URL"), ("isbn", "ISBN"), ("note", "note"))
        haskey(campos, b) && !haskey(r, k) && (r[k] = limpiar_bib(campos[b]))
    end
    haskey(campos, "pages") && (r["page"] = replace(limpiar_bib(campos["pages"]), r"\s*[–—-]+\s*" => "-"))
    # (la edición, en CSL, es el número: «2nd», «Second», «2.ª» → «2»; el estilo pone «2.ª ed.». Lo que no es un ordinal,
    # «Summer 2021» de una enciclopedia, se queda)
    if haskey(r, "edition")
        e = lowercase(strip(r["edition"]))
        palabras = Dict("first" => "1", "second" => "2", "third" => "3", "fourth" => "4", "fifth" => "5", "sixth" => "6",
                        "primera" => "1", "segunda" => "2", "tercera" => "3", "cuarta" => "4", "quinta" => "5")
        m = match(r"^(\d+)\s*(st|nd|rd|th|\.?\s*ª|\.?\s*º|\.?\s*a|\.?\s*o|\.)?(\s*(ed\.?|edition|edición))?$", e)
        p = match(r"^(\w+)(\s*(ed\.?|edition|edición))?$", e)
        r["edition"] = m !== nothing ? String(m[1]) : p !== nothing && haskey(palabras, p[1]) ? palabras[p[1]] : r["edition"]
    end
    año = something(get(campos, "year", nothing), (d = get(campos, "date", ""); isempty(d) ? nothing : first(d, 4)), "")
    m = match(r"\d{4}", año)
    m === nothing || (r["issued"] = Dict("date-parts" => [[parse(Int, m.match)]]))
    r["nota_revision"] = "Importada de BibTeX (clave «$clave»): verifícala."
    r["revisado"] = false
    return r
end

"""
Una entrada de thebibliography («R. Cawley y R. D. Mauldin, *Título*, Adv. Math. 92 (1992), 196–236.») como referencia
del registro: lo que se puede leer de ella (autores, título, año, páginas) y el texto entero en su nota, sin revisar.
"""
function csl_bibitem(clave, texto)
    r = objeto("id" => id_ref(clave), "type" => "article")
    m = match(r"^(.*?),\s*\*(.+?)\*\s*,?\s*(.*)$"s, texto)
    if m === nothing
        # Sin título en cursiva («P. G. Barrientos, F. H. Ghane y D. Malicet, On the chaos game…, preprint, …»): los
        # autores son los trozos que empiezan por iniciales; el título, el trozo siguiente.
        trozos = split(texto, r",\s+")
        k = findfirst(t -> !occursin(r"^(?:\p{Lu}[\p{Ll}]?\.\s*-?\s*)+\p{L}", strip(t)), trozos)
        if k !== nothing && k > 1 && k < length(trozos) + 1
            m = (join(trozos[1:k-1], ", "), trozos[k], join(trozos[k+1:end], ", "))
        end
    end
    if m !== nothing
        r["author"] = [let p = split(strip(a)); length(p) == 1 ? Dict("family" => p[1]) : Dict("family" => p[end], "given" => join(p[1:end-1], " ")) end
                       for a in split(replace(m[1], r"\s*\((?:eds?|coords?)\.?\)" => ""), r"\s*(?:,\s*|\s+y\s+|\s+and\s+|\s*&\s*)") if !isempty(strip(a))]
        occursin(r"\((?:eds?|coords?)\.?\)", m[1]) && (r["editor"] = r["author"]; delete!(r, "author"))
        r["title"] = strip(m[2])
        resto = strip(m[3], [' ', '.'])
        p = match(r"^(.*?)\s*\((\d{4})\)", resto)
        if p !== nothing && !isempty(strip(p[1]))
            r["type"] = "article-journal"
            v = match(r"^(.*?)[,\s]+(\d+)$", strip(p[1]))           # «Adv. Math. 92» → revista y volumen
            v === nothing ? (r["container-title"] = strip(p[1])) : (r["container-title"] = v[1]; r["volume"] = v[2])
        elseif occursin(r"(?i)\b(ed\.|editorial|press|verlag|springer|wiley|cambridge|oxford|dover|academic)\b", resto)
            r["type"] = "book"
        end
        pg = match(r"(\d+)\s*[–—-]+\s*(\d+)\s*$", resto)
        pg === nothing || (r["page"] = pg[1] * "-" * pg[2])
    end
    a = something(match(r"\((1[5-9]\d\d|20\d\d)\)", texto),             # (el año entre paréntesis; si no, uno suelto,
                  match(r"(?<![\d.:/])(1[5-9]\d\d|20\d\d)(?!\d|\.\d)", texto), # nunca el de «arXiv:1506.07101»)
                  Some(nothing))
    a === nothing || (r["issued"] = Dict("date-parts" => [[parse(Int, a[1])]]))
    r["nota_revision"] = "Importada de LaTeX (thebibliography, clave «$clave»): «$texto». Verifícala."
    r["revisado"] = false
    return r
end

"Lo del preámbulo que necesitan los dibujos TikZ: colores (\\definecolor, \\colorlet) y estilos (\\tikzset, \\tikzstyle)."
function preambulo_tikz(preambulo)
    lineas = String[]
    c = collect(preambulo)
    for m in eachmatch(r"\\(definecolor|colorlet|tikzset|tikzstyle)\b", preambulo)
        i = length(collect(preambulo[1:prevind(preambulo, m.offset)])) + 1
        n = m[1] == "definecolor" ? 3 : m[1] == "colorlet" ? 2 : m[1] == "tikzset" ? 1 : 0
        if n == 0
            f = findnext(==('\n'), c, i); push!(lineas, String(c[i:something(f, length(c) + 1)-1]))
        else
            _, args, j = argumentos(c, i + length(m.match), n; opcional = false)
            length(args) == n && push!(lineas, String(c[i:j-1]))
        end
    end
    return join(unique(lineas), "\n")
end

# ══ TikZ → SVG (tikz.mjs: TikZJax en Chrome) ═══════════════════════════════════════════════════════════════════════════
"El SVG que ocupa el sitio de un dibujo que no se ha podido convertir (con su número y su leyenda en la página)."
svg_pendiente(nombre) = """<svg xmlns="http://www.w3.org/2000/svg" width="420" height="90" viewBox="0 0 420 90" data-sin-convertir="1">
<rect x="1" y="1" width="418" height="88" rx="8" fill="#fff8e6" stroke="#c9a227" stroke-dasharray="6 4"/>
<text x="210" y="38" text-anchor="middle" font-family="sans-serif" font-size="15" fill="#6b5200">Dibujo TikZ sin convertir</text>
<text x="210" y="62" text-anchor="middle" font-family="monospace" font-size="13" fill="#6b5200">su código: img/$(replace(nombre, ".svg" => ".tex"))</text>
</svg>
"""

"Estado de la conversión de dibujos en segundo plano (para el panel): en_marcha, hechos, fallidos, total, capitulos."
const ESTADO = Dict{String, Any}("en_marcha" => false, "hechos" => 0, "fallidos" => 0, "total" => 0, "capitulos" => String[])

"""
    hacer_tikz(trabajos, bibliotecas, preambulo) -> número de SVG hechos

`trabajos`: [(código del tikzpicture, ruta del .svg)]. Escribe al lado de cada .svg su fuente (.tex), los convierte con
tikz.mjs (varios a la vez) y, en el sitio de los que no salen, deja un SVG que lo dice. Lleva la cuenta en ESTADO.
"""
function hacer_tikz(trabajos, bibliotecas, preambulo)
    isempty(trabajos) && return 0
    for (codigo, svg) in trabajos
        mkpath(dirname(svg)); write(replace(svg, r"\.svg$" => ".tex"), codigo * "\n")
        rm(svg; force = true)
    end
    lista = tempname() * ".json"
    write(lista, JSON.json([Dict("codigo" => c, "salida" => s, "bibliotecas" => bibliotecas, "preambulo" => preambulo) for (c, s) in trabajos]))
    hechos = 0
    try
        open(`node $(joinpath(@__DIR__, "tikz.mjs")) $lista`) do io
            for l in eachline(io)
                if startswith(l, "✓")
                    hechos += 1; ESTADO["hechos"] += 1
                elseif startswith(l, "✗")
                    ESTADO["fallidos"] += 1
                end
            end
        end
    catch
    end
    rm(lista; force = true)
    for (_, s) in trabajos
        isfile(s) || write(s, svg_pendiente(basename(s)))
    end
    return hechos
end

"""
Los dibujos que quedaron SIN CONVERTIR en un capítulo (su SVG provisional), otra vez: p. ej., tras corregir su .tex.
"""
function rehacer_tikz(raiz, carpeta; bibliotecas = "calc", preambulo = "")
    img = joinpath(raiz, "Temas", carpeta, "img")
    pendientes = [(read(joinpath(img, f), String), joinpath(img, replace(f, ".tex" => ".svg"))) for f in readdir(img)
                  if occursin(r"^tikz-\d+\.tex$", f) && (!isfile(joinpath(img, replace(f, ".tex" => ".svg"))) ||
                                                        occursin("data-sin-convertir", read(joinpath(img, replace(f, ".tex" => ".svg")), String)))]
    return (hechos = hacer_tikz(pendientes, bibliotecas, preambulo), total = length(pendientes))
end

"Lanza los dibujos en segundo plano (el panel responde enseguida; ESTADO dice cómo van)."
function tikz_en_segundo_plano(trabajos, bibliotecas, preambulo, capitulos)
    ESTADO["en_marcha"] && throw(ArgumentError("ya se están convirtiendo dibujos de otra importación: espera a que acabe"))
    merge!(ESTADO, Dict("en_marcha" => true, "hechos" => 0, "fallidos" => 0, "total" => length(trabajos), "capitulos" => capitulos))
    @async try
        hacer_tikz(trabajos, bibliotecas, preambulo)
    finally
        ESTADO["en_marcha"] = false
    end
end

"Lo que dice el informe de los dibujos convertidos ahora."
function aviso_tikz!(ctx, hechos, total)
    total == 0 && return
    hechos == total && return push!(ctx.avisos, (total == 1 ? "El dibujo TikZ, convertido" : "Los $total dibujos TikZ, convertidos") *
" a SVG (su código, al lado: img/tikz-N.tex).")
    push!(ctx.avisos, "$hechos de $total dibujos TikZ convertidos a SVG. Los demás muestran «Dibujo TikZ sin convertir» " *
                      "(muy grandes para TikZJax, o con algo que no tiene: pgfplots…; sin Node o Chrome, ninguno): su código está " *
                      "en img/tikz-N.tex; corrígelo y vuelve a intentarlo, o haz la figura de otra forma.")
end

# ══ El informe ════════════════════════════════════════════════════════════════════════════════════════════════════════
function informe(ctx)
    r = copy(ctx.avisos)
    if !isempty(ctx.sinconvertir)
        lista = sort(collect(ctx.sinconvertir); by = x -> -x[2])
        push!(r, "Sin convertir (se han dejado tal cual): " * join(["$(k)$(v > 1 ? " ×$v" : "")" for (k, v) in first(lista, 25)], ", ") *
                 (length(lista) > 25 ? "…" : ""))
    end
    return unique(r)
end

# ══ Desde el panel ════════════════════════════════════════════════════════════════════════════════════════════════════
"""
Un TROZO de LaTeX para el editor (al cursor del capítulo `carpeta`): {texto, informe}. Sus dibujos TikZ se hacen SVG en
la carpeta de imágenes del capítulo (con números que no choquen con los que ya tiene); sus imágenes, no (no vienen con el
texto: se avisa).
"""
function fragmento(raiz, carpeta, tex)
    rel = ruta_pagina(raiz, carpeta)              # (un capítulo u otra página del códice: herramientas/comun/paginas.jl)
    isfile(joinpath(raiz, rel)) || throw(ArgumentError("no existe el capítulo $carpeta"))
    capitulos, ctx = convertir_documento(String(tex); dividir = "no")
    texto = isempty(capitulos) ? "" : enlazar(capitulos[1].texto, Dict{Int, String}())
    img = joinpath(raiz, dirname(rel), "img")
    usados = isdir(img) ? [parse(Int, m[1]) for f in readdir(img) for m in (match(r"^tikz-(\d+)\.", f),) if m !== nothing] : Int[]
    desde = isempty(usados) ? 0 : maximum(usados)
    texto = replace(texto, r"img/tikz-(\d+)\.svg" => m -> "img/tikz-$(parse(Int, match(r"\d+", m).match) + desde).svg")
    trabajos = [(t["codigo"], joinpath(img, "tikz-$(k + desde).svg")) for (k, t) in enumerate(ctx.tikz)]
    hechos = hacer_tikz(trabajos, ctx.bibliotecas_tikz, ctx.preambulo_tikz)
    aviso_tikz!(ctx, hechos, length(trabajos))
    isempty(trabajos) || registrar_imagenes!(raiz, carpeta, last.(trabajos); tikz = true)
    isempty(ctx.citas) || bib_al_registro!(raiz, ctx, nothing)
    return objeto("texto" => texto, "informe" => informe(ctx))
end

"Registra en img/creditos.json las imágenes nuevas de un capítulo, pendientes de revisar (de dónde salen, su licencia)."
function registrar_imagenes!(raiz, carpeta, ficheros; tikz = false)
    f = joinpath(raiz, "img", "creditos.json")
    reg = isfile(f) ? leer_json(f) : Objeto()
    autor = string(dato(configuracion_libro(raiz), "libro", "autor", ""))
    pagina = ruta_pagina(raiz, carpeta)                 # (Temas/<carpeta>/index.html, u otra página del códice)
    base = isempty(dirname(pagina)) ? "" : dirname(pagina) * "/"
    for p in ficheros
        clave = base * "img/" * basename(p)
        haskey(reg, clave) && continue
        reg[clave] = objeto("tipo" => tikz ? "diagrama" : "figura_libro", "origen" => tikz ? "propia" : "", "autor" => tikz ? autor : "",
                            "fuente" => tikz ? "img/" * replace(basename(p), ".svg" => ".tex") * " (TikZ)" : "importada de LaTeX",
                            "licencia" => "", "accion" => tikz ? "mantener" : "", "nota" => tikz ? "Dibujo TikZ convertido a SVG al importar de LaTeX." :
                            "Importada de LaTeX: di de dónde sale y su licencia.", "revisado" => tikz,
                            "paginas" => [pagina], "contexto" => Any[])
    end
    mkpath(dirname(f))
    escribir_texto(f * ".tmp", json_texto(reg; sangria = 1) * "\n"); reemplazar_fichero(f * ".tmp", f)
end

"Las citas del texto, al registro de referencias: las del .bib que no estén ya (sin revisar). Devuelve las que faltan."
function bib_al_registro!(raiz, ctx, bib)
    f = joinpath(raiz, "Bibliografia", "referencias.json")
    reg = isfile(f) ? leer_json(f) : objeto("descripcion" => "Las referencias del libro, en CSL-JSON.", "referencias" => Any[])
    hay = Set(string(r["id"]) for r in reg["referencias"])
    faltan, nuevas = String[], 0
    for k in sort(collect(ctx.citas))
        id_ref(k) in hay && continue
        if bib !== nothing && haskey(bib, k)
            push!(reg["referencias"], csl(k, bib[k]...)); nuevas += 1
        else
            if haskey(ctx.bibitems, k)
                push!(reg["referencias"], csl_bibitem(k, devolver(ctx, ctx.bibitems[k]))); nuevas += 1
            else
                push!(faltan, k)
            end
        end
    end
    if nuevas > 0
        mkpath(dirname(f))
        Main.ComunBibliografia.escribir_json_bib(f, reg; io = devnull)
        push!(ctx.avisos, "$nuevas referencias de la bibliografía añadidas al registro, sin revisar: verifícalas en «Herramientas → Referencias».")
    end
    isempty(faltan) || push!(ctx.avisos, "Citas sin referencia en el registro (añádelas en «Referencias»): " * join(["$k (@$(id_ref(k)))" for k in faltan], ", ") * ".")
    return faltan
end

"Los caracteres en que latin9 (ISO-8859-15) difiere de latin1 (ISO-8859-1)."
const LATIN9 = Dict{UInt8, Char}(0xA4 => '€', 0xA6 => 'Š', 0xA8 => 'š', 0xB4 => 'Ž', 0xB8 => 'ž', 0xBC => 'Œ', 0xBD => 'œ', 0xBE => 'Ÿ')

"""
    leer_tex(fichero; latin9 = false) -> (texto, convertido)

Un .tex como texto: en UTF-8 si lo es; si no, leído como latin1 (o latin9: los .tex antiguos con
`\\usepackage[latin1]{inputenc}` o `[latin9]`), y `convertido` lo dice.
"""
function leer_tex(fichero; latin9::Bool = false)
    b = read(fichero)
    s = String(copy(b))
    isvalid(s) && return (s, false)
    return (String([latin9 && haskey(LATIN9, x) ? LATIN9[x] : Char(x) for x in b]), true)
end

"""
El documento principal de un proyecto (el .tex con \\documentclass o \\begin{document}), con sus \\input e \\include dentro.
Los ficheros que no están en UTF-8 se leen como latin1 (o latin9, si el documento lo declara en inputenc) y se apuntan
en `convertidos`.
"""
function leer_proyecto(fichero; convertidos = String[])
    carpeta = dirname(fichero)
    principal_txt, conv = leer_tex(fichero)
    latin9 = occursin(r"\\usepackage\[[^\]]*\b(latin9|latin0|iso-8859-15)\b[^\]]*\]\{inputenc\}"i, principal_txt)
    latin9 && conv && ((principal_txt, conv) = leer_tex(fichero; latin9))
    conv && push!(convertidos, basename(fichero))
    function incluir(texto, profundidad = 0)
        profundidad > 8 && return texto
        replace(texto, r"\\(input|include|subfile)\{([^}]*)\}" => m -> begin
            x = match(r"\\(input|include|subfile)\{([^}]*)\}", m)
            p = joinpath(carpeta, x[2])
            isfile(p) || (p *= ".tex")
            isfile(p) || return m
            t, c = leer_tex(p; latin9)
            c && push!(convertidos, relpath(p, carpeta))
            incluir(replace(t, "\r\n" => "\n"), profundidad + 1)
        end)
    end
    return incluir(principal_txt), carpeta
end
"El aviso del informe de los ficheros leídos como latin1/latin9."
aviso_codificacion(convertidos) = isempty(convertidos) ? nothing :
    "$(length(convertidos)) ficheros no estaban en UTF-8 y se han leído como latin1 (ISO-8859-1/15): " *
    join(first(convertidos, 8), ", ") * (length(convertidos) > 8 ? "…" : ".") * " Comprueba las tildes en el resultado."

"El .tex principal de una carpeta: el que tiene \\documentclass (o el único)."
function principal(carpeta)
    texs = [joinpath(d, f) for (d, _, fs) in walkdir(carpeta) for f in fs if endswith(lowercase(f), ".tex")]
    isempty(texs) && throw(ArgumentError("no hay ningún .tex"))
    i = findfirst(p -> occursin("\\documentclass", leer_tex(p)[1]), texs)
    return i === nothing ? (length(texs) == 1 ? texs[1] : texs[findfirst(p -> basename(p) == "principal.tex", texs) |> x -> x === nothing ? 1 : x]) : texs[i]
end

"""
Las macros y entornos de recuadro del códice que se importan como bloques: `[importar] bloques` en libro.toml (p. ej.
`bloques = { act = "actividad" }`: \\act{…} → `!!!actividad:#`, «Actividad 3»). Ninguno si no lo dice.
"""
function bloques_del_libro(raiz)
    b = try
        dato(configuracion_libro(raiz), "importar", "bloques", Dict())
    catch
        Dict()
    end
    return Dict{String, String}(string(k) => string(v) for (k, v) in b)
end

"Los términos de \\index de cada pieza: [(término, veces)], en el orden en que aparecen por primera vez."
function terminos_por_pieza(ctx)
    r = Dict{Int, Vector{Pair{String, Int}}}()
    for (p, t) in ctx.terminos
        l = get!(r, p, Pair{String, Int}[])
        i = findfirst(x -> x.first == t, l)
        i === nothing ? push!(l, t => 1) : (l[i] = t => l[i].second + 1)
    end
    return r
end

"""
Los términos de \\index de los capítulos importados, a `Mapa/terminos_importados.json` (página del capítulo,
`Temas/<carpeta>/index.html` → [{termino, veces}]: con la ruta, «Renombrar la carpeta» de «Contenido» la cambia también
aquí): la semilla del mapa de conceptos (no se publica). Un capítulo ya apuntado se sustituye.
"""
function terminos_al_registro!(raiz, ctx, carpetas)
    isempty(ctx.terminos) && return
    f = joinpath(raiz, "Mapa", "terminos_importados.json")
    reg = isfile(f) ? leer_json(f) :
          objeto("descripcion" => "Los términos del índice (\\index) de los capítulos importados de LaTeX, con las veces que " *
                                  "aparecen, por la página de cada capítulo: semilla para el mapa de conceptos. Lo escribe " *
                                  "herramientas/importar/latex.jl; no se publica.",
                 "capitulos" => Objeto())
    n = 0
    for (p, l) in sort(collect(terminos_por_pieza(ctx)); by = first)
        haskey(carpetas, p) || continue
        reg["capitulos"]["Temas/$(carpetas[p])/index.html"] = [objeto("termino" => t, "veces" => v) for (t, v) in l]
        n += length(l)
    end
    n == 0 && return
    mkpath(dirname(f))
    escribir_texto(f * ".tmp", json_texto(reg; sangria = 1) * "\n"); reemplazar_fichero(f * ".tmp", f)
    push!(ctx.avisos, "$n términos del índice (\\index) apuntados en Mapa/terminos_importados.json, por capítulo: una semilla " *
                      "para el mapa de conceptos.")
end

"""
    importar(raiz, fichero; dividir = "capitulos", parte = nothing, titulo = "") -> {capitulos, partes, informe}

Un .tex (o un .zip con el proyecto: el .tex principal, sus \\input, imágenes y .bib) como capítulos NUEVOS del códice,
en la parte `parte` (su número, desde 0; si no, la última). `dividir` (ver `convertir_documento`): "capitulos" (uno por
\\chapter; cada \\part, una parte NUEVA del índice, tras la elegida; los de tras \\appendix, apéndices con su letra),
"secciones" (uno por \\section; cada \\chapter, una parte NUEVA del índice, tras la elegida) o "no" (todo en uno);
`true`/`false`, como "capitulos"/"no". La carpeta de cada capítulo sale de su título, con `prefijo` delante (p.
ej. "T1_"); si ya existe, numerada (_2, _3…). Copia sus imágenes y hace SVG sus dibujos TikZ; sus referencias van al
registro (las del .bib, sin revisar).
"""
function importar(raiz, fichero; dividir = "capitulos", parte = nothing, titulo = "", prefijo = "", segundo_plano::Bool = false,
                  bloques = nothing)
    dividir = dividir === true ? "capitulos" : dividir === false ? "no" : String(dividir)
    # (las macros y entornos de recuadro → bloques: los dados o, si no, los de libro.toml, [importar] bloques)
    bloques = bloques !== nothing ? bloques : bloques_del_libro(raiz)
    prefijo = String(strip(prefijo))
    occursin(r"^([A-Za-z][A-Za-z0-9_]{0,19})?$", prefijo) ||
        throw(ArgumentError("prefijo de las carpetas: hasta 20 letras sin tilde, números y «_», empezando por una letra"))
    origen = fichero
    tmp = nothing
    if endswith(lowercase(fichero), ".zip")
        tmp = mktempdir()
        ok = success(pipeline(`tar -xf $fichero -C $tmp`; stdout = devnull, stderr = devnull)) ||
             success(pipeline(`unzip -q $fichero -d $tmp`; stdout = devnull, stderr = devnull))
        ok || throw(ArgumentError("no se ha podido abrir el zip"))
        origen = principal(tmp)
    end
    try
        convertidos = String[]
        tex, carpeta = leer_proyecto(origen; convertidos)
        capitulos, ctx = convertir_documento(tex; base = carpeta, dividir, bloques)
        a = aviso_codificacion(convertidos); a === nothing || pushfirst!(ctx.avisos, a)
        isempty(capitulos) && throw(ArgumentError("el documento no tiene texto que importar"))
        dividir == "no" && !isempty(titulo) && (capitulos = [merge(capitulos[1], (titulo = titulo,))])
        bibs = [joinpath(d, f) for (d, _, fs) in walkdir(carpeta) for f in fs if endswith(lowercase(f), ".bib")]
        bib = Dict{String, Tuple{String, Dict{String, String}}}()
        for b in bibs; merge!(bib, leer_bib(read(b, String))); end
        isempty(ctx.citas) || bib_al_registro!(raiz, ctx, bib)
        # las partes: la elegida (o la última) y, tras ella, una nueva por cada \part (al dividir por capítulos) o cada
        # \chapter (al dividir por secciones)
        indice = Indice.leer_indice(raiz)
        isempty(indice["partes"]) && throw(ArgumentError("el índice no tiene partes: crea antes una en la página «Contenido»"))
        p0 = parte isa Integer && 0 <= parte < length(indice["partes"]) ? parte : length(indice["partes"]) - 1
        nuevas = unique([c.parte for c in capitulos if !isempty(c.parte)])
        for (k, t) in enumerate(nuevas)
            insert!(indice["partes"], p0 + 1 + k, objeto("titulo" => t, "capitulos" => Any[]))
        end
        isempty(nuevas) || Indice.guardar(raiz, indice)
        parte_de(c) = isempty(c.parte) ? p0 : p0 + findfirst(==(c.parte), nuevas)
        # primero, todos los capítulos (para saber sus carpetas: las referencias de uno a otro las necesitan). Cada carpeta,
        # de su título (con el prefijo); si ya existe, o la lleva otro capítulo de esta importación (dos «Introducción»),
        # numerada: Introduccion_2, _3… Todas se eligen antes de crear ninguna, así que una importación no se queda a medias.
        creados, dibujos = Any[], Tuple{String, String}[]
        nombre_doc = splitext(basename(origen))[1]
        carpetas = Dict{Int, String}()
        titulos = String[]
        usadas = Set{String}()
        for (k, cap) in enumerate(capitulos)
            t = isempty(cap.titulo) ? (isempty(titulo) ? nombre_doc : titulo) * (length(capitulos) > 1 ? " ($k)" : "") : cap.titulo
            base = first(prefijo * Capitulos.carpeta_para(t), 56)
            c, n = base, 2
            while ispath(joinpath(raiz, "Temas", c)) || lowercase(c) in usadas
                c = "$(base)_$n"; n += 1
            end
            Capitulos.comprobar_nombre(c)
            push!(usadas, lowercase(c)); carpetas[cap.id] = c; push!(titulos, t)
        end
        renombradas = [carpetas[cap.id] for (k, cap) in enumerate(capitulos)
                       if carpetas[cap.id] != first(prefijo * Capitulos.carpeta_para(titulos[k]), 56)]
        isempty(renombradas) || push!(ctx.avisos, "Carpetas numeradas porque su nombre ya existía: $(join(renombradas, ", ")) " *
                                                  "(se pueden cambiar en «Contenido», menú «⋯ → Renombrar la carpeta…»).")
        for (k, cap) in enumerate(capitulos)
            Capitulos.nuevo(raiz, Dict{String, Any}("titulo" => titulos[k], "carpeta" => carpetas[cap.id],
                                                    "descripcion" => "Importado de LaTeX", "parte" => parte_de(cap),
                                                    "numerado" => cap.numerado, "letra" => cap.letra))
        end
        sin_numero = [titulos[k] for (k, cap) in enumerate(capitulos) if !cap.numerado]
        isempty(sin_numero) || push!(ctx.avisos, "Sin número en el índice (\\chapter* o lo de antes del primer capítulo): " *
                                                 join(sin_numero, ", ") * ".")
        terminos_al_registro!(raiz, ctx, carpetas)
        for (k, cap) in enumerate(capitulos)
            t, c = titulos[k], carpetas[cap.id]
            md = enlazar(cap.texto, carpetas)
            dir = joinpath(raiz, "Temas", c)
            # las imágenes y los dibujos que usa ESTE capítulo
            img = joinpath(dir, "img")
            usadas = unique(f -> f["nombre"], [f for f in ctx.figuras if get(f, "pieza", string(cap.id)) == string(cap.id) &&
                                                                       occursin("img/" * f["nombre"], md)])
            isempty(usadas) || mkpath(img)
            foreach(f -> cp(f["origen"], joinpath(img, f["nombre"]); force = true), usadas)
            isempty(usadas) || registrar_imagenes!(raiz, c, [joinpath(img, f["nombre"]) for f in usadas])
            mios = [(x["codigo"], joinpath(img, x["nombre"] * ".svg")) for x in ctx.tikz if occursin("img/" * x["nombre"] * ".svg", md)]
            append!(dibujos, mios)
            isempty(mios) || registrar_imagenes!(raiz, c, last.(mios); tikz = true)
            refs = occursin(r"[\[{]@", md) ? "\n\n## Referencias\n\n<div class=\"referencias\" data-lecturas=\"\"></div>\n" : "\n"
            escribir_texto(joinpath(dir, "index.html"), Capitulos.cabecera(raiz) * "\n# $t\n\n" * md * refs)
            push!(creados, objeto("carpeta" => c, "titulo" => t))
        end
        # los dibujos TikZ, al final (todos a la vez): ahora o, desde el panel, en segundo plano
        if segundo_plano && !isempty(dibujos)
            tikz_en_segundo_plano(dibujos, ctx.bibliotecas_tikz, ctx.preambulo_tikz, [c["carpeta"] for c in creados])
            push!(ctx.avisos, "$(length(dibujos)) dibujos TikZ: se están convirtiendo a SVG en segundo plano (de unos segundos a " *
                              "un par de minutos cada uno); mientras, la página muestra un hueco en su lugar.")
        else
            aviso_tikz!(ctx, hacer_tikz(dibujos, ctx.bibliotecas_tikz, ctx.preambulo_tikz), length(dibujos))
        end
        return objeto("ok" => true, "capitulos" => creados, "partes" => nuevas, "informe" => informe(ctx), "dibujos" => length(dibujos))
    finally
        tmp === nothing || rm(tmp; recursive = true, force = true)
    end
end

"""
    regenerar(raiz, fichero, carpetas; dividir = "capitulos", bloques = nothing, segundo_plano = false) -> {capitulos, informe}

VUELVE A IMPORTAR un documento ya importado, con el importador corregido, SOBRE los capítulos que creó: `carpetas`, en el
orden en que salieron (aunque se hayan renombrado después en «Contenido»). Es el paso «mejorar el importador y regenerar»
de una migración (herramientas/importar/DE_LATEX_A_CODICE.md), mientras nadie haya editado los textos a mano. Cada texto
anterior va a `_antiguos/Temas/<carpeta>/`; el título de la página (su línea «# …») se conserva; las imágenes se copian de
nuevo y las nuevas entran en el registro; el índice, las carpetas y los demás registros no se tocan. Si el documento da
ahora otro número de capítulos, no se toca nada.
"""
function regenerar(raiz, fichero, carpetas::AbstractVector; dividir = "capitulos", bloques = nothing, segundo_plano::Bool = false)
    bloques = bloques !== nothing ? bloques : bloques_del_libro(raiz)
    convertidos = String[]
    tex, carpeta = leer_proyecto(fichero; convertidos)
    capitulos, ctx = convertir_documento(tex; base = carpeta, dividir = String(dividir), bloques)
    a = aviso_codificacion(convertidos); a === nothing || pushfirst!(ctx.avisos, a)
    length(capitulos) == length(carpetas) ||
        throw(ArgumentError("el documento da ahora $(length(capitulos)) capítulos y se importaron $(length(carpetas)): " *
                            "no se puede regenerar sobre ellos (retíralos en «Contenido» e impórtalo de nuevo)"))
    for c in carpetas
        isfile(joinpath(raiz, "Temas", c, "index.html")) || throw(ArgumentError("no existe el capítulo Temas/$c"))
    end
    nombres = Dict{Int, String}(cap.id => String(carpetas[k]) for (k, cap) in enumerate(capitulos))
    if !isempty(ctx.citas)
        bib = Dict{String, Tuple{String, Dict{String, String}}}()
        for b in [joinpath(d, f) for (d, _, fs) in walkdir(carpeta) for f in fs if endswith(lowercase(f), ".bib")]
            merge!(bib, leer_bib(read(b, String)))
        end
        bib_al_registro!(raiz, ctx, bib)
    end
    terminos_al_registro!(raiz, ctx, nombres)
    hechos, dibujos = Any[], Tuple{String, String}[]
    for cap in capitulos
        c = nombres[cap.id]
        dir = joinpath(raiz, "Temas", c)
        pagina = joinpath(dir, "index.html")
        antes = read(pagina, String)
        m = match(r"^# .*$"m, antes)
        titulo = m === nothing ? "# " * cap.titulo : String(m.match)
        cp(pagina, Capitulos.en_antiguos(raiz, joinpath("Temas", c, "index.html")))
        md = enlazar(cap.texto, nombres)
        img = joinpath(dir, "img")
        usadas = unique(f -> f["nombre"], [f for f in ctx.figuras if get(f, "pieza", string(cap.id)) == string(cap.id) &&
                                                                   occursin("img/" * f["nombre"], md)])
        isempty(usadas) || mkpath(img)
        foreach(f -> cp(f["origen"], joinpath(img, f["nombre"]); force = true), usadas)
        isempty(usadas) || registrar_imagenes!(raiz, c, [joinpath(img, f["nombre"]) for f in usadas])
        mios = [(x["codigo"], joinpath(img, x["nombre"] * ".svg")) for x in ctx.tikz if occursin("img/" * x["nombre"] * ".svg", md)]
        append!(dibujos, mios)
        isempty(mios) || registrar_imagenes!(raiz, c, last.(mios); tikz = true)
        refs = occursin(r"[\[{]@", md) ? "\n\n## Referencias\n\n<div class=\"referencias\" data-lecturas=\"\"></div>\n" : "\n"
        escribir_texto(pagina * ".tmp", Capitulos.cabecera(raiz) * "\n" * titulo * "\n\n" * md * refs)
        reemplazar_fichero(pagina * ".tmp", pagina)
        push!(hechos, objeto("carpeta" => c, "titulo" => cap.titulo))
    end
    push!(ctx.avisos, "Textos regenerados sobre los $(length(hechos)) capítulos; los anteriores, en _antiguos/Temas/<carpeta>/.")
    if segundo_plano && !isempty(dibujos)
        tikz_en_segundo_plano(dibujos, ctx.bibliotecas_tikz, ctx.preambulo_tikz, [h["carpeta"] for h in hechos])
        push!(ctx.avisos, "$(length(dibujos)) dibujos TikZ: se están convirtiendo a SVG en segundo plano.")
    else
        aviso_tikz!(ctx, hacer_tikz(dibujos, ctx.bibliotecas_tikz, ctx.preambulo_tikz), length(dibujos))
    end
    return objeto("ok" => true, "capitulos" => hechos, "informe" => informe(ctx), "dibujos" => length(dibujos))
end

"""
    probar(fichero; dividir = "capitulos", bloques = Dict()) -> {capitulos: [{titulo, numerado, parte, letra, lineas}], informe}

La conversión SIN escribir nada (como `latex.jl documento.tex` sin `--importar`), para el paso «Probar el importador» de
una migración: qué capítulos saldrían y el informe de lo que no ha sabido convertir.
"""
function probar(fichero; dividir = "capitulos", bloques = Dict{String, String}())
    convertidos = String[]
    tex, carpeta = leer_proyecto(fichero; convertidos)
    caps, ctx = convertir_documento(tex; base = carpeta, dividir = String(dividir), bloques)
    a = aviso_codificacion(convertidos); a === nothing || pushfirst!(ctx.avisos, a)
    isempty(ctx.terminos) || push!(ctx.avisos, "$(length(unique(last.(ctx.terminos)))) términos distintos del índice (\\index); " *
                                               "al importar, se apuntan en Mapa/terminos_importados.json.")
    return objeto("capitulos" => [objeto("titulo" => c.titulo, "numerado" => c.numerado, "parte" => c.parte, "letra" => c.letra,
                                         "lineas" => count(==('\n'), c.texto) + 1) for c in caps],
                  "informe" => informe(ctx))
end

end # module

if abspath(PROGRAM_FILE) == (@__FILE__)
    isempty(ARGS) && (println("uso: latex.jl documento.tex [--dividir capitulos|secciones|no] [--prefijo T1_] [--bloque macro=tipo]… [--importar <códice>] | --tikz <códice> <capítulo>"); exit(2))
    dividir = let k = findfirst(==("--dividir"), ARGS); k === nothing || k == length(ARGS) ? "capitulos" : ARGS[k+1] end
    # --bloque act=actividad (varias veces): la macro o el entorno de recuadro \act{…} → !!!actividad:#
    bloques_arg = Dict{String, String}(split(ARGS[k+1], '='; limit = 2)[1] => split(ARGS[k+1], '='; limit = 2)[2]
                                       for k in findall(==("--bloque"), ARGS) if k < length(ARGS) && occursin('=', ARGS[k+1]))
    if ARGS[1] == "--tikz"                     # latex.jl --tikz <códice> <capítulo> [bibliotecas] [preámbulo.tex]
        r = ImportarLatex.rehacer_tikz(abspath(ARGS[2]), ARGS[3]; bibliotecas = get(ARGS, 4, "calc"),
                                       preambulo = length(ARGS) >= 5 ? read(ARGS[5], String) : "")
        println("$(r.hechos) de $(r.total) dibujos convertidos")
    elseif "--importar" in ARGS
        k = findfirst(==("--importar"), ARGS)
        kp = findfirst(==("--prefijo"), ARGS)
        prefijo = kp === nothing || kp == length(ARGS) ? "" : ARGS[kp+1]
        r = ImportarLatex.importar(k < length(ARGS) ? abspath(ARGS[k+1]) : pwd(), ARGS[1]; dividir, prefijo,
                                   bloques = isempty(bloques_arg) ? nothing : bloques_arg)
        isempty(r["partes"]) || println("Partes nuevas: ", join(r["partes"], ", "))
        println("Capítulos: ", join([c["titulo"] * " (" * c["carpeta"] * ")" for c in r["capitulos"]], ", "))
        foreach(x -> println("  · ", x), r["informe"])
    else
        convertidos = String[]
        tex, carpeta = ImportarLatex.leer_proyecto(ARGS[1]; convertidos)
        caps, ctx = ImportarLatex.convertir_documento(tex; base = carpeta, dividir, bloques = bloques_arg)
        a = ImportarLatex.aviso_codificacion(convertidos); a === nothing || pushfirst!(ctx.avisos, a)
        carpetas = Dict(c.id => "capitulo-$(c.id)" for c in caps)
        for c in caps
            println("═══ ", isempty(c.parte) ? "" : "[$(c.parte)] ", c.titulo, isempty(c.letra) ? "" : " (apéndice $(c.letra))", c.numerado ? "" : " (sin número)",
                    " (capitulo-$(c.id)) ═══\n", ImportarLatex.enlazar(c.texto, carpetas), "\n")
        end
        isempty(ctx.terminos) || push!(ctx.avisos, "$(length(unique(last.(ctx.terminos)))) términos distintos del índice (\\index); " *
                                                   "al importar, se apuntan en Mapa/terminos_importados.json.")
        println("── Informe ──"); foreach(x -> println("  · ", x), ImportarLatex.informe(ctx))
    end
end
