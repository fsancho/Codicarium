#=
devolver_al_sistema.jl — DEVOLVER AL REPOSITORIO DEL SISTEMA los arreglos del sistema hechos en un códice (lo contrario de
actualizar_sistema.jl)

    julia --project=Julia/Servidor herramientas/nuevo_libro/devolver_al_sistema.jl <carpeta del códice>            la LISTA
    julia --project=Julia/Servidor herramientas/nuevo_libro/devolver_al_sistema.jl <carpeta del códice> --aplicar  y hacerlo

Se ejecuta desde el REPOSITORIO DEL SISTEMA. Al trabajar en un códice a veces se arregla algo del sistema (una herramienta,
un script de las páginas): esto lo trae aquí, para hacer el commit en el sistema y propagarlo luego a los demás libros
con actualizar_sistema.jl. Usa el mismo registro que actualizar_sistema (herramientas/sistema_instalado.json del códice:
la huella de cada fichero del sistema tal como lo recibió). Para cada fichero del sistema:
  · el códice lo cambió y el sistema no          → se TRAE (con las líneas propias del códice —su título en md/tema.js…—
                                                   cambiadas por las del sistema)
  · cambiaron los dos (o no hay registro)       → CONFLICTO: no se sobrescribe; la versión del códice se deja al lado,
                                                   como <fichero>.del-libro, para juntarlas a mano
  · el sistema lo cambió y el códice no          → nada (eso lo lleva actualizar_sistema al códice)
  · el códice lo cambió, pero ya no es sistema   → se avisa
Los ficheros NUEVOS del códice dentro de las carpetas del sistema no se traen solos: se listan, y los que sean del sistema
se copian a mano; los que sean del códice deberían estar en sus carpetas reservadas (md/libro/, herramientas/libro/), que
no se listan.
Con --aplicar, el repositorio del sistema tiene que tener git y los ficheros que se escriben, ningún cambio sin guardar
(así todo se puede deshacer); y en el códice se apunta en su registro que los ficheros traídos están al día.
=#
isdefined(Main, :Comun) || Base.include(Main, joinpath(@__DIR__, "..", "comun", "Comun.jl"))
isdefined(Main, :SistemaLibro) || Base.include(Main, joinpath(@__DIR__, "sistema_libro.jl"))

module DevolverAlSistema

using Main.Comun
using Main.SistemaLibro
using TOML

const TIPOS = ["traer", "igual", "conflicto", "del_sistema", "ya_no", "nuevos"]
# (en el idioma del autor al contarlo: ta_luego aquí, ta_dato al escribirlo)
const QUE = Dict("traer" => ta_luego("Cambiados en el códice (no en el sistema): se traen"),
                 "conflicto" => ta_luego("CONFLICTOS (cambiados en los dos, o sin registro): NO se sobrescriben; la versión del códice queda al lado, como <fichero>.del-libro"),
                 "del_sistema" => ta_luego("Cambiados en el sistema (no en el códice): nada que traer (los lleva actualizar_sistema.jl)"),
                 "ya_no" => ta_luego("Cambiados en el códice, pero ya no son del sistema: no se traen"),
                 "nuevos" => ta_luego("Nuevos en el códice dentro de las carpetas del sistema: no se traen solos (si son del sistema, a mano)"))

"""
    ficheros_git(raiz) -> Vector{String}

Los ficheros que ve git en `raiz` (con «/»; también los nuevos sin commit, nunca los que .gitignore deja fuera).
"""
function ficheros_git(raiz)
    salida = IOBuffer()
    p = run(pipeline(Cmd(`git -C $raiz ls-files -z --cached --others --exclude-standard`; ignorestatus = true);
                     stdout = salida, stderr = devnull))
    p.exitcode == 0 || throw(ErrorLibro(ta("No se puede leer la lista de ficheros de git de {carpeta}."; carpeta = raiz)))
    return [String(x) for x in split(String(take!(salida)), '\0') if !isempty(x)]
end

