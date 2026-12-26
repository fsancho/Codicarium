#=
portal/motor/portada.jl — LO DE LA PORTADA de una biblioteca de códices (pestaña Bibliotheca), para generar.jl: el campo
de conceptos (dónde va cada punto), sus datos y el estante de los códices. La portada es de tres capas: una pregunta con
su buscador y el campo; «Pruébalo», unas piezas que se tocan (pruebalo.jl); y los códices, en grupos.

Lo propio de cada biblioteca, en su portada.toml (todo es opcional): los textos, los ejemplos del buscador, los grupos
de códices (sin grupos, por su primera área) y, de cada códice, su nombre corto y su frase. Los códices se nombran por su
título y los conceptos por su id en el mapa de su códice; lo que ya no exista se salta, y se dice. En otro idioma, una
tabla con su código en cada bloque ([portada.en], [grupo.en]…).

Los datos van en dos ficheros, para que la página se vea enseguida: portada.json (los nombres, su sitio, los requisitos y
los capítulos) y definiciones.json (las definiciones y sus direcciones, que se piden después). Las fórmulas de los conceptos
van dos veces: en texto corriente (sin_latex), para el campo y el buscador, y con su LaTeX, para dibujarlas (recursos/formulas.js).
=#

const PALETA = ["#1d3a5f", "#8b1e1e", "#a87415", "#3f6b4f", "#6d4a73", "#2f7486", "#8a4b2f", "#6f7a1f", "#a8436f", "#5560b5", "#5b6470", "#b8501c"]   # (la misma de index-rerum.html)
const GRIEGAS = Dict("Delta" => "Δ", "lambda" => "λ", "mu" => "μ", "alpha" => "α", "beta" => "β", "gamma" => "γ", "delta" => "δ", "sigma" => "σ",
                     "Sigma" => "Σ", "varepsilon" => "ε", "epsilon" => "ε", "omega" => "ω", "Omega" => "Ω", "pi" => "π", "Pi" => "Π", "phi" => "φ",
                     "varphi" => "φ", "Phi" => "Φ", "theta" => "θ", "rho" => "ρ", "tau" => "τ", "to" => "→", "rightarrow" => "→", "leq" => "≤", "le" => "≤",
                     "geq" => "≥", "ge" => "≥", "neq" => "≠", "infty" => "∞", "ldots" => "…", "dots" => "…", "cdots" => "…", "cdot" => "·", "times" => "×",
                     "in" => "∈", "circ" => "∘", "cup" => "∪", "cap" => "∩", "subset" => "⊂", "sum" => "Σ", "models" => "⊨", "vdash" => "⊢", "neg" => "¬",
                     "land" => "∧", "wedge" => "∧", "lor" => "∨", "vee" => "∨", "forall" => "∀", "exists" => "∃", "mid" => "|", "sqrt" => "√", "nu" => "ν", "int" => "∫", "iint" => "∬", "bigcup" => "⋃", "bigcap" => "⋂",
                     "setminus" => "∖", "emptyset" => "∅", "ne" => "≠", "partial" => "∂", "sim" => "∼", "notin" => "∉", "pm" => "±", "ell" => "ℓ", "mapsto" => "↦",
                     "Lambda" => "Λ", "Gamma" => "Γ", "psi" => "ψ", "Psi" => "Ψ", "eta" => "η", "chi" => "χ", "zeta" => "ζ", "approx" => "≈", "supset" => "⊃",
                     "subsetneq" => "⊊", "subseteq" => "⊆", "colon" => ":", "sharp" => "♯", "langle" => "⟨", "rangle" => "⟩", "Rightarrow" => "⇒", "asymp" => "≍",
                     "downarrow" => "↓", "equiv" => "≡", "nabla" => "∇", "simeq" => "≃", "leftrightarrow" => "↔")
const FUNCIONES = Set(["dim", "log", "ln", "exp", "lim", "max", "min", "sup", "inf", "limsup", "liminf", "sin", "cos", "tan", "det", "arg", "gcd"])   # (con su nombre)

