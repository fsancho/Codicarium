#=
proponer_traducciones.jl — un MODELO DE LENGUAJE propone las traducciones que faltan en los catálogos del sistema (la
segunda parte de la pieza «Traducciones»: diseno/PLAN_IDIOMAS.md, paso 2.8). Las propuestas NO van al catálogo: esperan
en herramientas/idiomas/propuestas.json a que el autor las acepte (o las retoque, o las quite) en la bandeja de
«Revisar» del panel, como los conceptos o los resúmenes.

    julia --project=Julia/Servidor herramientas/idiomas/proponer_traducciones.jl [--conjunto=lector|autor|scriptorium]
          [--idioma=en] [--limite=N] [--modelo=nombre] [--perfil=nombre]

Sin --conjunto ni --idioma, todos los conjuntos y todos los idiomas que tienen catálogo. --limite: como mucho N textos
(por omisión, todos). El modelo, el de `[modelos] generar` de libro.toml (o --modelo), con el llm.toml del autor.

Por TANDAS de textos (con el fichero de cada uno y un glosario de las traducciones que ya hay, para que use los mismos
términos), y A PRUEBA DE CORTES: cada tanda se guarda en cuanto llega, y una nueva ejecución salta lo ya propuesto.
Cada propuesta se comprueba: los mismos huecos {x} que el original y, en los plurales, sus dos formas ({"one", "other"});
la que no pasa, no se guarda (sigue faltando, y la próxima vez se vuelve a pedir).

Desde el panel (bandeja.jl): `pendientes(raiz)`, `aceptar!(raiz, conjunto, codigo, clave, valor)`, `quitar!(…)` y
`deshacer!(…)`.
=#
isdefined(Main, :Comun) || Base.include(Main, joinpath(@__DIR__, "..", "comun", "Comun.jl"))
isdefined(Main, :Traducciones) || Base.include(Main, joinpath(@__DIR__, "traducciones.jl"))

module ProponerTraducciones

using Main.Comun
import Main.Traducciones
using Dates

# (el cliente de modelos del sistema, en su propio módulo: sus nombres no se mezclan con los de Comun)
module ClienteLLM
include(joinpath(@__DIR__, "..", "..", "Julia", "Servidor", "llm", "LLM.jl"))
end

const TANDA = 30                     # textos por petición
const PROPUESTAS = "herramientas/idiomas/propuestas.json"
const NOMBRES_IDIOMA = Dict("en" => "inglés", "fr" => "francés", "de" => "alemán", "it" => "italiano",
                            "pt" => "portugués", "ca" => "catalán", "gl" => "gallego", "eu" => "euskera")

# ── Las propuestas: {conjunto: {código: {clave: {propuesta, plural, fichero, modelo, fecha[, estado]}}}} ──
# (estado: "aceptada" o "quitada" mientras se puede deshacer en la bandeja; sin estado, pendiente)
ruta_propuestas(raiz) = joinpath(raiz, PROPUESTAS)
leer_propuestas(raiz) = isfile(ruta_propuestas(raiz)) ? leer_json(ruta_propuestas(raiz)) : Objeto()
function guardar_propuestas(raiz, p)
    ruta = ruta_propuestas(raiz)
    write(ruta * ".tmp", json_texto(p; sangria = 1) * "\n")
    reemplazar_fichero(ruta * ".tmp", ruta)
end
entradas(p, conjunto, codigo) = get!(get!(p, conjunto, Objeto()), codigo, Objeto())

# Los huecos de un texto ({n}, {titulo}…), para comprobar que la traducción los conserva
huecos(s) = sort([m.match for m in eachmatch(r"\{\w+\}", s)])

"¿Vale la propuesta `v` para la clave `x`? Devuelve el valor que se guarda, o `nothing`."
function validar(x, v)
    if x.plural
        v isa AbstractDict && haskey(v, "one") && haskey(v, "other") || return nothing
        uno, varios = string(v["one"]), string(v["other"])
        (isempty(strip(uno)) || isempty(strip(varios))) && return nothing
        huecos(varios) == huecos(x.clave) || return nothing
        return objeto("one" => uno, "other" => varios)
    end
    v isa AbstractString && !isempty(strip(v)) || return nothing
    huecos(v) == huecos(x.clave) || return nothing
    return String(v)
