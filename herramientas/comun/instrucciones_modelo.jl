# instrucciones_modelo.jl — las INSTRUCCIONES a los modelos que proponen algo para el códice, en el idioma del CÓDICE
# (fase 2 de diseno/PLAN_IDIOMAS.md, paso 2.6). Sin dependencias fuera de Base y TOML: lo incluye Comun (y lo exporta), y
# también, sueltas, las herramientas con modelos de lenguaje que corren en el entorno del CÓDICE (resumenes.jl,
# pegamento.jl, proponer_conceptos.jl, autoevaluacion.jl, usos.jl), que no cargan Comun: en ese entorno, JSON puede ser
# el 0.21, con el que Comun no carga.
#
#     @isdefined(instrucciones_modelo) || include(joinpath(@__DIR__, "..", "comun", "instrucciones_modelo.jl"))
using TOML
# (el idioma del códice, el del servidor: Julia/Servidor/src/idioma.jl, si no está ya)
@isdefined(Idioma) || include(joinpath(@__DIR__, "..", "..", "Julia", "Servidor", "src", "idioma.jl"))

const MODELOS_IDIOMA = Dict{String, Dict{String, Any}}()
const _RAIZ_MODELOS = rstrip(normpath(joinpath(@__DIR__, "..", "..")), ['\\', '/'])
"""
    instrucciones_modelo(nombre, texto; raiz = <la del sistema>) -> String

Las instrucciones a un modelo de lenguaje que propone algo PARA EL CÓDICE (resúmenes, conceptos, pegamento,
preguntas, usos…) en el idioma del CÓDICE, que es en el que escribe el modelo: `texto` es la versión española (la del
código); la de otro idioma, `nombre = \"\"\"…\"\"\"` en herramientas/idiomas/modelos_<código>.toml. Sin ella, la española
(la pieza «Traducciones» avisa si falta). `nombre` es SIEMPRE un literal: así la comprobación los encuentra. Los huecos
(`{libro}`, `{n}`…) se rellenan DESPUÉS, con `replace`, para que todas las versiones los lleven.
"""
function instrucciones_modelo(nombre::AbstractString, texto::AbstractString; raiz = _RAIZ_MODELOS)
    codigo = Idioma.idioma_del_libro(raiz)
    codigo == "es" && return String(texto)
    tabla = get!(MODELOS_IDIOMA, codigo) do
        f = joinpath(_RAIZ_MODELOS, "herramientas", "idiomas", "modelos_$codigo.toml")
        isfile(f) ? TOML.parsefile(f) : Dict{String, Any}()
    end
    v = get(tabla, nombre, "")
    return v isa AbstractString && !isempty(strip(v)) ? String(v) : String(texto)
end
