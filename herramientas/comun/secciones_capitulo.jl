#=
secciones_capitulo.jl — lo que comparten las herramientas en las que un MODELO DE LENGUAJE trabaja sección a sección
sobre un capítulo y deja lo suyo en la bandeja de «Revisar» del panel (herramientas/ejercicios/proponer_ejercicios.jl,
herramientas/revision/revision_critica.jl):

  - las UNIDADES de un capítulo: su introducción (clave `_introduccion`) y cada sección «##» con sus subsecciones, con su
    texto (de Mapa/secciones.json: «Actualizar el mapa» lo pone al día) y su huella, para saber si ha cambiado;
  - dónde está cada unidad en el FUENTE del capítulo (sus líneas), para poner algo al final de una sección;
  - el CUADERNO (sin modelo por la API: las peticiones en un fichero que responde una persona, o Claude en su sesión);
  - el REGISTRO de lo propuesto, `herramientas/<carpeta>/<capítulo>.json`.

    isdefined(Main, :SeccionesCapitulo) || Base.include(Main, joinpath(@__DIR__, "..", "comun", "secciones_capitulo.jl"))
    using Main.SeccionesCapitulo
=#
isdefined(Main, :Comun) || Base.include(Main, joinpath(@__DIR__, "Comun.jl"))

module SeccionesCapitulo

using Main.Comun

export INTRO, pagina_de, carpeta_capitulo, fuente_capitulo, titulo_capitulo, rellenar, unidades, lineas_unidad,
       encabezados, MARCA_CUADERNO, leer_cuaderno, leer_registro, guardar_registro, titulo_libro, conceptos_alrededor

const INTRO = "_introduccion"
# (las secciones en las que no hay nada que proponer: la bibliografía, el resumen, los ejercicios, por su título ENTERO)
const SIN_PROPUESTAS = r"^(Referencias|References|Bibliograf[ií]a|Bibliography|Lecturas( recomendadas)?|Further reading|Para saber más|Resumen|Summary|Ejercicios|Exercises)$"i

pagina_de(carpeta) = carpeta * "/index.html"                 # (la clave de Mapa/secciones.json)
nivel_de(s) = parse(Int, string(get(s, "nivel", "2")))

"La carpeta de un capítulo a partir de su carpeta o de su id de unidad del mapa."
function carpeta_capitulo(raiz, cap)
    isdir(joinpath(raiz, "Temas", cap)) && return cap
    f = joinpath(raiz, "Mapa", "conceptos.json")
    if isfile(f)
        for u in get(leer_json(f), "unidades", [])
            u["id"] == cap && return dirname(u["pagina"])
        end
    end
    error(ta("Capítulo desconocido: {capitulo} (la carpeta en Temas/ o su id en el mapa)"; capitulo = cap))
end

fuente_capitulo(raiz, carpeta) = read(joinpath(raiz, "Temas", carpeta, "index.html"), String)

"El título del capítulo (su `# `), sin la marca de nivel."
function titulo_capitulo(raiz, carpeta)
    for l in split(replace(fuente_capitulo(raiz, carpeta), "\r\n" => "\n"), '\n')
        startswith(l, "# ") && return titulo_sin_nivel(strip(l[3:end]))
    end
    return replace(carpeta, '_' => ' ')
end

titulo_libro(raiz) = string(something(dato(configuracion_libro(raiz), "libro", "titulo", ""), ""))

"Rellena los huecos `{nombre}` de una plantilla."
function rellenar(plantilla; pares...)
    t = plantilla
    for (k, v) in pares
        t = replace(t, "{" * string(k) * "}" => string(v))
    end
    return t
end

