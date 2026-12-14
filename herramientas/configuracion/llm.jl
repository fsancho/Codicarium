#=
llm.jl — ver y cambiar la configuración del MODELO DE LENGUAJE (llm.toml) desde el panel, sin enseñar nunca la clave
(página «Configuración»; PLAN_PANEL.md, fase 6 bis; en Julia desde PLAN_SISTEMA_JULIA.md, F1: hace lo mismo que llm.py)

llm.toml es de cada persona (servidor, clave, modelo) y está en .gitignore. Se busca en el MISMO orden que LLM.jl:
CODICE_LLM_CONFIG → mis_practicas/llm.toml → llm.toml (raíz) → ~/.codice/llm.toml → ~/.iajulia/llm.toml (la carpeta antigua, que sigue valiendo); se usa el primero que exista.

    julia --project=Julia/Servidor herramientas/configuracion/llm.jl estado            → JSON: fichero, perfil activo y
                                                    perfiles, SIN la clave (solo «definida (n caracteres)» o «sin definir»)
    julia --project=Julia/Servidor herramientas/configuracion/llm.jl guardar '<JSON>'  → {perfil, activo, url, modelo,
                                    modelo_embeddings, tiempo_limite, clave (opcional: vacía = no se toca)}

Si no hay ningún llm.toml, «guardar» crea el de la raíz a partir de llm.toml.ejemplo. Se cambian solo las líneas de
cada dato (con su comentario), y se comprueba que el resultado es un TOML válido antes de escribirlo. La CLAVE no sale
nunca de aquí: ni en el estado ni en los errores. Desde el panel: `ConfiguracionLLM.estado(raiz)` y
`ConfiguracionLLM.guardar(raiz, orden)`.
=#
isdefined(Main, :Comun) || Base.include(Main, joinpath(@__DIR__, "..", "comun", "Comun.jl"))

module ConfiguracionLLM

using Main.Comun
using TOML, JSON

const VARIABLES = ["url" => ["CODICE_LLM_URL", "LLAMUS_URL"], "clave" => ["CODICE_LLM_CLAVE", "LLAMUS_API_KEY"],
                   "modelo" => ["CODICE_LLM_MODELO", "LLAMUS_MODEL", "LLAMUS_CHAT_MODEL"],
                   "modelo_embeddings" => ["CODICE_LLM_MODELO_EMBEDDINGS", "LLAMUS_EMBED_MODEL"]]

"Un error para la página: NUNCA lleva la clave."
struct ErrorValidacion <: Exception
    mensaje::String
end
Base.showerror(io::IO, e::ErrorValidacion) = print(io, e.mensaje)

function candidatos(raiz)
    c = String[]
    isempty(get(ENV, "CODICE_LLM_CONFIG", "")) || push!(c, ENV["CODICE_LLM_CONFIG"])
    append!(c, [joinpath(raiz, "mis_practicas", "llm.toml"), joinpath(raiz, "llm.toml"), joinpath(homedir(), ".codice", "llm.toml"), joinpath(homedir(), ".iajulia", "llm.toml")])
    return c
end
en_uso(raiz) = (i = findfirst(isfile, candidatos(raiz)); i === nothing ? nothing : candidatos(raiz)[i])

# El nombre que se muestra: desde la raíz del libro, con «/»; si está fuera, la ruta completa
function nombre(f, raiz)
    Sys.iswindows() && uppercase(first(splitdrive(abspath(f))[1], 1)) != uppercase(first(splitdrive(abspath(raiz))[1], 1)) && return f
    r = relpath(f, raiz)
    return startswith(r, "..") ? f : replace(r, '\\' => '/')
end

"El estado de la configuración del modelo, SIN la clave."
function estado(raiz = RAIZ_SISTEMA)
    f = en_uso(raiz)
    entorno = sort(unique(vcat([v for (_, vs) in VARIABLES for v in vs if !isempty(get(ENV, v, ""))],
                               isempty(get(ENV, "CODICE_LLM_PERFIL", "")) ? String[] : ["CODICE_LLM_PERFIL"])))
    f === nothing && return objeto("existe" => false, "fichero" => nothing,
                                   "candidatos" => [nombre(x, raiz) for x in candidatos(raiz)], "entorno" => entorno)
    # (el error de TOML de Julia ENSEÑA la línea del fichero, que podría ser la de la clave: se da sin el texto)
    d = try
        TOML.parsefile(f)
    catch e
        e isa TOML.ParserError || rethrow()
        throw(ErrorValidacion(hasproperty(e, :line) ?
                              ta("{fichero} no es un TOML válido (línea {linea}): corrígelo a mano"; fichero = nombre(f, raiz), linea = e.line) :
                              ta("{fichero} no es un TOML válido: corrígelo a mano"; fichero = nombre(f, raiz))))
    end
    perfiles = Objeto()
    for (k, v) in d
        v isa AbstractDict || continue
        clave = texto_python(get(v, "clave", ""))
        perfiles[k] = objeto("url" => texto_python(get(v, "url", "")), "modelo" => texto_python(get(v, "modelo", "")),
                             "modelo_embeddings" => texto_python(get(v, "modelo_embeddings", "")),
                             "tiempo_limite" => get(v, "tiempo_limite", ""),
                             "clave" => isempty(clave) ? ta("sin definir") : ta("definida ({n} caracteres)"; n = length(clave)))
    end
    return objeto("existe" => true, "fichero" => nombre(f, raiz), "perfil_activo" => get(d, "perfil", nothing),
                  "perfiles" => perfiles, "candidatos" => [nombre(x, raiz) for x in candidatos(raiz)], "entorno" => entorno)
