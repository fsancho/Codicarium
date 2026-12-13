# svg.jl — las piezas con que diagramas.jl dibuja los diagramas del tutorial: cajas, bandas, flechas y textos, en SVG.
#
# Un diagrama es un `Lienzo` al que se añaden piezas con coordenadas a mano (en píxeles; el SVG escala con la página).
# Los colores son los del panel: cada CAPA (lo que escribe el autor, lo que se deriva, lo que propone un modelo, lo que
# se publica) con el suyo, el de la página Estado, para que el lector reconozca en el texto lo que verá en el panel.

include(joinpath(@__DIR__, "..", "..", "comun", "reemplazar.jl"))   # reemplazar_fichero (solo Base)

const CAPAS = Dict(
    :fuente      => "#9aa5b1",   # lo escribe el autor
    :derivada    => "#7fa7c9",   # se deriva solo
    :llm         => "#a593d6",   # lo propone un modelo
    :publicacion => "#7cb88a",   # se publica
    :sistema     => "#1d3a5f",   # el sistema (el acento)
    :persona     => "#c9a227",   # lo de cada persona
    :neutra      => "#b8c2cc")
const ACENTO = "#1d3a5f"
const TINTA = "#2b3640"
const GRIS = "#5b6b7b"
const BORDE = "#c9d3de"
const LETRA = "'Segoe UI', 'Helvetica Neue', Helvetica, Arial, sans-serif"
const MONO = "Consolas, 'DejaVu Sans Mono', Menlo, monospace"

mutable struct Lienzo
    ancho::Int
    alto::Int
    partes::Vector{String}
end
Lienzo(ancho, alto) = Lienzo(ancho, alto, String[])

esc(t) = replace(string(t), "&" => "&amp;", "<" => "&lt;", ">" => "&gt;", "\"" => "&quot;")
num(x) = string(round(x; digits = 1))
color(c::Symbol) = CAPAS[c]
color(c::AbstractString) = c

# Un rectángulo con nombre: sus puntos de enganche para las flechas
struct Caja
    x::Float64; y::Float64; w::Float64; h::Float64
end
izq(b::Caja, f = 0.5) = (b.x, b.y + f * b.h)
der(b::Caja, f = 0.5) = (b.x + b.w, b.y + f * b.h)
arr(b::Caja, f = 0.5) = (b.x + f * b.w, b.y)
aba(b::Caja, f = 0.5) = (b.x + f * b.w, b.y + b.h)
centro(b::Caja) = (b.x + b.w / 2, b.y + b.h / 2)

function texto!(L, x, y, t; tam = 13, col = TINTA, peso = "normal", ancla = "start", fuente = LETRA, estilo = "normal",
                halo = false, espaciado = 0)
    h = halo ? " stroke=\"#fff\" stroke-width=\"4\" stroke-linejoin=\"round\" paint-order=\"stroke\"" : ""
    e = espaciado == 0 ? "" : " letter-spacing=\"$(espaciado)\""
    # (lo que va entre comillas invertidas, en monoespaciada: «tu lista (`~/.libros-vivos/`)»)
    trozos = split(string(t), '`')
    cuerpo = length(trozos) < 3 ? esc(t) :
        join([isodd(i) ? esc(p) : "<tspan font-family=\"$(MONO)\" font-size=\"$(tam - 0.5)\" font-style=\"normal\">$(esc(p))</tspan>"
              for (i, p) in enumerate(trozos)])
    push!(L.partes, "<text x=\"$(num(x))\" y=\"$(num(y))\" font-family=\"$(fuente)\" font-size=\"$(tam)\" fill=\"$(color(col))\" " *
                    "font-weight=\"$(peso)\" font-style=\"$(estilo)\" text-anchor=\"$(ancla)\"$(h)$(e)>$(cuerpo)</text>")
end

# Varias líneas: las que empiezan por «`» van en monoespaciada (nombres de ficheros), las demás en la letra normal
function lineas!(L, x, y, ls; tam = 12, col = GRIS, salto = tam + 4, ancla = "start")
    for (i, l) in enumerate(ls)
        mono = startswith(l, "`") && count(==('`'), l) == 1     # (toda la línea; si hay más, van por trozos)
        texto!(L, x, y + (i - 1) * salto, mono ? strip(l, '`') : l; tam = mono ? tam - 0.5 : tam, col = col,
               fuente = mono ? MONO : LETRA, ancla = ancla)
    end
end

