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
=#

const RAIZ = normpath(joinpath(@__DIR__, "..", ".."))
include(joinpath(@__DIR__, "..", "..", "Julia", "Servidor", "src", "configuracion.jl"))   # libro.toml: las carpetas del código
const LIMITE = 20 * 60                                   # segundos por fichero
const ARGUMENTOS = let a = copy(ARGS), i = findfirst(==("--carpeta"), a)
    carpeta = nothing
    if i !== nothing
        i < length(a) || error("--carpeta necesita la ruta de la carpeta (desde la raíz del libro)")
        carpeta = normpath(joinpath(RAIZ, a[i + 1]))
        isdir(carpeta) || error("No existe la carpeta $(a[i + 1])")
        deleteat!(a, i:i+1)
    end
    (; carpeta, filtro = isempty(a) ? "" : a[1])
end
const PRACTICAS = something(ARGUMENTOS.carpeta, carpeta_codigo(RAIZ, "practicas"))
const FILTRO = ARGUMENTOS.filtro

es_pluto(f) = occursin("### A Pluto.jl notebook ###", first(read(f, String), 200))
ficheros = String[]
for (raiz, dirs, fs) in walkdir(PRACTICAS)
    filter!(d -> !(d in ("_antiguos", "datasets", "modelos")), dirs)
    for f in fs
        p = joinpath(raiz, f)
        endswith(f, ".jl") && !es_pluto(p) && occursin(FILTRO, p) && push!(ficheros, p)
    end
end
sort!(ficheros)
println(length(ficheros), " prácticas (límite de ", LIMITE ÷ 60, " minutos cada una)\n")

resultados = []
for (k, f) in enumerate(ficheros)
    nombre = relpath(f, PRACTICAS)
    print(lpad(k, 3), ". ", rpad(nombre, 62))
    flush(stdout)
    log = tempname()
    cmd = Cmd(`$(Base.julia_cmd()) --project=$RAIZ -e 'ENV["GKSwstype"] = "nul"; include(ARGS[1])' $(basename(f))`;
              dir = dirname(f), ignorestatus = true)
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
    println(rpad(estado, 15), lpad(segundos, 5), " s")
    if !ok
        lineas = readlines(log)
        i = findfirst(l -> occursin("ERROR", l), lineas)
        trozo = i === nothing ? last(lineas, 6) : lineas[i:min(end, i + 5)]
        foreach(l -> println("        ", first(l, 160)), trozo)
    end
    push!(resultados, (nombre, estado, segundos))
    rm(log; force = true)
end

malos = filter(r -> r[2] != "bien", resultados)
println("\n", length(resultados) - length(malos), " de ", length(resultados), " prácticas bien",
        isempty(malos) ? "." : "; con problemas: " * join(first.(malos), ", "))
exit(isempty(malos) ? 0 : 1)
