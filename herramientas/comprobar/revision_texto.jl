#=
revision_texto.jl — comprobaciones MECÁNICAS del texto de las páginas (sin modelo de lenguaje), antes de una revisión a
fondo (en Julia desde PLAN_SISTEMA_JULIA.md, F4: hace lo mismo que revision_texto.py)

    julia --project=Julia/Servidor herramientas/comprobar/revision_texto.jl                 (todas las páginas)
    julia --project=Julia/Servidor herramientas/comprobar/revision_texto.jl Optimizacion    (las que lo tengan en la ruta)

Busca lo que las demás herramientas no ven y que se puede detectar sin entender el texto:

  1. CIFRAS QUE NO CUADRAN: números con 2 o más decimales en el texto o en las fórmulas de una página con bloques
     ejecutables que no salen (redondeados a esos decimales) en ninguna de sus salidas guardadas ni en su código.
  2. FUNCIONES QUE NO EXISTEN: `nombre(` en el código en línea del texto que no es de ninguna librería del libro (índice
     de la ayuda emergente, md/ayuda_julia.js), ni de Julia, ni se define en los bloques de la página. Se ignoran los
     predicados de Prolog (argumentos en mayúscula) y las funciones de una letra.
  3. CAPÍTULOS POR NÚMERO («capítulo 7», «tema 3»): el libro los cita por su nombre (salvo los de otros libros).
  4. PUNTO DECIMAL: el libro usa la coma (0,5 en el texto; 0{,}5 en las fórmulas).
  5. «satisfacible» (se escribe «satisfactible»).

Es una lista de CANDIDATOS para revisar a mano: no corrige nada. (Los nombres de Julia los da este mismo proceso.)
=#
isdefined(Main, :Comun) || Base.include(Main, joinpath(@__DIR__, "..", "comun", "Comun.jl"))

module RevisionTexto

using Main.Comun
using JSON, LinearAlgebra, Random, Statistics, Printf

const VALLA = r"^\s*(~{3,}|`{3,})(.*)$"
const NUMERO = r"(?<![\w.,{}])(\d+)(?:\.|,|\{,\})(\d+)(?![\w]|\.\d|,\d|\{,\}\d)"
const SEP = Sys.iswindows() ? "\\" : "/"

leer_js(ruta) = (t = read(ruta, String); JSON.parse(rstrip(rstrip(t[findfirst('{', t):end]), ';')))
nombres_de_julia() = Set(string(n) for m in (Base, Core, LinearAlgebra, Random, Statistics, Printf) for n in names(m))

function paginas(raiz)
    temas = joinpath(raiz, "Temas")
    ps = isdir(temas) ? sort(["Temas" * SEP * d * SEP * "index.html" for d in readdir(temas) if !startswith(d, ".") && isfile(joinpath(temas, d, "index.html"))]) : String[]
    append!(ps, [replace(p, '/' => SEP) for p in ("index.html", "Julia/index.html", "Julia/empieza.html",
                                                  "Julia/Proyectos/index.html", "Compl/Ejercicios/index.html")])
    return [p for p in ps if isfile(joinpath(raiz, p))]   # (otro libro puede no tener alguna)
end

"[(línea, texto)] de la prosa (sin bloques de código) y la lista de bloques de código."
function partes(texto)
    prosa, bloques, valla, buf = Tuple{Int, String}[], String[], nothing, String[]
    for (n, l) in enumerate(split(texto, '\n'))
        m = match(VALLA, l)
        if m !== nothing && valla === nothing
            valla, buf = m[1], String[]
        elseif m !== nothing && valla !== nothing && m[1][1] == valla[1] && isempty(strip(m[2]))
            push!(bloques, join(buf, "\n"))
            valla = nothing
        elseif valla !== nothing
            push!(buf, l)
        else
            push!(prosa, (n, String(l)))
        end
    end
    return prosa, bloques
end

numeros_de(texto) = [parse(Float64, m[1] * "." * m[2]) for m in eachmatch(r"(\d+)\.(\d+)", texto)]

"¿Sale el número (con esos decimales) en las salidas o el código, tal cual o redondeado?"
function cuadra(entero, decimales, numeros, texto_plano)
    x = parse(Float64, entero * "." * decimales)
    occursin(entero * "." * decimales, texto_plano) && return true
    d = length(decimales)
    return any(v -> abs(round(v; digits = d) - x) < 10.0^-(d + 3), numeros)
end

texto_valor(v) = v isa AbstractString ? v : v === nothing ? "None" : texto_python(v)

