#=
paginas.jl — comprueba las páginas del códice DIBUJADAS, en Chrome sin ventana (paginas.mjs, con Node): lo que solo se
ve cuando markdeep, markdeep-plus, MathJax y los scripts del sistema han hecho su trabajo.

    julia --project=Julia/Servidor herramientas/comprobar/paginas.jl                  (la portada y todos los capítulos)
    julia --project=Julia/Servidor herramientas/comprobar/paginas.jl Listas           (los que lo tengan en la carpeta)

Por cada página avisa de: imágenes que no cargan; referencias sin resolver ([[#x]] a una etiqueta que no existe, citas
a una referencia que no está en el registro, \ref de LaTeX); enlaces rotos (a un ancla de la misma página o de otra
revisada, o a una página que no existe); fórmulas que MathJax no entiende; marcado sin convertir en el texto visible
(«!!!tipo», órdenes de LaTeX, «[[#», «^[», vallas); y errores de la consola y excepciones de JavaScript.

Pensada para repasar un libro recién importado de LaTeX (herramientas/importar/latex.jl), pero vale para cualquier
códice tras un cambio grande. No corrige nada: es una lista de avisos para mirar a mano. Necesita Node 22+ y Chrome (o
Edge; otra ruta, en la variable CHROME). Unos segundos por página.
=#
isdefined(Main, :Comun) || Base.include(Main, joinpath(@__DIR__, "..", "comun", "Comun.jl"))

module ComprobarPaginas

using Main.Comun

"Las páginas que se revisan: la portada y los capítulos, en el orden del índice (y luego los que no estén en él)."
function paginas(raiz, filtro = "")
    temas = joinpath(raiz, "Temas")
    carpetas = String[]
    indice = joinpath(temas, "indice.json")
    if isfile(indice)
        for parte in get(leer_json(indice), "partes", []), cap in get(parte, "capitulos", [])
            push!(carpetas, cap["carpeta"])
        end
    end
    if isdir(temas)
        append!(carpetas, sort([d for d in readdir(temas) if !startswith(d, ".") && !startswith(d, "_") && !(d in carpetas)]))
    end
    ps = ["Temas/$c/index.html" for c in carpetas if isfile(joinpath(temas, c, "index.html")) && occursin(filtro, c)]
    isempty(filtro) && isfile(joinpath(raiz, "index.html")) && pushfirst!(ps, "index.html")
    return ps
end

function main(args)
    raiz = RAIZ_SISTEMA
    filtro = isempty(args) ? "" : args[1]
    ps = paginas(raiz, filtro)
    if isempty(ps)
        println(isempty(filtro) ? ta("No hay páginas que revisar.") : ta("No hay páginas que revisar con «{filtro}» en su carpeta."; filtro = filtro))
        return 0
    end
    if Sys.which("node") === nothing
        println(ta("Hace falta Node (22 o posterior) para abrir las páginas en Chrome sin ventana."))
        return 2
    end
    println(tna(length(ps), "Revisando {n} página en Chrome sin ventana…", "Revisando {n} páginas en Chrome sin ventana…"), "\n")
    flush(stdout)
    p = run(Cmd(`node $(joinpath(@__DIR__, "paginas.mjs")) $raiz $ps`; ignorestatus = true, dir = raiz))
    return p.exitcode
end

end # module ComprobarPaginas

abspath(PROGRAM_FILE) == (@__FILE__) && exit(ComprobarPaginas.main(ARGS))