"""
    texto_para_el_sistema(rel, libro, sistema, propias) -> Union{String, Nothing}

El texto del fichero del códice tal como tiene que quedar en el sistema: con el fin de línea del sistema y, en los
ficheros con líneas propias de cada códice (sistema.toml, [sistema.lineas_del_libro] y los trozos de [sistema.trozos_del_libro]), esas líneas
(y trozos) cambiadas por las del sistema, en el mismo orden. `nothing` si no se puede (no hay las mismas en los dos).
"""
function texto_para_el_sistema(rel, libro, sistema, propias)
    t = replace(read(libro, String), "\r\n" => "\n")
    s = isfile(sistema) ? read(sistema, String) : ""
    crlf = isfile(sistema) ? occursin("\r\n", s) : occursin("\r\n", read(libro, String))
    p = get(propias, rel, nothing)
    if p !== nothing && p.lineas !== nothing
        de_sistema = [l for l in split(replace(s, "\r\n" => "\n"), '\n') if occursin(p.lineas, l)]
        lineas = split(t, '\n')
        posiciones = findall(l -> occursin(p.lineas, l), lineas)
        length(posiciones) == length(de_sistema) || return nothing
        for (k, i) in enumerate(posiciones)
            lineas[i] = de_sistema[k]
        end
        t = join(lineas, "\n")
    end
    # (los trozos, igual: cada uno, por el del sistema, en el mismo orden)
    if p !== nothing && p.trozos !== nothing
        de_sistema = [m.match for m in eachmatch(p.trozos, replace(s, "\r\n" => "\n"))]
        length(collect(eachmatch(p.trozos, t))) == length(de_sistema) || return nothing
        k = Ref(0)
        t = replace(t, p.trozos => _ -> de_sistema[k[] += 1])
    end
    return crlf ? replace(t, "\n" => "\r\n") : t
end

"""
    plan(libro; raiz = RAIZ_SISTEMA) -> (plan, con_registro)

Qué pasaría con cada fichero del sistema (un Dict tipo => rutas).
"""
function plan(libro; raiz = RAIZ_SISTEMA)
    propias = lineas_del_libro(raiz)
    sistema = ficheros_sistema(raiz)
    s = TOML.parsefile(joinpath(raiz, "sistema.toml"))["sistema"]
    reg = joinpath(libro, REGISTRO)
    instalado = isfile(reg) ? leer_json(reg)["ficheros"] : Dict{String, Any}()
    p = Dict(t => String[] for t in TIPOS)
    en_sistema = Set(sistema)
    for rel in sort(collect(union(en_sistema, keys(instalado))))
        t = huella_sistema(joinpath(libro, rel), rel, propias)
        t === nothing && continue                                  # (el códice no lo tiene: lo pondrá actualizar_sistema)
        o = rel in en_sistema ? huella_sistema(joinpath(raiz, rel), rel, propias) : nothing
        i = get(instalado, rel, nothing)
        if o === nothing
            rel in get(s, "al_libro", String[]) && continue       # (pasó a ser del códice: el sistema ya no lo quiere)
            i !== nothing && t != i && push!(p["ya_no"], rel)
        elseif o == t
            push!(p["igual"], rel)
        elseif i !== nothing && t == i
            push!(p["del_sistema"], rel)
        elseif i !== nothing && o == i
            push!(p["traer"], rel)
        else
            push!(p["conflicto"], rel)
        end
    end
    # los nuevos del códice: en git, en las carpetas del sistema (incluir y no excluir), y ni en el sistema ni en el registro
    for rel in ficheros_git(libro)
        (rel in en_sistema || haskey(instalado, rel)) && continue
        casa_algun_comodin(rel, s["incluir"]) && !casa_algun_comodin(rel, get(s, "excluir", String[])) && push!(p["nuevos"], rel)
    end
    return p, !isempty(instalado)
end

"Los nuevos, agrupados por carpeta cuando son muchos de la misma (p. ej. una copia de otro proyecto en md/)."
function resumir(rels; max = 12)
    length(rels) <= max && return rels
    grupos = Dict{String, Int}()
    for r in rels
        d = dirname(r)
        grupos[d] = get(grupos, d, 0) + 1
    end
    return [n == 1 ? first(filter(r -> dirname(r) == d, rels)) : "$d/  " * ta("({n} ficheros)"; n = n) for (d, n) in sort(collect(grupos))]
end

