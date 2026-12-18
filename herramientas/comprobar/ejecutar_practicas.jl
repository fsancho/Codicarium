#=
ejecutar_practicas.jl — ejecuta todas las prácticas del libro y resume cuáles fallan

    julia --project=. herramientas/comprobar/ejecutar_practicas.jl            (desde la raíz)
    julia --project=. herramientas/comprobar/ejecutar_practicas.jl Logica    (solo las carpetas que contengan "Logica")
    julia --project=. herramientas/comprobar/ejecutar_practicas.jl --carpeta Soluciones/Practicas   (otra carpeta)

Con `--carpeta` (ruta desde la raíz) ejecuta los ficheros de otra carpeta en lugar de la de las prácticas de libro.toml:
p. ej. las versiones COMPLETAS (con soluciones) que un libro guarda fuera de `Julia/` para que no entren en el paquete.

Cada fichero .jl de Julia/Practicas se ejecuta en un proceso aparte, desde su carpeta
(como lo haría un alumno en VS Code), con un tiempo límite. Se saltan las carpetas
_antiguos, datasets y modelos (los entrenamientos tienen su propio script) y los
cuadernos de Pluto. Úsalo después de tocar una librería.

Si el códice tiene prácticas de PYTHON o de JAVASCRIPT (las carpetas de [codigo.python] y [codigo.javascript] de
libro.toml; con --carpeta, los .py y .js de esa carpeta), también se ejecutan: las de Python con uv (la versión y los
paquetes de [codigo.python], como el núcleo del servidor; sin uv, con el python del PATH), con la carpeta de sus
librerías en PYTHONPATH y matplotlib sin ventanas; las de JavaScript, con Node. Sin uv ni python, o sin Node, se
saltan con un aviso.
=#

const RAIZ = normpath(joinpath(@__DIR__, "..", ".."))
include(joinpath(@__DIR__, "..", "..", "Julia", "Servidor", "src", "configuracion.jl"))   # libro.toml: las carpetas del código
const LIMITE = 20 * 60                                   # segundos por fichero
# (lo que se dice al AUTOR, en su idioma: ta de Julia/Servidor/src/idioma.jl, sin dependencias: corre en el entorno del
#  códice, donde Comun puede no cargar)
@isdefined(Idioma) || include(joinpath(@__DIR__, "..", "..", "Julia", "Servidor", "src", "idioma.jl"))
using .Idioma: ta, tna
Idioma.cargar_autor!(RAIZ)
const ARGUMENTOS = let a = copy(ARGS), i = findfirst(==("--carpeta"), a)
    carpeta = nothing
    if i !== nothing
        i < length(a) || error(ta("--carpeta necesita la ruta de la carpeta (desde la raíz del libro)"))
        carpeta = normpath(joinpath(RAIZ, a[i + 1]))
        isdir(carpeta) || error(ta("No existe la carpeta {carpeta}"; carpeta = a[i + 1]))
        deleteat!(a, i:i+1)
    end
    (; carpeta, filtro = isempty(a) ? "" : a[1])
end
const PRACTICAS = something(ARGUMENTOS.carpeta, carpeta_codigo(RAIZ, "practicas"))
const FILTRO = ARGUMENTOS.filtro
# Las carpetas de cada lenguaje (con --carpeta, la misma para los tres)
const CARPETAS_PRACTICAS = ARGUMENTOS.carpeta === nothing ?
    merge(carpetas_codigo(RAIZ, "practicas"), Dict("julia" => PRACTICAS)) :
    Dict(l => PRACTICAS for l in ("julia", "python", "javascript"))
const EXTENSIONES = Dict("julia" => ".jl", "python" => ".py", "javascript" => ".js")
include(joinpath(@__DIR__, "..", "..", "Julia", "Servidor", "src", "python.jl"))   # uv y los paquetes de Python