end

cadena(v) = "\"" * replace(texto_python(v), "\\" => "\\\\", "\"" => "\\\"") * "\""

"Cambia (o crea) un perfil de llm.toml y devuelve el estado nuevo (sin la clave)."
function guardar(raiz, orden)
    perfil = strip(texto_python(get(orden, "perfil", "")))
    occursin(r"^[A-Za-z0-9_-]+$", perfil) || throw(ErrorValidacion(ta("nombre de perfil no válido (letras, cifras, _ y -)")))
    cambios = Pair{String, String}[]
    for k in ("url", "modelo", "modelo_embeddings")
        haskey(orden, k) || continue
        v = strip(texto_python(orden[k]))
        (occursin('\n', v) || occursin('"', v)) && throw(ErrorValidacion(ta("{dato}: valor no válido"; dato = k)))
        k == "url" && !isempty(v) && !occursin(r"^https?://\S+$", v) && throw(ErrorValidacion(ta("url: debe empezar por http:// o https://")))
        push!(cambios, k => cadena(v))
    end
    if !isempty(strip(texto_python(get(orden, "tiempo_limite", ""))))
        t = strip(texto_python(orden["tiempo_limite"]))
        occursin(r"^\d{1,5}$", t) || throw(ErrorValidacion(ta("tiempo_limite: un número de segundos")))
        push!(cambios, "tiempo_limite" => t)
    end
    clave = get(orden, "clave", nothing)
    if verdadero(clave)                                           # (vacía = se deja la que haya)
        clave = strip(texto_python(clave))
        (occursin('\n', clave) || occursin('"', clave) || length(clave) > 500) && throw(ErrorValidacion(ta("{dato}: valor no válido"; dato = "clave")))
        push!(cambios, "clave" => cadena(clave))
    end

    f = en_uso(raiz)
    if f === nothing                                              # el primero: el de la raíz, desde la plantilla
        f = joinpath(raiz, "llm.toml")
        plantilla = joinpath(raiz, "llm.toml.ejemplo")            # (del códice; si no la tiene, se empieza de cero)
        texto = isfile(plantilla) ? replace(read(plantilla, String), "\r\n" => "\n", "\r" => "\n") : "perfil = \"$perfil\"\n"
    else
        texto = read(f, String)
    end
    nl = occursin("\r\n", texto) ? "\r\n" : "\n"
    lineas = split(texto, nl)
    ini = findfirst(l -> strip(l) == "[$perfil]", lineas)
    if ini === nothing                                            # perfil nuevo: al final (con su línea en blanco delante)
        while !isempty(lineas) && strip(lineas[end]) == ""
            pop!(lineas)
        end
        append!(lineas, ["", "[$perfil]", ""])
        ini = length(lineas) - 1
    end
    j = findfirst(i -> occursin(r"^\s*\[", lineas[i]), ini+1:length(lineas))
    fin = j === nothing ? length(lineas) + 1 : ini + j
    for (k, v) in cambios
        n = findfirst(i -> occursin(Regex("^\\s*$k\\s*="), lineas[i]), ini+1:fin-1)
        if n === nothing
            pos = fin
            while pos - 1 > ini && strip(lineas[pos-1]) == ""
                pos -= 1
            end
            insert!(lineas, pos, "$k = $v")
            fin += 1
        else
            n = ini + n
            m = match(r"^(\s*[^=]+=\s*(?:\"(?:[^\"\\]|\\.)*\"|[^#]*?))(\s+#.*)?$", lineas[n])
            lineas[n] = "$k = $v" * (m !== nothing && m[2] !== nothing ? m[2] : "")
        end
    end
    if verdadero(get(orden, "activo", nothing))                   # el perfil que se usa (la línea `perfil = …` de arriba)
        n = findfirst(i -> occursin(r"^\s*perfil\s*=", lineas[i]) && !any(l -> occursin(r"^\s*\[", l), lineas[1:i-1]),
                      1:length(lineas))
        if n === nothing
            primera = something(findfirst(l -> occursin(r"^\s*\[", l), lineas), length(lineas) + 1)
            insert!(lineas, primera, "perfil = $(cadena(perfil))")
        else
            lineas[n] = "perfil = $(cadena(perfil))"
        end
    end
    nuevo = join(lineas, nl)
    try
        TOML.parse(nuevo)
    catch
        throw(ErrorValidacion(ta("el resultado no sería un TOML válido: no se ha escrito nada")))   # (sin el texto: lleva la clave)
    end
    mkpath(dirname(f))
    write(f, nuevo)
    return estado(raiz)
end

function main(args)
    orden = isempty(args) ? "" : args[1]
    try
        if orden == "estado"
            println(json_texto(estado()))
        elseif orden == "guardar"
            println(json_texto(guardar(RAIZ_SISTEMA, JSON.parse(args[2]))))
        else
            println("uso: llm.jl estado | guardar '<JSON>'")
            return 2
        end
    catch e
        e isa ErrorValidacion || rethrow()
        println(stderr, e.mensaje)
        return 1
    end
    return 0
end

end # module ConfiguracionLLM

abspath(PROGRAM_FILE) == (@__FILE__) && exit(ConfiguracionLLM.main(ARGS))