end

"Un glosario: traducciones cortas que ya hay en los catálogos de `codigo`, para que el modelo use los mismos términos."
function glosario(raiz, codigo; n = 60)
    pares = Pair{String, String}[]
    for cj in Traducciones.CONJUNTOS
        isdir(joinpath(raiz, cj.catalogos)) || continue
        _, cat = Traducciones.leer_catalogo(raiz, codigo, cj.catalogos)
        for (k, v) in cat
            v isa AbstractString && 3 <= length(k) <= 28 && !occursin('{', k) && push!(pares, String(k) => String(v))
        end
    end
    sort!(unique!(pares); by = p -> (length(p.first), p.first))
    return first(pares, n)
end

const INSTRUCCIONES = raw"""
Traduces al {idioma} los textos de la interfaz de un sistema para hacer libros universitarios con código que se
ejecuta (sus libros se llaman «códices»). Cada texto es una clave en español; tu respuesta, SOLO un objeto JSON con las
mismas claves, tal cual, y su traducción como valor. Junto a cada texto va el fichero en que aparece, para que sepas
dónde se ve (una página del lector, el panel del autor, un mensaje de una herramienta…).

Reglas:
- Conserva TAL CUAL los huecos entre llaves ({n}, {titulo}…), las etiquetas HTML, lo que va entre `comillas de código`,
  las rutas y nombres de ficheros, carpetas y funciones, los atajos de teclado y los símbolos (▶ ✎ ↺ ⟳ → ✓ ⚠…).
- El tono y la longitud, como en el original: textos de interfaz, breves y claros.
- Las comillas «…» del español, con las del {idioma} (en inglés, “…”).
- Los textos marcados PLURAL llevan como valor un objeto {"one": singular, "other": plural} (el original es la forma
  plural; el singular es para n = 1).
- Usa los términos del glosario: son las traducciones que ya tiene el sistema.

Glosario:
{glosario}

Textos:
{textos}
"""

function peticion(raiz, codigo, tanda)
    textos = join(["- " * json_texto(x.clave) * (x.plural ? "  (PLURAL)" : "") * "  [" * x.fichero * "]" for x in tanda], "\n")
    glos = join(["- " * json_texto(k) * " → " * json_texto(v) for (k, v) in glosario(raiz, codigo)], "\n")
    return replace(INSTRUCCIONES, "{idioma}" => get(NOMBRES_IDIOMA, codigo, "idioma «$codigo»"),
                   "{glosario}" => isempty(glos) ? "(vacío)" : glos, "{textos}" => textos)
end

"""
    pendientes_de_proponer(raiz; conjunto = nothing, idioma = nothing) -> [(conjunto, codigo, faltan)]

Lo que falta en cada catálogo y no tiene ya una propuesta.
"""
function pendientes_de_proponer(raiz; conjunto = nothing, idioma = nothing)
    p = leer_propuestas(raiz)
    e = Traducciones.estado(raiz)
    lista = Any[]
    for c in e.conjuntos, i in c.idiomas
        (conjunto === nothing || c.id == conjunto) && (idioma === nothing || i.codigo == idioma) || continue
        ya = get(get(p, c.id, Dict()), i.codigo, Dict())
        faltan = [x for x in i.faltan if !haskey(ya, x.clave)]
        isempty(faltan) || push!(lista, (conjunto = c.id, codigo = i.codigo, faltan = faltan))
    end
    return lista
end

