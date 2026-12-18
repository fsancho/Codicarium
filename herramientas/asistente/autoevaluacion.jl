#=
autoevaluacion.jl — PREGUNTAS DE AUTOEVALUACIÓN al final de cada sección de un capítulo (PLAN_ASISTENTE.md, fase 5).

Un LLM las redacta A PARTIR DEL TEXTO de la sección (2 o 3 por sección: opción múltiple, numéricas y «¿qué devuelve
este código?") y se COMPRUEBAN antes de que las vea el autor:
  - las numéricas y las de código se EJECUTAN con la librería del capítulo (comprobar_codigo.jl, en otro proceso y con
    tiempo límite); si no sale lo que dicen, se le devuelve al modelo el error o el valor obtenido para que la corrija
    (una vez) y, si sigue mal, quedan como «fallo»;
  - las de opción múltiple las responde OTRO modelo sin ver la solución: si elige otra o ve dos defendibles, «dudosa».
Se guardan en herramientas/asistente/preguntas/<carpeta>.json (NO se publica), con la huella de la sección («desfasada»
si cambia el texto), y preguntas.jl escribe el borrador .js (para verlas en la página en modo autor) y la parte
publicable, Temas/<carpeta>/index.preguntas.js (solo las REVISADAS por el autor, en el panel).

    julia --project=. herramientas/asistente/autoevaluacion.jl --capitulo=mdp           # id de unidad del mapa
    opciones: --forzar (rehacer las secciones ya hechas)   --desfasados (solo las que han cambiado)
              --seccion=texto (solo las secciones cuyo título lo contiene)   --limite=N (como mucho N secciones)
              --modelo=… (genera; por defecto DeepSeek V4.1 Flash)   --juez=… (segunda opinión; gpt-oss:120b)   --perfil=…
              --comprobar (SIN modelo: vuelve a ejecutar el código de las preguntas editadas en el panel; con --forzar,
                           el de todas las numéricas y de código)
              --pedir=f.md y --respuestas=f.md (sin API: un CUADERNO con las peticiones, que responde una persona o un
                           modelo en conversación; las de código se ejecutan al registrarlas)
              --pedir-juez=f.md y --respuestas-juez=f.md (sin API: la segunda opinión de las de opción múltiple, que
                           debe dar OTRO, sin ver las soluciones)

A prueba de cortes, como resumenes.jl: cada sección se guarda al terminar y una nueva ejecución salta lo ya hecho.
=#
include(joinpath(@__DIR__, "..", "..", "Julia", "Servidor", "llm", "LLM.jl"))   # (el cliente de modelos del sistema)
using JSON, Dates, SHA, Random
@isdefined(reemplazar_fichero) || include(joinpath(@__DIR__, "..", "comun", "reemplazar.jl"))

const RAIZ = normpath(joinpath(@__DIR__, "..", ".."))
const CARPETA_PREGUNTAS = joinpath(@__DIR__, "preguntas")
include(joinpath(@__DIR__, "..", "..", "Julia", "Servidor", "src", "configuracion.jl"))
# (las instrucciones al modelo, en el idioma del códice: herramientas/idiomas/modelos_<código>.toml)
@isdefined(instrucciones_modelo) || include(joinpath(@__DIR__, "..", "comun", "instrucciones_modelo.jl"))
# (lo que se dice al AUTOR, en su idioma: ta y tna de Julia/Servidor/src/idioma.jl, que ya ha cargado instrucciones_modelo.jl)
using .Idioma: ta, tna
Idioma.cargar_autor!(RAIZ)
const CARPETA_LIBRERIAS = carpeta_codigo(RAIZ, "librerias")   # (libro.toml)
const MODELO_POR_DEFECTO = dato(configuracion_libro(normpath(joinpath(@__DIR__, "..", ".."))), "modelos", "generar", "mlx-community--DeepSeek-V4.1-Flash-1017-oQ4e-mtp")   # (libro.toml)
const JUEZ_POR_DEFECTO = dato(configuracion_libro(normpath(joinpath(@__DIR__, "..", ".."))), "modelos", "juez", "gpt-oss:120b")   # (libro.toml; gemma4:31b hasta el 26-11-2026, cuando LLAMUS lo retiró)
# El libro, para presentárselo al modelo («de un libro de texto universitario («Título»)…»; libro.toml)
const DEL_LIBRO = let t = dato(configuracion_libro(RAIZ), "libro", "titulo", ""); isempty(t) ? "" : " («$t»)" end
const MIN_PALABRAS = 150                    # secciones más cortas: sin preguntas propias
const MAX_FUENTE = 12000                    # caracteres del texto de la sección que se le pasan
const TIEMPO_CODIGO = 240                   # segundos para ejecutar el código de las preguntas de una sección
# (el título ENTERO: «Ejercicios que se corrigen solos» sí lleva preguntas)
const SIN_PREGUNTAS = r"^(Referencias|Resumen|Ejercicios|Para saber más|References|Summary|Exercises|Further reading)( del capítulo| of the chapter)?\s*$"i

const DATOS = JSON.parsefile(joinpath(RAIZ, "Mapa", "conceptos.json"))
const SECCIONES = JSON.parsefile(joinpath(RAIZ, "Mapa", "secciones.json"))
const UNIDAD = Dict(u["id"] => u for u in DATOS["unidades"])

n_palabras(t) = length(split(strip(String(t))))

# ---------------------------------------------------------------- lo que se le da al modelo
const INSTRUCCIONES = replace(instrucciones_modelo("autoevaluacion.preguntas", raw"""
Eres profesor universitario y redactas las preguntas de AUTOEVALUACIÓN que aparecen al final de una sección de un
libro de texto{libro}, en español. El lector acaba de leer la sección y quiere saber si
la ha entendido: si falla, la explicación le dirá qué debe repasar.

Te doy el TEXTO de la sección, los CONCEPTOS que trata, la LIBRERÍA de Julia del capítulo (sus funciones) y los
EJERCICIOS del capítulo.

Reglas obligatorias:
- Se responden con lo que explica ESTA sección (y lo anterior del libro), no con datos de fuera.
- Comprueban COMPRENSIÓN, no memoria: al menos una de nivel «aplicar» o «analizar». Nada sobre autores, fechas,
  nombres de figuras ni la redacción literal del texto.
- Tipos de pregunta:
  · opcion: 4 opciones con EXACTAMENTE una correcta e indiscutible. Los distractores son ERRORES TÍPICOS plausibles
    (confundir dos conceptos, olvidar un término de la fórmula, invertir una desigualdad…), no opciones absurdas. Nada
    de «todas las anteriores» ni «ninguna de las anteriores». Opciones de longitud parecida.
  · numerica: un cálculo pequeño, que se hace a mano o con calculadora en un par de minutos; la respuesta es un número.
  · codigo: un fragmento corto de Julia (como mucho 12 líneas) que usa la librería; se pregunta qué devuelve; las 4
    opciones son VALORES escritos en Julia (0.75, :arriba, (2, 3), [1, 2], "texto", true…).
  Si la sección tiene fórmulas o algoritmos que se puedan calcular, al menos una pregunta debe ser numerica o codigo.
- El código de las preguntas numerica (COMPROBACION) y codigo (CODIGO) SE EJECUTARÁ con la librería cargada para
  comprobar la respuesta. Por eso:
  · debe ser AUTOCONTENIDO: construye todo lo que necesite; NO uses variables que define la página (mundo, ip, vi…);
  · usa solo Julia básica y las funciones de la librería que te doy, con sus argumentos tal como aparecen en las firmas;
  · su ÚLTIMA expresión es el valor de la respuesta (un número en las numerica);
  · nada aleatorio sin semilla fija, nada de gráficos, nada de println.
- No repitas ni resuelvas los ejercicios del capítulo (te doy sus enunciados): las preguntas son más pequeñas.
- EXPLICACION: por qué la respuesta correcta lo es, con la idea de la sección (2-4 frases; si hay cálculo, los pasos).
  ERRORES: para cada opción errónea, qué error refleja (una frase).
- Fórmulas en LaTeX entre signos de dólar, con la notación del texto. En el texto, coma decimal (0,812); en el código,
  en las opciones de las preguntas codigo y en RESPUESTA, punto decimal (0.812).
- Cada pregunta se entiende sola: sin «como se ve arriba», «en el listado», «en la figura» ni referencias a ejercicios.
- Escribe «satisfactible» (no «satisfacible»).
"""), "{libro}" => DEL_LIBRO)

const FORMATO = instrucciones_modelo("autoevaluacion.formato", raw"""
Responde SOLO con las preguntas, cada una tras su marcador y con estos campos (cada campo en su propia línea, en
mayúsculas y sin acentos; los que no tocan a un tipo se omiten):

=== PREGUNTA 1 ===
TIPO: opcion | numerica | codigo
NIVEL: recordar | aplicar | analizar
CONCEPTOS: ids de la lista, separados por comas
ENUNCIADO:
(el texto de la pregunta)
CODIGO:
```julia
(solo en codigo: el fragmento que ve el lector y que se ejecuta)
```
OPCIONES:
A) …
B) …
C) …
D) …
CORRECTA: (letra; en opcion y codigo)
RESPUESTA: (solo en numerica: el número, con punto decimal)
TOLERANCIA: (solo en numerica: el error admitido al teclearla, p. ej. 0.01)
COMPROBACION:
```julia
(solo en numerica: código cuya última expresión es la respuesta)
```
EXPLICACION:
(por qué es la correcta)
ERRORES:
A) (por qué es un error; solo las opciones erróneas)
""")

# ---------------------------------------------------------------- secciones de un capítulo
# Las secciones con preguntas: niveles 2-4 con al menos MIN_PALABRAS de texto PROPIO (las subsecciones tienen las suyas).
function secciones_con_preguntas(pagina)
    lista = SECCIONES[pagina]
    [k for (k, s) in enumerate(lista)
       if 2 <= s["nivel"] <= 4 && s["ancla"] !== nothing && !occursin(SIN_PREGUNTAS, s["titulo"]) &&
          n_palabras(s["cuerpo"]) >= MIN_PALABRAS]
end

function recortar_codigo(texto; max_lineas = 30)
    replace(texto, r"(?ms)^(\s*(?:~{3,}|`{3,})[^\n]*\n)(.*?)(^\s*(?:~{3,}|`{3,})\s*$)" => s -> begin
        m = match(r"(?ms)^(\s*(?:~{3,}|`{3,})[^\n]*\n)(.*?)(^\s*(?:~{3,}|`{3,})\s*$)", s)
        lineas = split(m.captures[2], '\n')
        length(lineas) <= max_lineas + 1 ? s : m.captures[1] * join(lineas[1:max_lineas], '\n') * "\n   …\n" * m.captures[3]
    end)
end

function texto_seccion(pagina, k)
    t = recortar_codigo(SECCIONES[pagina][k]["cuerpo"])
    length(t) > MAX_FUENTE && (t = first(t, MAX_FUENTE) * "\n…")
    return t
end

# Los conceptos del mapa que se DEFINEN en la sección (y, si no hay, los que aparecen en ella)
function conceptos_de(unidad, pagina, k)
    s = SECCIONES[pagina][k]
    en(d) = d !== nothing && get(d, "unidad", "") == unidad &&
            (get(d, "ancla", nothing) == s["ancla"] || get(d, "seccion", "") == s["titulo"])
    definidos = [c for c in DATOS["conceptos"] if en(get(c, "definido_en", nothing))]
    isempty(definidos) || return definidos
    return [c for c in DATOS["conceptos"] if any(en, get(c, "aparece_en", []))]
end

# Las librerías que carga la página y las firmas de sus funciones que salen en el texto del capítulo
const AYUDA = let t = read(joinpath(RAIZ, "md", "ayuda_julia.js"), String)
    JSON.parse(t[findfirst('{', t):findlast('}', t)])
end
function librerias_de(pagina)
    texto = join((s["cuerpo"] for s in SECCIONES[pagina]), "\n")
    libs = unique([m.captures[1] for m in eachmatch(r"include\(\"([A-Za-z_]+\.jl)\"\)", texto)])
    filter(l -> isfile(joinpath(CARPETA_LIBRERIAS, l)), libs)
end
# Los ficheros que cargan las librerías `libs`, siguiendo sus `include` por toda la cadena (rutas desde la carpeta de las
# librerías, con «/», como el campo «lib» de la ayuda): en un libro con librerías en subcarpetas, las funciones están
# en `<Librería>/src/…`, no en el fichero de entrada que carga la página
function ficheros_de_librerias(libs)
    vistos = Set{String}()
    pendientes = [normpath(joinpath(CARPETA_LIBRERIAS, l)) for l in libs]
    while !isempty(pendientes)
        f = pop!(pendientes)
        f in vistos && continue
        push!(vistos, f)
        append!(pendientes, incluidos(f))
    end
    return Set(replace(relpath(f, CARPETA_LIBRERIAS), '\\' => '/') for f in vistos)
end

function firmas_de(pagina, libs)
    texto = join((s["cuerpo"] for s in SECCIONES[pagina]), "\n")
    lineas = String[]
    ficheros = ficheros_de_librerias(libs)
    for (nombre, entradas) in sort(collect(AYUDA["nombres"]); by = first)
        for e in entradas
            get(e, "lib", "") in ficheros || continue
            occursin(Regex("\\b" * replace(nombre, r"([^\w])" => s"\\\1") * "\\b"), texto) || continue
            doc = first(split(get(e, "doc", ""), r"\.\s|\n\n"))
            for f in (isempty(get(e, "firmas", [])) ? [nombre] : e["firmas"])
                push!(lineas, "- " * f * (isempty(doc) ? "" : "  # " * replace(doc, '\n' => ' ')))
            end
        end
    end
    return join(lineas, "\n")
end

# Los enunciados de los ejercicios del capítulo (del índice del asistente), para no repetirlos
const INDICE = let t = read(joinpath(RAIZ, "md", "asistente_indice.js"), String)
    JSON.parse(t[findfirst('{', t):findlast('}', t)])
end
# La sección de ejercicios no siempre se llama como el capítulo («Lógica» para Lógica Proposicional, «Fundamentos de ML»
# para Fundamentos Teóricos de ML, «Redes Neuronales» para las tres de redes): la de más palabras, todas en el título
function ejercicios_de(titulo_unidad)
    palabras(t) = Set(split(lowercase(t)))
    ultima(d) = strip(last(split(d["ru"], "›")))
    secciones = unique(ultima(d) for d in INDICE["docs"] if d["t"] == "e")
    validas = filter(s -> palabras(s) ⊆ palabras(titulo_unidad), secciones)
    isempty(validas) && return String[]
    mejor = validas[argmax(length.(palabras.(validas)))]
    return [first(d["tx"], 300) for d in INDICE["docs"] if d["t"] == "e" && ultima(d) == mejor]
end

# ---------------------------------------------------------------- leer la respuesta
const CAMPOS = ["TIPO", "NIVEL", "CONCEPTOS", "ENUNCIADO", "CODIGO", "OPCIONES", "CORRECTA", "RESPUESTA", "TOLERANCIA",
                "COMPROBACION", "EXPLICACION", "ERRORES"]
const RX_CAMPO = Regex("^[ \\t*#]*(" * join(CAMPOS, "|") * ")[ \\t*]*:[ \\t*]*(.*)\$")

codigo_de(t) = (m = match(r"(?s)```[a-zA-Z]*\s*\n(.*?)```", t); strip(m === nothing ? t : m.captures[1]))

function opciones_de(t)
    ops = Dict{Char, String}()
    actual = nothing
    for l in split(t, '\n')
        m = match(r"^\s*\**\s*([A-D])\s*[\)\.:]\**\s*(.*)$", l)
        if m !== nothing
            actual = m.captures[1][1]; ops[actual] = String(m.captures[2])
        elseif actual !== nothing && !isempty(strip(l))
            ops[actual] *= " " * strip(l)
        end
    end
    return Dict(k => strip(replace(v, r"^`(.*)`$" => s"\1")) for (k, v) in ops)
end

# Lo que se le dice al modelo de sus preguntas cuando no valen (vuelve a él en los reintentos) y lo que se anota de cada
# una al comprobarla (su «comprobacion_nota», en el registro del códice, que ve también el autor): en el idioma del códice
const PROBLEMA = (
    falta_campo = instrucciones_modelo("autoevaluacion.falta_campo", "falta {campo}"),
    falta_tipo = instrucciones_modelo("autoevaluacion.falta_tipo", "falta TIPO (opcion, numerica o codigo)"),
    respuesta_no_numero = instrucciones_modelo("autoevaluacion.respuesta_no_numero", "RESPUESTA no es un número"),
    faltan_opciones = instrucciones_modelo("autoevaluacion.faltan_opciones", "faltan OPCIONES (A, B, C y D)"),
    correcta_no_letra = instrucciones_modelo("autoevaluacion.correcta_no_letra", "CORRECTA no es una letra"),
    falta_pregunta = instrucciones_modelo("autoevaluacion.falta_pregunta", "falta la pregunta {i}"),
    en_pregunta = instrucciones_modelo("autoevaluacion.en_pregunta", "pregunta {i}: {problema}"),
    no_termino = instrucciones_modelo("autoevaluacion.no_termino", "no terminó en {s} s"),
    fallo_proceso = instrucciones_modelo("autoevaluacion.fallo_proceso", "falló el proceso de comprobación. {detalle}"),
    fallo_error = instrucciones_modelo("autoevaluacion.fallo_error", "al ejecutar su código da este error: {error}"),
    fallo_numerica = instrucciones_modelo("autoevaluacion.fallo_numerica",
                                          "su código de COMPROBACION devuelve {obtenido}, no la RESPUESTA {respuesta}"),
    fallo_codigo = instrucciones_modelo("autoevaluacion.fallo_codigo", "el CODIGO devuelve {obtenido}; {coincide} y la CORRECTA dice {correcta}"),
    ninguna_opcion = instrucciones_modelo("autoevaluacion.ninguna_opcion", "no coincide con ninguna opción"),
    coincide_opcion = instrucciones_modelo("autoevaluacion.coincide_opcion", "coincide con la opción {letras}"),
    comprobada = instrucciones_modelo("autoevaluacion.comprobada", "comprobada ejecutándola (da {obtenido})"),
    # (las notas del juez, que se guardan en el registro del códice: no van al modelo, pero son del códice)
    juez_bien = instrucciones_modelo("autoevaluacion.juez_bien", "el juez ({juez}) la responde bien"),
    juez_error = instrucciones_modelo("autoevaluacion.juez_error", "no se pudo consultar al juez: {error}"),
    juez_falta = instrucciones_modelo("autoevaluacion.juez_falta", "falta la segunda opinión (cuaderno del juez: --pedir-juez)"))
falta(campo) = replace(PROBLEMA.falta_campo, "{campo}" => campo)
en_pregunta(i, problema) = replace(PROBLEMA.en_pregunta, "{i}" => string(i), "{problema}" => problema)
comprobada(r) = replace(PROBLEMA.comprobada, "{obtenido}" => string(get(r, "obtenido", "")))

# Una pregunta a partir de su bloque de texto, o un mensaje de error (String) si le falta algo
function leer_pregunta(bloque)
    campos = Dict{String, String}()
    actual = nothing
    for l in split(bloque, '\n')
        m = match(RX_CAMPO, l)
        if m !== nothing && !(actual in ("CODIGO", "COMPROBACION") && occursin("```", get(campos, actual, "")) &&
                              count("```", campos[actual]) == 1)
            actual = String(m.captures[1]); campos[actual] = String(m.captures[2])
        elseif actual !== nothing
            campos[actual] *= "\n" * l
        end
    end
    campos = Dict(k => String(strip(v)) for (k, v) in campos)
    tipo = lowercase(get(campos, "TIPO", ""))
    tipo = occursin("numer", tipo) ? "numerica" : occursin("codigo", tipo) || occursin("código", tipo) ? "codigo" :
           occursin("opcion", tipo) || occursin("opción", tipo) ? "opcion" : ""
    isempty(tipo) && return PROBLEMA.falta_tipo
    isempty(get(campos, "ENUNCIADO", "")) && return falta("ENUNCIADO")
    isempty(get(campos, "EXPLICACION", "")) && return falta("EXPLICACION")
    p = Dict{String, Any}("tipo" => tipo, "enunciado" => campos["ENUNCIADO"], "explicacion" => campos["EXPLICACION"],
                          "nivel" => lowercase(strip(get(campos, "NIVEL", ""))),
                          "conceptos" => [String(strip(c)) for c in split(get(campos, "CONCEPTOS", ""), ',') if !isempty(strip(c))])
    if tipo == "numerica"
        r = tryparse(Float64, replace(strip(get(campos, "RESPUESTA", ""), ['`', ' ']), ',' => '.'))
        r === nothing && return PROBLEMA.respuesta_no_numero
        tol = tryparse(Float64, replace(strip(get(campos, "TOLERANCIA", ""), ['`', ' ']), ',' => '.'))
        p["respuesta"] = r
        p["tolerancia"] = tol === nothing ? max(abs(r) * 0.01, 1e-3) : tol
        isempty(get(campos, "COMPROBACION", "")) && return falta("COMPROBACION")
        p["comprobacion"] = codigo_de(campos["COMPROBACION"])
    else
        ops = opciones_de(get(campos, "OPCIONES", ""))
        all(c -> haskey(ops, c), 'A':'D') || return PROBLEMA.faltan_opciones
        letra = uppercase(strip(get(campos, "CORRECTA", ""), [' ', '*', ')', '.']))
        (length(letra) == 1 && letra[1] in 'A':'D') || return PROBLEMA.correcta_no_letra
        p["opciones"] = [ops[c] for c in 'A':'D']
        p["correcta"] = letra[1] - 'A' + 1
        errs = opciones_de(get(campos, "ERRORES", ""))
        p["errores"] = [get(errs, c, "") for c in 'A':'D']
        if tipo == "codigo"
            isempty(get(campos, "CODIGO", "")) && return falta("CODIGO")
            p["codigo"] = codigo_de(campos["CODIGO"])
        end
    end
    return p
end

# Los bloques «=== PREGUNTA i ===» de una respuesta: Dict i => texto
function bloques_preguntas(texto)
    partes = Dict{Int, String}()
    marcas = collect(eachmatch(r"(?m)^[ \t*#]*=+\s*PREGUNTA\s+(\d+)\s*=+[ \t*]*$", texto))
    for (j, m) in enumerate(marcas)
        fin = j < length(marcas) ? marcas[j + 1].offset - 1 : lastindex(texto)
        partes[parse(Int, m.captures[1])] = String(texto[m.offset + ncodeunits(m.match):fin])
    end
    return partes
end

# ---------------------------------------------------------------- comprobar
const PROYECTO = Base.active_project()

# Ejecuta el código de las preguntas numéricas y de código (en otro proceso, con tiempo límite). Devuelve id => resultado.
function ejecutar_codigo(preguntas, libs)
    casos = Any[]
    for p in preguntas
        if p["tipo"] == "numerica"
            push!(casos, Dict("id" => p["id"], "codigo" => p["comprobacion"], "esperado" => p["respuesta"], "tolerancia" => p["tolerancia"]))
        elseif p["tipo"] == "codigo"
            push!(casos, Dict("id" => p["id"], "codigo" => p["codigo"], "opciones" => p["opciones"], "correcta" => p["correcta"],
                              "tolerancia" => 1e-6))
        end
    end
    isempty(casos) && return Dict{String, Any}()
    entrada, salida, errores = tempname() * ".json", tempname() * ".json", tempname() * ".txt"
    write(entrada, JSON.json(Dict("librerias" => [joinpath(CARPETA_LIBRERIAS, l) for l in libs], "casos" => casos)))
    cmd = `$(Base.julia_cmd()) --startup-file=no --project=$(dirname(PROYECTO)) $(joinpath(@__DIR__, "comprobar_codigo.jl")) $entrada $salida`
    t0 = time()
    proc = run(pipeline(cmd; stdout = devnull, stderr = errores); wait = false)
    agotado = timedwait(() -> process_exited(proc), TIEMPO_CODIGO) == :timed_out
    if agotado
        kill(proc); timedwait(() -> process_exited(proc), 20)
    end
    res = try isfile(salida) ? JSON.parsefile(salida) : Any[] catch; Any[] end
    detalle = try first(strip(read(errores, String)), 300) catch; "" end
    for f in (entrada, salida, errores)          # (en Windows, el fichero puede seguir abierto un momento)
        try rm(f; force = true) catch end
    end
    println("    (", ta("código de {n} pregunta(s) ejecutado en {s} s"; n = length(casos), s = round(Int, time() - t0)),
            agotado ? ta(", SE AGOTÓ EL TIEMPO") : "", ")")
    d = Dict{String, Any}(r["id"] => r for r in res)
    for c in casos      # las que no llegaron a terminar
        haskey(d, c["id"]) || (d[c["id"]] = Dict("id" => c["id"], "ok" => false,
            "error" => agotado ? replace(PROBLEMA.no_termino, "{s}" => string(TIEMPO_CODIGO)) :
                                replace(PROBLEMA.fallo_proceso, "{detalle}" => detalle)))
    end
    return d
end

function describir_fallo(p, r)
    if haskey(r, "error")
        return replace(PROBLEMA.fallo_error, "{error}" => r["error"])
    elseif p["tipo"] == "numerica"
        return replace(PROBLEMA.fallo_numerica, "{obtenido}" => string(r["obtenido"]), "{respuesta}" => string(p["respuesta"]))
    else
        c = get(r, "coinciden", [])
        return replace(PROBLEMA.fallo_codigo, "{obtenido}" => string(r["obtenido"]),
                       "{coincide}" => isempty(c) ? PROBLEMA.ninguna_opcion :
                                       replace(PROBLEMA.coincide_opcion, "{letras}" => join(('A' .+ (c .- 1)), ", ")),
                       "{correcta}" => string('A' + p["correcta"] - 1))
    end
end

const INSTRUCCIONES_JUEZ = replace(instrucciones_modelo("autoevaluacion.estudiante", raw"""
Eres un estudiante muy cuidadoso que acaba de leer esta sección de un libro{libro}. Responde a la
pregunta de opción múltiple usando el texto. Después di si la pregunta es AMBIGUA: si más de una opción podría
defenderse como correcta, o ninguna lo es del todo, según el texto.

Responde SOLO con estas tres líneas:
RESPUESTA: (letra)
AMBIGUA: si | no
MOTIVO: (una o dos frases)
"""), "{libro}" => DEL_LIBRO)

# (los rótulos de lo que se le da al modelo, en el idioma del códice)
rotulo_texto(titulo) = replace(instrucciones_modelo("autoevaluacion.etiqueta_texto", "TEXTO DE LA SECCIÓN «{titulo}»:"), "{titulo}" => titulo)

function juzgar_pregunta(juez, texto, titulo, p)
    q = p["enunciado"] * (haskey(p, "codigo") ? "\n```julia\n" * p["codigo"] * "\n```" : "") * "\n" *
        join(["$(c)) $(o)" for (c, o) in zip('A':'D', p["opciones"])], "\n")
    msj = [sistema(INSTRUCCIONES_JUEZ), usuario(rotulo_texto(titulo) * "\n<<<\n$texto\n>>>\n\n" *
                                                  instrucciones_modelo("autoevaluacion.etiqueta_pregunta", "PREGUNTA:") * "\n$q")]
    r = responder(juez, msj; temperatura = 0.0)
    return leer_juicio(r.texto, p)
end

# El veredicto del juez (sus líneas RESPUESTA, AMBIGUA y MOTIVO) sobre la pregunta p
function leer_juicio(texto, p)
    letra = match(r"RESPUESTA\W*([A-D])\b"i, texto)
    # (a veces escribe «RESPUESTA: la opción C» o solo «C)»)
    letra === nothing && (letra = match(r"RESPUESTA[^\n]*?\b(?:opci[oó]n\s+)?([A-D])\b", texto))
    letra === nothing && (letra = match(r"(?m)^\W*([A-D])\)", texto))
    ambigua = match(r"AMBIGUA\W*(s[ií]|no)"i, texto)
    motivo = match(r"MOTIVO\W*(.*)"is, texto)
    letra === nothing && return (ok = false, nota = "el juez no dio una letra")
    elegida = uppercase(letra.captures[1])[1] - 'A' + 1
    amb = ambigua !== nothing && lowercase(ambigua.captures[1])[1] == 's'
    nota = motivo === nothing ? "" : strip(first(motivo.captures[1], 400))
    ok = elegida == p["correcta"] && !amb
    return (ok = ok, nota = (elegida == p["correcta"] ? "" : "el juez elige la $('A' + elegida - 1). ") * (amb ? "Ve la pregunta ambigua. " : "") * nota)
end

# ---------------------------------------------------------------- una sección
id_pregunta(p) = bytes2hex(sha1(p["enunciado"] * get(p, "codigo", "")))[1:10]

# Baraja las opciones (la correcta no siempre en la B), de forma reproducible
function barajar!(p)
    haskey(p, "opciones") || return p
    orden = randperm(MersenneTwister(parse(UInt32, p["id"][1:8]; base = 16)), 4)
    p["opciones"] = p["opciones"][orden]
    p["errores"] = p["errores"][orden]
    p["correcta"] = findfirst(==(p["correcta"]), orden)
    return p
end

# Lo que se le pide al modelo para una sección (sin las INSTRUCCIONES generales): cuántas preguntas, los conceptos, la
# librería, los ejercicios y el texto
function peticion(unidad, pagina, k, libs, firmas, ejercicios)
    s = SECCIONES[pagina][k]
    n = n_palabras(s["cuerpo"]) < 400 ? 2 : 3
    conceptos = conceptos_de(unidad, pagina, k)
    # (los rótulos, en el idioma del códice)
    texto = replace(instrucciones_modelo("autoevaluacion.escribe", "ESCRIBE {n} PREGUNTAS."), "{n}" => string(n)) * "\n\n" *
        instrucciones_modelo("autoevaluacion.etiqueta_conceptos", "CONCEPTOS (id: nombre — descripción):") * "\n" *
        join(["- $(c["id"]): $(c["nombre"]) — $(get(c, "descripcion", ""))" for c in conceptos], "\n") * "\n\n" *
        replace(instrucciones_modelo("autoevaluacion.etiqueta_libreria", "LIBRERÍA ({librerias}; solo estas funciones y Julia básica):"),
                "{librerias}" => join(libs, ", ")) * "\n" * firmas * "\n\n" *
        instrucciones_modelo("autoevaluacion.etiqueta_ejercicios", "EJERCICIOS DEL CAPÍTULO (no los repitas):") * "\n" *
        join(["- " * e for e in ejercicios], "\n") *
        "\n\n" * rotulo_texto(s["titulo"]) * "\n<<<\n" * texto_seccion(pagina, k) * "\n>>>"
    return (n = n, texto = texto, ids_validos = Set(c["id"] for c in conceptos))
end

function generar_seccion(modelo, juez, nombres, unidad, pagina, k, libs, firmas, ejercicios)
    s = SECCIONES[pagina][k]
    texto = texto_seccion(pagina, k)
    pet = peticion(unidad, pagina, k, libs, firmas, ejercicios)
    n, ids_validos = pet.n, pet.ids_validos
    instruccion = INSTRUCCIONES * "\n" * pet.texto
    mensajes = [sistema(FORMATO), usuario(instruccion)]
    t0 = time()
    preguntas = Dict{Int, Any}()
    # 1) redactarlas (con hasta dos rondas para completar lo que falte o venga mal formado)
    for intento in 1:3
        r = responder(modelo, mensajes; temperatura = 0.2)
        push!(mensajes, asistente(r.texto))
        problemas = String[]
        bloques = bloques_preguntas(r.texto)
        for i in 1:n
            haskey(preguntas, i) && !haskey(bloques, i) && continue
            haskey(bloques, i) || (push!(problemas, replace(PROBLEMA.falta_pregunta, "{i}" => string(i))); continue)
            p = leer_pregunta(bloques[i])
            p isa String ? push!(problemas, en_pregunta(i, p)) : (preguntas[i] = p)
        end
        isempty(problemas) && break
        intento == 3 && break
        push!(mensajes, usuario(replace(instrucciones_modelo("autoevaluacion.reintento_formato", "Hay problemas de formato: " *
                                "{problemas}. Repite SOLO esas preguntas, completas y con su marcador «=== PREGUNTA n ===»."),
                                "{problemas}" => join(problemas, "; "))))
    end
    isempty(preguntas) && (println("  ✗ ", ta("«{titulo}»: sin preguntas legibles"; titulo = s["titulo"])); return nothing)
    for (i, p) in preguntas
        p["id"] = id_pregunta(p)
        p["conceptos"] = filter(in(ids_validos), p["conceptos"])
    end
    # 2) ejecutar el código; lo que falle vuelve al modelo una vez
    res = ejecutar_codigo(collect(values(preguntas)), libs)
    malas = sort([i for (i, p) in preguntas if haskey(res, p["id"]) && !res[p["id"]]["ok"]])
    if !isempty(malas)
        # (en el idioma del códice, como lo que dice describir_fallo)
        fallo = instrucciones_modelo("autoevaluacion.fallo", "en la pregunta {i}, {fallo}")
        push!(mensajes, usuario(replace(instrucciones_modelo("autoevaluacion.reintento_codigo",
            "He ejecutado el código de las preguntas con la librería: {fallos}. Corrige esas preguntas (el código, la " *
            "respuesta o las opciones, lo que esté mal) y repítelas completas, con su marcador «=== PREGUNTA n ===». " *
            "Recuerda: el código debe ser autocontenido."),
            "{fallos}" => join([replace(fallo, "{i}" => string(i), "{fallo}" => describir_fallo(preguntas[i], res[preguntas[i]["id"]]))
                                for i in malas], "; "))))
        r = responder(modelo, mensajes; temperatura = 0.2)
        bloques = bloques_preguntas(r.texto)
        for i in malas
            haskey(bloques, i) || continue
            p = leer_pregunta(bloques[i])
            p isa String && continue
            p["id"] = id_pregunta(p)
            p["conceptos"] = filter(in(ids_validos), p["conceptos"])
            p["reparada"] = true
            preguntas[i] = p
        end
        merge!(res, ejecutar_codigo([preguntas[i] for i in malas], libs))
    end
    # 3) las de opción múltiple, a la segunda opinión
    for i in sort(collect(keys(preguntas)))
        p = preguntas[i]
        if haskey(res, p["id"])
            r = res[p["id"]]
            p["comprobacion_estado"] = r["ok"] ? "ok" : "fallo"
            p["comprobacion_nota"] = r["ok"] ? comprobada(r) : describir_fallo(p, r)
        else
            j = try
                juzgar_pregunta(juez, texto, s["titulo"], p)
            catch err
                (ok = false, nota = replace(PROBLEMA.juez_error, "{error}" => first(sprint(showerror, err), 150)))
            end
            p["comprobacion_estado"] = j.ok ? "ok" : "dudosa"
            p["comprobacion_nota"] = j.ok ? replace(PROBLEMA.juez_bien, "{juez}" => string(nombres.juez)) : j.nota
        end
        p["revisado"] = false
        barajar!(p)
    end
    lista = [preguntas[i] for i in sort(collect(keys(preguntas)))]
    estados = join([p["comprobacion_estado"] for p in lista], ", ")
    println("  ✓ ", ta("«{titulo}»: {n} preguntas ({estados}) en {s} s"; titulo = s["titulo"], n = length(lista), estados = estados,
                       s = round(Int, time() - t0)))
    for p in lista
        p["comprobacion_estado"] == "ok" || println("      $(p["comprobacion_estado"]) · $(p["tipo"]): $(first(p["comprobacion_nota"], 200))")
    end
    flush(stdout)
    return Dict{String, Any}("titulo" => s["titulo"], "nivel" => s["nivel"], "huella" => s["huella"],
                             "modelo" => nombres.modelo, "juez" => nombres.juez,
                             "fecha" => Dates.format(now(), "yyyy-mm-dd HH:MM"), "preguntas" => lista)
end

# ---------------------------------------------------------------- sin modelo por la API: CUADERNOS
# Las mismas peticiones, para quien no está detrás de una API (una persona, o un modelo en conversación), como en
# resumenes.jl. Dos cuadernos, porque la segunda opinión tiene que darla OTRO, sin ver las soluciones:
#  - --pedir=<fichero>: las instrucciones y el formato (una vez) y, por cada sección por hacer, su marca, su huella, lo
#    que se pide y un hueco «RESPUESTA:», debajo del cual se escriben las preguntas con sus marcadores «=== PREGUNTA n ===».
#    --respuestas=<fichero> --modelo=<quién responde> las lee, EJECUTA el código de las numéricas y de código (las que
#    fallan quedan como «fallo», con lo que dio, para corregirlas en el panel o pedirlas de nuevo) y las guarda; las de
#    opción múltiple, «sin comprobar» hasta el juez.
#  - --pedir-juez=<fichero>: las de opción múltiple «sin comprobar», con el texto de su sección y SIN la solución; quien
#    juzga escribe bajo cada «=== PREGUNTA id ===» sus líneas RESPUESTA, AMBIGUA y MOTIVO. --respuestas-juez=<fichero>
#    --juez=<quién juzga> las da por buenas («ok») o «dudosas», como el juez por la API.
# Si el texto de una sección cambia entre la petición y la respuesta (su huella), no se guarda: hay que pedirla de nuevo.
const MARCA = "##### SECCIÓN "
const RX_MARCA_PREGUNTA = r"(?m)^[ \t*#]*=+\s*PREGUNTA\s+([0-9a-f]+)\s*=+[ \t*]*$"

function trozos_cuaderno(fichero)
    texto = replace(read(fichero, String), "\r" => "")
    d = Dict{String, Tuple{String, String}}()
    for trozo in split(texto, MARCA)[2:end]
        ancla = strip(first(split(first(split(trozo, '\n')), " — ")))
        h = match(r"(?m)^HUELLA: *(\S*)", trozo)
        # el hueco es la PRIMERA línea «RESPUESTA:» vacía (la de una numérica, «RESPUESTA: 0.34», o la del juez, no)
        k = findfirst(r"(?m)^RESPUESTA:[ \t]*$", trozo)
        d[ancla] = (h === nothing ? "" : String(h.captures[1]), k === nothing ? "" : String(strip(trozo[last(k)+1:end])))
    end
    return d
end

function escribir_cuaderno(fichero, u, hacer, libs, firmas, ejercicios, argumentos)
    pagina = u["pagina"]
    io = IOBuffer()
    println(io, "# Cuaderno de preguntas de autoevaluación: «$(u["titulo"])»\n")
    println(io, "Escribe DEBAJO de cada «RESPUESTA:» las preguntas de esa sección, en el formato de abajo. Después:\n",
            "    autoevaluacion.jl $(join(argumentos, ' ')) --respuestas=<este fichero> --modelo=<quién responde>\n")
    println(io, "## Formato\n\n", FORMATO, "\n## Instrucciones\n\n", INSTRUCCIONES)
    for k in hacer
        s = SECCIONES[pagina][k]
        println(io, "\n\n", MARCA, s["ancla"], " — «", s["titulo"], "»\n")
        println(io, "HUELLA: ", s["huella"], "\n\n", peticion(u["id"], pagina, k, libs, firmas, ejercicios).texto, "\n\nRESPUESTA:\n")
    end
    write(fichero, String(take!(io)))
    println(ta("Cuaderno con {n} secciones: {fichero}"; n = length(hacer), fichero = fichero))
end

function registrar_cuaderno(fichero, u, hacer, libs, firmas, ejercicios, nombre_modelo)
    pagina = u["pagina"]; carpeta = dirname(pagina)
    respuestas = trozos_cuaderno(fichero)
    hechas = 0
    for k in hacer
        s = SECCIONES[pagina][k]
        huella_pedida, texto = get(respuestas, s["ancla"], ("", ""))
        isempty(texto) && (println("  · ", ta("«{titulo}»: sin respuesta en el cuaderno"; titulo = s["titulo"])); continue)
        huella_pedida == s["huella"] || (println("  ✗ ", ta("«{titulo}»: su texto ha cambiado desde que se pidió (pídela de nuevo)"; titulo = s["titulo"])); continue)
        pet = peticion(u["id"], pagina, k, libs, firmas, ejercicios)
        bloques = bloques_preguntas(texto)
        preguntas = Any[]
        problemas = String[]
        for i in sort(collect(keys(bloques)))
            p = leer_pregunta(bloques[i])
            p isa String && (push!(problemas, en_pregunta(i, p)); continue)
            p["id"] = id_pregunta(p)
            p["conceptos"] = filter(in(pet.ids_validos), p["conceptos"])
            push!(preguntas, p)
        end
        isempty(problemas) || println("  ✗ «$(s["titulo"])»: ", join(problemas, "; "))
        isempty(preguntas) && continue
        length(preguntas) == pet.n || println("  · ", ta("«{titulo}»: {n} preguntas (se pedían {pedidas})"; titulo = s["titulo"],
                                                          n = length(preguntas), pedidas = pet.n))
        res = ejecutar_codigo(preguntas, libs)
        for p in preguntas
            if haskey(res, p["id"])
                r = res[p["id"]]
                p["comprobacion_estado"] = r["ok"] ? "ok" : "fallo"
                p["comprobacion_nota"] = r["ok"] ? comprobada(r) : describir_fallo(p, r)
            else
                p["comprobacion_estado"] = "sin_comprobar"
                p["comprobacion_nota"] = PROBLEMA.juez_falta
            end
            p["revisado"] = false
            barajar!(p)
            p["comprobacion_estado"] in ("ok", "sin_comprobar") ||
                println("      $(p["comprobacion_estado"]) · $(p["tipo"]): $(first(p["comprobacion_nota"], 200))")
        end
        reg = leer_registro(carpeta, pagina)
        reg["secciones"][s["ancla"]] = Dict{String, Any}("titulo" => s["titulo"], "nivel" => s["nivel"], "huella" => s["huella"],
            "modelo" => nombre_modelo, "juez" => "", "fecha" => Dates.format(now(), "yyyy-mm-dd HH:MM"), "preguntas" => preguntas)
        guardar_registro(carpeta, reg)
        hechas += 1
        println("  ✓ ", ta("«{titulo}»: {n} preguntas ({estados})"; titulo = s["titulo"], n = length(preguntas),
                           estados = join([p["comprobacion_estado"] for p in preguntas], ", ")))
        flush(stdout)
    end
    println("\n", ta("Guardadas: {hechas} de {total} secciones"; hechas = hechas, total = length(hacer)))
end

# Las de opción múltiple que esperan al juez, en secciones que no han cambiado: (ancla, sección del registro, k, preguntas)
function pendientes_de_juez(reg, pagina)
    # (con anclas repetidas, «The references» y «References», la primera, como en el navegador: por eso al revés)
    por_ancla = Dict(s["ancla"] => k for (k, s) in reverse(collect(enumerate(SECCIONES[pagina]))) if s["ancla"] !== nothing)
    lista = Any[]
    for (ancla, s) in sort(collect(reg["secciones"]); by = x -> get(por_ancla, x[1], 0))
        k = get(por_ancla, ancla, nothing)
        (k === nothing || SECCIONES[pagina][k]["huella"] != s["huella"]) && continue
        ps = [p for p in s["preguntas"] if p["tipo"] == "opcion" && get(p, "comprobacion_estado", "") == "sin_comprobar" &&
                                            !get(p, "quitada", false)]
        isempty(ps) || push!(lista, (ancla, s, k, ps))
    end
    return lista
end

function escribir_cuaderno_juez(fichero, u, reg, argumentos)
    pagina = u["pagina"]
    pend = pendientes_de_juez(reg, pagina)
    io = IOBuffer()
    println(io, "# Cuaderno del juez: «$(u["titulo"])»\n")
    println(io, "Bajo cada «RESPUESTA:», para cada pregunta de esa sección, su línea «=== PREGUNTA id ===» y debajo:\n\n",
            INSTRUCCIONES_JUEZ, "\nDespués:\n    autoevaluacion.jl $(join(argumentos, ' ')) --respuestas-juez=<este fichero> --juez=<quién juzga>\n")
    for (ancla, s, k, ps) in pend
        println(io, "\n\n", MARCA, ancla, " — «", s["titulo"], "»\n\nHUELLA: ", s["huella"], "\n")
        println(io, rotulo_texto(s["titulo"]), "\n<<<\n", texto_seccion(pagina, k), "\n>>>\n")
        for p in ps
            println(io, "=== PREGUNTA ", p["id"], " ===\n", p["enunciado"])
            haskey(p, "codigo") && println(io, "```julia\n", p["codigo"], "\n```")
            println(io, join(["$(c)) $(o)" for (c, o) in zip('A':'D', p["opciones"])], "\n"), "\n")
        end
        println(io, "RESPUESTA:\n")
    end
    write(fichero, String(take!(io)))
    println(ta("Cuaderno del juez con {preguntas} preguntas de {secciones} secciones: {fichero}";
               preguntas = sum(length(x[4]) for x in pend; init = 0), secciones = length(pend), fichero = fichero))
end

function registrar_cuaderno_juez(fichero, u, nombre_juez)
    pagina = u["pagina"]; carpeta = dirname(pagina)
    reg = leer_registro(carpeta, pagina)
    respuestas = trozos_cuaderno(fichero)
    juzgadas = 0; dudosas = 0
    for (ancla, s, k, ps) in pendientes_de_juez(reg, pagina)
        huella_pedida, texto = get(respuestas, ancla, ("", ""))
        isempty(texto) && continue
        huella_pedida == s["huella"] || (println("  ✗ ", ta("«{titulo}»: su texto ha cambiado desde que se pidió"; titulo = s["titulo"])); continue)
        marcas = collect(eachmatch(RX_MARCA_PREGUNTA, texto))
        for (j, m) in enumerate(marcas)
            p = findfirst(q -> q["id"] == m.captures[1], ps)
            p === nothing && continue
            p = ps[p]
            fin = j < length(marcas) ? marcas[j + 1].offset - 1 : lastindex(texto)
            juicio = leer_juicio(texto[m.offset + ncodeunits(m.match):fin], p)
            p["comprobacion_estado"] = juicio.ok ? "ok" : "dudosa"
            p["comprobacion_nota"] = juicio.ok ? replace(PROBLEMA.juez_bien, "{juez}" => string(nombre_juez)) : juicio.nota
            juzgadas += 1
            juicio.ok || (dudosas += 1; println("  ⚠ «$(s["titulo"])»: $(first(p["enunciado"], 70))… — $(first(juicio.nota, 200))"))
        end
        s["juez"] = nombre_juez
    end
    juzgadas > 0 && guardar_registro(carpeta, reg)
    println(ta("Juzgadas: {juzgadas} · dudosas: {dudosas}"; juzgadas = juzgadas, dudosas = dudosas))
end

# ---------------------------------------------------------------- registro
ruta_registro(carpeta) = joinpath(CARPETA_PREGUNTAS, carpeta * ".json")
function leer_registro(carpeta, pagina)
    f = ruta_registro(carpeta)
    isfile(f) ? JSON.parsefile(f) : Dict{String, Any}("pagina" => pagina, "secciones" => Dict{String, Any}())
end
function guardar_registro(carpeta, reg)
    mkpath(CARPETA_PREGUNTAS)
    f = ruta_registro(carpeta)
    open(io -> JSON.print(io, reg, 1), f * ".tmp", "w")
    reemplazar_fichero(f * ".tmp", f)
    # el borrador .js y la parte publicable (solo lo revisado)
    # (preguntas.jl, con el entorno del sistema: Julia/Servidor)
    run(`$(Base.julia_cmd()) --project=$(joinpath(@__DIR__, "..", "..", "Julia", "Servidor")) --startup-file=no $(joinpath(@__DIR__, "preguntas.jl")) js $carpeta`)
end

function main(args)
    opcion(n, def = nothing) = (a = findfirst(x -> startswith(x, "--$n="), args); a === nothing ? def : split(args[a], '='; limit = 2)[2])
    unidad = opcion("capitulo")
    unidad === nothing && error(ta("Falta --capitulo=<id de unidad del mapa> (p. ej. --capitulo=mdp)"))
    if !haskey(UNIDAD, unidad)          # (también vale la carpeta del capítulo: Procesos_Decision_Markov)
        u = findfirst(x -> dirname(x["pagina"]) == unidad, collect(values(UNIDAD)))
        u === nothing || (unidad = collect(values(UNIDAD))[u]["id"])
    end
    haskey(UNIDAD, unidad) || error(ta("Capítulo desconocido: {capitulo} (ids: {ids})"; capitulo = unidad, ids = join(sort(collect(keys(UNIDAD))), ", ")))
    forzar = "--forzar" in args; desfasados = "--desfasados" in args
    limite = parse(Int, opcion("limite", "1000")); filtro = opcion("seccion")
    nombres = (modelo = opcion("modelo", MODELO_POR_DEFECTO), juez = opcion("juez", JUEZ_POR_DEFECTO))
    perfil = opcion("perfil")
    u = UNIDAD[unidad]
    pagina = u["pagina"]; carpeta = dirname(pagina)
    libs = librerias_de(pagina)
    firmas = firmas_de(pagina, libs)
    ejercicios = ejercicios_de(u["titulo"])
    reg = leer_registro(carpeta, pagina)
    if "--comprobar" in args
        # Sin modelo: vuelve a ejecutar el código de las numéricas y de código editadas en el panel (o de todas, con --forzar)
        cambiadas = 0
        for (ancla, s) in reg["secciones"]
            ps = [p for p in s["preguntas"] if p["tipo"] != "opcion" && (forzar || p["comprobacion_estado"] == "sin_comprobar")]
            isempty(ps) && continue
            res = ejecutar_codigo(ps, libs)
            for p in ps
                r = res[p["id"]]
                p["comprobacion_estado"] = r["ok"] ? "ok" : "fallo"
                p["comprobacion_nota"] = r["ok"] ? comprobada(r) : describir_fallo(p, r)
                println("  $(r["ok"] ? "✓" : "✗") «$(s["titulo"])»: $(first(p["enunciado"], 70))…"); flush(stdout)
                cambiadas += 1
            end
        end
        cambiadas > 0 && guardar_registro(carpeta, reg)
        println(ta("Comprobadas de nuevo: {n}"; n = cambiadas))
        return
    end
    hacer = Int[]
    for k in secciones_con_preguntas(pagina)
        s = SECCIONES[pagina][k]
        filtro !== nothing && !occursin(lowercase(filtro), lowercase(s["titulo"])) && continue
        ya = get(reg["secciones"], s["ancla"], nothing)
        (ya === nothing || forzar || (desfasados && ya["huella"] != s["huella"])) && push!(hacer, k)
    end
    hacer = first(hacer, limite)
    # Sin API: los cuadernos (con los mismos argumentos salvo los de los cuadernos, --modelo y --juez)
    argumentos = filter(a -> !any(p -> startswith(a, p), ("--pedir", "--respuestas", "--modelo=", "--juez=")), args)
    opcion("pedir-juez") === nothing || return escribir_cuaderno_juez(opcion("pedir-juez"), u, reg, argumentos)
    opcion("respuestas-juez") === nothing || return registrar_cuaderno_juez(opcion("respuestas-juez"), u, nombres.juez)
    println(ta("«{titulo}»: {n} secciones por hacer · librerías: {librerias} · {ejercicios} ejercicios · {modelo} (juez: {juez})";
               titulo = u["titulo"], n = length(hacer), librerias = join(libs, ", "), ejercicios = length(ejercicios),
               modelo = nombres.modelo, juez = nombres.juez)); flush(stdout)
    isempty(hacer) && return
    opcion("pedir") === nothing || return escribir_cuaderno(opcion("pedir"), u, hacer, libs, firmas, ejercicios, argumentos)
    opcion("respuestas") === nothing || return registrar_cuaderno(opcion("respuestas"), u, hacer, libs, firmas, ejercicios, nombres.modelo)
    # Con un límite de espera más largo que el de llm.toml (180 s): redactar tres preguntas con código, pensando antes,
    # puede tardar varios minutos sin mandar ni un byte (la respuesta llega entera al final)
    paciente(m) = ModeloAPI(m.url, m.clave, m.modelo, m.modelo_embeddings, max(m.tiempo_limite, 900.0))
    modelo = paciente(ModeloAPI(; perfil, modelo = nombres.modelo))
    juez = paciente(ModeloAPI(; perfil, modelo = nombres.juez))
    ESPERAS = (30, 120, 300); MAX_FALLOS = 3
    fallos_seguidos = 0
    for (n, k) in enumerate(hacer)
        s = SECCIONES[pagina][k]
        hecho = nothing
        for intento in 0:length(ESPERAS)
            try
                hecho = generar_seccion(modelo, juez, nombres, unidad, pagina, k, libs, firmas, ejercicios)
                break
            catch err
                msg = sprint(showerror, err)
                intento < length(ESPERAS) || (println("  ✗ «$(s["titulo"])»: $(first(msg, 200))"); break)
                println("  … ", ta("«{titulo}»: {error} → reintento en {s} s"; titulo = s["titulo"], error = first(msg, 160),
                                   s = ESPERAS[intento + 1])); flush(stdout)
                sleep(ESPERAS[intento + 1])
            end
        end
        if hecho === nothing
            fallos_seguidos += 1
            fallos_seguidos >= MAX_FALLOS && (println("\n", ta("{n} secciones seguidas sin respuesta: me paro (al relanzarlo sigue donde lo dejó).";
                                                               n = MAX_FALLOS)); break)
            continue
        end
        fallos_seguidos = 0
        reg = leer_registro(carpeta, pagina)          # (se relee: así se puede revisar en el panel mientras tanto)
        reg["secciones"][s["ancla"]] = hecho
        guardar_registro(carpeta, reg)
        println("    ", ta("[{n} de {total}]"; n = n, total = length(hacer))); flush(stdout)
    end
    todas = [p for s in values(leer_registro(carpeta, pagina)["secciones"]) for p in s["preguntas"]]
    cuenta(e) = count(p -> p["comprobacion_estado"] == e, todas)
    println("\n", ta("En el registro: {n} preguntas · ok {ok} · dudosas {dudosas} · fallos {fallos}"; n = length(todas),
                     ok = cuenta("ok"), dudosas = cuenta("dudosa"), fallos = cuenta("fallo")))
end

main(ARGS)
