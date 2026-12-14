#=
figuras.jl — the figures of the chapter «Showcase», REPRODUCIBLE: this script draws them again. It only uses Julia
(it writes the SVG by hand), so it needs no package:

    julia Temas/Muestrario/img/figuras.jl
=#

"The triangular numbers 1, 3, 6, 10 as triangles of dots: the sum 1 + 2 + … + n, seen."
function triangular(file; up_to = 4, r = 7, step = 20, gap = 40)
    pieces = String[]
    x0 = 20
    height = up_to * step + 40
    for n in 1:up_to
        for row in 1:n, k in 1:row
            cx = x0 + (k - 1) * step + (n - row) * step / 2
            cy = 20 + (row - 1) * step
            push!(pieces, """<circle cx="$cx" cy="$cy" r="$r" fill="#1d3a5f"/>""")
        end
        push!(pieces, """<text x="$(x0 + (n - 1) * step / 2)" y="$(height - 8)" text-anchor="middle" """ *
                      """font-family="Georgia, serif" font-size="15" fill="#333">$(n * (n + 1) ÷ 2)</text>""")
        x0 += n * step + gap
    end
    width = x0 - gap + 10
    open(file, "w") do f
        println(f, """<svg xmlns="http://www.w3.org/2000/svg" width="$width" height="$height" viewBox="0 0 $width $height">""")
        foreach(t -> println(f, "  ", t), pieces)
        println(f, "</svg>")
    end
    return file
end

triangular(joinpath(@__DIR__, "triangulares.svg"))
