#=
portal/motor/mapa_ruta.jl — EL MAPA de un itinerario (itinerarios.jl): un dibujo pequeño en el que cada códice es una región
de su color; cada parada, un pueblo con su número; y el camino, la carretera que los une. Se hace solo, a partir de las
paradas, y siempre sale igual (los números al azar son propios, con semilla fija: no cambia de una versión de Julia a otra).

  1. `colocar_pueblos`: sitios para las paradas, buscados por templado simulado: los de un códice, juntos; las regiones,
     sin mezclarse; la carretera, sin cruces ni pasar por encima de otro pueblo.
  2. `contorno`: la región de un códice es lo que queda cerca de sus pueblos y más cerca de ellos que de los demás, con el
     borde un poco ondulado (cuadrados que marchan, marching squares).
  3. `mapa_ruta`: el SVG. Lo mueve itinera.css (la carretera se dibuja al verlo); sin JavaScript, sale ya dibujado.
=#

const MAPA_ANCHO, MAPA_ALTO = 340.0, 210.0

"Números al azar propios (xorshift): los mismos en cualquier versión de Julia."
mutable struct Azar; s::UInt64; end
function (a::Azar)()
    a.s ⊻= a.s << 13; a.s ⊻= a.s >> 7; a.s ⊻= a.s << 17
    return (a.s >> 11) / 2.0^53
end

distancia(a, b) = hypot(a[1] - b[1], a[2] - b[2])
function distancia(p, a, b)                                         # (de un punto a un segmento)
    dx, dy = b[1] - a[1], b[2] - a[2]
    l = dx^2 + dy^2
    t = l == 0 ? 0.0 : clamp(((p[1] - a[1]) * dx + (p[2] - a[2]) * dy) / l, 0.0, 1.0)
    return hypot(p[1] - a[1] - t * dx, p[2] - a[2] - t * dy)
end
giro(a, b, c) = (b[1] - a[1]) * (c[2] - a[2]) - (b[2] - a[2]) * (c[1] - a[1])
se_cruzan(a, b, c, d) = giro(a, b, c) * giro(a, b, d) < 0 && giro(c, d, a) * giro(c, d, b) < 0

"Los pares de pueblos de una región que la mantienen unida (un árbol de recorrido mínimo)."
function union_region(P, is)
    dentro, fuera, pares = [is[1]], Set(is[2:end]), Tuple{Int, Int}[]
    while !isempty(fuera)
        _, a, b = minimum((distancia(P[a], P[b]), a, b) for a in dentro for b in fuera)
        push!(pares, (a, b)); push!(dentro, b); delete!(fuera, b)
    end
    return pares
end

function energia(P, L)
    n, e = length(P), 0.0
    for i in 1:n, j in 1:i-1
        d, minimo = distancia(P[i], P[j]), L[i] == L[j] ? 38.0 : 54.0
        d < minimo && (e += 0.05 * (minimo - d)^2)
        L[i] == L[j] && (e += 0.012 * d)                            # (los de un códice, juntos)
    end
    for i in 1:n-1
        e += 0.0012 * max(0.0, distancia(P[i], P[i+1]) - 52)^2       # (tramos de largo parecido)
        for k in 1:n
            (k == i || k == i + 1) && continue
            d = distancia(P[k], P[i], P[i+1])
            d < 22 && (e += 0.06 * (22 - d)^2)
        end
        for j in 1:i-2
            se_cruzan(P[i], P[i+1], P[j], P[j+1]) && (e += 25)
        end
        # (sin vueltas cerradas)
        if i > 1
            a, b = (P[i][1] - P[i-1][1], P[i][2] - P[i-1][2]), (P[i+1][1] - P[i][1], P[i+1][2] - P[i][2])
            c = (a[1] * b[1] + a[2] * b[2]) / (hypot(a...) * hypot(b...) + 1e-9)
            c < -0.3 && (e += 6 * (-0.3 - c))
        end
    end
    # las regiones, sin mezclarse: ningún pueblo cerca de lo que une a los de otra
    for l in unique(L)
        is = findall(==(l), L)
        for (a, b) in union_region(P, is), k in 1:n
            L[k] == l && continue
            d = distancia(P[k], P[a], P[b])
            d < 40 && (e += 0.08 * (40 - d)^2)
        end
    end
    return e + 0.01 * (P[1][1] - P[n][1])                            # (se empieza por la izquierda)
end