const FRACCION = r"\\[dt]?frac\s*(\{[^{}]*\}|\\[a-zA-Z]+|\w)\s*(\{[^{}]*\}|\\[a-zA-Z]+|\w)"
"Un texto con fórmulas de LaTeX, legible sin dibujarlas (`\$f_c(z)=z^2\$` → f_c(z)=z^2)."
function sin_latex(s)
    f = function (m)
        x = replace(chop(m; head = 1, tail = 1), "\\{" => "\u27e6", "\\}" => "\u27e7", r"\\[,;:! ]" => " ")   # (las llaves que se ven)
        x = replace(x, r"\\(?:mathcal|mathbb|mathbf|text|mathrm|operatorname)\s*\{?(\w+)\}?" => s"\1")
        fraccion(w) = (p = match(FRACCION, w); en(q) = (q = strip(q, ['{', '}']); occursin(r"[-+ /]", q) ? "(" * q * ")" : q); en(p[1]) * "/" * en(p[2]))
        for _ in 1:3; x = replace(x, FRACCION => fraccion); end                                   # (también unas dentro de otras)
        x = replace(x, r"\\[a-zA-Z]+" => function (w)
            n = w[2:end]
            n in FUNCIONES ? n * " " : get(GRIEGAS, n, "")
        end)
        x = replace(x, r"\b(dim|lim|limsup|liminf|max|min|sup|inf|log) (?=[_^({⟦])" => s"\1", r" {2,}" => " ")
        return strip(replace(x, r"[{}\\]" => "", "\u27e6" => "{", "\u27e7" => "}"))
    end
    return strip(replace(replace(string(s), r"\$[^$]+\$" => f), "`" => "", "**" => ""))
end

const FORMULA = r"\$[^$]+\$"
"Lo que lleva fórmulas de un concepto del índice (`n`, `c`, `d`, `a`), en texto corriente; vacío si no lleva ninguna."
function en_llano(c)
    t = Dict{String, Any}(k => sin_latex(c[k]) for k in ("n", "c", "d") if occursin(FORMULA, c[k]))
    any(a -> occursin(FORMULA, a), c["a"]) && (t["a"] = sin_latex.(c["a"]))
    return t
end

"""
`s` hasta `n` letras, cortado entre palabras y nunca dentro de una fórmula (que cuenta por lo que ocupa en texto corriente,
no por su LaTeX).
"""
function hasta_palabra(s, n)
    s = strip(replace(string(s), r"\s+" => " "))
    largo(x) = length(sin_latex(x))
    largo(s) <= n && return s
    salida, van = "", 0
    for m in eachmatch(r"\s*(?:\$[^$]+\$|[^\s$]|\$)+", s)                 # (una palabra, con las fórmulas que lleve pegadas)
        van += largo(m.match) + startswith(m.match, " ")
        van > n - 1 && !isempty(salida) && break
        salida *= m.match
    end
    return replace(salida, r"[\s,;:(]+$" => "") * "…"
end

"""
    en_anillo(ronda, central, radio) -> Matrix (3 × códices)

El centro de cada códice: `central`, en medio; los de `ronda`, en ese orden, alrededor, cada uno con el arco que pide su
radio.
"""
function en_anillo(ronda, central, radio)
    centros = zeros(3, length(radio))
    total = sum(radio[l] + 1.2 for l in ronda; init = 0.0)
    angulo = 0.80π                                      # (el primero, abajo a la izquierda)
    for (k, l) in enumerate(ronda)
        paso = 2π * (radio[l] + 1.2) / total
        k > 1 && (angulo += paso / 2)
        d = max(radio[central] + radio[l] + 1.0, total / 2π * 1.7)
        centros[:, l] = [d * cos(angulo), 0.92d * sin(angulo), 0.22d * (isodd(k) ? 1 : -1)]
        angulo += paso / 2
    end
    return centros
end

