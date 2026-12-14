#=
editar.jl — cambia los campos de una imagen en img/creditos.json (lo usa el panel; en Julia desde PLAN_SISTEMA_JULIA.md,
F3: hace lo mismo que editar.py)

    julia --project=Julia/Servidor herramientas/imagenes/editar.jl <ruta de la imagen> '<JSON con los cambios>'

Conserva el orden y el formato del fichero (los mismos que escribe inventario) y escribe la entrada resultante en la
salida estándar, en JSON. Después pone al día los créditos visibles (generar_creditos). Desde el panel:
`EditarImagen.editar(raiz, ruta, cambios)`.
=#
isdefined(Main, :Comun) || Base.include(Main, joinpath(@__DIR__, "..", "comun", "Comun.jl"))
isdefined(Main, :GenerarCreditos) || Base.include(Main, joinpath(@__DIR__, "generar_creditos.jl"))

module EditarImagen

using Main.Comun
import Main.GenerarCreditos
using JSON

const EDITABLES = Set(["tipo", "origen", "autor", "fuente", "licencia", "accion", "nota", "revisado"])

struct ErrorImagen <: Exception
    mensaje::String
end
Base.showerror(io::IO, e::ErrorImagen) = print(io, e.mensaje)

function editar(raiz, ruta, cambios)
    fichero = joinpath(raiz, "img", "creditos.json")
    registro = leer_json(fichero)
    haskey(registro, ruta) || throw(ErrorImagen(ta("imagen no registrada: {ruta}"; ruta = ruta)))
    for (k, v) in cambios
        k in EDITABLES || throw(ErrorImagen(ta("campo no editable: {campo}"; campo = k)))
        registro[ruta][k] = k == "revisado" ? v === true : texto_python(v)
    end
    escribir_texto(fichero * ".tmp", json_texto(registro; sangria = 1) * "\n")
    reemplazar_fichero(fichero * ".tmp", fichero)        # (nunca borra el registro si Nextcloud lo tiene abierto)
    # los créditos visibles (img/creditos.js y la lista de LICENCIA.md), al día con el registro
    GenerarCreditos.principal(raiz; io = devnull)
    return registro[ruta]
end

function main(args)
    length(args) == 2 || (println(stderr, "uso: editar.jl <ruta de la imagen> '<JSON con los cambios>'"); return 1)
    try
        println(json_texto(editar(RAIZ_SISTEMA, args[1], JSON.parse(args[2]))))
    catch e
        e isa ErrorImagen || rethrow()
        println(stderr, e.mensaje)
        return 1
    end
    return 0
end

end # module EditarImagen

abspath(PROGRAM_FILE) == (@__FILE__) && exit(EditarImagen.main(ARGS))
