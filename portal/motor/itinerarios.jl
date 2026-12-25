#=
portal/motor/itinerarios.jl — LOS ITINERARIOS ENTRE CÓDICES de una biblioteca (pestaña Itinera), para generar.jl
(diseno/PLAN_ITINERARIOS_ENTRE_CODICES.md). Un itinerario es una lista corta de PARADAS que escribe una persona: cada una,
en un códice, con lo que se lee allí y por qué. Está en itinerarios/<id>.toml de la biblioteca:

    titulo      = "Lógica para la IA"
    descripcion = "…"                          (de qué va, en una o dos frases)
    para        = "…"                          (para quién es)
    trae        = "…"                          (qué hay que saber antes)
    orden       = 1                            (opcional: su sitio en la lista)
    borrador    = true                         (opcional: se comprueba, pero no se publica)
    en          = {titulo = "…", …}            (lo mismo en otro idioma de la biblioteca; también en cada parada)

    [[parada]]
    codice    = "Lógica Informática"           (por su título, como en portada.toml)
    titulo    = "Que lo decida una máquina"
    porque    = "…"
    conceptos = ["lp.clausula", "lp.dpll"]     (del mapa de ese códice: se lee la sección donde se explica cada uno)
    secciones = ["Capitulo", "Capitulo#ancla"] (opcional: capítulos enteros, o secciones que no tienen concepto)
                                               (las lecturas de un mismo capítulo salen en el orden del capítulo)
    recordar  = ["lp.equivalencia"]            (opcional: lo que se usa sin haberlo leído y basta con recordarlo)
    otra_vez  = ["csp.csp"]                    (opcional: lo ya leído en otro códice que aquí se lee otra vez, a propósito)

Al generar se COMPRUEBA con los mapas de los códices y los conceptos comunes («mismo»: leído en uno, sabido en todos). Se
avisa de lo que ya no existe (se quita, y lo demás se publica: un cambio en un códice no deja la biblioteca sin web), de
lo que hace falta DIRECTAMENTE y no se ha leído (sale en la parada como recordatorio, con su enlace; en `recordar`, ya no se avisa), de lo
que se explica más tarde y de lo que se repite (en `otra_vez`, tampoco se avisa). Los minutos salen de las palabras de cada sección (Mapa/secciones.js).
=#

include(joinpath(@__DIR__, "mapa_ruta.jl"))                   # (el mapa de cada itinerario)

const PALABRAS_POR_MINUTO = 150        # (texto con fórmulas, leído para entenderlo)

"Las secciones de un códice (página → sus secciones, con su texto), de su Mapa/secciones.js; vacío si no se pueden leer."
function leer_secciones(f, base, carpeta)
    rel = string(get(get(f, "recursos", Dict()), "mapa_conceptos", ""))
    (isempty(rel) || occursin("..", rel)) && return Dict{String, Any}()
    rel = replace(rel, r"[^/]*$" => "secciones.js")
    try
        t = carpeta !== nothing ? read(joinpath(carpeta, rel), String) :
            String(HTTP.get(base * rel; readtimeout = 40, retry = false).body)
        i, j = findfirst("MAPA_SECCIONES", t), findlast('}', t)
        return Dict{String, Any}(JSON.parse(t[findnext('{', t, last(i)):j]))
    catch
        return Dict{String, Any}()
    end
end

