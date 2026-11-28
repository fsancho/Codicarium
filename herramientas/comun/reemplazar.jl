#=
reemplazar.jl — poner un fichero nuevo en lugar de otro sin perder nunca el original (herramienta del SISTEMA)

Solo usa Base: lo incluye Comun.jl (y lo exporta), y también los scripts que no cargan Comun (los del asistente y del
mapa que van en el entorno del libro, y las huellas del panel):

    @isdefined(reemplazar_fichero) || include(joinpath(@__DIR__, "..", "comun", "reemplazar.jl"))

Por qué (26-11-2026): los registros se guardaban escribiendo «x.json.tmp» y después `mv(tmp, x; force = true)`. En
Windows, si otro programa tiene «x.json» abierto en ese momento (Nextcloud mientras lo sube, un editor, el
indexador), el renombrado falla y `mv` BORRA entonces el destino antes de reintentar; como el nombre sigue ocupado
hasta que ese programa lo suelta, los demás intentos también fallan y el registro desaparece (lo nuevo queda solo en
el .tmp). Pasó dos veces al revisar imágenes en el panel. Aquí el reemplazo es siempre de una vez (en Windows,
MoveFileEx con reemplazo): o se hace entero o no se hace, y se reintenta con esperas crecientes.
=#

"""
    reemplazar_fichero(nuevo, destino; espera_max = 30, io = nothing) -> destino

Pone el fichero `nuevo` (normalmente `destino * ".tmp"`, recién escrito) en lugar de `destino`, de una sola vez y SIN
borrar antes `destino`. Si otro programa lo tiene abierto, reintenta con esperas crecientes durante `espera_max`
segundos (con `io`, avisa allí una vez de que espera). Si no lo consigue, lanza un error y deja los dos ficheros como
estaban: el original intacto y lo nuevo en `nuevo`.
"""
function reemplazar_fichero(nuevo::AbstractString, destino::AbstractString; espera_max::Real = 30, io = nothing)
    inicio, pausa, avisado = time(), 0.1, false
    while true
        try
            Base.Filesystem.rename(nuevo, destino)          # reemplaza si existe; si falla, no toca `destino`
            return destino
        catch err
            (err isa Base.IOError && err.code != Base.UV_ENOENT) || rethrow()
            if time() - inicio > espera_max
                error("no se ha podido guardar $(basename(destino)): otro programa (Nextcloud, un editor...) lo tiene " *
                      "abierto. El fichero anterior sigue intacto y lo nuevo está en $(basename(nuevo)); vuelve a intentarlo.")
            end
            if io !== nothing && !avisado && time() - inicio > 1
                println(io, "    (", basename(destino), " está bloqueado por otro programa: espero)"); flush(io)
                avisado = true
            end
            sleep(pausa)
            pausa = min(2pausa, 2.0)
        end
    end
end