"""
    devolver(libro; aplicar = false, io = stdout, raiz = RAIZ_SISTEMA)

Cuenta en `io` lo que traería y, con `aplicar`, lo hace. Un ErrorLibro si no se puede.
"""
function devolver(carpeta; aplicar::Bool = false, io = stdout, raiz = RAIZ_SISTEMA)
    libro = rstrip(abspath(carpeta), ['\\', '/'])
    lowercase(normpath(libro)) == lowercase(normpath(raiz)) &&
        throw(ErrorLibro(ta("Ese es el propio repositorio del sistema: se devuelve DESDE un códice, hacia aquí.")))
    isfile(joinpath(libro, "libro.toml")) || throw(ErrorLibro(ta("{carpeta} no parece un códice del sistema (no tiene libro.toml)."; carpeta = libro)))

    p, con_registro = plan(libro; raiz)
    println(io, ta("Arreglos del sistema en {libro} → sistema de {raiz}"; libro = libro, raiz = raiz))
    con_registro || println(io, "  ", ta("(ese códice no tiene registro de lo instalado: todo lo que difiere cuenta como conflicto)"))
    println(io, "  ", ta("{n} ficheros iguales"; n = length(p["igual"])))
    for k in ("traer", "conflicto", "del_sistema", "ya_no", "nuevos")
        isempty(p[k]) && continue
        println(io, "\n", ta_dato(QUE[k]), " ($(length(p[k]))):")
        foreach(r -> println(io, "  · ", r), k == "nuevos" ? resumir(p[k]) : p[k])
    end
    hay_algo = !isempty(p["traer"]) || !isempty(p["conflicto"])
    if !aplicar
        println(io, "\n", hay_algo ? ta("Es solo la LISTA. Para hacerlo, repite la orden con --aplicar.") :
                                     ta("Nada que traer: el códice no ha cambiado nada del sistema."))
        return p
    end
    hay_algo || (println(io, "\n", ta("Nada que traer.")); return p)

    # --aplicar: con git, y sin cambios sin guardar en lo que se va a escribir (así todo se puede deshacer)
    propias = lineas_del_libro(raiz)
    textos = Dict{String, String}()
    for rel in p["traer"]
        t = texto_para_el_sistema(rel, joinpath(libro, rel), joinpath(raiz, rel), propias)
        t === nothing ? push!(p["conflicto"], rel) : (textos[rel] = t)
    end
    filter!(r -> haskey(textos, r), p["traer"])
    destinos = vcat(p["traer"], [r * ".del-libro" for r in p["conflicto"]])
    salida = IOBuffer()
    r = run(pipeline(Cmd(`git -C $raiz status --porcelain -- $destinos`; ignorestatus = true); stdout = salida, stderr = devnull))
    r.exitcode == 0 || throw(ErrorLibro("\n" * ta("ALTO: el repositorio del sistema no tiene git; sin él no se podría deshacer.")))
    sucios = strip(String(take!(salida)))
    isempty(sucios) ||
        throw(ErrorLibro("\n" * ta("ALTO: en el repositorio del sistema hay cambios sin guardar en lo que se iba a escribir:\n{cambios}\nGuárdalos (commit) antes."; cambios = sucios)))
    for rel in p["traer"]
        mkpath(dirname(joinpath(raiz, rel)))
        escribir_texto(joinpath(raiz, rel), textos[rel])
    end
    for rel in p["conflicto"]
        cp(joinpath(libro, rel), joinpath(raiz, rel * ".del-libro"); force = true)
    end
    # en el registro del códice, los traídos cuentan ya como recibidos (si no, el próximo cambio del sistema en ellos
    # saldría como conflicto al actualizar el códice)
    if con_registro && !isempty(p["traer"])
        reg = leer_json(joinpath(libro, REGISTRO))
        for rel in p["traer"]
            reg["ficheros"][rel] = huella_sistema(joinpath(raiz, rel), rel, propias)
        end
        escribir_texto(joinpath(libro, REGISTRO), json_texto(reg; sangria = 1) * "\n")
    end
    println(io, "\n", isempty(p["conflicto"]) ? ta("Hecho: {n} traídos."; n = length(p["traer"])) :
                      ta("Hecho: {n} traídos, {conflictos} conflictos (busca los *.del-libro)."; n = length(p["traer"]), conflictos = length(p["conflicto"])))
    println(io, ta("Aquí: revisa los cambios (git diff), haz el commit y lleva el sistema a los demás libros con actualizar_sistema.jl."))
    return p
end

function main(args)
    posicionales = [a for a in args if !startswith(a, "--")]
    otras = [a for a in args if startswith(a, "--") && a != "--aplicar"]
    if length(posicionales) != 1 || !isempty(otras)
        println(stderr, "uso: devolver_al_sistema.jl <carpeta del códice> [--aplicar]")
        return 2
    end
    try
        devolver(posicionales[1]; aplicar = "--aplicar" in args)
    catch e
        e isa ErrorLibro || rethrow()
        println(stderr, e.mensaje)
        return 1
    end
    return 0
end

end # module DevolverAlSistema

abspath(PROGRAM_FILE) == (@__FILE__) && exit(DevolverAlSistema.main(ARGS))
