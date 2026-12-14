#=
actualizar_sistema.jl — ACTUALIZAR EL SISTEMA de otro códice desde este (PLAN_PANEL.md, 6 bis, punto 4; en Julia desde
PLAN_SISTEMA_JULIA.md, F2: hace lo mismo que actualizar_sistema.py)

    julia --project=Julia/Servidor herramientas/nuevo_libro/actualizar_sistema.jl <carpeta del otro códice>            la LISTA
    julia --project=Julia/Servidor herramientas/nuevo_libro/actualizar_sistema.jl <carpeta del otro códice> --aplicar  y hacerlo
    … --registrar   (la primera vez, con un códice que no tiene registro de lo instalado —p. ej. el que fue el origen del
                     sistema antes de que este tuviera su repositorio—: lo que el códice tiene cuenta como lo recibido)

Se ejecuta desde el REPOSITORIO DEL SISTEMA (como nuevo_libro). El sistema es lo que dice su sistema.toml; el contenido
del códice no se toca nunca. Lo que el códice haya cambiado del sistema (un arreglo hecho trabajando en él) se lleva antes
al repositorio del sistema con devolver_al_sistema.jl.

Para saber qué ha cambiado el autor del otro códice, cada códice guarda la huella de cada fichero del sistema tal como lo
recibió (herramientas/sistema_instalado.json; lo escriben nuevo_libro y este programa). Para cada fichero:
  · nuevo en el sistema                         → se añade
  · el sistema lo cambió y el autor no          → se actualiza
  · el autor lo cambió y el sistema no          → se queda como está (se avisa)
  · cambiaron los dos (o no hay registro)       → CONFLICTO: no se sobrescribe; la versión nueva se deja al lado,
                                                   como <fichero>.sistema-nuevo, para juntarlas a mano
  · ya no es del sistema y el autor no lo tocó  → se borra
  · pasa a ser del códice (al_libro de sistema.toml) → se queda como esté y deja de estar en el registro
Las líneas que cada códice escribe con su configuración (las de [sistema.lineas_del_libro] de sistema.toml: el título y
los datos del códice en md/tema.js, el pie de licencia del mapa) no cuentan como cambios, y al terminar se reescriben
con aplicar.jl del otro códice. Con --aplicar, el otro códice tiene que tener git y ningún cambio sin guardar: así todo
se puede deshacer (git checkout / git clean).
=#
isdefined(Main, :Comun) || Base.include(Main, joinpath(@__DIR__, "..", "comun", "Comun.jl"))
isdefined(Main, :SistemaLibro) || Base.include(Main, joinpath(@__DIR__, "sistema_libro.jl"))

module ActualizarSistema

using Main.Comun
using Main.SistemaLibro
import TOML
import Main.SistemaLibro: herramienta_del_libro

const TIPOS = ["anadir", "actualizar", "igual", "local", "conflicto", "borrar", "ya_no", "al_libro"]
# (en el idioma del autor al contarlo: ta_luego aquí, ta_dato al escribirlo)
const QUE = Dict("anadir" => ta_luego("Nuevos en el sistema: se añaden"), "actualizar" => ta_luego("Cambiados en el sistema (no en el códice): se actualizan"),
                 "local" => ta_luego("Cambiados en el códice (no en el sistema): se quedan como están"),
                 "conflicto" => ta_luego("CONFLICTOS (cambiados en los dos, o sin registro): NO se sobrescriben; la versión nueva queda al lado, como <fichero>.sistema-nuevo"),
                 "borrar" => ta_luego("Ya no son del sistema y el códice no los tocó: se borran"),
                 "ya_no" => ta_luego("Ya no son del sistema, pero el códice los cambió: se quedan"),
                 "al_libro" => ta_luego("Pasan a ser del códice (al_libro de sistema.toml): se quedan como están y el sistema ya no los toca"))

"""
    plan(destino; raiz = RAIZ_SISTEMA, registrar = false) -> (plan, sistema, con_registro)

Qué pasaría con cada fichero del sistema en el otro códice (un Dict tipo => rutas). Con `registrar`, si el códice no tiene
registro, lo que tiene ahora cuenta como lo recibido.
"""
function plan(destino; raiz = RAIZ_SISTEMA, registrar = false)
    propias = lineas_del_libro(raiz)
    sistema = ficheros_sistema(raiz)
    reg = joinpath(destino, REGISTRO)
    instalado = isfile(reg) ? leer_json(reg)["ficheros"] : Dict{String, Any}()
    if registrar && !isfile(reg)
        for rel in sistema
            h = huella_sistema(joinpath(destino, rel), rel, propias)
            h === nothing || (instalado[rel] = h)
        end
    end
    p = Dict(t => String[] for t in TIPOS)
    en_sistema = Set(sistema)
    al_libro = Set(get(get(TOML.parsefile(joinpath(raiz, "sistema.toml")), "sistema", Dict()), "al_libro", String[]))
    for rel in sort(collect(union(en_sistema, keys(instalado))))
        o = rel in en_sistema ? huella_sistema(joinpath(raiz, rel), rel, propias) : nothing
        t = huella_sistema(joinpath(destino, rel), rel, propias)
        i = get(instalado, rel, nothing)
        if o !== nothing
            t === nothing ? push!(p["anadir"], rel) :
            o == t ? push!(p["igual"], rel) :
            (i !== nothing && t == i) ? push!(p["actualizar"], rel) :
            (i !== nothing && o == i) ? push!(p["local"], rel) : push!(p["conflicto"], rel)
        elseif t !== nothing
            rel in al_libro ? push!(p["al_libro"], rel) :
            push!((i !== nothing && t == i) ? p["borrar"] : p["ya_no"], rel)
        end
    end
    return p, sistema, !isempty(instalado)
