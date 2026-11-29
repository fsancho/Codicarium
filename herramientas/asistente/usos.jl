#=
usos.jl — los USOS de las funciones de las librerías y de los conceptos del mapa, para el ÍNDICE del asistente del
lector (PLAN_ASISTENTE.md, §6: la búsqueda léxica no encuentra «cómo planteo un problema»).

El lector pregunta con palabras de su problema («el camino más corto en un laberinto»), y el libro habla con las del
método («A*», «búsqueda heurística»). Este programa pide a un LLM, UNA SOLA VEZ (no en cada pregunta), unas líneas por
función o concepto con los problemas y situaciones en que se usa, dichos como los diría un estudiante. Se guardan en
herramientas/asistente/usos.json e indice.jl los añade al índice (campo `us`): la búsqueda en el navegador sigue siendo
léxica, sin modelo, pero ahora también encuentra por el problema.

    julia --project=. herramientas/asistente/usos.jl                 # lo que falte (funciones y conceptos)
    opciones: --solo=f | --solo=c (solo funciones o solo conceptos)   --forzar (rehacerlo todo)
              --desfasados (rehacer aquellos cuyo docstring o descripción ha cambiado)   --limite=N (como mucho N grupos)
              --modelo=… (por defecto DeepSeek V4.1 Flash, como los resúmenes)   --perfil=…

Una petición por GRUPO: hasta 20 funciones de la misma librería (con la cabecera de la librería) o 20 conceptos del
mismo capítulo. Cada uso guarda la HUELLA de lo que se le pasó (docstring o descripción): si cambia, queda desfasado.
A prueba de cortes, como resumenes.jl: guarda cada grupo al terminarlo y, al relanzarlo, sigue donde lo dejó.
Al acabar, regenera el índice del asistente (indice.jl). Tarea «Generar los usos…» del panel.
=#
include(joinpath(@__DIR__, "..", "..", "Julia", "Servidor", "llm", "LLM.jl"))   # (la copia del sistema: PLAN_PANEL.md, 6 bis)
using JSON, Dates, SHA
@isdefined(reemplazar_fichero) || include(joinpath(@__DIR__, "..", "comun", "reemplazar.jl"))

const RAIZ = normpath(joinpath(@__DIR__, "..", ".."))
const USOS = joinpath(@__DIR__, "usos.json")
include(joinpath(@__DIR__, "..", "..", "Julia", "Servidor", "src", "configuracion.jl"))
const MODELO_POR_DEFECTO = dato(configuracion_libro(normpath(joinpath(@__DIR__, "..", ".."))), "modelos", "generar", "mlx-community--DeepSeek-V4.1-Flash-1017-oQ4e-mtp")   # (libro.toml)
const POR_GRUPO = 20
const MAX_DOC = 600                          # caracteres del docstring de cada función que se le pasan
# Los conceptos que se «usan» para algo (los de tipo definición, idea, teorema o propiedad, no)
const TIPOS_CONCEPTO = Set(["algoritmo", "tecnica", "modelo", "problema", "herramienta", "metrica"])

# El libro, para presentárselo al modelo («de un libro de texto universitario («Título»)…»; libro.toml)
const DEL_LIBRO = let t = dato(configuracion_libro(RAIZ), "libro", "titulo", ""); isempty(t) ? "" : " («$t»)" end
const INSTRUCCIONES = replace(raw"""
Eres el editor de un libro universitario{libro} en español, con librerías propias en Julia. El libro
tiene un buscador por palabras para sus lectores. Los lectores preguntan con las palabras de SU problema («quiero el
camino más corto en un laberinto», «agrupar clientes sin etiquetas»), pero el libro habla con las del método («A*»,
«búsqueda heurística», «k-medias»), y el buscador no los une.

Te doy una lista de elementos del libro (funciones de una librería o conceptos de un capítulo) con lo que el libro dice
de ellos. Para CADA elemento escribe una o dos frases (entre 15 y 45 palabras) con los PROBLEMAS, TAREAS y SITUACIONES
para los que un lector lo usaría, dichos con palabras corrientes, como los escribiría un estudiante en una pregunta.

Reglas obligatorias:
- Básate SOLO en lo que se te da: no atribuyas al elemento capacidades que no tiene.
- Usa palabras distintas del nombre técnico: sinónimos, ejemplos de problemas concretos (laberinto, mapa de carreteras,
  correo basura, clientes, ventas, robots, jugadores, fotos, textos...) y verbos de tarea (encontrar, agrupar, predecir,
  clasificar, decidir, repartir, simular, dibujar, comprobar...). Solo pon ejemplos concretos que encajen de verdad.
- Si el elemento es auxiliar (dibujar, mostrar, convertir, un tipo de datos, un paso interno de otro algoritmo), dilo
  así: para qué sirve en la práctica y dentro de qué tarea se usa.
- Sin fórmulas, sin código, sin listas, sin comillas y sin valoraciones («potente», «fundamental»). No empieces con
  «Sirve para» en todos: varía. Escribe en español.
""", "{libro}" => DEL_LIBRO)