"""
    orden_del_anillo(orden, radio, comparten) -> Vector{Int}

En qué orden van los códices alrededor del central (`orden[1]`): el que hace más cortas, en total, las líneas entre los que
comparten conceptos. Se parte de uno grande y uno pequeño por turnos, y se cambian dos de sitio, o se le da la vuelta a un
tramo, mientras mejore. El más grande de ellos se queda el primero: así el dibujo no gira al entrar un códice.
"""
function orden_del_anillo(orden, radio, comparten)
    resto = orden[2:end]; ronda = Int[]
    while !isempty(resto); push!(ronda, popfirst!(resto)); isempty(resto) || push!(ronda, pop!(resto)); end
    function largo(r)
        c = en_anillo(r, orden[1], radio)
        return sum(comparten[a, b] * hypot(c[1, a] - c[1, b], c[2, a] - c[2, b]) for a in r, b in r if a < b; init = 0.0)
    end
    mejor = largo(ronda); mejora = true
    while mejora
        mejora = false
        for i in 2:length(ronda)-1, j in i+1:length(ronda), vuelta in (false, true)
            otra = copy(ronda)
            vuelta ? reverse!(otra, i, j) : ((otra[i], otra[j]) = (otra[j], otra[i]))
            l = largo(otra)
            l < mejor - 1e-9 && ((ronda, mejor, mejora) = (otra, l, true))
        end
    end
    return ronda
end

"""
    disposicion(libro, req, puentes) -> Vector{NTuple{3, Float64}}

El sitio de cada concepto en el campo (en una bola de radio 1): el códice más grande en el centro y los demás
alrededor, cada uno con el hueco que pide su tamaño y cerca de los que más conceptos comparten con él; dentro, los requisitos atraen y los conceptos se separan. Siempre
sale igual con los mismos mapas (el azar es propio: el de Julia cambia de una versión a otra).
"""
function disposicion(libro::Vector{Int}, req::Vector{Vector{Tuple{Int, Bool}}}, puentes)
    n = length(libro)
    n == 0 && return NTuple{3, Float64}[]
    nl = maximum(libro)
    radio = [0.42 * sqrt(count(==(l), libro)) + 0.6 for l in 1:nl]
    orden = sortperm(radio; rev = true)
    comparten = zeros(nl, nl)                            # (cuántos conceptos enlazan cada dos códices)
    for (i, j, _) in puentes; a, b = libro[i], libro[j]; comparten[a, b] += 1; comparten[b, a] += 1; end
    centros = en_anillo(orden_del_anillo(orden, radio, comparten), orden[1], radio)
    semilla = Ref(7)                                     # (un Ref: así `p` tiene tipo conocido y el bucle va deprisa)
    azar() = (semilla[] = semilla[] * 16807 % 2147483647; semilla[] / 2147483647 - 0.5)
    p = Float64[centros[k, libro[i]] + 1.2radio[libro[i]] * azar() for k in 1:3, i in 1:n]
    v, f = zeros(3, n), zeros(3, n)
    vueltas = clamp(round(Int, 260 * (3000 / n)^2), 60, 260)
    for t in 1:vueltas
        fill!(f, 0.0)
        @inbounds for i in 1:n-1, j in i+1:n
            x, y, z = p[1, i] - p[1, j], p[2, i] - p[2, j], p[3, i] - p[3, j]
            q = x * x + y * y + z * z + 0.05
            q > 30 && continue
            c = 0.32 / q
            f[1, i] += x * c; f[2, i] += y * c; f[3, i] += z * c
            f[1, j] -= x * c; f[2, j] -= y * c; f[3, j] -= z * c
        end
        for i in 1:n, (j, fuerte) in req[i], k in 1:3
            e = (p[k, j] - p[k, i]) * (fuerte ? 0.05 : 0.025); f[k, i] += e; f[k, j] -= e
        end
        for (i, j, _) in puentes, k in 1:3
            e = (p[k, j] - p[k, i]) * 0.012; f[k, i] += e; f[k, j] -= e
        end
        for i in 1:n, k in 1:3
            f[k, i] += (centros[k, libro[i]] - p[k, i]) * 0.03
            v[k, i] = (v[k, i] + f[k, i] * (1 - t / (vueltas + 10))) * 0.6
            p[k, i] += clamp(v[k, i], -1, 1)
        end
    end
    medio = [(maximum(p[k, :]) + minimum(p[k, :])) / 2 for k in 1:3]
    p .-= medio
    m = max(maximum(sqrt(sum(abs2, p[:, i])) for i in 1:n), 1e-9)
    return [(p[1, i] / m, p[2, i] / m, p[3, i] / m) for i in 1:n]