"""
    itinerarios(carpeta, indice, fuentes, avisar) -> Vector{Dict}

Los de la biblioteca, comprobados. `indice` es el de indice_conceptos; `fuentes`, de dónde leer las secciones de cada
códice (título → ficha, dirección y carpeta). En orden: `orden`, y luego el nombre.
"""
function itinerarios(carpeta, indice, fuentes, avisar)
    d = joinpath(carpeta, "itinerarios")
    isdir(d) || return Any[]
    leidas = Dict{String, Any}()
    secciones(titulo) = get!(leidas, titulo) do
        s = leer_secciones(fuentes[titulo]...)
        isempty(s) && avisar("no se pueden leer las secciones de «$titulo»: sus lecturas, en los itinerarios, salen sin tiempo")
        s
    end
    C = indice["conceptos"]
    donde = Dict((c["l"], string(c["id"])) => i for (i, c) in enumerate(C))
    libro = Dict(string(l["titulo"]) => k - 1 for (k, l) in enumerate(indice["libros"]))
    en_seccion = Dict{String, Vector{Int}}()
    for (i, c) in enumerate(C); isempty(c["u"]) || push!(get!(en_seccion, c["u"], Int[]), i); end
    salida = Any[]
    for x in sort(filter(endswith(".toml"), readdir(d)))
        id = x[1:end-5]
        occursin(r"^[\w-]+$", id) || (avisar("itinerarios/$x: el nombre, solo con letras, números y guiones"); continue)
        conf = try TOML.parsefile(joinpath(d, x)) catch; avisar("itinerarios/$x: no se puede leer (no es TOML válido)"); continue end
        paradas = comprobar_itinerario(conf, s -> avisar("itinerarios/$x, $s"), C, donde, libro, en_seccion, indice, secciones)
        isempty(paradas) || get(conf, "borrador", false) === true || push!(salida, Dict("id" => id, "conf" => conf, "paradas" => paradas))
    end
    return sort(salida; by = r -> (get(r["conf"], "orden", 1000), r["id"]))
end

