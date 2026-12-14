#=
choques.jl — busca CHOQUES DE NOMBRES entre las librerías del libro ([codigo] librerias de libro.toml)

    julia herramientas/comprobar/choques.jl            (desde la raíz; no necesita el entorno del libro)
    julia herramientas/comprobar/choques.jl carpeta    (las librerías de otra carpeta)

Casi todas las librerías del libro son ficheros sin módulo: lo que definen va a parar al mismo espacio de
nombres que lo de las demás que se carguen en la misma sesión. Ahí, en Julia:

  - dos funciones con el MISMO NOMBRE y argumentos de TIPOS DISTINTOS no chocan: son dos métodos de la misma
    función (multiple dispatch). Ejemplo: `aplicar(σ, t::Termino)` (LPO.jl) y `aplicar(a::Accion, s)`
    (Planificacion.jl). Se listan como información;
  - SÍ chocan (ERROR):
      · dos TIPOS con el mismo nombre (struct, abstract type) o un tipo y una constante;
      · un tipo en una librería y una función con su nombre en otra;
      · dos métodos con la MISMA FIRMA (mismo nombre y mismos tipos de argumentos): el segundo sustituye
        al primero sin avisar.
  - Las librerías que son módulos (NN, PropositionalLogic) no chocan con nada por dentro; solo se avisa si
    EXPORTAN un nombre que también define una librería sin módulo (tras `using`, Julia avisa y hay que
    escribir el prefijo).

Regla del libro (CLAUDE.md, «MÓDULOS»): ante un choque, renombrar; módulo solo si choca un tipo que no se
puede renombrar con naturalidad o la librería es grande. PASARLO al crear una librería o al ampliar una.
Lee el código sin ejecutarlo (Meta.parseall): las firmas se comparan tal como están escritas.
Sale con código 1 si hay errores.
=#

include(joinpath(@__DIR__, "..", "..", "Julia", "Servidor", "src", "configuracion.jl"))   # libro.toml: las carpetas del código
# (lo que se dice al AUTOR, en su idioma: ta de Julia/Servidor/src/idioma.jl, sin dependencias, como configuracion.jl)
@isdefined(Idioma) || include(joinpath(@__DIR__, "..", "..", "Julia", "Servidor", "src", "idioma.jl"))
using .Idioma: ta, tna
Idioma.cargar_autor!(normpath(joinpath(@__DIR__, "..", "..")))
const CARPETA_LIBRERIAS = isempty(ARGS) ? carpeta_codigo(normpath(joinpath(@__DIR__, "..", ".."))) : ARGS[1]   # (otra carpeta: para probarlo)

# ---------------------------------------------------------------- lectura de una librería
struct Definiciones
    tipos::Dict{String, Int}                         # nombre => línea
    constantes::Dict{String, Int}
    metodos::Vector{Tuple{String, String, Int}}      # (nombre, firma, línea)
    exporta::Set{String}
    incluye::Vector{String}
end
Definiciones() = Definiciones(Dict(), Dict(), [], Set(), [])

nombre_de(x::Symbol) = string(x)
nombre_de(x::QuoteNode) = nombre_de(x.value)
nombre_de(x::Expr) = x.head == :. ? join(nombre_de.(x.args), ".") :           # Base.show
                     x.head == :curly ? nombre_de(x.args[1]) :                # T{X}(…)
                     x.head == :(::) ? nombre_de(x.args[end]) : string(x)     # (f::Tipo)(…), objetos invocables
nombre_de(x) = string(x)

"""La llamada de una definición de función: quita `where` y el tipo de retorno."""
function llamada(lhs)
    while lhs isa Expr && lhs.head in (:where, :(::)) && !(lhs.head == :(::) && length(lhs.args) == 1)
        lhs.head == :(::) && lhs.args[1] isa Expr && lhs.args[1].head == :call ? (lhs = lhs.args[1]) :
        lhs.head == :where ? (lhs = lhs.args[1]) : break
    end
    return lhs isa Expr && lhs.head == :call ? lhs : nothing
end

"""Las firmas (una por número de argumentos, si hay opcionales) de una llamada `f(x::T, y = 1; k)`."""
function firmas(c::Expr)
    obligatorios, opcionales = String[], String[]
    for a in c.args[2:end]
        a isa Expr && a.head == :parameters && continue                       # (las palabras clave no cuentan)
        if a isa Expr && a.head == :kw
            push!(opcionales, tipo_arg(a.args[1]))
        else
            push!(obligatorios, tipo_arg(a))
        end
    end
    return [join(vcat(obligatorios, opcionales[1:k]), ", ") for k in 0:length(opcionales)]