"""
    unidades(raiz, carpeta; min_palabras = 40) -> [(clave, titulo, texto, huella, orden, indice)]

Las unidades de un capítulo: la introducción (clave `_introduccion`) y cada sección «##», con el texto de sus
subsecciones detrás (con su título); la huella junta las de todas; `indice`, su posición en Mapa/secciones.json (la de
su encabezado en el fuente). Sin las de la bibliografía, el resumen o los ejercicios, ni las de menos palabras.
"""
function unidades(raiz, carpeta; min_palabras = 40)
    f = joinpath(raiz, "Mapa", "secciones.json")
    isfile(f) || error(ta("Falta Mapa/secciones.json: pon el mapa al día («Actualizar el mapa»)."))
    lista = get(leer_json(f), pagina_de(carpeta), nothing)
    lista === nothing && error(ta("Mapa/secciones.json no tiene el capítulo {carpeta}: pon el mapa al día."; carpeta = carpeta))
    us = Any[]
    actual = nothing
    for (i, s) in enumerate(lista)
        n = nivel_de(s)
        titulo = titulo_sin_nivel(s["titulo"])
        if n <= 2
            actual = Dict{String, Any}("clave" => n == 1 ? INTRO : string(something(get(s, "ancla", ""), "")), "titulo" => titulo,
                                       "texto" => string(get(s, "cuerpo", "")), "huellas" => [string(get(s, "huella", ""))],
                                       "orden" => length(us), "indice" => i)
            push!(us, actual)
        elseif actual !== nothing
            actual["texto"] *= "\n\n" * "#"^n * " " * titulo * "\n\n" * string(get(s, "cuerpo", ""))
            push!(actual["huellas"], string(get(s, "huella", "")))
        end
    end
    filter!(u -> !isempty(u["clave"]) && !occursin(SIN_PROPUESTAS, strip(u["titulo"])) &&
                 length(split(u["texto"])) >= min_palabras, us)
    return [(clave = u["clave"], titulo = u["titulo"], texto = u["texto"], huella = join(u["huellas"], ","),
             orden = u["orden"], indice = u["indice"]) for u in us]
end

# ── Los conceptos del mapa alrededor de una unidad ──
"""
    conceptos_alrededor(raiz, carpeta, u; maximo = 150) -> (antes, despues)

Los conceptos del mapa antes (o en) y después de la unidad `u` (basta con su `indice` en Mapa/secciones.json): dos
listas de líneas «- nombre (alias…) — «capítulo»». Los usan la revisión crítica y el asistente de «Escribir».
"""
function conceptos_alrededor(raiz, carpeta, u; maximo = 150)
    f = joinpath(raiz, "Mapa", "conceptos.json")
    isfile(f) || return String[], String[]
    datos = leer_json(f)
    orden = Dict(x["id"] => get(x, "orden", 0) for x in get(datos, "unidades", []))
    titulo = Dict(x["id"] => get(x, "titulo", x["id"]) for x in get(datos, "unidades", []))
    i = findfirst(x -> x["pagina"] == pagina_de(carpeta), get(datos, "unidades", []))
    i === nothing && return String[], String[]
    esta = datos["unidades"][i]["id"]
    # (dentro del capítulo, por la posición de su sección en Mapa/secciones.json: la unidad va de su encabezado al siguiente «##»)
    secs = get(leer_json(joinpath(raiz, "Mapa", "secciones.json")), pagina_de(carpeta), [])
    posicion = Dict(string(something(get(s, "ancla", ""), "")) => k for (k, s) in enumerate(secs))
    fin_unidad = something(findnext(s -> parse(Int, string(get(s, "nivel", "2"))) <= 2, secs, u.indice + 1), length(secs) + 1) - 1
    antes, despues = String[], String[]
    for c in get(datos, "conceptos", [])
        d = get(c, "definido_en", nothing)
        d isa AbstractDict || continue
        un = get(d, "unidad", get(c, "unidad", ""))
        alias = [a for a in get(c, "alias", []) if a isa AbstractString]
        linea = "- " * c["nombre"] * (isempty(alias) ? "" : " (" * join(alias, ", ") * ")") * " — «" * titulo_sin_nivel(get(titulo, un, un)) * "»"
        if un == esta
            k = get(posicion, string(something(get(d, "ancla", ""), "")), nothing)
            k === nothing && continue
            k > fin_unidad ? push!(despues, linea) : push!(antes, linea)
        else
            get(orden, un, 0) > get(orden, esta, 0) ? push!(despues, linea) : push!(antes, linea)
        end
    end
    return last(antes, maximo), first(despues, maximo)