leer_usos() = isfile(USOS) ? Dict{String, Any}(JSON.parsefile(USOS)) : Dict{String, Any}()
function guardar_usos(u)
    tmp = USOS * ".tmp"
    open(f -> JSON.print(f, u, 1), tmp, "w")
    reemplazar_fichero(tmp, USOS; espera_max = 240)          # (Nextcloud puede tener el fichero abierto un momento)
end
huella(s) = bytes2hex(sha1(s))[1:12]

# ---------------------------------------------------------------- los elementos: (clave, nombre, texto, grupo, contexto)
struct Elemento
    clave::String
    nombre::String
    texto::String
    grupo::String       # librería o capítulo
end

function elementos_funciones()
    t = read(joinpath(RAIZ, "md", "ayuda_julia.js"), String)
    inicio = findnext('{', t, findfirst("window.LIBRO_AYUDA", t)[1])
    ay = JSON.parse(rstrip(rstrip(t[inicio:end]), ';'))
    out = Elemento[]
    for (nombre, entradas) in ay["nombres"], e in entradas
        doc = something(get(e, "doc", nothing), "")
        texto = (get(e, "tipo", "función") == "función" ? "" : "($(e["tipo"])) ") *
                (isempty(doc) ? nombre : first(replace(doc, r"\s+" => " "), MAX_DOC))
        push!(out, Elemento("f|$(e["lib"])|$nombre", nombre, texto, e["lib"]))
    end
    cabeceras = Dict(lib => first(replace(something(get(l, "cabecera", nothing), ""), r"\s+" => " "), 900)
                     for (lib, l) in ay["librerias"])
    return out, cabeceras
end

function elementos_conceptos()
    datos = JSON.parsefile(joinpath(RAIZ, "Mapa", "conceptos.json"))
    res = isfile(joinpath(RAIZ, "Mapa", "resumenes.json")) ? JSON.parsefile(joinpath(RAIZ, "Mapa", "resumenes.json")) : Dict()
    titulo = Dict(u["id"] => u["titulo"] for u in datos["unidades"])
    out = Elemento[]
    for c in datos["conceptos"]
        c["tipo"] in TIPOS_CONCEPTO || continue
        r = get(get(res, c["id"], Dict()), "texto", "")
        texto = "($(c["tipo"])) " * get(c, "descripcion", "") * (isempty(r) ? "" : " " * r)
        push!(out, Elemento("c|$(c["id"])", c["nombre"], texto, get(titulo, c["unidad"], c["unidad"])))
    end
    return out
end

# Los n usos de una respuesta «=== USO i ===\n texto», o nothing si falta alguno
function leer_marcadores(texto, n)
    partes = Dict{Int, String}()
    marcas = collect(eachmatch(r"(?m)^[ \t*#]*=+\s*USO\s+(\d+)\s*=+[ \t*]*$", texto))
    for (j, m) in enumerate(marcas)
        fin = j < length(marcas) ? marcas[j + 1].offset - 1 : lastindex(texto)
        t = strip(replace(strip(texto[m.offset + ncodeunits(m.match):fin]), r"\s*\n\s*" => " "))
        isempty(t) || (partes[parse(Int, m.captures[1])] = String(t))
    end
    all(i -> haskey(partes, i), 1:n) || return nothing
    return [partes[i] for i in 1:n]
end