"Las paradas de un itinerario: qué se lee en cada una, cuánto se tarda y qué hay que recordar."
function comprobar_itinerario(conf, avisar, C, donde, libro, en_seccion, indice, secciones)
    grupo(i) = get(C[i], "g", -i)                                   # (los «mismo» comparten grupo)
    sin_codigo(a) = lowercase(HTTP.unescapeuri(string(a)))
    paradas = Any[]
    for (n, p) in enumerate(get(conf, "parada", Any[]))
        aqui = "parada $n («$(get(p, "titulo", ""))»)"
        l = get(libro, string(get(p, "codice", "")), nothing)
        l === nothing && (avisar("$aqui: no hay ningún códice «$(get(p, "codice", ""))» con mapa de conceptos (se salta)"); continue)
        S = secciones(string(p["codice"]))
        lecturas, objetivos = Any[], Int[]
        # (las secciones de la página de esa dirección, y cuál es)
        function de_la_pagina(u)
            camino, ancla = (split(u, "#"; limit = 2)..., "")[1:2]
            pagina = findfirst(k -> endswith(camino, "/" * k), Dict(k => k for k in keys(S)))
            ss = pagina === nothing ? Any[] : S[pagina]
            return ss, findfirst(s -> sin_codigo(something(get(s, "ancla", nothing), "")) == sin_codigo(ancla), ss)
        end
        palabras(s) = length(split(string(get(s, "cuerpo", ""))))
        function leer!(u, capitulo, titulo, w, sitio)
            any(r -> r["u"] == u, lecturas) || push!(lecturas, Dict{String, Any}("u" => u, "capitulo" => capitulo, "titulo" => titulo, "palabras" => w, "sitio" => something(sitio, 0)))
        end
        for c in string.(get(p, "conceptos", Any[]))
            i = get(donde, (l, c), nothing)
            i === nothing && (avisar("$aqui: ya no existe el concepto $c (se quita)"); continue)
            push!(objetivos, i)
            u = C[i]["u"]; isempty(u) && continue
            ss, k = de_la_pagina(u)
            !isempty(ss) && k === nothing && avisar("$aqui: la sección de $c no está en su capítulo (hay que poner al día el mapa de ese códice)")
            leer!(u, sin_latex(C[i]["c"]), k === nothing ? sin_latex(C[i]["n"]) : sin_latex(ss[k]["titulo"]), k === nothing ? 0 : palabras(ss[k]), k)
        end
        web = string(indice["libros"][l + 1]["web"]); endswith(web, "/") || (web *= "/")
        for s in string.(get(p, "secciones", Any[]))
            cap, ancla = (split(s, "#"; limit = 2)..., "")[1:2]
            u = web * "Temas/" * cap * "/index.html" * (isempty(ancla) ? "" : "#" * ancla)
            ss, k = de_la_pagina(u)
            k === nothing && (avisar("$aqui: no existe la sección $s (se quita)"); continue)
            entero = isempty(ancla)
            leer!(u, sin_latex(ss[1]["titulo"]), sin_latex(ss[k]["titulo"]), entero ? sum(palabras, ss) : palabras(ss[k]), k)
            lecturas[end]["entero"] = entero
            for (v, is) in en_seccion; (v == u || (entero && startswith(v, u * "#"))) && append!(objetivos, is); end
        end
        isempty(lecturas) && (avisar("$aqui: no queda nada que leer (se salta)"); continue)
        # (las de un mismo capítulo, en su orden: «El problema» antes de lo que lo resuelve; los capítulos, en el de la parada)
        pagina(r) = first(split(r["u"], "#"))
        paginas = unique(pagina.(lecturas))
        sort!(lecturas; by = r -> (findfirst(==(pagina(r)), paginas), r["sitio"]), alg = MergeSort)
        push!(paradas, Dict{String, Any}("conf" => p, "l" => l, "n" => n, "aqui" => aqui, "lecturas" => lecturas, "objetivos" => objetivos))
    end
    # lo que se aprende en cada parada: lo que se busca en ella y lo demás que se explica en sus secciones
    aprende = [Set(grupo(i) for i in vcat(q["objetivos"], (get(en_seccion, r["u"], Int[]) for r in q["lecturas"])...)) for q in paradas]
    sabido = Set{Int}()
    for (k, q) in enumerate(paradas)
        for i in q["objetivos"]
            m = findfirst(j -> any(o -> grupo(o) == grupo(i) && C[o]["l"] != q["l"], paradas[j]["objetivos"]), 1:k-1)
            m === nothing || string(C[i]["id"]) in string.(get(q["conf"], "otra_vez", Any[])) || avisar("$(q["aqui"]): «$(C[i]["n"])» ($(C[i]["id"])) ya se ha leído en la parada $(paradas[m]["n"]), en otro códice")
        end
        union!(sabido, aprende[k])
        falta, vistos = Int[], Set{Int}()
        function ir(i)
            for r in C[i]["r"]
                startswith(r, "~") && continue
                j = get(donde, (C[i]["l"], string(r)), nothing)
                (j === nothing || j in vistos || grupo(j) in sabido) && continue
                push!(vistos, j); ir(j); push!(falta, j)
            end
        end
        foreach(ir, q["objetivos"])
        recordar = Set(string.(get(q["conf"], "recordar", Any[])))
        # (se dicen solo los requisitos DIRECTOS: la cadena entera, a mitad de un códice, son decenas; el resto está tras cada enlace)
        directos = Set(string(x) for i in q["objetivos"] for x in C[i]["r"])
        cadena, falta = falta, [j for j in falta if string(C[j]["id"]) in directos]
        for j in falta
            m = findfirst(z -> grupo(j) in aprende[z], k+1:length(paradas))
            m === nothing || avisar("$(q["aqui"]): «$(C[j]["n"])» hace falta aquí y se explica después, en la parada $(paradas[k + m]["n"])")
        end
        nuevos = [j for j in falta if !(string(C[j]["id"]) in recordar)]
        isempty(nuevos) || avisar("$(q["aqui"]): hace falta y no se ha leído: " * join(["«$(C[j]["n"])» ($(C[j]["id"]))" for j in nuevos], ", "))
        for c in recordar
            any(j -> string(C[j]["id"]) == c, cadena) || avisar("$(q["aqui"]): `recordar` $c sobra (no hace falta, ya se ha leído o no existe)")
        end
        union!(sabido, grupo.(cadena))
        q["falta"] = falta
        q["minutos"] = max(1, round(Int, sum(r["palabras"] for r in q["lecturas"]) / PALABRAS_POR_MINUTO))
        q["clave"] = string(q["l"] + 1, "|", isempty(q["objetivos"]) ? q["lecturas"][1]["u"] : C[q["objetivos"][1]]["id"])
    end
    return paradas
end