end
tipo_arg(::Symbol) = "Any"
tipo_arg(a::Expr) = a.head == :(::) ? string(a.args[end]) : a.head == :... ? "Vararg" : string(a)
tipo_arg(a) = string(a)

function recorrer!(d::Definiciones, ex, linea::Ref{Int})
    ex isa LineNumberNode && (linea[] = ex.line; return)
    ex isa Expr || return
    h = ex.head
    if h in (:toplevel, :block)
        foreach(x -> recorrer!(d, x, linea), ex.args)
    elseif h == :macrocall                                    # docstrings (@doc) y macros: lo definido es el último
        foreach(x -> x isa LineNumberNode && (linea[] = x.line), ex.args)
        recorrer!(d, ex.args[end], linea)
    elseif h == :struct
        d.tipos[nombre_de(ex.args[2] isa Expr && ex.args[2].head == :<: ? ex.args[2].args[1] : ex.args[2])] = linea[]
    elseif h == :abstract
        t = ex.args[1]
        d.tipos[nombre_de(t isa Expr && t.head == :<: ? t.args[1] : t)] = linea[]
    elseif h == :const && ex.args[1] isa Expr && ex.args[1].head == :(=)
        d.constantes[nombre_de(ex.args[1].args[1])] = linea[]
    elseif h == :export
        foreach(x -> push!(d.exporta, string(x)), ex.args)
    elseif h in (:function, :(=)) && !isempty(ex.args)
        c = llamada(ex.args[1])
        c === nothing && return
        n = nombre_de(c.args[1])
        foreach(f -> push!(d.metodos, (n, f, linea[])), firmas(c))
    end
end

"""(módulo o nothing, definiciones) de un fichero."""
function leer(fichero)
    ex = Meta.parseall(read(fichero, String); filename = fichero)
    d, linea = Definiciones(), Ref(0)
    cuerpo = filter(x -> !(x isa LineNumberNode), ex.args)
    modulo = nothing
    # (un módulo puede llevar delante su docstring: «"""…""" module X … end» es un @doc del módulo)
    m = length(cuerpo) == 1 ? cuerpo[1] : nothing
    m isa Expr && m.head == :macrocall && m.args[end] isa Expr && m.args[end].head == :module && (m = m.args[end])
    if m isa Expr && m.head == :module
        modulo = string(m.args[2])
        recorrer!(d, m.args[3], linea)
    else
        recorrer!(d, ex, linea)
    end
    # Lo que incluye, por su ruta desde CARPETA_LIBRERIAS (`incluidos`, de configuracion.jl: también include(joinpath(@__DIR__, …)))
    append!(d.incluye, [ruta_libreria(f, CARPETA_LIBRERIAS) for f in incluidos(fichero) if !startswith(relpath(f, CARPETA_LIBRERIAS), "..")])
    return modulo, d
end

# ---------------------------------------------------------------- comparación
# Todos los ficheros de las librerías, también los de las subcarpetas (por su ruta desde CARPETA_LIBRERIAS)
ficheros = [ruta_libreria(f, CARPETA_LIBRERIAS) for f in ficheros_julia(CARPETA_LIBRERIAS)]
lecturas = Dict(f => leer(joinpath(CARPETA_LIBRERIAS, f)) for f in ficheros)
# Lo que incluye un módulo es parte de él (Paquete.jl incluye Paquete_a.jl y Paquete_b.jl), y lo que esto incluye a su vez
modulo_de = Dict(f => lecturas[f][1] for f in ficheros)
cambio = true
while cambio
    global cambio = false
    for f in ficheros, g in lecturas[f][2].incluye
        if modulo_de[f] !== nothing && haskey(modulo_de, g) && modulo_de[g] === nothing
            modulo_de[g] = modulo_de[f]; global cambio = true
        end
    end
end
sueltas = [f for f in ficheros if modulo_de[f] === nothing]
D = Dict(f => lecturas[f][2] for f in ficheros)

errores, avisos = String[], String[]
lugar(f, l) = "$f:$l"