function generar_grupo(modelo, nombre_modelo, grupo, elems, contexto)
    lista = join(["$i. $(e.nombre): $(e.texto)" for (i, e) in enumerate(elems)], "\n\n")
    formato = "Responde SOLO con los usos, cada uno precedido de una línea con su marcador y sin nada más:\n" *
              join(["=== USO $i ===\n(usos de «$(e.nombre)»)" for (i, e) in enumerate(elems)], "\n")
    peticion = INSTRUCCIONES * "\n" * contexto * "\n\nELEMENTOS:\n\n" * lista
    mensajes = [sistema(formato), usuario(peticion)]
    t0 = time(); valor = nothing; intentos = 0
    for intento in 1:3
        intentos = intento
        r = responder(modelo, mensajes; temperatura = 0.0)
        valor = leer_marcadores(r.texto, length(elems))
        valor === nothing || break
        push!(mensajes, asistente(r.texto))
        push!(mensajes, usuario("Falta algún uso o algún marcador. Repite la respuesta completa: $(length(elems)) usos, " *
                                "cada uno tras su línea «=== USO n ===»."))
    end
    valor === nothing && (println("  ✗ $grupo: respuesta incompleta tras $intentos intentos"); return Dict{String, Any}())
    println("  ✓ $grupo ($(length(elems))): $(round(time() - t0; digits = 1)) s"); flush(stdout)
    fecha = Dates.format(now(), "yyyy-mm-dd HH:MM")
    return Dict{String, Any}(e.clave => Dict{String, Any}("texto" => valor[i], "modelo" => nombre_modelo, "fecha" => fecha,
                                                         "huella" => huella(e.texto), "revisado" => false)
                             for (i, e) in enumerate(elems))
end

function main(args)
    forzar = "--forzar" in args; desfasados = "--desfasados" in args
    limite = typemax(Int); perfil = nothing; nombre_modelo = MODELO_POR_DEFECTO; solo = ""
    for a in args
        startswith(a, "--limite=") && (limite = parse(Int, a[10:end]))
        startswith(a, "--perfil=") && (perfil = a[10:end])
        startswith(a, "--modelo=") && (nombre_modelo = a[10:end])
        startswith(a, "--solo=") && (solo = a[8:end])
    end
    funciones, cabeceras = elementos_funciones()
    todos = vcat(solo == "c" ? Elemento[] : funciones, solo == "f" ? Elemento[] : elementos_conceptos())
    hechos = leer_usos()
    hacer = filter(todos) do e
        ya = get(hechos, e.clave, nothing)
        ya === nothing || forzar || (desfasados && get(ya, "huella", "") != huella(e.texto))
    end
    # Grupos: misma librería o mismo capítulo, como mucho POR_GRUPO
    grupos = Tuple{String, Vector{Elemento}, String}[]
    for g in unique(e.grupo for e in hacer)
        es = filter(e -> e.grupo == g, hacer)
        funcion = startswith(es[1].clave, "f|")
        contexto = funcion ? "Son funciones y tipos de la librería $g. Su cabecera dice: $(get(cabeceras, g, ""))" :
                             "Son conceptos del capítulo «$g» del libro."
        for (k, trozo) in enumerate(Iterators.partition(es, POR_GRUPO))
            push!(grupos, (length(es) > POR_GRUPO ? "$g ($k)" : g, collect(trozo), contexto))
        end
    end
    println("Por hacer: $(length(hacer)) de $(length(todos)) ($(length(grupos)) grupos) con $nombre_modelo")
    grupos = first(grupos, min(limite, length(grupos)))
    isempty(grupos) && return
    modelo = ModeloAPI(; perfil, modelo = nombre_modelo)
    ESPERAS = (30, 120, 300); MAX_FALLOS = 4
    fallos_seguidos = 0; hechos_n = 0
    for (n, (g, es, contexto)) in enumerate(grupos)
        nuevos = Dict{String, Any}()
        for intento in 0:length(ESPERAS)
            try
                nuevos = generar_grupo(modelo, nombre_modelo, g, es, contexto); break
            catch err
                msg = first(sprint(showerror, err), 180)
                intento < length(ESPERAS) || (println("  ✗ $g: $msg"); break)
                println("  … $g: $msg → reintento en $(ESPERAS[intento + 1]) s"); flush(stdout)
                sleep(ESPERAS[intento + 1])
            end
        end
        if isempty(nuevos)
            (fallos_seguidos += 1) >= MAX_FALLOS && (println("\n$MAX_FALLOS grupos seguidos sin respuesta: me paro. Relánzalo y seguirá."); break)
            continue
        end
        fallos_seguidos = 0; hechos_n += 1
        u = leer_usos(); merge!(u, nuevos); guardar_usos(u)
        println("    [$n de $(length(grupos))]"); flush(stdout)
    end
    println("\nGrupos hechos: $hechos_n · usos guardados en total: $(length(leer_usos())).")
    # El índice del asistente, con los usos nuevos
    if hechos_n > 0
        try
            run(`$(Base.julia_cmd()) --project=$(joinpath(@__DIR__, "..", "..", "Julia", "Servidor")) --startup-file=no $(joinpath(@__DIR__, "indice.jl"))`)
        catch
            println("No he podido regenerar el índice: julia --project=Julia/Servidor herramientas/asistente/indice.jl")
        end
    end
end

main(ARGS)
