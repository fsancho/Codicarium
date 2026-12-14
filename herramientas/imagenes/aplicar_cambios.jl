#=
aplicar_cambios.jl — aplica al registro los cambios de una sustitución de imágenes (en Julia desde PLAN_SISTEMA_JULIA.md,
F3: hace lo mismo que aplicar_cambios.py)

    julia --project=Julia/Servidor herramientas/imagenes/aplicar_cambios.jl             (desde la raíz)

Primero hace el inventario (para que entren las imágenes nuevas y salgan las borradas); después lee
herramientas/imagenes/cambios_*.json:
    { "nuevas":       {ruta: {tipo, nota}},                 imágenes propias nuevas
      "atribuciones": {ruta: {autor, fuente, licencia, tipo?, nota?}},  ajenas libres que se quedan
      "borradas":     [rutas] }                             (solo informativo: las quita el inventario)
y marca las nuevas como propias (licencia del libro) y las atribuidas como ajenas libres, todas revisadas, y regenera
los créditos visibles (generar_creditos). Los ficheros cambios_*.json aplicados pasan a herramientas/imagenes/aplicados/.
=#
isdefined(Main, :Comun) || Base.include(Main, joinpath(@__DIR__, "..", "comun", "Comun.jl"))
isdefined(Main, :Inventario) || Base.include(Main, joinpath(@__DIR__, "inventario.jl"))
isdefined(Main, :GenerarCreditos) || Base.include(Main, joinpath(@__DIR__, "generar_creditos.jl"))

module AplicarCambios

using Main.Comun
import Main.Inventario, Main.GenerarCreditos

function aplicar(raiz = RAIZ_SISTEMA; io = stdout)
    Inventario.inventario(raiz; io)
    fichero = joinpath(raiz, "img", "creditos.json")
    r = leer_json(fichero)
    cfg = configuracion_libro(raiz)                    # las imágenes propias: del autor, con la licencia de los textos
    autor, licencia = dato(cfg, "libro", "autor", ""), dato(cfg, "libro", "licencia_textos", "")
    carpeta = joinpath(raiz, "herramientas", "imagenes")
    mkpath(joinpath(carpeta, "aplicados"))
    for nombre in sort([f for f in readdir(carpeta) if startswith(f, "cambios_") && endswith(f, ".json")])
        f = joinpath(carpeta, nombre)
        c = leer_json(f)
        faltan = String[]
        for (ruta, d) in get(c, "nuevas", Objeto())
            ruta = replace(ruta, '\\' => '/')
            haskey(r, ruta) || (push!(faltan, ruta); continue)
            for (k, v) in ("tipo" => get(d, "tipo", ""), "origen" => "propia", "autor" => autor,
                           "licencia" => licencia, "fuente" => get(d, "fuente", ""), "accion" => "mantener",
                           "nota" => get(d, "nota", ""), "revisado" => true)
                r[ruta][k] = v
            end
        end
        for (ruta, d) in get(c, "atribuciones", Objeto())
            ruta = replace(ruta, '\\' => '/')
            haskey(r, ruta) || (push!(faltan, ruta); continue)
            r[ruta]["origen"] = "ajena_libre"; r[ruta]["accion"] = "atribuir"; r[ruta]["revisado"] = true
            for k in ("autor", "fuente", "licencia", "tipo", "nota")
                haskey(d, k) && (r[ruta][k] = d[k])
            end
        end
        # (como Python, que escribe la lista con repr: ['a', 'b'])
        println(io, ta("{fichero}: {nuevas} nuevas, {atribuciones} atribuciones"; fichero = nombre,
                       nuevas = length(get(c, "nuevas", [])), atribuciones = length(get(c, "atribuciones", []))) *
                    (isempty(faltan) ? "" : ta("; NO están en el registro (¿no se usan?): [{rutas}]"; rutas = join(["'$x'" for x in faltan], ", "))))
        mv(f, joinpath(carpeta, "aplicados", nombre); force = true)
    end
    escribir_texto(fichero, json_texto(r; sangria = 1) * "\n")
    pend = [k for (k, e) in r if !(get(e, "accion", nothing) in ("mantener", "atribuir"))]
    println(io, ta("{n} imágenes en el registro; {pendientes} por resolver (sustituir, rehacer, redibujar, Commons)";
                   n = length(r), pendientes = length(pend)))
    GenerarCreditos.principal(raiz; io)
end

main(args) = (aplicar(); 0)

end # module AplicarCambios

abspath(PROGRAM_FILE) == (@__FILE__) && exit(AplicarCambios.main(ARGS))