"Un sitio para cada parada; `L`, el códice de cada una."
function colocar_pueblos(L; intentos = 6, pasos = 7000)
    n, azar = length(L), Azar(0x2545F4914F6CDD1D)
    x0, x1, y0, y1 = 34.0, MAPA_ANCHO - 34, 32.0, MAPA_ALTO - 32
    mejor, e_mejor = Tuple{Float64, Float64}[], Inf
    for _ in 1:intentos
        P = [(x0 + (x1 - x0) * (i - 0.5) / n, y0 + (y1 - y0) * azar()) for i in 1:n]
        e = energia(P, L)
        for k in 1:pasos
            T = 8 * (1 - k / pasos)^2 + 1e-3
            i, r = 1 + floor(Int, n * azar()), 6 + 70 * (1 - k / pasos)
            antes = P[i]
            P[i] = (clamp(antes[1] + r * (2azar() - 1), x0, x1), clamp(antes[2] + r * (2azar() - 1), y0, y1))
            nueva = energia(P, L)
            nueva <= e || azar() < exp((e - nueva) / T) ? (e = nueva) : (P[i] = antes)
        end
        e < e_mejor && ((mejor, e_mejor) = (copy(P), e))
    end
    return llenar(mejor)
end

"Centrado, y estirado (sin pasarse) para llenar el mapa."
function llenar(P; borde = (42.0, 40.0), tope = 1.4)
    ajustes = map((1, 2), (MAPA_ANCHO, MAPA_ALTO)) do c, total
        a, b = extrema(p[c] for p in P)
        (min(tope, (total - 2borde[c]) / max(b - a, 1.0)), (a + b) / 2, total / 2)
    end
    return [ntuple(c -> ajustes[c][3] + ajustes[c][1] * (p[c] - ajustes[c][2]), 2) for p in P]
end

"Una función positiva dentro de la región de cada códice y negativa fuera."
function regiones(P, L)
    ls = unique(L)
    formas = [(is = findall(==(l), L); isempty(union_region(P, is)) ? [(is[1], is[1])] : union_region(P, is)) for l in ls]
    K = 7.0
    function cerca(c, p)                                            # (la distancia, suavizada: sin picos donde se juntan dos)
        return -K * log(sum(exp(-distancia(p, P[a], P[b]) / K) for (a, b) in formas[c]))
    end
    return ls, function (c, x, y)
        p = (x + 3.6sin(y / 11 + 1) + 1.6sin(y / 4.7), y + 3.6sin(x / 13 + 2) + 1.6sin(x / 5.3))
        d = cerca(c, p)
        otra = minimum((cerca(o, p) for o in eachindex(ls) if o != c); init = Inf)
        return min(33 - d, (otra - d) / 2 - 0.9)
    end
end

"El borde de {f > 0} en el mapa: el camino (d) de un <path>, con las esquinas redondeadas."
function contorno(f; paso = 4.0)
    nx, ny = round(Int, MAPA_ANCHO / paso), round(Int, MAPA_ALTO / paso)
    V = [i in (0, nx) || j in (0, ny) ? -1.0 : f(i * paso, j * paso) for i in 0:nx, j in 0:ny]
    corte(a, b) = (va = V[a...]; vb = V[b...]; t = va / (va - vb); paso .* ((a .- 1) .+ t .* (b .- a)))
    sigue, punto = Dict{Any, Any}(), Dict{Any, Any}()
    arista(a, b) = (k = minmax(a, b); get!(() -> corte(k...), punto, k); k)
    for i in 1:nx, j in 1:ny
        e = ((i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1))
        dentro = [V[q...] > 0 for q in e]
        # (con lo de dentro a un lado: se entra en la casilla por donde se sale de la región)
        salen = [arista(e[k], e[mod1(k + 1, 4)]) for k in 1:4 if dentro[k] && !dentro[mod1(k + 1, 4)]]
        entran = [arista(e[k], e[mod1(k + 1, 4)]) for k in 1:4 if !dentro[k] && dentro[mod1(k + 1, 4)]]
        for (a, b) in zip(salen, entran); sigue[a] = b; end
    end
    io = IOBuffer()
    r(x) = round(x; digits = 1)
    while !isempty(sigue)
        k = minimum(keys(sigue)); Q = Any[]
        while haskey(sigue, k); push!(Q, punto[k]); k = pop!(sigue, k); end
        length(Q) < 6 && continue
        medio(i) = (Q[mod1(i, length(Q))] .+ Q[mod1(i + 1, length(Q))]) ./ 2
        print(io, "M", join(r.(medio(0)), " "))
        for i in eachindex(Q); print(io, "Q", join(r.(Q[i]), " "), " ", join(r.(medio(i)), " ")); end
        print(io, "Z")
    end
    return String(take!(io))
end

"La carretera (d): una curva suave por todos los pueblos."
function carretera(P)
    r(x) = join(round.(x; digits = 1), " ")
    q(i) = P[clamp(i, 1, length(P))]
    t = 0.14                                                        # (poca curva: con más, se saldría de donde se ha comprobado)
    return "M" * r(P[1]) * join("C" * r(q(i) .+ t .* (q(i + 1) .- q(i - 1))) * " " * r(q(i + 1) .- t .* (q(i + 2) .- q(i))) * " " * r(q(i + 1)) for i in 1:length(P)-1)
