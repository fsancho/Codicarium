# modelo_falso.jl — un servicio de modelos de lenguaje FALSO (compatible con OpenAI) para probar el asistente sin
# gastar ni depender de un modelo de verdad, y sin tocar el llm.toml de nadie.
#
#   julia --project=Julia/Servidor pruebas/modelo_falso.jl [carpeta] [puerto]
#
# Escucha en 127.0.0.1:<puerto> (18778 por defecto). /v1/models responde «modelo-eco»; cada petición a
# /v1/chat/completions se guarda en <carpeta>/eco_N.txt (los mensajes que recibió, tal cual: así se ve el prompt que
# manda el servidor del códice) y se responde con un texto fijo que lleva una fórmula, una cita [1] y un párrafo
# «Fuera del libro», para ver cómo los pinta la página. <carpeta>: por defecto, una temporal (se dice al arrancar).
#
# El servidor del códice se apunta a él con CODICE_LLM_CONFIG=pruebas/llm_falso.toml (nunca el llm.toml del autor).
using HTTP, JSON

const DIR = length(ARGS) >= 1 ? abspath(ARGS[1]) : mktempdir(; cleanup = false)
const PUERTO = length(ARGS) >= 2 ? parse(Int, ARGS[2]) : 18778
const N = Ref(0)
mkpath(DIR)
println("Modelo falso en http://127.0.0.1:$PUERTO/v1 ; peticiones en $DIR")

HTTP.serve("127.0.0.1", PUERTO) do req
    endswith(req.target, "/models") &&
        return HTTP.Response(200, JSON.json(Dict("data" => [Dict("id" => "modelo-eco")])))
    d = JSON.parse(String(req.body))
    N[] += 1
    open(joinpath(DIR, "eco_$(N[]).txt"), "w") do io
        for m in get(d, "messages", [])
            println(io, "=== ", m["role"], " ===\n", m["content"])
        end
    end
    texto = "Respuesta $(N[]): el trozo dice que la media es \$\\frac{1}{n}\\sum x_i\$ [1].\n\n" *
            "**Fuera del libro:** una analogía que no está en el libro."
    HTTP.Response(200, JSON.json(Dict("choices" => [Dict("message" => Dict("content" => texto))],
                                      "usage" => Dict("prompt_tokens" => 10, "completion_tokens" => 5))))
end