"""
    proponer(raiz; conjunto, idioma, limite, modelo, nombre_modelo, io) -> número de propuestas guardadas

Pide al `modelo` (un ClienteLLM.Modelo; por omisión, el de llm.toml) las traducciones que faltan, por tandas.
"""
function proponer(raiz = RAIZ_SISTEMA; conjunto = nothing, idioma = nothing, limite = typemax(Int), modelo = nothing,
                  nombre_modelo = "", perfil = nothing, io = stdout)
    trabajo = pendientes_de_proponer(raiz; conjunto, idioma)
    total = sum(length(t.faltan) for t in trabajo; init = 0)
    if total == 0
        println(io, ta("No falta ninguna traducción por proponer.")); return 0
    end
    println(io, ta("Textos sin traducir ni propuesta: {n}{limite}"; n = total,
                   limite = limite < total ? ta(" (ahora, como mucho {n})"; n = limite) : ""))
    if modelo === nothing
        isempty(nombre_modelo) && (nombre_modelo = string(something(dato(configuracion_libro(raiz), "modelos", "generar", ""), "")))
        modelo = ClienteLLM.ModeloAPI(; perfil, modelo = isempty(nombre_modelo) ? nothing : nombre_modelo)
    end
    nombre = modelo isa ClienteLLM.ModeloAPI ? modelo.modelo : string(typeof(modelo))
    guardadas, fallos = 0, 0
    quedan = limite
    for t in trabajo
        quedan <= 0 && break
        lista = first(t.faltan, quedan)
        for tanda in Iterators.partition(lista, TANDA)
            tanda = collect(tanda)
            r = try
                ClienteLLM.buscar_json(ClienteLLM.pedir(modelo, peticion(raiz, t.codigo, tanda); temperatura = 0.0, formato_json = true))
            catch err
                println(io, "  ", ta("[{conjunto}, {codigo}] la petición ha fallado: {error}"; conjunto = t.conjunto, codigo = t.codigo,
                                     error = first(sprint(showerror, err), 200)))
                (fallos += 1) >= 3 && (println(io, ta("Tres fallos: lo dejo. Vuelve a lanzarlo y seguirá donde lo dejó.")); return guardadas)
                continue
            end
            r isa AbstractDict || (println(io, "  ", ta("[{conjunto}, {codigo}] la respuesta no es un objeto JSON"; conjunto = t.conjunto, codigo = t.codigo)); continue)
            p = leer_propuestas(raiz)                  # (releída: la bandeja puede haber cambiado algo mientras)
            ent = entradas(p, t.conjunto, t.codigo)
            buenas = 0
            for x in tanda
                v = validar(x, get(r, x.clave, nothing))
                v === nothing && continue
                ent[x.clave] = objeto("propuesta" => v, "plural" => x.plural, "fichero" => x.fichero,
                                      "modelo" => nombre, "fecha" => Dates.format(today(), "dd-mm-yyyy"))
                buenas += 1
            end
            guardar_propuestas(raiz, p)
            guardadas += buenas
            println(io, "  ", ta("[{conjunto}, {codigo}] {buenas} de {n} propuestas"; conjunto = t.conjunto, codigo = t.codigo,
                                 buenas = buenas, n = length(tanda)))
        end
        quedan -= length(lista)
    end
    println(io, ta("Hecho: {n} propuestas nuevas, para revisar en «Revisar» del panel."; n = guardadas))
    return guardadas
end

# ── La revisión (bandeja.jl) ──

"""
    pendientes(raiz) -> [(conjunto, codigo, clave, propuesta, plural, fichero, modelo)]

Las propuestas que esperan al autor (y que siguen haciendo falta: si alguien ya la tradujo, no cuenta).
"""
function pendientes(raiz = RAIZ_SISTEMA)
    p = leer_propuestas(raiz)
    isempty(p) && return Any[]
    faltan = Dict((c.id, i.codigo) => Set(x.clave for x in i.faltan) for c in Traducciones.estado(raiz).conjuntos for i in c.idiomas)
    lista = Any[]
    for (cj, por_idioma) in p, (codigo, ent) in por_idioma, (clave, e) in ent
        haskey(e, "estado") && continue
        clave in get(faltan, (cj, codigo), Set{String}()) || continue
        push!(lista, (conjunto = cj, codigo = codigo, clave = clave, propuesta = e["propuesta"], plural = get(e, "plural", false),
                      fichero = get(e, "fichero", ""), modelo = get(e, "modelo", "")))
    end
    return sort(lista; by = x -> (x.conjunto, x.codigo, x.fichero, x.clave))