end

"""
    campo(indice, mapas) -> (; posicion, req, puntos, definiciones)

Lo del campo, a partir del índice de conceptos (indice_conceptos): `posicion`, (título del códice, id) → su sitio en la
lista (desde 0); `req`, los requisitos de cada uno; y los datos de los dos ficheros.
"""
function campo(indice, mapas)
    C = indice["conceptos"]
    titulos = [t for (t, _, _) in mapas]
    enteras = Dict((l - 1, string(c["id"])) => string(something(get(c, "descripcion", nothing), "")) for (l, (_, _, m)) in enumerate(mapas) for c in get(m, "conceptos", Any[]))
    donde = Dict((c["l"], string(c["id"])) => i for (i, c) in enumerate(C))
    req = [Tuple{Int, Bool}[] for _ in C]
    for (i, c) in enumerate(C), r in c["r"]
        j = get(donde, (c["l"], string(lstrip(r, '~'))), 0)
        j == 0 || j == i || push!(req[i], (j, !startswith(r, "~")))
    end
    puentes = [(donde[(e["a"][1], e["a"][2])], donde[(e["b"][1], e["b"][2])], e["tipo"] == "mismo") for e in indice["enlaces"]]
    sitio = disposicion(Int[c["l"] + 1 for c in C], req, puentes)
    capitulos = unique((c["l"], c["c"]) for c in C)
    cap = Dict(k => i - 1 for (i, k) in enumerate(capitulos))
    r3(x) = round(x; digits = 3)
    puntos = [Any[sin_latex(c["n"]), c["l"], cap[(c["l"], c["c"])], join(sin_latex.(c["a"]), "|"), r3.(sitio[i])...] for (i, c) in enumerate(C)]
    # (la definición en texto corriente y, si ella o el nombre llevan fórmulas, los dos con ellas: los dibuja formulas.js)
    definiciones = map(C) do c
        d = hasta_palabra(replace(get(enteras, (c["l"], string(c["id"])), c["d"]), "`" => "", "**" => ""), 300)
        x = Any[sin_latex(d), c["u"], haskey(c, "g") ? "g$(c["g"])" : "c$(c["l"])|$(c["id"])"]
        fd, fn = occursin(FORMULA, d), occursin(FORMULA, c["n"])
        (fd || fn) && push!(x, fd ? d : "")
        fn && push!(x, c["n"])
        return x
    end
    return (; posicion = Dict((titulos[l + 1], id) => i - 1 for ((l, id), i) in donde), req,
              puntos = Dict("c" => puntos, "caps" => [sin_latex(k[2]) for k in capitulos], "req" => [[[j - 1, Int(f)] for (j, f) in r] for r in req],
                            "pu" => [[a - 1, b - 1] for (a, b, _) in puentes]),
              definiciones)
end

"Lo que hace falta antes de la idea `i` (los requisitos necesarios, con los suyos), ella la última."
function camino_hasta(req, i)
    vistos, salida = Set{Int}(), Int[]
    function ir(k)
        k in vistos && return
        push!(vistos, k)
        foreach(r -> r[2] && ir(r[1]), req[k])
        push!(salida, k)
    end
    ir(i)
    return salida
end

"Destinos para un camino que no los dice: las ideas más usadas de las que tienen entre 3 y 7 antes, de varios códices."
function destinos_del_motor(campo, indice)
    req = campo.req
    usos = zeros(Int, length(req)); for rs in req, (j, _) in rs; usos[j] += 1; end
    buenas = sort(filter(i -> 4 <= length(camino_hasta(req, i)) <= 8, eachindex(req)); by = i -> -usos[i])
    por_libro = Dict{Int, Int}()
    elegidas = filter(i -> (l = indice["conceptos"][i]["l"]; por_libro[l] = get(por_libro, l, 0) + 1; por_libro[l] <= 2), buenas)
    return [Dict("i" => i - 1, "texto" => campo.puntos["c"][i][1]) for i in first(elegidas, 9)]