"Para quien los escribe (generar.jl --itinerarios): los avisos y las paradas de cada uno, sin hacer la web."
function decir_itinerarios(io, carpeta, de_cada_uno)
    vale = [x for x in de_cada_uno if !(x isa Exception) && x[5] !== nothing]
    dato(f, k) = string(get(f, k, ""))
    indice = indice_conceptos([(dato(f, "titulo"), dato(f, "web"), m) for (f, _, _, _, m) in vale], joinpath(carpeta, "conceptos_comunes.json"))
    rutas = itinerarios(carpeta, indice, Dict{String, Any}(dato(f, "titulo") => (f, base, c) for (f, base, c, _, _) in vale), x -> println(io, "  ! ", x))
    for r in rutas
        ps = r["paradas"]
        println(io, "\n", get(r["conf"], "titulo", r["id"]), " — ", length(ps), " paradas, ", tiempo(sum(q["minutos"] for q in ps)))
        for (k, q) in enumerate(ps)
            println(io, "  $k. ", get(q["conf"], "titulo", ""), " (", indice["libros"][q["l"] + 1]["titulo"], ", ", q["minutos"], " min)")
            for x in q["lecturas"]; println(io, "       ", x["capitulo"], " › ", x["titulo"], " (", x["palabras"], " palabras)"); end
            isempty(q["falta"]) || println(io, "       se da por sabido: ", join([indice["conceptos"][j]["n"] for j in q["falta"]], ", "))
        end
    end
    return length(rutas)
end

"Un tiempo de lectura: «35 min», «3 h 5 min» (de cinco en cinco, si pasa de una hora)."
function tiempo(m)
    m < 60 && return "$m min"
    m = 5round(Int, m / 5)
    return "$(m ÷ 60) h" * (m % 60 == 0 ? "" : " $(m % 60) min")
end