es_pluto(f) = occursin("### A Pluto.jl notebook ###", first(read(f, String), 200))
ficheros = String[]
for (l, carpeta) in CARPETAS_PRACTICAS
    isdir(carpeta) || continue
    for (raiz, dirs, fs) in walkdir(carpeta)
        filter!(d -> !(d in ("_antiguos", "datasets", "modelos", "__pycache__", "node_modules")), dirs)
        for f in fs
            p = joinpath(raiz, f)
            endswith(f, EXTENSIONES[l]) && !(l == "julia" && es_pluto(p)) && occursin(FILTRO, p) && push!(ficheros, p)
        end
    end
end
unique!(sort!(ficheros))

# La orden que ejecuta una práctica, según su lenguaje (nothing si falta el programa que la ejecuta)
const CONFIGURACION = configuracion_libro(RAIZ)
function orden_practica(f)
    if endswith(f, ".py")
        lista, version = NucleoPython.paquetes(CONFIGURACION)
        u = NucleoPython.uv()
        py = u !== nothing ? `$u run --no-project --quiet --python $version $(reduce(vcat, [["--with", p] for p in lista]; init = String[])) python -u` :
             something(Sys.which("python3"), Sys.which("python"), Some(nothing))
        py === nothing && return nothing
        entorno = Dict("PYTHONPATH" => carpetas_codigo(RAIZ, "librerias")["python"], "MPLBACKEND" => "Agg",
                       "PYTHONIOENCODING" => "utf-8")
        return addenv(`$py $(basename(f))`, entorno)
    elseif endswith(f, ".js")
        node = Sys.which("node")
        node === nothing && return nothing
        return `$node $(basename(f))`
    end
    return `$(Base.julia_cmd()) --project=$RAIZ -e 'ENV["GKSwstype"] = "nul"; include(ARGS[1])' $(basename(f))`
end
println(ta("{n} prácticas (límite de {minutos} minutos cada una)"; n = length(ficheros), minutos = LIMITE ÷ 60), "\n")

resultados = []
for (k, f) in enumerate(ficheros)
    nombre = replace(relpath(f, endswith(f, ".jl") ? PRACTICAS : RAIZ), '\\' => '/')
    print(lpad(k, 3), ". ", rpad(nombre, 62))
    flush(stdout)
    orden = orden_practica(f)
    if orden === nothing
        println(ta("SALTADA: falta {programa} para ejecutarla"; programa = endswith(f, ".py") ? "uv (o python)" : "Node"))
        continue
    end
    log = tempname()
    cmd = Cmd(orden; dir = dirname(f), ignorestatus = true)
    t0 = time()
    proceso = run(pipeline(cmd; stdout = log, stderr = log); wait = false)
    while process_running(proceso) && time() - t0 < LIMITE
        sleep(1)
    end
    agotado = process_running(proceso)
    agotado && kill(proceso)
    wait(proceso)
    segundos = round(Int, time() - t0)
    ok = !agotado && proceso.exitcode == 0
    estado = agotado ? "TIEMPO AGOTADO" : ok ? "bien" : "ERROR"
    println(rpad(agotado ? ta("TIEMPO AGOTADO") : ok ? ta("bien") : "ERROR", 15), lpad(segundos, 5), " s")
    if !ok
        lineas = readlines(log)
        i = findfirst(l -> occursin("ERROR", l) || startswith(l, "Traceback") || occursin(r"^\w*Error\b", l), lineas)
        trozo = i === nothing ? last(lineas, 6) : lineas[i:min(end, i + 5)]
        foreach(l -> println("        ", first(l, 160)), trozo)
    end
    push!(resultados, (nombre, estado, segundos))
    rm(log; force = true)
end

malos = filter(r -> r[2] != "bien", resultados)
println("\n", ta("{bien} de {total} prácticas bien"; bien = length(resultados) - length(malos), total = length(resultados)),
        isempty(malos) ? "." : ta("; con problemas: {practicas}"; practicas = join(first.(malos), ", ")))
exit(isempty(malos) ? 0 : 1)