end

"Un bloque de portada.toml o pruebalo.toml, en un idioma (lo de su tabla `[….en]`, sobre lo de siempre)."
en_idioma(d, idioma) = merge(d, get(d, idioma, Dict()) isa AbstractDict ? get(d, idioma, Dict()) : Dict())

"La colección «Pruébalo», para la página, en su idioma; `avisar`, lo que no se encuentra."
function piezas_portada(carpeta, idioma, campo, indice, avisar)
    salida = Any[]
    sitio(d) = get(campo.posicion, (string(get(d, "codice", "")), string(get(d, "concepto", ""))), nothing)
    for p0 in Pruebalo.piezas(carpeta)
        p = en_idioma(p0, idioma)
        tipo = string(get(p, "tipo", ""))
        q = Dict{String, Any}("id" => p["id"], "tipo" => tipo, "activa" => get(p, "activa", true) === true,
                              (k => string(get(p, k, "")) for k in ("pestana", "subtitulo", "texto"))...)
        if haskey(p, "concepto")
            i = sitio(p)
            i === nothing ? avisar("pruebalo.toml, «$(p["id"])»: no existe el concepto $(p["concepto"]) de «$(get(p, "codice", ""))»") :
                            (q["i"] = i; q["enlace"] = string(get(p, "enlace", "")))
        end
        if tipo == "figura"
            q["figura"] = string(get(p, "figura", p["id"]))
            Pruebalo.figura(carpeta, q["figura"]) === nothing && (avisar("pruebalo.toml, «$(p["id"])»: no está pruebalo/$(q["figura"]).js"); continue)
        elseif tipo == "codigo"
            merge!(q, Dict("fuente" => strip(string(get(p, "fuente", "")), '\n'), "botones" => get(p, "botones", Any[]), "grupo_botones" => string(get(p, "grupo_botones", ""))))
        elseif tipo == "camino"
            ds = Any[]
            for d0 in get(p, "destinos", Any[])
                i = sitio(d0)
                i === nothing ? avisar("pruebalo.toml, «$(p["id"])»: no existe el concepto $(get(d0, "concepto", "")) de «$(get(d0, "codice", ""))»") :
                                push!(ds, Dict("i" => i, "texto" => string(get(d0, idioma, get(d0, "texto", "")))))
            end
            isempty(ds) && (ds = destinos_del_motor(campo, indice))
            isempty(ds) && continue
            q["destinos"] = ds
        else
            avisar("pruebalo.toml, «$(p["id"])»: tipo desconocido «$tipo»"); continue
        end
        push!(salida, q)
    end
    return salida
end

"Un códice en el estante: su portada y su frase. Sin JavaScript es un enlace a su web; con él, enseña lo que tiene dentro."
function tomo(k, l, idioma, T)
    lengua = l["idioma"] == idioma || isempty(l["idioma"]) ? "" : " <span class=\"lengua\">($(esc(get(NOMBRES_IDIOMA, l["idioma"], uppercase(l["idioma"])))))</span>"
    img = l["portada"] === nothing ? "<span class=\"sin-portada\">$(esc(first(l["titulo"], 1)))</span>" : "<img src=\"$(esc(l["portada"]))\" alt=\"\" loading=\"lazy\">"
    return "<a class=\"libro\" data-b=\"$k\" href=\"$(esc(l["web"]))\"><span class=\"tomo\"><span class=\"hoja\" aria-hidden=\"true\">$("<i></i>"^14)</span>$img</span>" *
           "<strong lang=\"$(esc(l["idioma"]))\">$(esc(l["titulo"]))</strong><span class=\"una\">$(esc(l["frase"]))$lengua</span></a>"
end