end

# ── Dónde está una unidad en el fuente del capítulo ──
const VALLA = r"^\s*(~{3,}|`{3,})"
const ENCABEZADO = r"^(#{1,6})\s+(.*?)\s*#*\s*$"

"(índice de línea, nivel, texto) de cada encabezado fuera de los bloques de código (como herramientas/mapa/secciones.jl)."
function encabezados(lineas)
    salida, valla = Tuple{Int, Int, String}[], nothing
    for (i, linea) in enumerate(lineas)
        m = match(VALLA, linea)
        if m !== nothing
            marca = m[1][1]
            if valla === nothing
                valla = marca
            elseif valla == marca && isempty(strip(linea[m.offset+ncodeunits(m.match):end]))
                valla = nothing
            end
            continue
        end
        if valla === nothing
            e = match(ENCABEZADO, linea)
            e === nothing || push!(salida, (i, length(e[1]), String(e[2])))
        end
    end
    return salida
end

limpio(t) = String(strip(replace(replace(replace(t, r"\^\[[^\]]*\]" => ""), r"[*_`$\\]" => ""), r"\s+" => " ")))

"""
    lineas_unidad(lineas, u) -> (inicio, fin) o nothing

Las líneas de una unidad en el fuente de su capítulo (`lineas`: todas, la primera es la cabecera): la de su encabezado
y la última que no está en blanco antes del encabezado siguiente de nivel 1 o 2 (o del final). Se busca por su posición
en Mapa/secciones.json, que empareja los encabezados en orden; si no cuadra (el mapa, desfasado), por su título.
"""
function lineas_unidad(lineas, u)
    enc = [(i + 1, n, t) for (i, n, t) in encabezados(lineas[2:end])]   # (sin la cabecera: como secciones.jl)
    k = nothing
    if u.indice <= length(enc) && limpio(titulo_sin_nivel(enc[u.indice][3])) == limpio(u.titulo)
        k = u.indice
    else
        k = findfirst(e -> e[2] <= 2 && limpio(titulo_sin_nivel(e[3])) == limpio(u.titulo), enc)
    end
    k === nothing && return nothing
    siguiente = findfirst(e -> e[2] <= 2, enc[k+1:end])
    fin = siguiente === nothing ? length(lineas) : enc[k + siguiente][1] - 1
    while fin > enc[k][1] && isempty(strip(lineas[fin]))
        fin -= 1
    end
    return (enc[k][1], fin)
end

# ── Sin modelo por la API: el cuaderno ──
const MARCA_CUADERNO = "##### SECCIÓN "

"Las respuestas de un cuaderno: clave de la sección → lo escrito tras su «RESPUESTA:» (hasta la marca siguiente)."
function leer_cuaderno(fichero)
    texto = replace(read(fichero, String), "\r" => "")
    respuestas = Dict{String, String}()
    for trozo in split(texto, MARCA_CUADERNO)[2:end]
        clave = strip(first(split(first(split(trozo, '\n')), " — ")))
        k = findlast("\nRESPUESTA:", trozo)
        respuestas[clave] = k === nothing ? "" : strip(trozo[last(k)+1:end])
    end
    return respuestas
end

# ── El registro: <carpeta de la herramienta>/<capítulo>.json, {pagina, secciones: {clave: {…}}} ──
ruta_registro(raiz, dir, carpeta) = joinpath(raiz, dir, carpeta * ".json")
function leer_registro(raiz, dir, carpeta)
    f = ruta_registro(raiz, dir, carpeta)
    isfile(f) ? leer_json(f) : objeto("pagina" => "Temas/" * pagina_de(carpeta), "secciones" => Objeto())
end
function guardar_registro(raiz, dir, carpeta, reg)
    f = ruta_registro(raiz, dir, carpeta)
    mkpath(dirname(f))
    write(f * ".tmp", json_texto(reg; sangria = 1) * "\n")
    reemplazar_fichero(f * ".tmp", f)
end

end # module