end

"""
    actualizar(destino; aplicar = false, io = stdout, raiz = RAIZ_SISTEMA)

Cuenta en `io` lo que cambiaría y, con `aplicar`, lo hace. Un ErrorLibro si no se puede.
"""
function actualizar(carpeta; aplicar::Bool = false, registrar::Bool = false, io = stdout, raiz = RAIZ_SISTEMA)
    destino = rstrip(abspath(carpeta), ['\\', '/'])
    lowercase(normpath(destino)) == lowercase(normpath(raiz)) &&
        throw(ErrorLibro(ta("Ese es este mismo códice: el sistema se actualiza en OTRO libro, desde este.")))
    isfile(joinpath(destino, "libro.toml")) || throw(ErrorLibro(ta("{carpeta} no parece un códice del sistema (no tiene libro.toml)."; carpeta = destino)))

    p, sistema, con_registro = plan(destino; raiz, registrar)
    registrar && !isfile(joinpath(destino, REGISTRO)) &&
        println(io, "  ", ta("(sin registro de lo instalado: --registrar toma lo que el códice tiene ahora como lo recibido)"))
    c = commit_de(raiz)
    println(io, ta("Sistema de {raiz} (commit {commit}) → {destino}"; raiz = raiz, commit = isempty(c) ? "?" : c, destino = destino))
    con_registro || println(io, "  ", ta("(ese códice no tiene registro de lo instalado: todo lo que difiere cuenta como conflicto)"))
    println(io, "  ", ta("{n} ficheros iguales"; n = length(p["igual"])))
    for k in ("anadir", "actualizar", "borrar", "local", "ya_no", "al_libro", "conflicto")
        isempty(p[k]) && continue
        println(io, "\n", ta_dato(QUE[k]), " ($(length(p[k]))):")
        foreach(r -> println(io, "  · ", r), p[k])
    end
    hay_algo = any(k -> !isempty(p[k]), ("anadir", "actualizar", "borrar", "conflicto"))
    if !aplicar
        println(io, "\n", hay_algo ? ta("Es solo la LISTA. Para hacerlo, repite la orden con --aplicar.") :
                                     ta("Nada que hacer: el sistema ya está al día."))
        return p
    end

    # --aplicar: solo con git y sin cambios sin guardar (así todo se puede deshacer)
    salida = IOBuffer()
    r = run(pipeline(Cmd(`git -C $destino status --porcelain`; ignorestatus = true); stdout = salida, stderr = devnull))
    r.exitcode == 0 || throw(ErrorLibro("\n" * ta("ALTO: ese códice no tiene git; sin él no se podría deshacer. Crea el repositorio y haz un commit antes.")))
    isempty(strip(String(take!(salida)))) ||
        throw(ErrorLibro("\n" * ta("ALTO: ese códice tiene cambios sin guardar. Guárdalos (commit) antes de actualizar su sistema.")))
    for rel in vcat(p["anadir"], p["actualizar"])
        copiar_con_fecha(joinpath(raiz, rel), joinpath(destino, rel))
    end
    for rel in p["conflicto"]
        copiar_con_fecha(joinpath(raiz, rel), joinpath(destino, rel * ".sistema-nuevo"))
    end
    for rel in p["borrar"]
        rm(joinpath(destino, rel))
    end
    # las líneas propias del códice (título, datos, licencias), con SU configuración; y su portada, con SU índice
    herramienta_del_libro(destino, "herramientas", "configuracion", "aplicar.jl")
    herramienta_del_libro(destino, "herramientas", "indice", "indice.jl")
    # el registro: la versión del sistema entregada de cada fichero (también la de los conflictos, que queda al lado)
    escribir_registro(destino, sistema, raiz)
    # (esta línea, siempre en español: la reconoce .claude/skills/propagar-y-publicar/propagar.sh, «^Hecho:» y «conflictos»)
    println(io, "\nHecho: $(length(p["anadir"])) añadidos, $(length(p["actualizar"])) actualizados, $(length(p["borrar"])) borrados" *
                (isempty(p["conflicto"]) ? "" : ", $(length(p["conflicto"])) conflictos (busca los *.sistema-nuevo)") * ".")
    println(io, ta("En ese códice: revisa los cambios con git (git status, git diff), reinicia su panel y «Poner al día»."))
    return p
end

function main(args)
    posicionales = [a for a in args if !startswith(a, "--")]
    otras = [a for a in args if startswith(a, "--") && !(a in ("--aplicar", "--registrar"))]
    if length(posicionales) != 1 || !isempty(otras)
        println(stderr, "uso: actualizar_sistema.jl <carpeta del otro códice> [--aplicar] [--registrar]")
        return 2
    end
    try
        actualizar(posicionales[1]; aplicar = "--aplicar" in args, registrar = "--registrar" in args)
    catch e
        e isa ErrorLibro || rethrow()
        println(stderr, e.mensaje)
        return 1
    end
    return 0
end

end # module ActualizarSistema

abspath(PROGRAM_FILE) == (@__FILE__) && exit(ActualizarSistema.main(ARGS))