"""
    portada(carpeta, leidos, campo, indice, idioma, T, raiz, avisar, version, …) -> Dict de huecos

Los huecos de bibliotheca.html: los textos, el estante ({{estante}}), «Haz el tuyo» ({{tuyo}}) y los datos ({{datos_portada}}). `pagina_indice`, la
de los conceptos, a la que lleva la ficha de cada idea.
"""
function portada(carpeta, leidos, campo, indice, idioma, T, raiz, avisar, version, hay_itinerarios = false, pagina_indice = "")
    f = joinpath(carpeta, "portada.toml")
    conf = isfile(f) ? TOML.parsefile(f) : Dict{String, Any}()
    p = en_idioma(get(conf, "portada", Dict{String, Any}()), idioma)
    tuyo = en_idioma(get(conf, "tuyo", Dict{String, Any}()), idioma)
    propios = Dict(string(c["titulo"]) => en_idioma(c, idioma) for c in get(conf, "codice", Any[]))
    en_indice = Dict(string(l["titulo"]) => i - 1 for (i, l) in enumerate(indice["libros"]))
    libros = map(leidos) do (f, img, cursos)
        titulo, web = string(get(f, "titulo", "")), string(get(f, "web", ""))
        isempty(web) || endswith(web, "/") || (web *= "/")
        q, r, c = get(propios, titulo, Dict()), get(f, "recursos", Dict()), get(f, "cifras", Dict())
        cuantos(k, uno, varios) = (n = get(c, k, 0); n isa Number && n > 0 ? cifra(n, uno, varios, T) : "")
        Dict{String, Any}("titulo" => titulo, "web" => web, "autor" => string(get(f, "autor", "")), "idioma" => string(get(f, "idioma", "")),
            "descripcion" => string(get(f, "descripcion", "")), "licencia" => string(get(get(f, "licencia", Dict()), "textos", "")),
            "portada" => img === nothing || occursin("://", img) ? img : raiz * img, "corto" => string(get(q, "corto", titulo)),
            "frase" => string(get(q, "frase", get(f, "descripcion", ""))), "l" => get(en_indice, titulo, -1),
            "busca" => join([titulo, get(f, "autor", ""), join(areas_de(f), " "), join(get(get(f, "portal", Dict()), "palabras", Any[]), " ")], " "),
            "cifras" => filter(!isempty, [cuantos("capitulos", "capítulo", "capítulos"), cuantos("conceptos", "idea en su mapa", "ideas en su mapa"),
                                          cuantos("bloques_ejecutables", "bloque de código que se ejecuta", "bloques de código que se ejecutan"),
                                          cuantos("practicas", "práctica", "prácticas")]),
            "enlaces" => [[T(t), web * string(u)] for (t, u) in (("Por dónde empezar", get(r, "empieza", nothing)), ("Ejercicios", get(r, "ejercicios", nothing)),
                                                                ("Mapa de conceptos", haskey(r, "mapa_conceptos") ? "Mapa/index.html" : nothing)) if u !== nothing],
            "cursos" => [[string(get(k, "titulo", "")), web * string(get(k, "pagina", ""))] for k in cursos])
    end
    indice_de = Dict(l["titulo"] => k for (k, l) in enumerate(libros))
    aparte = [indice_de[t] for t in string.(get(tuyo, "codices", Any[])) if haskey(indice_de, t)]
    # el estante: los grupos de portada.toml o, si no hay, uno por área; los que no están en ninguno, al final
    grupos = Tuple{String, Vector{Int}}[]
    puestos = Set(aparte)
    for g0 in get(conf, "grupo", Any[])
        g = en_idioma(g0, idioma)
        ks = Int[]
        for t in string.(get(g, "codices", Any[]))
            haskey(indice_de, t) ? push!(ks, indice_de[t]) : avisar("portada.toml: no hay ningún códice «$t» en la biblioteca")
        end
        isempty(ks) || push!(grupos, (string(get(g, "titulo", "")), ks))
        union!(puestos, ks)
    end
    faltan = [k for k in eachindex(libros) if !(k in puestos)]
    if isempty(grupos) && length(faltan) > 4
        areas = unique(first([areas_de(leidos[k][1]); T("Otros")]) for k in faltan)
        length(areas) < length(faltan) && (append!(grupos, [(a, [k for k in faltan if first([areas_de(leidos[k][1]); T("Otros")]) == a]) for a in areas]); empty!(faltan))
    end
    isempty(faltan) || push!(grupos, (isempty(grupos) ? "" : T("Más códices"), faltan))
    estante = isempty(libros) ? "<p class=\"nota\">$(T("Todavía no hay códices en la biblioteca."))</p>" :
        "<div class=\"estanteria\" id=\"estanteria\">" * join(["<section class=\"grupo\" style=\"--n:$(length(ks))\">" * (isempty(t) ? "" : "<h3>$(esc(t))</h3>") *
            "<div class=\"libros\">$(join([tomo(k - 1, libros[k], idioma, T) for k in ks]))</div></section>" for (t, ks) in grupos], "\n") * "</div>"
    # «Haz el tuyo»: los códices que enseñan a hacer un códice
    cajon = isempty(tuyo) ? "" : """
        <section class="tuyo" aria-labelledby="t-tuyo"><div class="ancho">
          $(isempty(aparte) || libros[aparte[1]]["portada"] === nothing ? "" : "<img src=\"$(esc(libros[aparte[1]]["portada"]))\" alt=\"\" width=\"120\" height=\"160\" loading=\"lazy\">")
          <div><h2 id="t-tuyo">$(esc(get(tuyo, "titulo", T("Haz el tuyo"))))</h2><p>$(get(tuyo, "texto", ""))</p>
          <p class="enlaces">$(isempty(get(tuyo, "boton", "")) ? "" : "<a class=\"boton\" href=\"$(esc(get(tuyo, "enlace", "")))\">$(esc(tuyo["boton"]))</a> ")$(join(["<a href=\"$(esc(libros[k]["web"]))\" lang=\"$(esc(libros[k]["idioma"]))\">$(esc(libros[k]["titulo"]))</a>" for k in aparte], " "))</p></div>
        </div></section>"""
    ejemplos = Any[]
    for e0 in get(conf, "ejemplo", Any[])
        i = get(campo.posicion, (string(get(e0, "codice", "")), string(get(e0, "concepto", ""))), nothing)
        i === nothing ? avisar("portada.toml: no existe el concepto $(get(e0, "concepto", "")) de «$(get(e0, "codice", ""))»") :
                        push!(ejemplos, Dict("i" => i, "texto" => string(get(e0, idioma, get(e0, "texto", "")))))
    end
    isempty(get(conf, "ejemplo", Any[])) && (ejemplos = first(destinos_del_motor(campo, indice), 4))
    en_estante = length(libros) - length(aparte)
    datos = Dict("raiz" => raiz, "version" => version, "colores" => PALETA, "libros" => [merge(l, Dict("aparte" => k in aparte)) for (k, l) in enumerate(libros)],
                 "ejemplos" => ejemplos, "piezas" => piezas_portada(carpeta, idioma, campo, indice, avisar), "cuantas" => get(Pruebalo.leer(carpeta), "cuantas", 3), "itinerarios" => hay_itinerarios,
                 "indice" => pagina_indice)                          # (la página del Index rerum, para «Ver su vecindario»; vacía si no la tiene)
    return Dict{String, String}(
        "pregunta" => esc(get(p, "pregunta", T("¿Qué quieres entender?"))),
        "lema" => string(get(p, "lema", T("Un códice es un libro abierto que responde cuando lo tocas: sus figuras se mueven, su código se ejecuta y cada idea lleva a las que necesita. En el navegador, y sin registrarse."))),
        "ademas" => string(get(p, "ademas", "")),
        "entradilla_codices" => string(get(p, "codices", en_estante > 1 ? T("Elige uno para ver qué hay dentro.") : "")),
        "estante" => estante, "tuyo" => cajon,
        # (dentro de un <script>: que ningún texto lo cierre)
        "datos_portada" => replace(JSON.json(datos), "</" => "<\\/"))
end

"Lo de cada códice que va en portada.json: sus partes, con sus capítulos (título, página y descripción)."
partes_de(f) = [Dict("t" => sin_latex(get(b, "titulo", "")), "u" => [[sin_latex(get(u, "titulo", "")), string(get(u, "pagina", "")), sin_latex(something(get(u, "descripcion", nothing), ""))]
                     for u in get(f, "unidades", Any[]) if get(u, "bloque", nothing) == b["id"]]) for b in get(f, "bloques", Any[])]
