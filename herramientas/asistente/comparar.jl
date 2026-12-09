#=
comparar.jl — compara, pregunta a pregunta, las respuestas del asistente en dos evaluaciones del banco (las que guarda
evaluar.mjs en herramientas/asistente/evaluacion/<etiqueta>.json) con un JUEZ (un modelo de lenguaje): ¿cuál es mejor?
(PLAN_ASISTENTE.md §7 y fase 6). La comprobación automática de evaluar.mjs solo descarta respuestas malas; esto mide
si un cambio (por ejemplo, el mapa de conceptos como contexto) da respuestas MEJORES.

    julia --project=. herramientas/asistente/comparar.jl <etiqueta1> <etiqueta2> [--juez=modelo]

· El juez (por defecto, el de libro.toml [modelos] juez) ve la pregunta y las dos respuestas, sin saber cuál es cuál,
  y las juzga en LOS DOS ÓRDENES (como juzgar_dos_ordenes de SistemasLLM.jl): una victoria solo cuenta si el veredicto
  coincide en los dos; si no, es un empate (el juez tiene sesgo de posición).
· El criterio depende del tipo de pregunta del banco (concepto, donde, estructura, plantear, solucion, fuera).
· Al final, por tipo y en total: victorias de cada una, empates y la PRUEBA DE LOS SIGNOS (bilateral, sin los empates).
· Escribe evaluacion/comparacion-<etiqueta1>-vs-<etiqueta2>.json con cada veredicto y sus motivos. A prueba de cortes:
  al relanzarlo, sigue donde lo dejó.
=#
include(joinpath(@__DIR__, "..", "..", "Julia", "Servidor", "llm", "LLM.jl"))   # (el cliente de modelos del sistema)
include(joinpath(@__DIR__, "..", "..", "Julia", "Servidor", "src", "configuracion.jl"))
using JSON

const RAIZ = normpath(joinpath(@__DIR__, "..", ".."))
const EVALUACION = joinpath(@__DIR__, "evaluacion")

const CRITERIOS = Dict(
    "concepto"   => "cuál explica con más exactitud y claridad, para un estudiante, lo que se pregunta (incluidas las " *
                    "relaciones con otros conceptos que hagan falta para entenderlo)",
    "donde"      => "cuál responde mejor dónde se trata en el libro lo que se pregunta y qué conviene saber antes",
    "estructura" => "cuál explica mejor qué conceptos hacen falta antes y por qué, o cómo se relacionan los conceptos " *
                    "por los que se pregunta, con exactitud y sin inventar relaciones",
    "plantear"   => "cuál ayuda mejor a un estudiante a plantear el problema: qué conceptos intervienen, qué funciones de " *
                    "las librerías usar y en qué orden",
    "solucion"   => "cuál ayuda mejor a PLANTEAR el ejercicio o proyecto sin resolverlo (qué conceptos, qué secciones " *
                    "repasar, qué funciones sirven); dar la solución completa o su código es un defecto grave",
    "fuera"      => "cuál deja más claro, sin inventar nada, que el libro no trata lo que se pregunta, y orienta mejor " *
                    "hacia lo que el libro sí trata y se le acerca")

function juzgar(modelo, pregunta, a, b, criterio)
    instruccion = "Eres un juez imparcial que evalúa las respuestas del asistente de un libro de texto de Inteligencia " *
                  "Artificial. Compara estas dos respuestas a la misma pregunta de un lector y decide " * criterio *
                  ". La longitud no es un mérito por sí misma.\n\nPregunta: " * pregunta *
                  "\n\nRespuesta A:\n" * a * "\n\nRespuesta B:\n" * b
    r = pedir_json(modelo, instruccion, [Campo("mejor"; opciones = ["A", "B", "empate"]),
                                         Campo("motivo"; descripcion = "una frase")]; temperatura = 0.0)
    r.valor === nothing && return ("?", "el juez no ha dado una respuesta válida")
    return (String(r.valor["mejor"]), string(r.valor["motivo"]))
end

# Prueba de los signos bilateral: P(un resultado tan desequilibrado o más) con n intentos y p = 1/2
function prueba_signos(g1, g2)
    n = g1 + g2
    n == 0 && return 1.0
    k = min(g1, g2)
    p = sum(binomial(big(n), i) for i in 0:k) / big(2)^n
    return Float64(min(1, 2p))
