# modelo_falso.jl — un servicio de modelos de lenguaje FALSO (compatible con OpenAI) para probar el asistente sin
# gastar ni depender de un modelo de verdad, y sin tocar el llm.toml de nadie.
#
#   julia --project=Julia/Servidor pruebas/modelo_falso.jl [carpeta] [puerto] [grabadas]
#
# Escucha en 127.0.0.1:<puerto> (18778 por defecto). /v1/models responde «modelo-eco»; cada petición a
# /v1/chat/completions se guarda en <carpeta>/eco_N.txt (los mensajes que recibió, tal cual: así se ve el prompt que
# manda el servidor del códice) y se responde con un texto fijo que lleva una fórmula, una cita [1] y un párrafo
# «Fuera del libro», para ver cómo los pinta la página. <carpeta>: por defecto, una temporal (se dice al arrancar).
#
# Con [grabadas], una carpeta de RESPUESTAS GRABADAS de un modelo de verdad (cada una, un .toml con `contiene`, un
# trozo de la petición que la distingue; `respuesta`, lo que respondió, mejor entre ''' … ''' para que las barras de
# las fórmulas no cuenten como escapes; y `segundos`, lo que tardó), la petición que contenga el `contiene` de una
# recibe su respuesta tras esperar esos segundos (así la página dice lo que tardó de verdad); las demás, el texto
# fijo. Lo usan las capturas del tutorial que enseñan una respuesta del asistente (herramientas/libro/capturas/).
#
# El servidor del códice se apunta a él con CODICE_LLM_CONFIG=pruebas/llm_falso.toml (nunca el llm.toml del autor).
using HTTP, JSON, TOML

const DIR = length(ARGS) >= 1 && !isempty(ARGS[1]) ? abspath(ARGS[1]) : mktempdir(; cleanup = false)
const PUERTO = length(ARGS) >= 2 ? parse(Int, ARGS[2]) : 18778
const GRABADAS = length(ARGS) >= 3 ?
    [TOML.parsefile(f) for f in sort(readdir(abspath(ARGS[3]); join = true)) if endswith(f, ".toml")] : Dict{String,Any}[]
const N = Ref(0)
mkpath(DIR)
println("Modelo falso en http://127.0.0.1:$PUERTO/v1 ; peticiones en $DIR",
        isempty(GRABADAS) ? "" : " ; $(length(GRABADAS)) respuestas grabadas")

HTTP.serve("127.0.0.1", PUERTO) do req
    endswith(req.target, "/models") &&
        return HTTP.Response(200, JSON.json(Dict("data" => [Dict("id" => "modelo-eco")])))
    d = JSON.parse(String(req.body))
    N[] += 1
    peticion = sprint() do io
        for m in get(d, "messages", [])
            println(io, "=== ", m["role"], " ===\n", m["content"])
        end
    end
    write(joinpath(DIR, "eco_$(N[]).txt"), peticion)
    i = findfirst(g -> occursin(g["contiene"], peticion), GRABADAS)
    texto = if i === nothing
        "Respuesta $(N[]): el trozo dice que la media es \$\\frac{1}{n}\\sum x_i\$ [1].\n\n" *
        "**Fuera del libro:** una analogía que no está en el libro."
    else
        sleep(get(GRABADAS[i], "segundos", 0))
        strip(GRABADAS[i]["respuesta"])
    end
    HTTP.Response(200, JSON.json(Dict("choices" => [Dict("message" => Dict("content" => texto))],
                                      "usage" => Dict("prompt_tokens" => 10, "completion_tokens" => 5))))
end
