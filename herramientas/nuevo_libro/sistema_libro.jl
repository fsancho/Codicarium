#=
sistema_libro.jl — lo que comparten nuevo_libro.jl y actualizar_sistema.jl: QUÉ ES EL SISTEMA de un libro (sistema.toml +
git), la huella de cada fichero y el registro de lo que recibió cada libro (herramientas/sistema_instalado.json).
(En Julia desde PLAN_SISTEMA_JULIA.md, F2: lo mismo que hacían nuevo_libro.py y actualizar_sistema.py.)
=#
isdefined(Main, :Comun) || Base.include(Main, joinpath(@__DIR__, "..", "comun", "Comun.jl"))

module SistemaLibro

using Main.Comun
using TOML, SHA, Dates

export ficheros_sistema, lineas_del_libro, huella_sistema, commit_de, escribir_registro, nombre_sistema, REGISTRO, ErrorLibro

const REGISTRO = "herramientas/sistema_instalado.json"

"Un error que se cuenta al autor (sin traza)."
struct ErrorLibro <: Exception
    mensaje::String
end
Base.showerror(io::IO, e::ErrorLibro) = print(io, e.mensaje)

"""
    ficheros_sistema(raiz) -> Vector{String}

Los ficheros del SISTEMA (rutas desde la raíz, con «/»): los de git (también los nuevos aún sin commit, pero nunca los
que .gitignore deja fuera, como llm.toml) que sistema.toml incluye y no excluye.
"""
function ficheros_sistema(raiz)
    s = TOML.parsefile(joinpath(raiz, "sistema.toml"))["sistema"]
    salida = IOBuffer()
    p = run(pipeline(Cmd(`git -C $raiz ls-files -z --cached --others --exclude-standard`; ignorestatus = true);
                     stdout = salida, stderr = devnull))
    p.exitcode == 0 || throw(ErrorLibro(ta("No se puede leer la lista de ficheros de git: el sistema se copia desde un repositorio.")))
    en_git = [String(x) for x in split(String(take!(salida)), '\0') if !isempty(x)]
    return sort([f for f in en_git if casa_algun_comodin(f, s["incluir"]) && !casa_algun_comodin(f, get(s, "excluir", String[])) &&
                 isfile(joinpath(raiz, f))])
end

"El nombre del sistema (`nombre` en sistema.toml; provisional, así que no se escribe en ningún otro sitio)."
nombre_sistema(raiz) = get(get(TOML.parsefile(joinpath(raiz, "sistema.toml")), "sistema", Dict()), "nombre",
                           "el sistema de códices")

"Lo que escribe la configuración de un libro en un fichero del sistema: líneas enteras o trozos de una línea."
struct Propias
    lineas::Union{Regex, Nothing}
    trozos::Union{Regex, Nothing}
end

"""
    lineas_del_libro(raiz) -> Dict{String, Propias}

{fichero: lo que escribe en él la configuración de cada libro (no es parte del sistema)}: las líneas enteras que casan con
`[sistema.lineas_del_libro]` de sistema.toml y los trozos que casan con `[sistema.trozos_del_libro]`.
"""
function lineas_del_libro(raiz)
    s = get(TOML.parsefile(joinpath(raiz, "sistema.toml")), "sistema", Dict())
    l = get(s, "lineas_del_libro", Dict())
    t = get(s, "trozos_del_libro", Dict())
    return Dict(k => Propias(haskey(l, k) ? Regex(l[k]) : nothing, haskey(t, k) ? Regex(t[k]) : nothing)
                for k in union(keys(l), keys(t)))
end

"El texto sin lo propio del libro (sin sus líneas y sin sus trozos)."
function sin_propias(datos, p::Propias)
    p.lineas === nothing || (datos = join([l for l in split(datos, '\n') if !occursin(p.lineas, l)], "\n"))
    p.trozos === nothing || (datos = replace(datos, p.trozos => ""))
    return datos
end

"La huella de un fichero del sistema: sin los fines de línea (\\r) ni lo propio de cada libro."
function huella_sistema(ruta, rel, propias)
    isfile(ruta) || return nothing
    datos = replace(read(ruta, String), "\r\n" => "\n")
    haskey(propias, rel) && (datos = sin_propias(datos, propias[rel]))
    return bytes2hex(sha256(datos))[1:20]
end

function commit_de(raiz)
    salida = IOBuffer()
    p = run(pipeline(Cmd(`git -C $raiz rev-parse --short HEAD`; ignorestatus = true); stdout = salida, stderr = devnull))
    return p.exitcode == 0 ? strip(String(take!(salida))) : ""
end

"""
    escribir_registro(destino, rels, origen)

El registro de lo instalado: la huella de cada fichero del sistema TAL COMO SE ENTREGÓ (la del sistema de origen). Así,
un conflicto ya entregado (con su .sistema-nuevo al lado) y luego juntado a mano por el autor cuenta la próxima vez como
«cambiado en el libro», y no vuelve a salir.
"""
function escribir_registro(destino, rels, origen)
    propias = lineas_del_libro(origen)
    ficheros = Objeto()
    for r in sort(rels)
        ficheros[r] = huella_sistema(joinpath(origen, r), r, propias)
    end
    # (si el códice ya tenía recibidos estos mismos ficheros, el registro se queda como estaba: reescribirlo solo por la
    #  fecha dejaría un cambio, y un commit, sin nada dentro en cada propagación que no le trae nada)
    camino = joinpath(destino, REGISTRO)
    if isfile(camino)
        antes = try get(leer_json(camino), "ficheros", nothing) catch; nothing end
        antes !== nothing && Dict{String, Any}(antes) == Dict{String, Any}(ficheros) && return
    end
    reg = objeto("descripcion" => "Los ficheros del SISTEMA tal como los recibió este libro (los escribe nuevo_libro.jl y " *
                                  "actualizar_sistema.jl): así se sabe qué ha cambiado el autor y qué el sistema. No editar.",
                 "origen_commit" => commit_de(origen), "fecha" => Dates.format(now(), "yyyy-mm-ddTHH:MM"), "ficheros" => ficheros)
    escribir_texto(joinpath(destino, REGISTRO), json_texto(reg; sangria = 1) * "\n")
end

"""
    herramienta_del_libro(raiz_libro, partes...; io = devnull) -> Bool

Ejecuta una herramienta de Julia de OTRO libro (su copia, p. ej. herramientas/indice/indice.jl), con el entorno con el
que corre este proceso (el del otro libro puede no estar instalado aún). Devuelve si ha ido bien; su salida va a `io`.
"""
function herramienta_del_libro(raiz_libro, partes...; io = devnull)
    script = joinpath(raiz_libro, partes...)
    isfile(script) || return false
    # (el entorno con el que corre ESTE proceso: seguro que está instalado)
    entorno = Base.active_project() === nothing ? joinpath(RAIZ_SISTEMA, "Julia", "Servidor") : dirname(Base.active_project())
    p = run(pipeline(Cmd(`$(Base.julia_cmd()) --project=$entorno --startup-file=no $script`; ignorestatus = true, dir = raiz_libro);
                     stdout = io, stderr = io))
    return p.exitcode == 0
end

end # module SistemaLibro