function revisar(raiz = RAIZ_SISTEMA, filtro = ""; io = stdout)
    ayuda = leer_js(joinpath(raiz, "md", "ayuda_julia.js"))
    de_libreria = Set(keys(ayuda["nombres"]))
    de_julia = nombres_de_julia()
    informe = Dict(k => Any[] for k in ("cifras", "funciones", "capitulos", "punto", "satisfacible"))
    for p in paginas(raiz)
        rel = replace(p, '\\' => '/')
        occursin(filtro, rel) || continue
        prosa, bloques = partes(replace(read(joinpath(raiz, p), String), "\r\n" => "\n", "\r" => "\n"))
        codigo = join(bloques, "\n")
        salidas = ""
        s = joinpath(raiz, p[1:end-5] * ".salidas.js")
        if isfile(s)
            for b in leer_js(s)["bloques"]
                r = something(get(b, "resultado", nothing), Objeto())
                salidas *= "\n" * texto_valor(get(r, "salida", "")) * texto_valor(get(r, "valor", "")) * json_texto(get(r, "consola", ""))
            end
        end
        numeros = numeros_de(salidas * "\n" * codigo)
        definidos = Set(m[1] for m in eachmatch(r"([A-Za-z_][\w!]*)\s*\(", codigo))
        for (n, l) in prosa
            sin_html = replace(l, r"<[^>]*>" => " ")                      # (atributos como style="width:18.6%")
            sin_codigo = replace(sin_html, r"`[^`]*`" => " ")
            sin_enlaces = replace(sin_codigo, r"\]\([^)]*\)" => "]")       # (rutas y URL)
            # (y las citas: su localizador, «{@sutton2018, ejemplo 6.6}», no es un decimal)
            sin_enlaces = replace(sin_enlaces, r"\{@[^}]*\}|\[@[^\]]*\]" => " ")
            # 1. Cifras (solo en páginas con salidas guardadas)
            if !isempty(salidas)
                for m in eachmatch(NUMERO, sin_enlaces)
                    length(m[2]) >= 2 && !cuadra(m[1], m[2], numeros, salidas * codigo) && push!(informe["cifras"], (rel, n, m.match))
                end
            end
            # 2. Funciones citadas en el código en línea
            for c in eachmatch(r"`([^`]+)`", l), f in eachmatch(r"(?<![\w.])([a-z_][\w!]*)\(([^)]*)", c[1])
                nombre, args = f[1], f[2]
                (length(nombre) == 1 || nombre in de_libreria || nombre in de_julia || nombre in definidos) && continue
                (occursin(r"^\s*(_|[A-Z])", args) || (!occursin('_', nombre) && !occursin('!', nombre))) && continue   # Prolog, o una palabra suelta
                push!(informe["funciones"], (rel, n, nombre))
            end
            # 3. Capítulos por número (salvo los de otros libros: «capítulo 7 de {@...}», «(…, cap. 7)»)
            for m in eachmatch(r"\b(?:[Cc]apítulo|[Tt]ema)s?\s+\d+", sin_codigo)
                fin = m.offset + ncodeunits(m.match)
                siguiente = first(SubString(sin_codigo, fin), 80)
                occursin(r"@|\*[^*]+\*|de \[", siguiente) || push!(informe["capitulos"], (rel, n, m.match))
            end
            # 4. Punto decimal (en el texto y en las fórmulas), salvo números de sección («sección 4.7»)
            for m in eachmatch(r"(?<![\w.\\/:%])\d+\.\d+(?![\w.%])", sin_enlaces)
                antes_ = SubString(sin_enlaces, 1, prevind(sin_enlaces, m.offset))
                antes = last(antes_, 12)
                occursin(r"(?i)secci[oó]n\s*$|versi[oó]n\s*$|Julia\s*$|PDDL\s*$|MD\s*$|markdeep\s*$", antes) && continue
                push!(informe["punto"], (rel, n, m.match))
            end
            # 5. Ortografía acordada
            occursin(r"(?i)satisfacible", sin_codigo) && push!(informe["satisfacible"], (rel, n, "satisfacible"))
        end
    end
    titulos = ["cifras" => ta("Cifras del texto que no salen en las salidas ni en el código"),
               "funciones" => ta("Funciones citadas que no existen (ni en las librerías, ni en Julia, ni en la página)"),
               "capitulos" => ta("Capítulos citados por número"), "punto" => ta("Punto decimal (el libro usa coma)"),
               "satisfacible" => ta("«satisfacible» (se escribe «satisfactible»)")]
    for (k, titulo) in titulos
        lista = informe[k]
        println(io, "\n=== $titulo: $(length(lista))")
        if k == "punto"                     # (son muchos: por página, con las líneas)
            por = Pair{String, Vector{Int}}[]
            for (rel, n, _) in lista
                i = findfirst(x -> x.first == rel, por)
                i === nothing ? push!(por, rel => [n]) : push!(por[i].second, n)
            end
            for (rel, ns) in sort(por; by = x -> -length(x.second))           # (estable, como sorted)
                lineas = sort(unique(ns))
                println(io, "  ", ta("{pagina}: {n} (líneas {lineas})"; pagina = rel, n = length(ns),
                                     lineas = join(first(lineas, 12), ", ") * (length(lineas) > 12 ? " …" : "")))
            end
        else
            for (rel, n, x) in lista
                println(io, "  $rel:$n  $x")
            end
        end
    end
end

main(args) = (revisar(RAIZ_SISTEMA, isempty(args) ? "" : args[1]); 0)

end # module RevisionTexto

abspath(PROGRAM_FILE) == (@__FILE__) && exit(RevisionTexto.main(ARGS))