end

function entrada(p, conjunto, codigo, clave)
    e = get(get(get(p, conjunto, Dict()), codigo, Dict()), clave, nothing)
    e === nothing && error(ta("no hay propuesta de traducción para «{clave}»"; clave = clave))
    return e
end

"Acepta una propuesta (con `valor`, si el autor la ha retocado): va al catálogo de su conjunto."
function aceptar!(raiz, conjunto, codigo, clave, valor = nothing)
    p = leer_propuestas(raiz)
    e = entrada(p, conjunto, codigo, clave)
    x = (clave = clave, plural = get(e, "plural", false))
    v = validar(x, valor === nothing ? e["propuesta"] : valor)
    v === nothing && error(ta("la traducción tiene que llevar los mismos huecos que el original ({huecos})";
                              huecos = isempty(huecos(clave)) ? "—" : join(huecos(clave), " ")))
    f = tempname() * ".json"
    write(f, json_texto(objeto(clave => v)))
    try
        Traducciones.fusionar(raiz, codigo, [f]; io = devnull, conjunto_id = conjunto)
    finally
        rm(f; force = true)
    end
    e["estado"] = "aceptada"
    e["aceptada"] = v
    guardar_propuestas(raiz, p)
    return Dict("ok" => true)
end

"Quita una propuesta (no vale): sigue faltando la traducción."
function quitar!(raiz, conjunto, codigo, clave)
    p = leer_propuestas(raiz)
    entrada(p, conjunto, codigo, clave)["estado"] = "quitada"
    guardar_propuestas(raiz, p)
    return Dict("ok" => true)
end

"Deshace lo último que se hizo con una propuesta en la bandeja (y, si se aceptó, la saca del catálogo)."
function deshacer!(raiz, conjunto, codigo, clave)
    p = leer_propuestas(raiz)
    e = entrada(p, conjunto, codigo, clave)
    if get(e, "estado", "") == "aceptada"
        cj = Traducciones.conjunto(conjunto)
        cabecera, cat = Traducciones.leer_catalogo(raiz, codigo, cj.catalogos)
        Traducciones.escribir_catalogo(raiz, codigo, cabecera, [String(k) => v for (k, v) in cat if k != clave], cj.catalogos)
    end
    delete!(e, "estado"); delete!(e, "aceptada")
    guardar_propuestas(raiz, p)
    return Dict("ok" => true)
end

"Olvida lo ya revisado (aceptado o quitado): al empezar una nueva ronda de propuestas."
function limpiar!(raiz)
    p = leer_propuestas(raiz)
    isempty(p) && return
    for (_, por_idioma) in p, (_, ent) in por_idioma
        for k in [k for (k, e) in ent if haskey(e, "estado")]
            delete!(ent, k)
        end
    end
    guardar_propuestas(raiz, p)
end

function main(args)
    opcion(n) = (i = findfirst(a -> startswith(a, "--$n="), args); i === nothing ? nothing : String(split(args[i], '='; limit = 2)[2]))
    conjunto, idioma, perfil = opcion("conjunto"), opcion("idioma"), opcion("perfil")
    limite = something(tryparse(Int, something(opcion("limite"), "")), typemax(Int))
    conjunto === nothing || conjunto in ("lector", "autor", "scriptorium") ||
        (println(stderr, ta("--conjunto: lector, autor o scriptorium")); return 2)
    idioma === nothing || occursin(r"^[a-z]{2,3}$", idioma) || (println(stderr, ta("--idioma: el código del idioma (en, fr…)")); return 2)
    limpiar!(RAIZ_SISTEMA)
    proponer(RAIZ_SISTEMA; conjunto, idioma, limite, perfil, nombre_modelo = something(opcion("modelo"), ""))
    return 0
end

end # module

abspath(PROGRAM_FILE) == (@__FILE__) && exit(ProponerTraducciones.main(ARGS))