# Tipos (y constantes) con el mismo nombre en dos librerías sin módulo, o un tipo y una función
tipos = Dict{String, Vector{String}}()
for f in sueltas, (n, l) in merge(D[f].tipos, D[f].constantes)
    push!(get!(tipos, n, String[]), lugar(f, l))
end
for (n, ls) in sort(collect(tipos))
    length(ls) > 1 && push!(errores, ta("tipo o constante «{nombre}» definido en varias librerías: {lugares}"; nombre = n, lugares = join(ls, ", ")))
end
funciones = Dict{String, Vector{Tuple{String, String, Int}}}()
for f in sueltas, (n, firma, l) in D[f].metodos
    push!(get!(funciones, n, Tuple{String, String, Int}[]), (f, firma, l))
end
for (n, ls) in sort(collect(tipos)), (g, _, l) in get(funciones, n, [])
    # (los constructores de un tipo en su propio fichero son normales; en otro fichero, solo si es el mismo tipo)
    any(x -> startswith(x, g * ":"), ls) || push!(errores, ta("«{nombre}» es un tipo o constante en {lugares} y una función en {lugar}";
                                                              nombre = n, lugares = join(ls, ", "), lugar = lugar(g, l)))
end

# Métodos con la misma firma en dos librerías distintas
compartidas = String[]
for (n, ms) in sort(collect(funciones))
    libs = unique(first.(ms))
    length(libs) > 1 || continue
    por_firma = Dict{String, Vector{String}}()
    for (f, firma, l) in ms
        push!(get!(por_firma, firma, String[]), lugar(f, l))
    end
    choque = false
    for (firma, ls) in sort(collect(por_firma))
        if length(unique(first.(split.(ls, ":")))) > 1
            push!(errores, ta("método {nombre}({firma}) con la misma firma en: {lugares}"; nombre = n, firma = firma, lugares = join(ls, ", ")))
            choque = true
        end
    end
    choque || startswith(n, "Base.") || push!(compartidas, "$n (" * join(libs, ", ") * ")")
end

# Lo que exportan los módulos y define también una librería sin módulo
nombres_sueltos = Dict{String, Vector{String}}()
for f in sueltas
    for n in Iterators.flatten((keys(D[f].tipos), keys(D[f].constantes), first.(D[f].metodos)))
        push!(get!(nombres_sueltos, string(n), String[]), f)
    end
end
for f in ficheros
    modulo_de[f] === nothing && continue
    for n in sort(collect(D[f].exporta))
        haskey(nombres_sueltos, n) && push!(avisos, ta("el módulo {modulo} ({fichero}) exporta «{nombre}», que también define {librerias}";
                                                       modulo = modulo_de[f], fichero = f, nombre = n, librerias = join(unique(nombres_sueltos[n]), ", ")))
    end
end
# Dos módulos que exportan nombres iguales: no chocan mientras no se carguen los dos en la misma sesión (p. ej. las
# librerías de lógica proposicional y de primer orden, que exportan Literal, Clause…: a propósito)
exportados = Dict{String, Set{String}}()
for f in ficheros
    modulo_de[f] === nothing || union!(get!(exportados, modulo_de[f], Set{String}()), D[f].exporta)
end
mods = sort(collect(keys(exportados)))
for (i, a) in enumerate(mods), b in mods[i+1:end]
    comunes = sort(collect(intersect(exportados[a], exportados[b])))
    isempty(comunes) || push!(avisos, ta("los módulos {a} y {b} exportan {n} nombres iguales ({nombres}): no se pueden cargar los dos en la misma sesión";
                                         a = a, b = b, n = length(comunes),
                                         nombres = join(first(comunes, 6), ", ") * (length(comunes) > 6 ? "…" : "")))
end

# ---------------------------------------------------------------- informe
println(ta("Librerías: {n} ({sueltas} sin módulo; módulos: {modulos})"; n = length(ficheros), sueltas = length(sueltas),
           modulos = join(sort(unique(filter(!isnothing, collect(values(modulo_de))))), ", ")), "\n")
println(ta("ERRORES ({n})"; n = length(errores)))
foreach(e -> println("  ", e), errores)
println("\n", ta("AVISOS ({n})"; n = length(avisos)))
foreach(a -> println("  ", a), avisos)
println("\n", ta("Funciones que comparten nombre entre librerías con métodos distintos (no es un choque: multiple dispatch) ({n})";
                 n = length(compartidas)))
foreach(c -> println("  ", c), compartidas)
exit(isempty(errores) ? 0 : 1)
