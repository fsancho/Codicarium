#=
fusionar_propuestas.jl — incorpora al registro las propuestas de una preclasificación (en Julia desde
PLAN_SISTEMA_JULIA.md, F3: hace lo mismo que fusionar_propuestas.py)

    julia --project=Julia/Servidor herramientas/imagenes/fusionar_propuestas.jl           (desde la raíz)

Lee herramientas/imagenes/propuestas_*.json ({ruta: {tipo, origen, fuente_probable, accion, como, confianza,
observacion}}) y guarda cada propuesta en el campo "propuesta" de su imagen en img/creditos.json. No toca la
clasificación de las imágenes ya revisadas (solo su propuesta, que es orientativa).
=#
isdefined(Main, :Comun) || Base.include(Main, joinpath(@__DIR__, "..", "comun", "Comun.jl"))

module FusionarPropuestas

using Main.Comun

function fusionar(raiz = RAIZ_SISTEMA; io = stdout)
    fichero = joinpath(raiz, "img", "creditos.json")
    registro = leer_json(fichero)
    carpeta = joinpath(raiz, "herramientas", "imagenes")
    n, desconocidas = 0, String[]
    for nombre in sort([f for f in readdir(carpeta) if startswith(f, "propuestas_") && endswith(f, ".json")])
        for (ruta, p) in leer_json(joinpath(carpeta, nombre))
            ruta = replace(ruta, '\\' => '/')
            haskey(registro, ruta) || (push!(desconocidas, ruta); continue)
            registro[ruta]["propuesta"] = p
            n += 1
        end
    end
    escribir_texto(fichero, json_texto(registro; sangria = 1) * "\n")
    sin = count(e -> !verdadero(get(e, "revisado", nothing)) && !verdadero(get(e, "propuesta", nothing)), values(registro))
    println(io, ta("{n} propuestas incorporadas; {sin} imágenes sin revisar ni propuesta"; n = n, sin = sin))
    # (como Python, que escribe la lista con repr: ['a', 'b'])
    isempty(desconocidas) || println(io, ta("rutas que no están en el registro: [{rutas}]"; rutas = join(["'$x'" for x in first(desconocidas, 10)], ", ")))
end

main(args) = (fusionar(); 0)

end # module FusionarPropuestas

abspath(PROGRAM_FILE) == (@__FILE__) && exit(FusionarPropuestas.main(ARGS))