# Una caja: fondo blanco, borde fino y, a la izquierda, la franja del color de su capa (como las piezas del panel).
# Alto automático si h = 0: título y líneas.
function caja!(L, x, y, w, h = 0; titulo = "", lineas = String[], capa = :neutra, tam = 13.5, tam_lineas = 12,
               fondo = "#fff", franja = true, borde = BORDE, centrar = false, grueso = 1, discontinua = false)
    salto = tam_lineas + 4
    h == 0 && (h = 14 + (isempty(titulo) ? 0 : tam + 4) + length(lineas) * salto + 4)
    d = discontinua ? " stroke-dasharray=\"5 4\"" : ""
    # (la franja: la caja entera del color de la capa y, encima, el fondo desplazado; después, el borde)
    franja && push!(L.partes, "<rect x=\"$(num(x))\" y=\"$(num(y))\" width=\"$(num(w))\" height=\"$(num(h))\" rx=\"7\" fill=\"$(color(capa))\"/>")
    push!(L.partes, "<rect x=\"$(num(x + (franja ? 5 : 0)))\" y=\"$(num(y))\" width=\"$(num(w - (franja ? 5 : 0)))\" height=\"$(num(h))\" rx=\"7\" fill=\"$(fondo)\"/>")
    push!(L.partes, "<rect x=\"$(num(x))\" y=\"$(num(y))\" width=\"$(num(w))\" height=\"$(num(h))\" rx=\"7\" fill=\"none\" " *
                    "stroke=\"$(color(borde))\" stroke-width=\"$(grueso)\"$(d)/>")
    cx = centrar ? x + w / 2 : x + (franja ? 14 : 10)
    an = centrar ? "middle" : "start"
    yt = y + 8 + tam
    if !isempty(titulo)
        for (i, t) in enumerate(split(titulo, '\n'))
            texto!(L, cx, yt + (i - 1) * (tam + 3), t; tam = tam, col = ACENTO, peso = "600", ancla = an)
        end
        yt += (count(==('\n'), titulo)) * (tam + 3) + salto + 2
    end
    lineas!(L, cx, yt, lineas; tam = tam_lineas, ancla = an)
    return Caja(x, y, w, h)
end

# Una banda: el fondo de una columna o de una zona, con su título arriba
function banda!(L, x, y, w, h; titulo = "", sub = "", capa = :neutra, opacidad = 0.13, tam = 14)
    c = color(capa)
    push!(L.partes, "<rect x=\"$(num(x))\" y=\"$(num(y))\" width=\"$(num(w))\" height=\"$(num(h))\" rx=\"10\" fill=\"$(c)\" " *
                    "fill-opacity=\"$(opacidad)\" stroke=\"$(c)\" stroke-opacity=\"0.55\"/>")
    isempty(titulo) || texto!(L, x + 12, y + 8 + tam, uppercase(titulo); tam = tam - 2, col = ACENTO, peso = "700", espaciado = 0.8)
    isempty(sub) || texto!(L, x + 12, y + 8 + tam + 17, sub; tam = 11.5, col = GRIS, estilo = "italic")
    return Caja(x, y, w, h)
end

# Una píldora: un rótulo redondeado (cabeceras de columna, pasos)
function pildora!(L, x, y, w, h, t; capa = :sistema, tam = 13, claro = false)
    c = color(capa)
    push!(L.partes, "<rect x=\"$(num(x))\" y=\"$(num(y))\" width=\"$(num(w))\" height=\"$(num(h))\" rx=\"$(num(h / 2))\" " *
                    (claro ? "fill=\"#fff\" stroke=\"$(c)\" stroke-width=\"1.5\"/>" : "fill=\"$(c)\"/>"))
    for (i, l) in enumerate(split(t, '\n'))
        n = count(==('\n'), t) + 1
        texto!(L, x + w / 2, y + h / 2 + tam * 0.36 + (i - (n + 1) / 2) * (tam + 2), l; tam = tam,
               col = claro ? ACENTO : "#fff", peso = "600", ancla = "middle")
    end
    return Caja(x, y, w, h)
end