"""
    paginas_itinerarios(rutas, indice, libros, idioma, T; web = "", biblioteca = "") -> (lista, páginas)

El HTML de la lista (hueco {{itinerarios}} de itinera.html) y la página de cada itinerario. `libros`: título → su nombre corto y su idioma.
`web`, la de la biblioteca en ese idioma: con ella, los enlaces llevan al códice con la barra del itinerario (md/itinera.js del
sistema: ?ruta=…&parada=…&de=…), que lee los `datos` de cada página (itinera-<id>.json).
"""
function paginas_itinerarios(rutas, indice, libros, idioma, T; web = "", biblioteca = "")
    de = rstrip(replace(web, r"^https?://" => ""), '/')
    function con_barra(u, r, k)
        isempty(de) && return u
        p = split(u, "#"; limit = 2)
        return p[1] * "?ruta=$(r["id"])&parada=$k&de=$de" * (length(p) == 2 ? "#" * p[2] : "")
    end
    C = indice["conceptos"]
    color(l) = PALETA[mod1(l + 1, length(PALETA))]
    nombre(l) = get(libros, string(indice["libros"][l + 1]["titulo"]), (string(indice["libros"][l + 1]["titulo"]), "es"))
    codice(l) = "<span class=\"codice\"><i class=\"punto\" style=\"--c:$(color(l))\"></i>$(esc(nombre(l)[1]))</span>"
    lengua(l) = nombre(l)[2] == idioma || isempty(nombre(l)[2]) ? "" : " lang=\"$(esc(nombre(l)[2]))\""
    # (la tira: un tramo por parada, del color de su códice y del ancho de su tiempo)
    tira(ps) = "<span class=\"tira\" aria-hidden=\"true\">" * join(["<i data-k=\"$(esc(q["clave"]))\" style=\"--c:$(color(q["l"]));flex-grow:$(q["minutos"])\"></i>" for q in ps]) * "</span>"
    lista, paginas = String[], Any[]
    for r in rutas
        conf, ps = en_idioma(r["conf"], idioma), r["paradas"]
        t(k) = strip(string(get(conf, k, "")))
        total = tiempo(sum(q["minutos"] for q in ps))
        pagina = "itinera-$(r["id"]).html"
        codices = [q["l"] for q in ps]
        sitios = get!(() -> colocar_pueblos(codices), r, "sitios")   # (los mismos en todos los idiomas)
        mapa = mapa_ruta(codices, sitios, color, l -> nombre(l)[1], [string(get(en_idioma(q["conf"], idioma), "titulo", "")) for q in ps], [q["clave"] for q in ps])
        quienes = join(codice.(unique(q["l"] for q in ps)), " ")
        push!(lista, """
            <article class="ruta" data-ruta="$(r["id"])">
              <div>
              <h2><a href="$pagina">$(esc(t("titulo")))</a></h2>
              <p>$(esc(t("descripcion")))</p>
              $(tira(ps))
              <p class="nota">$quienes <span>$(cifra(length(ps), "parada", "paradas", T)) · $total</span> <span class="hechas"></span></p>
              </div>
              $mapa
            </article>""")
        dato(titulo, x) = isempty(x) ? "" : "<div><dt>$(T(titulo))</dt><dd>$(esc(x))</dd></div>"
        trozos = map(enumerate(ps)) do (k, q)
            p = en_idioma(q["conf"], idioma)
            leer = join(["<li><a href=\"$(esc(con_barra(x["u"], r, k)))\">$(esc(x["titulo"]))</a> <small>" *
                         (get(x, "entero", false) ? "<span lang=\"$idioma\">$(T("capítulo entero"))</span>" : x["capitulo"] == x["titulo"] ? "<span lang=\"$idioma\">$(T("el principio del capítulo"))</span>" : esc(x["capitulo"])) *
                         (x["palabras"] > 0 ? " · $(max(1, round(Int, x["palabras"] / PALABRAS_POR_MINUTO))) min" : "") * "</small></li>" for x in q["lecturas"]])
            recuerda = isempty(q["falta"]) ? "" : "<p class=\"recuerda\">$(T("Se da por sabido:")) " *
                join(["<a href=\"$(esc(con_barra(C[j]["u"], r, k)))\" title=\"$(esc(sin_latex(C[j]["d"])))\"$(lengua(q["l"]))>$(esc(sin_latex(C[j]["n"])))</a>" for j in q["falta"]], ", ") * ".</p>"
            """
            <li id="parada-$k" data-k="$(esc(q["clave"]))" style="--c:$(color(q["l"]))">
              <h2>$(esc(get(p, "titulo", "")))</h2>
              <p class="nota">$(codice(q["l"])) $(q["minutos"]) min</p>
              <p>$(esc(get(p, "porque", "")))</p>
              <ul$(lengua(q["l"]))>$leer</ul>
              $recuerda
              <label class="hecha" hidden><input type="checkbox"> $(T("Parada hecha"))</label>
            </li>"""
        end
        push!(paginas, Dict("salida" => pagina, "de" => "itinera.html", "titulo" => t("titulo"), "descripcion" => t("descripcion"),
            "datos" => Dict("titulo" => t("titulo"), "biblioteca" => biblioteca,
                            "paradas" => [Dict("titulo" => string(get(en_idioma(q["conf"], idioma), "titulo", "")), "codice" => nombre(q["l"])[1],
                                               "lecturas" => [Dict("u" => x["u"], "titulo" => x["titulo"]) for x in q["lecturas"]]) for q in ps]),
            "contenido" => """
            <link rel="stylesheet" href="{{raiz}}itinera.css?v={{version}}">
            <div class="itinerario" data-ruta="$(r["id"])">
            <p class="nota"><a href="itinera.html">$(T("Todos los itinerarios"))</a></p>
            <div class="arriba">
            <div>
            <h1>$(esc(t("titulo")))</h1>
            <p class="intro">$(esc(t("descripcion")))</p>
            <dl>$(dato("Para quién", t("para")))$(dato("Qué hay que saber antes", t("trae")))$(dato("Cuánto se tarda", total * ". " * T("Es solo leer: sin los ejercicios ni el código.")))</dl>
            </div>
            $mapa
            </div>
            $(tira(ps))
            <p class="nota">$quienes</p>
            <p><a class="boton" id="seguir" href="#parada-1">$(T("Empezar por la primera parada"))</a> <span class="hechas nota"></span></p>
            <ol class="paradas">
            $(join(trozos, "\n"))
            </ol>
            <p class="nota">$(T("En los códices, una barra al pie de la página te lleva a la lectura siguiente, a cualquier parada o de vuelta aquí. Las paradas hechas se guardan solo en este navegador."))</p>
            </div>
            <script src="itinera.js?v={{version}}"></script>"""))
    end
    return join(lista, "\n"), paginas
end