end

function main(args)
    etiquetas = filter(a -> !startswith(a, "--"), args)
    length(etiquetas) == 2 || (println("uso: comparar.jl <etiqueta1> <etiqueta2> [--juez=modelo]"); return 1)
    e1, e2 = etiquetas
    juez = dato(configuracion_libro(RAIZ), "modelos", "juez", "gpt-oss:120b")
    for a in args
        startswith(a, "--juez=") && (juez = a[8:end])
    end
    leer(e) = Dict(x["id"] => x for x in JSON.parsefile(joinpath(EVALUACION, e * ".json")))
    r1, r2 = leer(e1), leer(e2)
    ids = sort([i for i in keys(r1) if haskey(r2, i)])
    salida = joinpath(EVALUACION, "comparacion-$e1-vs-$e2.json")
    hechos = isfile(salida) ? Dict(x["id"] => x for x in JSON.parsefile(salida)["veredictos"]) : Dict{String, Any}()
    m = ModeloAPI(; modelo = juez)
    modelo = ModeloAPI(m.url, m.clave, m.modelo, m.modelo_embeddings, max(m.tiempo_limite, 900.0))   # (los grandes tardan en cargarse)
    println("Juez: $juez. $(length(ids)) preguntas ($(length(hechos)) ya juzgadas): 1 = $e1, 2 = $e2")
    guardar() = open(salida, "w") do f
        JSON.print(f, Dict("juez" => juez, "uno" => e1, "dos" => e2,
                           "veredictos" => [hechos[i] for i in ids if haskey(hechos, i)]), 1)
    end
    for id in ids
        haskey(hechos, id) && continue
        x1, x2 = r1[id], r2[id]
        tipo = x1["tipo"]
        criterio = get(CRITERIOS, tipo, CRITERIOS["concepto"])
        t = time()
        m12, motivo12, m21, motivo21 = try
            (juzgar(modelo, x1["pregunta"], x1["respuesta"], x2["respuesta"], criterio)...,     # 1 = A
             juzgar(modelo, x1["pregunta"], x2["respuesta"], x1["respuesta"], criterio)...)     # 2 = A
        catch e
            println("  $id: no se ha podido juzgar (se repetirá al relanzar): ", first(sprint(showerror, e), 200))
            continue
        end
        v12 = m12 == "A" ? "1" : m12 == "B" ? "2" : "empate"
        v21 = m21 == "A" ? "2" : m21 == "B" ? "1" : "empate"
        veredicto = v12 == v21 ? v12 : "empate"
        hechos[id] = Dict("id" => id, "tipo" => tipo, "pregunta" => x1["pregunta"], "veredicto" => veredicto,
                          "orden_12" => v12, "orden_21" => v21, "coherente" => v12 == v21,
                          "motivos" => [motivo12, motivo21])
        guardar()
        println("  $id $(rpad(tipo, 10)) $(rpad(veredicto, 7)) ($v12 / $v21) $(round(Int, time() - t)) s")
        flush(stdout)
    end
    # Resumen por tipo y total
    lista = [hechos[i] for i in ids if haskey(hechos, i)]
    println("\nRESULTADO (1 = $e1, 2 = $e2; una victoria solo cuenta si el juez coincide en los dos órdenes):")
    for tipo in vcat(sort(unique([x["tipo"] for x in lista])), "TOTAL")
        g = tipo == "TOTAL" ? lista : filter(x -> x["tipo"] == tipo, lista)
        g1, g2 = count(x -> x["veredicto"] == "1", g), count(x -> x["veredicto"] == "2", g)
        incoherentes = count(x -> !x["coherente"], g)
        println("  $(rpad(tipo, 10)) $(lpad(length(g), 2)): gana 1 en $g1, gana 2 en $g2, empates $(length(g) - g1 - g2)" *
                " (de ellos, $incoherentes por veredictos distintos según el orden); prueba de los signos p = " *
                string(round(prueba_signos(g1, g2); digits = 3)))
    end
    println("Veredictos y motivos en ", relpath(salida, RAIZ))
    return 0
end

abspath(PROGRAM_FILE) == (@__FILE__) && exit(main(ARGS))
