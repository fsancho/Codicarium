#=
secciones.jl — el TEXTO de los capítulos, partido por secciones, para montar cursos a partir de itinerarios (fase 2 del
mapa: PLAN_ITINERARIOS.md, F0; en Julia desde PLAN_SISTEMA_JULIA.md, F4: hace lo mismo que secciones.py)

    julia --project=Julia/Servidor herramientas/mapa/secciones.jl

Lee el markdeep de cada unidad del mapa (Mapa/conceptos.json → unidades → pagina) y lo parte por sus encabezados (# a
######, fuera del código). Cada encabezado se empareja, EN ORDEN, con el ancla que markdeep le da de verdad
(herramientas/mapa/anclas.json, que lee actualizar_mapa en Chrome): así no hay que imitar cómo construye markdeep las
anclas.

Escribe Mapa/secciones.json y su copia Mapa/secciones.js (window.MAPA_SECCIONES, para file://):
    { "<pagina, relativa a Temas/>": [ { "ancla", "titulo", "nivel", "cuerpo", "huella" }, ... ] }
en el orden de la página. El «cuerpo» de una sección es su texto PROPIO: desde su encabezado (sin él) hasta el encabezado
siguiente, de cualquier nivel. La huella (SHA-1 del cuerpo) sirve para saber si algo precalculado ha quedado desfasado.
El primer elemento (nivel 1) es el título de la página con su introducción.

Ejecutarlo cuando cambie el texto de un capítulo (lo llama actualizar_mapa al final). Al terminar pone al día las
fuentes de cada concepto del mapa (Mapa/fuentes.js) y el índice del asistente (md/asistente_indice.js).
=#
isdefined(Main, :Comun) || Base.include(Main, joinpath(@__DIR__, "..", "comun", "Comun.jl"))
isdefined(Main, :FuentesMapa) || Base.include(Main, joinpath(@__DIR__, "..", "bibliografia", "fuentes_mapa.jl"))
isdefined(Main, :IndiceAsistente) || Base.include(Main, joinpath(@__DIR__, "..", "asistente", "indice.jl"))

module Secciones

using Main.Comun
import Main.FuentesMapa, Main.IndiceAsistente
using SHA, Printf

const VALLA = r"^\s*(~{3,}|`{3,})"
const ENCABEZADO = r"^(#{1,6})\s+(.*?)\s*#*\s*$"

"(índice de línea, nivel, texto) de cada encabezado fuera de los bloques de código."
function encabezados(lineas)
    salida, valla = Tuple{Int, Int, String}[], nothing
    for (i, linea) in enumerate(lineas)
        m = match(VALLA, linea)
        if m !== nothing
            marca = m[1][1]
            if valla === nothing
                valla = marca
            elseif valla == marca && isempty(strip(linea[m.offset+ncodeunits(m.match):end]))
                valla = nothing       # (una valla CON lenguaje dentro de un bloque cierra y abre otro: sigue dentro)
            end
            continue
        end
        if valla === nothing
            e = match(ENCABEZADO, linea)
            e === nothing || push!(salida, (i, length(e[1]), String(e[2])))   # (con su marca de nivel, si la lleva)
        end
    end
    return salida
end

limpio(t) = String(strip(replace(replace(t, r"[*_`$\\]" => ""), r"\s+" => " ")))

function principal(raiz = RAIZ_SISTEMA; io = stdout)
    datos = leer_json(joinpath(raiz, "Mapa", "conceptos.json"))
    # (sin anclas leídas en Chrome todavía —un libro nuevo—, se emparejan los encabezados por su título)
    f_anclas = joinpath(raiz, "herramientas", "mapa", "anclas.json")
    anclas = isfile(f_anclas) ? leer_json(f_anclas) : Objeto()
    salida, avisos = Objeto(), String[]
    for u in datos["unidades"]
        pagina = u["pagina"]
        ruta = joinpath(raiz, "Temas", pagina)          # (las páginas de las unidades son relativas a Temas/)
        isfile(ruta) || continue
        lineas = split(replace(read(ruta, String), "\r\n" => "\n", "\r" => "\n"), '\n')[2:end]   # (1.ª línea: cabecera)
        enc = encabezados(lineas)
        lista = get(anclas, pagina, [])
        if length(enc) == length(lista) && all(e[2] == a["nivel"] for (e, a) in zip(enc, lista))
            pares = collect(zip(enc, lista))
        else
            push!(avisos, ta("{pagina}: {n} encabezados en el texto y {anclas} anclas: se emparejan por título"; pagina = pagina, n = length(enc), anclas = length(lista)))
            pares = Any[]
            for e in enc
                t = titulo_sin_nivel(e[3])
                i = findfirst(x -> x["nivel"] == e[2] && limpio(x["texto"]) == limpio(t), lista)
                push!(pares, (e, i === nothing ? objeto("nivel" => e[2], "texto" => limpio(t), "ancla" => nothing) : lista[i]))
            end
        end
        secciones = Any[]
        for (k, ((i, nivel, texto), a)) in enumerate(pares)
            fin = k < length(pares) ? pares[k+1][1][1] - 1 : length(lineas)
            cuerpo = strip(join(lineas[i+1:fin], "\n"), '\n')
            s = objeto("ancla" => get(a, "ancla", nothing), "titulo" => a["texto"], "nivel" => nivel,
                       "cuerpo" => cuerpo, "huella" => bytes2hex(sha1(cuerpo))[1:12])
            # (el nivel, solo en las secciones marcadas: lo demás de secciones.json no cambia; la huella es la del
            # CUERPO, así que marcar una sección no desfasa sus conceptos ni sus resúmenes)
            seccion_avanzada(texto) && (s["avanzada"] = true)
            push!(secciones, s)
        end
        salida[pagina] = secciones
        # ¿Se encuentran todas las secciones en las que el mapa dice que se explica algo?
        titulos = Set(s["titulo"] for s in secciones)
        for c in datos["conceptos"]
            d = verdadero(get(c, "definido_en", nothing)) ? c["definido_en"] : Objeto()
            if get(d, "unidad", nothing) == u["id"] && verdadero(get(d, "seccion", nothing)) && !(d["seccion"] in titulos)
                push!(avisos, ta("{id}: sección «{seccion}» no encontrada en {pagina}"; id = c["id"], seccion = d["seccion"], pagina = pagina))
            end
        end
    end
    # (secciones.json, como json.dump sin salto final; secciones.js, con él)
    escribir_texto(joinpath(raiz, "Mapa", "secciones.json"), json_texto(salida; sangria = 1))
    f_js = joinpath(raiz, "Mapa", "secciones.js")
    escribir_texto(f_js, "// Generado por herramientas/mapa/secciones.jl: el texto de los capítulos por secciones (copia de secciones.json)\n" *
                         "window.MAPA_SECCIONES = " * json_texto(salida) * ";\n")
    n = sum(length(v) for v in values(salida); init = 0)
    println(io, ta("{n} secciones de {paginas} páginas en Mapa/secciones.json ({kb} KB)"; n = n, paginas = length(salida),
                   kb = @sprintf("%.0f", filesize(f_js) / 1024)))
    FuentesMapa.principal(raiz; io)
    IndiceAsistente.principal(raiz; io)
    if !isempty(avisos)
        println(io, "\n", ta("AVISOS ({n})"; n = length(avisos)))
        foreach(a -> println(io, "  - ", a), avisos)
    end
end

main(args) = (principal(); 0)

end # module Secciones

abspath(PROGRAM_FILE) == (@__FILE__) && exit(Secciones.main(ARGS))
