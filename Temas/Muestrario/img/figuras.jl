#=
figuras.jl — las figuras del capítulo «Muestrario», REPRODUCIBLES: este script las vuelve a dibujar. Solo usa Julia
(escribe el SVG a mano), así que no necesita ningún paquete:

    julia Temas/Muestrario/img/figuras.jl
=#

"Los números triangulares 1, 3, 6, 10 como triángulos de puntos: la suma 1 + 2 + … + n, vista."
function triangulares(fichero; hasta = 4, r = 7, paso = 20, hueco = 40)
    trozos = String[]
    x0 = 20
    alto = hasta * paso + 40
    for n in 1:hasta
        for fila in 1:n, k in 1:fila
            cx = x0 + (k - 1) * paso + (n - fila) * paso / 2
            cy = 20 + (fila - 1) * paso
            push!(trozos, """<circle cx="$cx" cy="$cy" r="$r" fill="#1d3a5f"/>""")
        end
        push!(trozos, """<text x="$(x0 + (n - 1) * paso / 2)" y="$(alto - 8)" text-anchor="middle" """ *
                      """font-family="Georgia, serif" font-size="15" fill="#333">$(n * (n + 1) ÷ 2)</text>""")
        x0 += n * paso + hueco
    end
    ancho = x0 - hueco + 10
    open(fichero, "w") do f
        println(f, """<svg xmlns="http://www.w3.org/2000/svg" width="$ancho" height="$alto" viewBox="0 0 $ancho $alto">""")
        foreach(t -> println(f, "  ", t), trozos)
        println(f, "</svg>")
    end
    return fichero
end

triangulares(joinpath(@__DIR__, "triangulares.svg"))
