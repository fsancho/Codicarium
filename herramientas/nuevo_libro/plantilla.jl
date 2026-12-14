#=
plantilla.jl — cómo se vuelve un fichero de la PLANTILLA de un códice nuevo (esqueleto/ y ejemplo/, aquí al lado) el
fichero del códice, según su IDIOMA. Lo usan nuevo_libro.jl, al crear el códice, y tutorial/primeros_pasos.jl, para
saber si un capítulo sigue siendo el de la plantilla (y así lo hacen igual).

  - VARIANTES: un fichero puede tener al lado su versión en otro idioma, con el código antes de la última extensión
    (LEEME.en.md, Julia/empieza.en.html, llm.toml.en.ejemplo). En un códice de ese idioma se usa la variante, con el
    nombre del original; en los demás, la variante no se copia. Los códigos: los de los catálogos md/idiomas/.
  - TEXTOS {{t:Texto}}: el texto en el idioma del códice (catálogos de md/idiomas/), con los datos como huecos
    ({librerias}).
  - NOMBRES (nombres.toml): los que la plantilla escribe en español y deben ir en el idioma del códice aunque el
    fichero no tenga variante —las carpetas de los capítulos de ejemplo, los ids que salen de ellas, las funciones y
    las librerías de ejemplo—. Se cambian como palabras enteras en las rutas y en el texto de cada fichero, tal como los
    lista la tabla (cada forma, explícita: Primer_Capitulo y primer_capitulo).
=#
isdefined(Main, :Comun) || Base.include(Main, joinpath(@__DIR__, "..", "comun", "Comun.jl"))

module Plantilla

using Main.Comun: RAIZ_SISTEMA
using Main.Comun.Idioma: t
using TOML

export codigos_idioma, variante, fichero_de_plantilla, nombres, renombrar, original_de, traducir_textos

"Los códigos de idioma con catálogo del lector (md/idiomas/<código>.js)."
codigos_idioma(raiz = RAIZ_SISTEMA) =
    Set(replace(f, ".js" => "") for f in readdir(joinpath(raiz, "md", "idiomas")) if occursin(r"^[a-z]{2,3}\.js$", f))

"Si `rel` es una variante de idioma (`X.en.md`), el match con (base, código, extensión); si no, `nothing`."
variante(rel, codigos) = (m = match(r"^(.*)\.([a-z]{2,3})(\.[^./]+)$", rel); m !== nothing && m[2] in codigos ? m : nothing)

"El nombre de la variante de `rel` en `idioma` (`LEEME.md` → `LEEME.en.md`)."
con_idioma(rel, idioma) = (m = match(r"^(.*)(\.[^./]+)$", rel); m === nothing ? rel * "." * idioma : m[1] * "." * idioma * m[2])

"""
    fichero_de_plantilla(carpeta, rel, idioma) -> String | Nothing

El fichero de la plantilla que da `rel` en un códice de `idioma`: su variante si la tiene; si no, el original (o
`nothing` si no hay ninguno).
"""
function fichero_de_plantilla(carpeta, rel, idioma)
    v = joinpath(carpeta, con_idioma(rel, idioma))
    idioma != "es" && isfile(v) && return v
    f = joinpath(carpeta, rel)
    return isfile(f) ? f : nothing
end

"""
    nombres(idioma) -> Vector{Pair{String, String}}

La tabla de nombres de `idioma` (nombres.toml): español => idioma, los más largos primero. Vacía si no tiene.
"""
function nombres(idioma)
    f = joinpath(@__DIR__, "nombres.toml")
    isfile(f) || return Pair{String, String}[]
    tabla = get(TOML.parsefile(f), idioma, Dict{String, Any}())
    return sort([String(k) => String(v) for (k, v) in tabla]; by = p -> -length(p.first))
end

escapar_regex(s) = replace(s, r"([\\.^$|?*+()\[\]{}])" => s"\\\1")

"Cambia en `texto` los nombres de la tabla, como palabras enteras."
function renombrar(texto, pares)
    isempty(pares) && return texto
    d = Dict(pares)
    return replace(texto, Regex("\\b(" * join([escapar_regex(p.first) for p in pares], "|") * ")\\b") => m -> d[m])
end

"El nombre en español (el de la plantilla) de un nombre del códice: el inverso de `renombrar`, para uno solo."
original_de(nombre, pares) = (i = findfirst(p -> p.second == nombre, pares); i === nothing ? nombre : pares[i].first)

"Los textos {{t:…}} de la plantilla, en el idioma del códice (cargado con Idioma.cargar!), con `datos` en sus huecos."
traducir_textos(texto, datos) =
    replace(texto, r"\{\{t:(.*?)\}\}"s => m -> t(chop(m; head = 4, tail = 2); (Symbol(k) => v for (k, v) in datos)...))

end # module
