#=
portal/motor/pruebalo.jl — LA COLECCIÓN «PRUÉBALO» de una biblioteca de códices: las cosas que quien llega puede tocar en
la portada sin abrir ningún códice. Cada visita enseña unas pocas, elegidas al azar entre las ACTIVAS (una de cada tipo,
si puede ser). La colección está en pruebalo.toml de la biblioteca (o, si no lo tiene, el del motor). Tipos de pieza:

  · figura — una figura que se mueve: `figura = "julia"` es pruebalo/julia.js, de la biblioteca o del motor. El fichero
             registra window.PRUEBALO['julia'] = (caja, U) => {…}, que dibuja en `caja`;
  · codigo — código de JavaScript (`fuente`) que se cambia y se ejecuta: pinta(fila), una fila de ceros y unos, o
             pinta(rejilla), todas a la vez; `botones` = [{texto, busca, pon}], cambios rápidos (busca: expresión regular);
  · camino — hasta una idea, con lo que hace falta antes según el mapa de conceptos: `destinos`, una lista de ideas, una
             por línea; cada visita saca una (ninguna se repite hasta que han salido todas). Sin `destinos`, las elige el
             motor. Mejor ideas con 5 a 12 pasos: con menos no hay camino, y con más, no se acaba.

Aquí, leerla y cambiarla (lo usa el Scriptorium, «Portal y referencias»): activar una pieza, y añadir o quitar destinos.
Se cambian solo esas líneas del fichero: los comentarios y lo demás se quedan como están.
=#
module Pruebalo

using TOML
include(joinpath(@__DIR__, "..", "..", "herramientas", "comun", "reemplazar.jl"))

const MOTOR = @__DIR__

"El pruebalo.toml de la biblioteca o, si no lo tiene, el del motor."
fichero(carpeta) = (f = joinpath(carpeta, "pruebalo.toml"); isfile(f) ? f : joinpath(MOTOR, "pruebalo.toml"))
leer(carpeta) = TOML.parsefile(fichero(carpeta))
piezas(carpeta) = get(leer(carpeta), "pieza", Any[])

"El fichero de una figura: el de la biblioteca o el del motor; `nothing` si no está."
function figura(carpeta, nombre)
    occursin(r"^[\w-]+$", nombre) || return nothing
    for d in (carpeta, MOTOR)
        f = joinpath(d, "pruebalo", nombre * ".js")
        isfile(f) && return f
    end
    return nothing
end

"Cambia las líneas del bloque [[pieza]] con ese id: `f(lineas)` devuelve las nuevas."
function cambiar!(f, carpeta, id)
    propio = joinpath(carpeta, "pruebalo.toml")
    lineas = split(replace(read(fichero(carpeta), String), "\r\n" => "\n"), "\n")
    inicios = findall(l -> strip(l) == "[[pieza]]", lineas)
    for (k, i) in enumerate(inicios)
        j = k < length(inicios) ? inicios[k + 1] - 1 : length(lineas)
        any(l -> (m = match(r"^\s*id\s*=\s*\"([^\"]*)\"", l); m !== nothing && m[1] == id), lineas[i:j]) || continue
        texto = join([lineas[1:i-1]; f(lineas[i:j]); lineas[j+1:end]], "\n")
        TOML.parse(texto)                                   # (si no se puede leer, no se guarda)
        tmp = propio * ".tmp"
        write(tmp, texto)
        reemplazar_fichero(tmp, propio)
        return nothing
    end
    error("no hay ninguna pieza «$id» en la colección")
end

"Que una pieza salga (o deje de salir) en la portada."
function activar!(carpeta, id, si::Bool)
    otras = count(p -> get(p, "activa", true) === true && p["id"] != id, piezas(carpeta))
    si || otras > 0 || error("tiene que quedar alguna activa")
    cambiar!(carpeta, id) do ls
        k = findfirst(l -> occursin(r"^\s*activa\s*=", l), ls)
        k === nothing ? [ls[1:2]; "activa = $si"; ls[3:end]] : [ls[1:k-1]; "activa = $si"; ls[k+1:end]]
    end
end

texto_toml(s) = replace(strip(replace(string(s), r"\s+" => " ")), "\\" => "\\\\", "\"" => "\\\"")

"Añade a un camino la idea `concepto` (su id) del códice `codice` (su título), con el texto con que sale."
function anadir_destino!(carpeta, id, codice, concepto, texto)
    any(strip(string(x)) == "" for x in (codice, concepto, texto)) && error("falta el códice, la idea o su texto")
    cambiar!(carpeta, id) do ls
        any(l -> occursin("concepto = \"$(texto_toml(concepto))\"", l) && occursin("codice = \"$(texto_toml(codice))\"", l), ls) && error("ese destino ya está")
        nueva = "  {codice = \"$(texto_toml(codice))\", concepto = \"$(texto_toml(concepto))\", texto = \"$(texto_toml(texto))\"},"
        a = findfirst(l -> occursin(r"^\s*destinos\s*=\s*\[\s*$", l), ls)
        if a === nothing
            k = something(findfirst(l -> startswith(strip(l), "[pieza."), ls), something(findlast(l -> !isempty(strip(l)) && !startswith(strip(l), "#"), ls), 1) + 1)
            return [ls[1:k-1]; "destinos = ["; nueva; "]"; ls[k:end]]
        end
        z = findnext(l -> strip(l) == "]", ls, a)
        z === nothing && error("no se entiende la lista de destinos (cada uno, en su línea)")
        [ls[1:z-1]; nueva; ls[z:end]]
    end
end

function quitar_destino!(carpeta, id, codice, concepto)
    cambiar!(carpeta, id) do ls
        de = l -> occursin("concepto = \"$(texto_toml(concepto))\"", l) && occursin("codice = \"$(texto_toml(codice))\"", l) && occursin(r"^\s*\{", l)
        count(l -> occursin(r"^\s*\{.*concepto\s*=", l), ls) > 1 || error("tiene que quedar algún destino")
        any(de, ls) || error("ese destino no está")
        filter(!de, ls)
    end
end

end # module
