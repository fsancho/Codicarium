#=
tareas.jl — las TAREAS del panel, leídas de herramientas/panel/tareas.json (PLAN_PANEL.md, fase 3).

Antes cada tarea era código en panel.jl (una función que validaba los parámetros y montaba la orden). Ahora son DATOS y
este fichero es su intérprete: valida el fichero al arrancar (si algo no es válido, el panel no arranca) y, al lanzar
una tarea, valida los parámetros y monta la orden. La lista sigue siendo CERRADA: el panel solo ejecuta los programas y
scripts de tareas.json, y los parámetros solo entran donde dice su descripción y tras cumplir su patrón. Para otro códice
se cambia tareas.json, no el panel.
=#

const PROGRAMAS = ("julia_libro", "julia_sistema", "julia_sin_inicio", "julia", "git")   # (sin Python: PLAN_SISTEMA_JULIA.md, F5)
const FORMAS = ("posicional", "opcion", "bandera", "entorno", "pagina", "dinamico")
const DINAMICOS = ("paginas_desactualizadas", "paginas_todas")

# Comprueba que la descripción de una tarea es válida (al arrancar el panel): si no, un error que dice qué falla
function validar_tarea(d)
    id = get(d, "id", "?")
    falla(m) = error("tareas.json, tarea «$id»: $m")
    for c in ("id", "seccion", "titulo", "cuando", "duracion", "programa", "argumentos", "parametros")
        haskey(d, c) || falla("falta «$c»")
    end
    occursin(r"^[a-z0-9_]+$", id) || falla("id no válido")
    d["programa"] in PROGRAMAS || falla("programa desconocido: $(d["programa"])")
    if haskey(d, "script")
        s = d["script"]
        (occursin("..", s) || startswith(s, "/") || occursin('\\', s)) && falla("script no válido: $s")
        isfile(joinpath(RAIZ, split(s, '/')...)) || falla("no existe el script $s")
    end
    nombres = Set(p["nombre"] for p in d["parametros"])
    for a in d["argumentos"]
        a isa AbstractString && continue
        a isa AbstractDict || falla("argumento no válido")
        get(a, "forma", "") in FORMAS || falla("forma desconocida: $(get(a, "forma", ""))")
        a["forma"] == "dinamico" && (get(a, "valor", "") in DINAMICOS || falla("argumento dinámico desconocido"))
        a["forma"] != "dinamico" && (get(a, "param", "") in nombres || falla("argumento de un parámetro que no existe: $(get(a, "param", ""))"))
        haskey(a, "patron") && Regex(a["patron"])          # (un patrón mal escrito, error al arrancar)
        haskey(a, "lista") && Regex(a["lista"])
    end
    return d
end

# El valor (texto) de un parámetro: recortado salvo que se diga lo contrario
valor_texto(p, a) = (v = string(get(p, a["param"], "")); get(a, "sin_recortar", false) === true ? v : String(strip(v)))
marcada(p, a) = get(p, a["param"], false) === true

# Los argumentos de una tarea con unos parámetros (validados): (lista de argumentos, entorno extra)
function argumentos_de(d, p)
    args, entorno = String[], Pair{String, String}[]
    falla(a, m) = error(haskey(a, "error") ? Main.Comun.Idioma.ta_dato(a["error"]) : m)
    for a in d["argumentos"]
        if a isa AbstractString
            push!(args, a); continue
        end
        forma = a["forma"]
        if forma == "bandera"
            marcada(p, a) && push!(args, a["valor"])
        elseif forma == "entorno"
            marcada(p, a) && push!(entorno, a["variable"] => a["valor"])
        elseif forma == "pagina"
            push!(args, pagina_valida(get(p, a["param"], nothing)))
        elseif forma == "dinamico"
            lista = a["valor"] == "paginas_todas" ? rel.(paginas_live()) :
                    [x["pagina"] for x in estado()["paginas"] if x["estado"] != "al día"]
            isempty(lista) && falla(a, ta("no hay nada que hacer"))
            append!(args, lista)
        else                                               # posicional u opcion, con su texto
            v = valor_texto(p, a)
            if isempty(v)
                get(a, "obligatorio", false) === true && falla(a, ta("falta «{parametro}»"; parametro = a["param"]))
                append!(args, get(a, "si_vacio", String[]))
                continue
            end
            partes = haskey(a, "lista") ? String.(split(v, Regex(a["lista"]); keepempty = false)) : [v]
            haskey(a, "patron") && !all(x -> occursin(Regex(a["patron"]), x), partes) && falla(a, ta("valor no válido"))
            if forma == "posicional"
                append!(args, partes)
            else
                push!(args, a["prefijo"] * join(partes, get(a, "unir", ",")))
            end
        end
    end
    return args, entorno
end

# La orden completa: el programa, el script y los argumentos
function orden_de(d, p)
    args, entorno = argumentos_de(d, p)
    script = haskey(d, "script") ? [joinpath(split(d["script"], '/')...)] : String[]
    prog = d["programa"]
    cmd = prog == "julia_libro" ? `$JULIA --project=$RAIZ $script $args` :
          # (las herramientas del SISTEMA: en su entorno, Julia/Servidor, no en el del códice; PLAN_SISTEMA_JULIA.md)
          prog == "julia_sistema" ? `$JULIA --project=$(joinpath(RAIZ, "Julia", "Servidor")) --startup-file=no $script $args` :
          prog == "julia_sin_inicio" ? `$JULIA --startup-file=no $script $args` :
          prog == "julia" ? `$JULIA $script $args` : `git $args`
    return cmd, entorno
end

# Las tareas del SISTEMA (tareas.json) y las propias de ESTE códice (tareas_libro.json, si existe; p. ej. entrenar sus
# modelos): un códice nuevo recibe el primero y empieza sin el segundo (PLAN_PANEL.md, 6 bis, punto 4)
function leer_tareas_json(carpeta = @__DIR__)
    tareas = Any[JSON.parsefile(joinpath(carpeta, "tareas.json"))["tareas"]...]
    propio = joinpath(carpeta, "tareas_libro.json")
    isfile(propio) && append!(tareas, JSON.parsefile(propio)["tareas"])
    return tareas
end

function cargar_tareas(carpeta = @__DIR__)
    defs = validar_tarea.(leer_tareas_json(carpeta))
    ids = [d["id"] for d in defs]
    length(unique(ids)) == length(ids) || error("tareas.json + tareas_libro.json: hay ids repetidos")
    return [Tarea(d["id"], d["seccion"], d["titulo"], d["cuando"], d["duracion"],
                  Dict{String, Any}.(d["parametros"]), p -> orden_de(d, p)) for d in defs]
end