end

"""
Dónde escribir los nombres de las regiones, en una línea o en dos, sin tapar nada: dentro de la suya si cabe; si no, en el
blanco de al lado; y si tampoco, en ningún sitio (también están debajo, con su color). Da (x, y, líneas) de cada una.
"""
function sitios_de_nombres(f, P, nombres)
    puestos = NTuple{4, Float64}[]                                  # (las cajas ya escritas: centro y mitades)
    n = length(P)
    return map(eachindex(nombres)) do c
        palabras = split(nombres[c])
        formas = [[nombres[c]]]
        length(palabras) > 1 && push!(formas, (k = cld(length(palabras), 2); [join(palabras[1:k], " "), join(palabras[k+1:end], " ")]))
        for dentro in (true, false), lineas in formas
            a, b = 2.6maximum(length, lineas) + 1, 5.5length(lineas)
            mejor, cuanto = nothing, dentro ? 0.0 : -Inf
            for x in a+2:3:MAPA_ANCHO-a-2, y in b+2:3:MAPA_ALTO-b-2
                any(q -> abs(x - q[1]) < a + q[3] + 3 && abs(y - q[2]) < b + q[4], puestos) && continue
                borde = [(x + u * a, y + v * b) for u in -1:0.08:1, v in (-1, 0, 1)]
                valor = dentro ? minimum(f(c, q...) for q in borde) : -maximum(f(o, q...) for o in eachindex(nombres), q in borde)
                valor > (dentro ? 1.0 : 1.5) || continue
                d = minimum(max(abs(x - p[1]) - a, abs(y - p[2]) - b) for p in P) - 9            # (hasta el pueblo más cercano)
                d > 1.5 || continue
                camino = minimum(distancia(q, P[i], P[i+1]) for q in borde, i in 1:n-1; init = 99.0)
                camino > 4 || continue
                nota = dentro ? min(d, camino, 3valor) : maximum(f(c, q...) for q in borde)      # (fuera: lo más cerca de la suya)
                # (y fuera, pegado a la suya y no a otra: si no, parecería el nombre de la de al lado)
                dentro || (nota > -9 && nota > 3 + maximum(f(o, q...) for o in eachindex(nombres) if o != c for q in borde; init = -Inf)) || continue
                nota > cuanto && ((mejor, cuanto) = ((x, y), nota))
            end
            mejor === nothing && continue
            push!(puestos, (mejor..., a, b))
            return (mejor..., lineas)
        end
        return nothing
    end
end

"""
    mapa_ruta(L, P, colores, nombres, titulos, claves) -> SVG

`L`, el códice de cada parada; `P`, su sitio (colocar_pueblos); `colores` y `nombres`, funciones del códice; `titulos` y
`claves`, los de cada parada (la clave, para marcar las hechas: itinera.js).
"""
function mapa_ruta(L, P, colores, nombres, titulos, claves)
    ls, f = regiones(P, L)
    io = IOBuffer()
    print(io, "<svg class=\"mapa\" viewBox=\"0 0 $(Int(MAPA_ANCHO)) $(Int(MAPA_ALTO))\" aria-hidden=\"true\">")
    for (c, l) in enumerate(ls)
        print(io, "<path class=\"region\" style=\"--c:$(colores(l))\" d=\"", contorno((x, y) -> f(c, x, y)), "\"/>")
    end
    for (l, s) in zip(ls, sitios_de_nombres(f, P, String.(nombres.(ls))))
        s === nothing && continue
        x, y, lineas = s
        for (k, linea) in enumerate(lineas)
            print(io, "<text class=\"nombre\" style=\"--c:$(colores(l))\" x=\"$x\" y=\"$(y + 3 + 11 * (k - (length(lineas) + 1) / 2))\">$(esc(linea))</text>")
        end
    end
    d = carretera(P)
    print(io, "<path class=\"arcen\" pathLength=\"1\" d=\"$d\"/><path class=\"carretera\" pathLength=\"1\" d=\"$d\"/>")
    largo = cumsum([0.0; [distancia(P[i], P[i+1]) for i in 1:length(P)-1]])
    for (k, p) in enumerate(P)
        cuando = round(largo[k] / max(largo[end], 1); digits = 3)    # (cuándo llega la carretera: de 0 a 1)
        print(io, "<g class=\"pueblo\" data-k=\"$(esc(claves[k]))\" style=\"--c:$(colores(L[k]));--t:$cuando\"><title>$(esc(titulos[k]))</title>",
              "<circle cx=\"$(round(p[1]; digits = 1))\" cy=\"$(round(p[2]; digits = 1))\" r=\"8.5\"/><text x=\"$(round(p[1]; digits = 1))\" y=\"$(round(p[2] + 3.4; digits = 1))\">$k</text></g>")
    end
    print(io, "</svg>")
    return String(take!(io))
end