# Una flecha: de un punto a otro, recta o curva (curva = desplazamiento de los puntos de control), con su etiqueta.
# `por` = puntos intermedios (una línea quebrada con esquinas redondeadas).
function flecha!(L, a, b; etiqueta = "", col = GRIS, discontinua = false, curva = nothing, por = [], grosor = 1.6,
                 pos = 0.5, dx = 0, dy = -6, tam = 11.5, ancla = "middle", punta = true, doble = false)
    c = color(col)
    d = discontinua ? " stroke-dasharray=\"6 4\"" : ""
    id = "p" * string(hash(c); base = 16)[1:6]
    m = punta ? " marker-end=\"url(#$(id))\"" : ""
    m *= doble ? " marker-start=\"url(#$(id)i)\"" : ""
    if curva !== nothing
        (c1, c2) = curva
        camino = "M$(num(a[1])),$(num(a[2])) C$(num(c1[1])),$(num(c1[2])) $(num(c2[1])),$(num(c2[2])) $(num(b[1])),$(num(b[2]))"
        t = pos
        bx(p, q, r, s) = (1 - t)^3 * p + 3(1 - t)^2 * t * q + 3(1 - t) * t^2 * r + t^3 * s
        mx, my = bx(a[1], c1[1], c2[1], b[1]), bx(a[2], c1[2], c2[2], b[2])
    elseif !isempty(por)
        pts = [a; por; b]
        camino = "M$(num(a[1])),$(num(a[2]))"
        for i in 2:length(pts)-1
            p, q, r = pts[i-1], pts[i], pts[i+1]
            rad = min(10, hypot(q[1] - p[1], q[2] - p[2]) / 2, hypot(r[1] - q[1], r[2] - q[2]) / 2)
            u1 = ((q[1] - p[1]), (q[2] - p[2])) ./ max(hypot(q[1] - p[1], q[2] - p[2]), 1e-9)
            u2 = ((r[1] - q[1]), (r[2] - q[2])) ./ max(hypot(r[1] - q[1], r[2] - q[2]), 1e-9)
            camino *= " L$(num(q[1] - u1[1] * rad)),$(num(q[2] - u1[2] * rad)) Q$(num(q[1])),$(num(q[2])) $(num(q[1] + u2[1] * rad)),$(num(q[2] + u2[2] * rad))"
        end
        camino *= " L$(num(b[1])),$(num(b[2]))"
        k = clamp(round(Int, pos * (length(pts) - 1)), 1, length(pts) - 1)
        mx, my = (pts[k][1] + pts[k+1][1]) / 2, (pts[k][2] + pts[k+1][2]) / 2
    else
        camino = "M$(num(a[1])),$(num(a[2])) L$(num(b[1])),$(num(b[2]))"
        mx, my = a[1] + pos * (b[1] - a[1]), a[2] + pos * (b[2] - a[2])
    end
    push!(L.partes, "<path d=\"$(camino)\" fill=\"none\" stroke=\"$(c)\" stroke-width=\"$(grosor)\"$(d)$(m)/>")
    if !isempty(etiqueta)
        for (i, l) in enumerate(split(etiqueta, '\n'))
            texto!(L, mx + dx, my + dy + (i - 1) * (tam + 3), l; tam = tam, col = col === GRIS ? GRIS : c, estilo = "italic",
                   ancla = ancla, halo = true)
        end
    end
end

# Las puntas de flecha: una por color usado (se buscan en las flechas al escribir el fichero)
function puntas(L)
    cs = unique(m.captures[1] for p in L.partes for m in eachmatch(r"stroke=\"(#[0-9a-fA-F]{6})\" stroke-width=\"[\d.]+\"[^>]*marker", p))
    join(["<marker id=\"p$(string(hash(c); base = 16)[1:6])\" viewBox=\"0 0 10 10\" refX=\"9\" refY=\"5\" markerWidth=\"7\" markerHeight=\"7\" " *
          "orient=\"auto-start-reverse\"><path d=\"M0,0 L10,5 L0,10 z\" fill=\"$(c)\"/></marker>" *
          "<marker id=\"p$(string(hash(c); base = 16)[1:6])i\" viewBox=\"0 0 10 10\" refX=\"9\" refY=\"5\" markerWidth=\"7\" markerHeight=\"7\" " *
          "orient=\"auto-start-reverse\"><path d=\"M0,0 L10,5 L0,10 z\" fill=\"$(c)\"/></marker>" for c in cs], "\n")
end

# Un círculo (los puntos de los recorridos)
function punto!(L, x, y, r; col = ACENTO, hueco = false, grosor = 2)
    push!(L.partes, "<circle cx=\"$(num(x))\" cy=\"$(num(y))\" r=\"$(num(r))\" " *
                    (hueco ? "fill=\"#fff\" stroke=\"$(color(col))\" stroke-width=\"$(grosor)\"/>" : "fill=\"$(color(col))\"/>"))
end
linea!(L, a, b; col = BORDE, grosor = 1, discontinua = false) =
    push!(L.partes, "<line x1=\"$(num(a[1]))\" y1=\"$(num(a[2]))\" x2=\"$(num(b[1]))\" y2=\"$(num(b[2]))\" stroke=\"$(color(col))\" " *
                    "stroke-width=\"$(grosor)\"$(discontinua ? " stroke-dasharray=\"4 4\"" : "")/>")

# Escribir el fichero (con su descripción, para quien lo abra: de dónde sale y cómo se rehace)
function guardar(L, fichero, titulo)
    mkpath(dirname(fichero))
    svg = """<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 $(L.ancho) $(L.alto)" width="$(L.ancho)" height="$(L.alto)" role="img" aria-label="$(esc(titulo))">
    <!-- $(esc(titulo)). Generado por herramientas/libro/diagramas/diagramas.jl: no editar a mano. -->
    <defs>$(puntas(L))</defs>
    <rect width="100%" height="100%" fill="#fff"/>
    $(join(L.partes, "\n"))
    </svg>
    """
    tmp = fichero * ".tmp"
    write(tmp, svg)
    reemplazar_fichero(tmp, fichero)
    println("✓ ", relpath(fichero, RAIZ))
end

# Una lista de dos columnas: el nombre (en monoespaciada si empieza por «`») y su explicación
function pares!(L, x, y, ps; sep = 130, tam = 12, salto = tam + 5)
    for (i, (a, b)) in enumerate(ps)
        lineas!(L, x, y + (i - 1) * salto, [a]; tam = tam)
        texto!(L, x + sep, y + (i - 1) * salto, b; tam = tam, col = GRIS)
    end
end
