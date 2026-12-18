#=
proponer_conceptos.jl — un modelo de lenguaje PROPONE los conceptos del mapa, sección a sección (el autor los acepta)

    julia --project=. herramientas/mapa/proponer_conceptos.jl --capitulo=<unidad o carpeta> [opciones]

Opciones: --seccion=<parte del título> (solo esas), --desfasados (también las secciones reescritas desde que se
propusieron o aceptaron sus conceptos), --forzar (todas), --limite=N, --modelo=…, --perfil=… (de llm.toml),
--pedir=<fichero> y --respuestas=<fichero> (sin API: un cuaderno con las peticiones, que responde una persona o un
modelo en conversación; ver «sin modelo por la API», más abajo) y, para
EVALUAR la herramienta en un libro que ya tiene mapa, --como-nuevo (el capítulo como si sus conceptos no estuvieran;
las propuestas van a propuestas/_evaluacion/ y se comparan con los conceptos de verdad).

Para cada sección (las de Mapa/secciones.json con texto propio, como en conceptos_propuestos.py), el modelo recibe su
texto, los conceptos que ya existen en el libro (los de los capítulos anteriores y este: el mapa no admite dependencias
hacia delante) y los criterios del mapa (herramientas/mapa/README.md), y devuelve:
  · los conceptos NUEVOS que la sección define, con su tipo, descripción, alias, funciones de la librería y sus
    requisitos DIRECTOS (necesario o recomendable, y por qué);
  · las APARICIONES: conceptos ya existentes que la sección usa, amplía o pone de ejemplo;
  · los conceptos que el mapa dice definidos aquí y que ya no ve en el texto.
Se validan solos (ids nuevos y bien formados; requisitos que existen y no son de capítulos posteriores; sin ciclos) y
se guardan en el registro SIN PUBLICAR herramientas/mapa/propuestas/<carpeta>.json, que se revisa en la bandeja del
panel: solo lo que el autor acepta pasa a Mapa/conceptos.json. A prueba de cortes: cada sección se guarda al
terminar; al relanzarlo sigue donde lo dejó.
=#
include(joinpath(@__DIR__, "..", "..", "Julia", "Servidor", "llm", "LLM.jl"))   # (el cliente de modelos del sistema)
include(joinpath(@__DIR__, "..", "..", "Julia", "Servidor", "src", "configuracion.jl"))
# (las instrucciones al modelo, en el idioma del códice: herramientas/idiomas/modelos_<código>.toml)
@isdefined(instrucciones_modelo) || include(joinpath(@__DIR__, "..", "comun", "instrucciones_modelo.jl"))
using JSON, Dates
@isdefined(reemplazar_fichero) || include(joinpath(@__DIR__, "..", "comun", "reemplazar.jl"))

const RAIZ = normpath(joinpath(@__DIR__, "..", ".."))
# (lo que se dice al AUTOR, en su idioma: ta y tna de Julia/Servidor/src/idioma.jl, que ya ha cargado instrucciones_modelo.jl)
using .Idioma: ta, tna
Idioma.cargar_autor!(RAIZ)
const MODELO_POR_DEFECTO = dato(configuracion_libro(RAIZ), "modelos", "generar", "mlx-community--DeepSeek-V4.1-Flash-1017-oQ4e-mtp")
const CARPETA_PROPUESTAS = Ref(joinpath(@__DIR__, "propuestas"))   # (--como-nuevo: propuestas/_evaluacion)
const COMO_NUEVO = Ref(false)
const MAX_FUENTE = 14000                     # caracteres del texto de la sección que se le pasan
const MIN_PALABRAS = 25                      # (como conceptos_propuestos.py)
const SIN_CONCEPTOS = r"^(Referencias|Resumen|Ejercicios|Para saber más|Lecturas|References|Summary|Exercises|Further reading)( del capítulo| of the chapter)?\s*$"i   # (el título entero)
const TIPOS = ["definicion", "algoritmo", "tecnica", "modelo", "teorema", "propiedad", "problema", "metrica", "idea", "herramienta"]
const ROLES = ["usa", "amplía", "ejemplo", "práctica", "se anticipa", "también se presenta aquí"]

const DATOS = JSON.parsefile(joinpath(RAIZ, "Mapa", "conceptos.json"))
const SECCIONES = JSON.parsefile(joinpath(RAIZ, "Mapa", "secciones.json"))
const UNIDAD = Dict(u["id"] => u for u in DATOS["unidades"])

const INSTRUCCIONES = instrucciones_modelo("proponer_conceptos", raw"""
Construyes el MAPA DE CONCEPTOS de un libro universitario (en español): un grafo con las ideas que el libro explica y
lo que cada una necesita para entenderse. Lo usa el lector para saber qué estudiar antes de algo, y el libro para
montar itinerarios. Te doy UNA sección del libro, los conceptos que YA están en el mapa y los que el mapa dice que se
definen en esta sección.

Criterios (obligatorios):
- Un CONCEPTO es una idea con nombre que el libro EXPLICA: una definición, un algoritmo, un teorema, un modelo, una
  técnica, un problema o ejemplo clásico, una métrica, una herramienta. Se define en UNA sola sección: aquella donde se
  explica de verdad. No es concepto una palabra que solo se nombra, ni un detalle de implementación.
- Solo propones conceptos NUEVOS que esta sección define. Si la sección solo vuelve a presentar, usa o amplía uno que
  ya existe, NO es un concepto nuevo: es una APARICIÓN. Si lo amplía de verdad hasta ser otra idea (p. ej. «resolución
  proposicional» → «resolución de primer orden»), son dos conceptos unidos por un requisito.
- REQUISITOS: solo los DIRECTOS (si A necesita B y B necesita C, A no lista C), y solo de la lista de conceptos que te
  doy (o de los nuevos que propones aquí). FUERZA: «necesario» (sin él no se entiende) o «recomendable» (ayuda o lo
  complementa). Cada uno con POR QUÉ: una frase concreta.
- Nada de requisitos de capítulos POSTERIORES (no están en la lista). Un anticipo («como veremos en…») no es requisito.
- Pocos conceptos y buenos: lo normal es de 0 a 3 por sección. Una sección que solo motiva, resume o pone ejemplos de
  lo ya visto puede no tener ninguno. La prueba: ¿lo buscaría un lector en el ÍNDICE del libro, o lo pediría como
  objetivo de estudio? Si no, no es un concepto. NO son conceptos aparte: un paso, una fórmula o una actualización
  interna de un algoritmo (van dentro del algoritmo), una variante que el texto solo menciona, un sinónimo de otro
  concepto (va en ALIAS), ni una librería o función del código (va en CODIGO del concepto que implementa).
- Los REQUISITOS de un concepto son las ideas que el lector debe conocer YA para entenderlo: casi siempre conceptos de
  secciones ANTERIORES (de este capítulo o de otros), no detalles de la misma sección.
- La DESCRIPCION, en 1-2 frases, dice qué es (no qué hace la sección); si la librería del libro lo implementa, nombra
  la función. Nombres en español, como en el texto.
""")

const FORMATO = instrucciones_modelo("proponer_conceptos.formato", raw"""
Responde SOLO con este formato (cada campo en su línea, en mayúsculas y sin acentos; los conceptos tras su marcador):

=== CONCEPTO 1 ===
ID: identificador corto en minúsculas, con _ (p. ej. iteracion_valor), sin el capítulo
NOMBRE: el nombre del concepto
TIPO: definicion | algoritmo | tecnica | modelo | teorema | propiedad | problema | metrica | idea | herramienta
DESCRIPCION: 1-2 frases
ALIAS: otros nombres, separados por comas (o nada)
CODIGO: funciones de la librería que lo implementan, separadas por comas (o nada)
REQUISITOS:
- id_del_concepto | necesario | por qué
- id_del_concepto | recomendable | por qué

(… un bloque por concepto nuevo; si no hay ninguno, escribe la línea «=== NINGUNO ===»)

=== APARICIONES ===
- id_del_concepto_existente | rol (usa | amplía | ejemplo | práctica | se anticipa | también se presenta aquí)

=== YA NO ESTAN ===
- id de un concepto que el mapa dice definido en esta sección y que ya no se explica en el texto
""")

# ---------------------------------------------------------------- las secciones de un capítulo y lo que se le da al modelo
# (como conceptos_propuestos.py: la introducción del capítulo —nivel 1, sin ancla; en el registro, INTRO— y las secciones
# con ancla —sin ella no se pueden enlazar: falta «Actualizar el mapa» con Chrome—, con texto propio suficiente)
const INTRO = "_introduccion"
clave_seccion(s) = get(s, "ancla", nothing) isa AbstractString ? s["ancla"] : INTRO
nivel_de(s) = parse(Int, string(get(s, "nivel", "2")))
secciones_de(pagina) = [s for s in get(SECCIONES, pagina, Any[])
                        if (nivel_de(s) == 1 || (get(s, "ancla", nothing) isa AbstractString && 2 <= nivel_de(s) <= 4)) &&
                           !occursin(SIN_CONCEPTOS, s["titulo"]) && length(split(get(s, "cuerpo", ""))) >= MIN_PALABRAS]

"""El texto PROPIO de la sección (sin el de sus subsecciones, que se tratan aparte: así cada concepto se propone donde
se explica de verdad), y los títulos de sus subsecciones, para que sepa qué se cuenta después."""
function texto_seccion(pagina, s)
    lista = SECCIONES[pagina]
    k = findfirst(x -> x === s, lista)
    nivel = parse(Int, string(lista[k]["nivel"]))
    subs = String[]
    for x in lista[k+1:end]
        parse(Int, string(x["nivel"])) <= nivel && break
        push!(subs, x["titulo"])
    end
    t = lista[k]["cuerpo"]
    t = length(t) > MAX_FUENTE ? first(t, MAX_FUENTE) * "\n[…]" : t
    isempty(subs) || (t *= "\n\n[" * replace(instrucciones_modelo("proponer_conceptos.subsecciones",
                               "Esta sección sigue con subsecciones que se tratan APARTE (no propongas sus conceptos aquí): {lista}"),
                               "{lista}" => join(subs, "; ")) * "]")
    return t
end

"Los conceptos que se pueden citar: los del mapa en capítulos ANTERIORES o en este, y los ya propuestos en este."
function disponibles(unidad, propuestos)
    orden = UNIDAD[unidad]["orden"]
    lista = [c for c in DATOS["conceptos"] if get(UNIDAD, c["unidad"], Dict("orden" => 10^6))["orden"] <= orden &&
                                              !(COMO_NUEVO[] && c["unidad"] == unidad)]
    return vcat([(c["id"], c["nombre"], get(c, "alias", String[])) for c in lista],
                [(c["id"], c["nombre"], get(c, "alias", String[])) for c in propuestos])
end

# ---------------------------------------------------------------- leer la respuesta
# (la clave para reconocer un id aunque el modelo lo escriba algo distinto: sin artículos ni preposiciones)
const VACIAS = Set(["de", "del", "la", "el", "los", "las", "y", "en", "a", "un", "una", "por", "con"])
clave_id(id) = join(filter(x -> !(x in VACIAS), split(lowercase(id), r"[_.]")), "_")
lista_coma(t) = [strip(x) for x in split(t, ',') if !isempty(strip(x)) && lowercase(strip(x)) ∉ ("nada", "ninguno", "-", "—")]
slug(t) = replace(lowercase(strip(t)), r"[^a-z0-9_]+" => "_") |> x -> strip(x, '_')

function leer_respuesta(texto)
    texto = replace(texto, "\r" => "")
    conceptos = Any[]
    for m in eachmatch(r"===\s*CONCEPTO\s*\d+\s*===\s*\n(.*?)(?=\n===|\z)"s, texto)
        b = m.captures[1]
        campo(n) = (x = match(Regex("^[ \\t*]*$n[ \\t*]*:[ \\t]*(.*)\$", "m"), b); x === nothing ? "" : strip(x.captures[1]))
        reqs = Any[]
        r = match(r"REQUISITOS\s*:\s*\n?(.*)"s, b)
        if r !== nothing
            for l in split(r.captures[1], '\n')
                p = [strip(x) for x in split(lstrip(strip(l), ['-', '*', ' ']), '|')]
                length(p) >= 2 && !isempty(p[1]) || continue
                push!(reqs, Dict{String, Any}("id" => strip(p[1], ['`', ' ']), "fuerza" => lowercase(p[2]),
                                              "por_que" => length(p) >= 3 ? join(p[3:end], " | ") : ""))
            end
        end
        push!(conceptos, Dict{String, Any}("id" => slug(campo("ID")), "nombre" => campo("NOMBRE"), "tipo" => lowercase(campo("TIPO")),
            "descripcion" => campo("DESCRIPCION"), "alias" => lista_coma(campo("ALIAS")), "codigo" => lista_coma(campo("CODIGO")),
            "requisitos" => reqs))
    end
    lineas_de(titulo) = (m = match(Regex("===\\s*$titulo\\s*===\\s*\\n(.*?)(?=\\n===|\\z)", "s"), texto);
                         m === nothing ? String[] : [lstrip(strip(l), ['-', '*', ' ']) for l in split(m.captures[1], '\n') if startswith(strip(l), r"[-*]")])
    apariciones = Any[]
    for l in lineas_de("APARICIONES")
        p = [strip(x, ['`', ' ']) for x in split(l, '|')]
        length(p) >= 1 && !isempty(p[1]) && push!(apariciones, Dict{String, Any}("id" => p[1], "rol" => length(p) >= 2 ? lowercase(p[2]) : "usa"))
    end
    ya_no = [strip(split(l, '|')[1], ['`', ' ']) for l in lineas_de("YA NO ESTAN") if !isempty(strip(l))]
    ninguno = occursin(r"===\s*NINGUNO\s*===", texto)
    return (; conceptos, apariciones, ya_no, ninguno)
end

# ---------------------------------------------------------------- validar
# Lo que se le dice al modelo de su respuesta cuando no vale (los problemas, que vuelven a él en el reintento) y los avisos
# de cada concepto, que se guardan en el registro del códice: en el idioma del códice
const PROBLEMA = (
    sin_bloques = instrucciones_modelo("proponer_conceptos.sin_bloques", "no encuentro ningún bloque «=== CONCEPTO n ===» ni «=== NINGUNO ===»"),
    sin_id = instrucciones_modelo("proponer_conceptos.sin_id", "un concepto sin ID"),
    ya_existe = instrucciones_modelo("proponer_conceptos.ya_existe", "{id} ya existe en el mapa: si es el mismo, es una aparición"),
    sin_nombre = instrucciones_modelo("proponer_conceptos.sin_nombre", "{id} sin NOMBRE"),
    ciclo = instrucciones_modelo("proponer_conceptos.ciclo", "hay un ciclo entre los requisitos de los conceptos nuevos"),
    tipo_raro = instrucciones_modelo("proponer_conceptos.tipo_raro", "tipo «{tipo}» no habitual"),
    requisito_descartado = instrucciones_modelo("proponer_conceptos.requisito_descartado",
                                                "requisito descartado: «{id}» no está en la lista (¿de un capítulo posterior o inventado?)"))

function validar!(r, unidad, existentes, definidos_aqui)
    problemas = String[]
    conocidos = Set(x[1] for x in existentes)
    for c in r.conceptos                       # (primero, todos los ids con su capítulo delante)
        isempty(c["id"]) && push!(problemas, PROBLEMA.sin_id)
        c["id"] = startswith(c["id"], unidad * ".") ? c["id"] : unidad * "." * c["id"]
    end
    nuevos = Set(x["id"] for x in r.conceptos)
    por_clave = Dict(clave_id(x) => x for x in union(conocidos, nuevos))     # (para los ids escritos algo distinto)
    for c in r.conceptos
        avisos = String[]
        c["id"] in conocidos && push!(problemas, replace(PROBLEMA.ya_existe, "{id}" => string(c["id"])))
        isempty(c["nombre"]) && push!(problemas, replace(PROBLEMA.sin_nombre, "{id}" => string(c["id"])))
        c["tipo"] == "ejemplo" && (c["tipo"] = "problema")          # (como en el mapa: un ejemplo clásico es un «problema»)
        c["tipo"] in TIPOS || (push!(avisos, replace(PROBLEMA.tipo_raro, "{tipo}" => string(c["tipo"]))); c["tipo"] = isempty(c["tipo"]) ? "idea" : c["tipo"])
        buenos = Any[]
        for q in c["requisitos"]
            # (un id sin capítulo puede ser de un concepto nuevo de esta misma sección)
            id = q["id"] in conocidos || q["id"] in nuevos ? q["id"] : (unidad * "." * q["id"]) in nuevos ? unidad * "." * q["id"] :
                 get(por_clave, clave_id(q["id"]), get(por_clave, clave_id(unidad * "." * q["id"]), q["id"]))
            if !(id in conocidos || id in nuevos)
                push!(avisos, replace(PROBLEMA.requisito_descartado, "{id}" => string(q["id"])))
            elseif id == c["id"]
                continue
            else
                q["id"] = id
                q["fuerza"] in ("necesario", "recomendable") || (q["fuerza"] = "recomendable")
                push!(buenos, q)
            end
        end
        c["requisitos"] = buenos
        c["avisos"] = avisos
        c["revisado"] = false
    end
    # ciclos entre los nuevos (los existentes no pueden depender de ellos)
    dep = Dict(c["id"] => [q["id"] for q in c["requisitos"]] for c in r.conceptos)
    function ciclo(id, camino)
        id in camino && return true
        any(d -> haskey(dep, d) && ciclo(d, vcat(camino, id)), get(dep, id, String[]))
    end
    any(c -> ciclo(c["id"], String[]), r.conceptos) && push!(problemas, PROBLEMA.ciclo)
    for a in r.apariciones                     # (como los requisitos: un id sin capítulo puede ser de este capítulo)
        a["id"] in conocidos && continue
        a["id"] = (unidad * "." * a["id"]) in conocidos ? unidad * "." * a["id"] :
                  get(por_clave, clave_id(a["id"]), get(por_clave, clave_id(unidad * "." * a["id"]), a["id"]))
    end
    filter!(a -> a["id"] in conocidos && !(a["id"] in definidos_aqui), r.apariciones)
    foreach(a -> (a["rol"] in ROLES || (a["rol"] = "usa"); a["revisado"] = false), r.apariciones)
    filter!(in(definidos_aqui), r.ya_no)
    return problemas
end

# ---------------------------------------------------------------- una sección
"Los ids de los conceptos que el mapa dice definidos en la sección `s` (ninguno con --como-nuevo)."
definidos_en(unidad, s) = COMO_NUEVO[] ? String[] :
    [c["id"] for c in DATOS["conceptos"] if c["definido_en"]["unidad"] == unidad &&
                                            something(c["definido_en"]["ancla"], "") == something(get(s, "ancla", nothing), "")]
titulos_de(pagina) = join(["  "^max(0, parse(Int, string(x["nivel"])) - 2) * "- " * x["titulo"] for x in SECCIONES[pagina]], "\n")
lista_conceptos(existentes) = join(["$(x[1]): $(x[2])" * (isempty(x[3]) ? "" : " [" * join(x[3], ", ") * "]") for x in existentes], "\n")
# (los rótulos de lo que se le da al modelo, en el idioma del códice)
const ROTULO_LISTA = instrucciones_modelo("proponer_conceptos.etiqueta_lista", "CONCEPTOS QUE YA ESTÁN EN EL MAPA (id: nombre [alias]) — los únicos que valen como requisitos y apariciones:")
rotulo_definidos(d) = replace(instrucciones_modelo("proponer_conceptos.etiqueta_definidos", "CONCEPTOS QUE EL MAPA DICE DEFINIDOS EN ESTA SECCIÓN: {lista}"),
                              "{lista}" => isempty(d) ? instrucciones_modelo("proponer_conceptos.ninguno", "ninguno") : join(d, ", "))
rotulo_capitulo(u, unidad, pagina) =
    replace(instrucciones_modelo("proponer_conceptos.etiqueta_capitulo", "CAPÍTULO: «{titulo}» (id del capítulo: {unidad}). Sus secciones:"),
            "{titulo}" => u["titulo"], "{unidad}" => unidad) * "\n" * titulos_de(pagina)
rotulo_texto(titulo) = replace(instrucciones_modelo("proponer_conceptos.etiqueta_texto", "TEXTO DE LA SECCIÓN «{titulo}»:"), "{titulo}" => titulo)

"Lo que se guarda en el registro de una sección (con lo que se ha leído en la respuesta, ya validado), y su informe."
function registro_seccion(s, r, existentes, definidos_aqui, nombre_modelo, t0)
    filter!(c -> !isempty(c["nombre"]) && !(c["id"] in Set(x[1] for x in existentes)), r.conceptos)
    println("  ✓ " * ta("«{titulo}»: {n} conceptos nuevos"; titulo = s["titulo"], n = length(r.conceptos)) *
            (isempty(r.conceptos) ? "" : " ($(join([c["nombre"] for c in r.conceptos], "; ")))") *
            ta(", {n} apariciones"; n = length(r.apariciones)) *
            (isempty(r.ya_no) ? "" : ta(", ya no están: {ids}"; ids = join(r.ya_no, ", "))) *
            " · $(round(Int, time() - t0)) s"); flush(stdout)
    return Dict{String, Any}("titulo" => s["titulo"], "huella" => s["huella"],
                             "estado" => (isempty(r.conceptos) && isempty(r.apariciones)) ? "aceptada" : "propuesta",
                             "fecha" => Dates.format(now(), "yyyy-mm-dd HH:MM"), "modelo" => nombre_modelo,
                             "definidos" => definidos_aqui, "conceptos" => r.conceptos, "apariciones" => r.apariciones,
                             "ya_no_estan" => r.ya_no)
end

function proponer_seccion(modelo, nombre_modelo, unidad, pagina, s, propuestos)
    existentes = disponibles(unidad, propuestos)
    definidos_aqui = definidos_en(unidad, s)
    u = UNIDAD[unidad]
    peticion = INSTRUCCIONES *
        "\n\n" * rotulo_capitulo(u, unidad, pagina) *
        "\n\n$ROTULO_LISTA\n" * lista_conceptos(existentes) *
        "\n\n" * rotulo_definidos(definidos_aqui) *
        "\n\n" * rotulo_texto(s["titulo"]) * "\n<<<\n" * texto_seccion(pagina, s) * "\n>>>"
    mensajes = [sistema(FORMATO), usuario(peticion)]
    t0 = time()
    r = nothing
    for intento in 1:2
        resp = responder(modelo, mensajes; temperatura = 0.2)
        push!(mensajes, asistente(resp.texto))
        r = leer_respuesta(resp.texto)
        if isempty(r.conceptos) && !r.ninguno && isempty(r.apariciones)
            problemas = [PROBLEMA.sin_bloques]
        else
            problemas = validar!(r, unidad, existentes, definidos_aqui)
        end
        isempty(problemas) && break
        intento == 2 && (println("    ", ta("(quedan problemas: {problemas})"; problemas = join(problemas, "; "))); break)
        push!(mensajes, usuario(replace(instrucciones_modelo("proponer_conceptos.reintento",
                                "Hay problemas: {problemas}. Repite la respuesta COMPLETA, corregida, con el mismo formato."),
                                "{problemas}" => join(problemas, "; "))))
    end
    return registro_seccion(s, r, existentes, definidos_aqui, nombre_modelo, t0)
end

# ---------------------------------------------------------------- sin modelo por la API: un CUADERNO
# Las mismas peticiones, para quien no está detrás de una API: una persona, o un modelo en conversación (en los libros
# del autor del sistema, Claude en su sesión). --pedir=<fichero> escribe el cuaderno del capítulo (instrucciones, formato
# y conceptos del mapa, una vez; luego cada sección por proponer, con su marca, su texto y un hueco «RESPUESTA:»); quien
# responde escribe debajo de cada sección; --respuestas=<fichero> lee esas respuestas, las valida como las del modelo
# (los problemas se avisan: no hay a quién repreguntar) y las guarda en el registro, con --modelo=<quién responde>. Se
# procesan en orden: los conceptos nuevos de una sección valen como requisitos en las siguientes.
const MARCA = "##### SECCIÓN "

function escribir_cuaderno(fichero, unidad, pagina, hacer, propuestos)
    u = UNIDAD[unidad]
    io = IOBuffer()
    println(io, "# Cuaderno de conceptos: «$(u["titulo"])» (id del capítulo: $unidad)\n")
    println(io, "Escribe la respuesta de cada sección DEBAJO de su «RESPUESTA:», con el formato de abajo. Los conceptos nuevos ",
            "de una sección valen como requisitos y apariciones en las siguientes (con su id completo: $unidad.<id>). Después:\n",
            "    proponer_conceptos.jl --capitulo=$unidad --respuestas=<este fichero> --modelo=<quién responde>\n")
    println(io, INSTRUCCIONES, "\n", FORMATO)
    println(io, rotulo_capitulo(u, unidad, pagina), "\n")
    println(io, ROTULO_LISTA, "\n", lista_conceptos(disponibles(unidad, propuestos)))
    for s in hacer
        println(io, "\n\n", MARCA, clave_seccion(s), " — «", s["titulo"], "»\n")
        println(io, rotulo_definidos(definidos_en(unidad, s)), "\n")
        println(io, rotulo_texto(s["titulo"]), "\n<<<\n", texto_seccion(pagina, s), "\n>>>\n\nRESPUESTA:\n")
    end
    write(fichero, String(take!(io)))
    println(ta("Cuaderno con {n} secciones: {fichero}"; n = length(hacer), fichero = fichero))
end

"Las respuestas de un cuaderno: clave de la sección → lo escrito tras su «RESPUESTA:» (hasta la marca siguiente)."
function leer_cuaderno(fichero)
    texto = replace(read(fichero, String), "\r" => "")
    respuestas = Dict{String, String}()
    for trozo in split(texto, MARCA)[2:end]
        clave = strip(first(split(first(split(trozo, '\n')), " — ")))
        k = findlast("\nRESPUESTA:", trozo)
        respuestas[clave] = k === nothing ? "" : strip(trozo[last(k)+1:end])
    end
    return respuestas
end

function registrar_cuaderno(fichero, nombre_modelo, unidad, pagina, carpeta, hacer)
    respuestas = leer_cuaderno(fichero)
    for s in hacer
        texto = get(respuestas, clave_seccion(s), "")
        isempty(texto) && (println("  · ", ta("«{titulo}»: sin respuesta en el cuaderno"; titulo = s["titulo"])); continue)
        reg = leer_registro(carpeta, pagina, unidad)
        propuestos = [c for (a, x) in reg["secciones"] if a != clave_seccion(s) for c in get(x, "conceptos", Any[]) if !get(c, "quitado", false)]
        existentes = disponibles(unidad, propuestos)
        definidos_aqui = definidos_en(unidad, s)
        r = leer_respuesta(texto)
        problemas = isempty(r.conceptos) && !r.ninguno && isempty(r.apariciones) ?
            [PROBLEMA.sin_bloques] : validar!(r, unidad, existentes, definidos_aqui)
        isempty(problemas) || println("  ! «$(s["titulo"])»: $(join(problemas, "; "))")
        foreach(c -> isempty(c["avisos"]) || println("  ! $(c["id"]): $(join(c["avisos"], "; "))"), r.conceptos)
        reg["secciones"][clave_seccion(s)] = registro_seccion(s, r, existentes, definidos_aqui, nombre_modelo, time())
        guardar_registro(carpeta, reg)
    end
end

# ---------------------------------------------------------------- registro y orden principal
ruta_registro(carpeta) = joinpath(CARPETA_PROPUESTAS[], carpeta * ".json")
leer_registro(carpeta, pagina, unidad) = isfile(ruta_registro(carpeta)) ? JSON.parsefile(ruta_registro(carpeta)) :
    Dict{String, Any}("pagina" => pagina, "unidad" => unidad, "secciones" => Dict{String, Any}())
function guardar_registro(carpeta, reg)
    mkpath(CARPETA_PROPUESTAS[])
    f = ruta_registro(carpeta)
    open(io -> (JSON.print(io, reg, 1); println(io)), f * ".tmp", "w")
    reemplazar_fichero(f * ".tmp", f)
end

function main(args)
    opcion(n, def = nothing) = (a = findfirst(x -> startswith(x, "--$n="), args); a === nothing ? def : split(args[a], '='; limit = 2)[2])
    unidad = opcion("capitulo")
    unidad === nothing && error(ta("Falta --capitulo=<id de unidad del mapa o carpeta del capítulo>"))
    if !haskey(UNIDAD, unidad)
        u = findfirst(x -> dirname(x["pagina"]) == unidad, collect(values(UNIDAD)))
        u === nothing || (unidad = collect(values(UNIDAD))[u]["id"])
    end
    haskey(UNIDAD, unidad) || error(ta("Capítulo desconocido: {capitulo} (ids: {ids})"; capitulo = unidad, ids = join(sort(collect(keys(UNIDAD))), ", ")))
    forzar = "--forzar" in args; desfasados = "--desfasados" in args
    # --como-nuevo (para EVALUAR la herramienta en un libro con mapa): el capítulo, como si sus conceptos no estuvieran
    # en el mapa; las propuestas, aparte, para compararlas con los de verdad
    if "--como-nuevo" in args
        COMO_NUEVO[] = true
        CARPETA_PROPUESTAS[] = joinpath(@__DIR__, "propuestas", "_evaluacion")
    end
    limite = parse(Int, opcion("limite", "1000")); filtro = opcion("seccion")
    nombre_modelo = opcion("modelo", MODELO_POR_DEFECTO); perfil = opcion("perfil")
    u = UNIDAD[unidad]
    pagina = u["pagina"]; carpeta = dirname(pagina)
    reg = leer_registro(carpeta, pagina, unidad)
    hacer = [s for s in secciones_de(pagina)
             if (filtro === nothing || occursin(lowercase(filtro), lowercase(s["titulo"]))) &&
                (forzar || !haskey(reg["secciones"], clave_seccion(s)) ||
                 (desfasados && reg["secciones"][clave_seccion(s)]["huella"] != s["huella"]))]
    hacer = first(hacer, limite)
    pedir = opcion("pedir"); respuestas = opcion("respuestas")
    if pedir !== nothing                                     # (el cuaderno, para responder sin la API)
        propuestos = [c for x in values(reg["secciones"]) for c in get(x, "conceptos", Any[]) if !get(c, "quitado", false)]
        return escribir_cuaderno(pedir, unidad, pagina, hacer, propuestos)
    elseif respuestas !== nothing
        println(ta("«{titulo}»: {n} secciones por proponer · respuestas de {fichero} ({modelo})"; titulo = u["titulo"], n = length(hacer),
                   fichero = respuestas, modelo = nombre_modelo))
        registrar_cuaderno(respuestas, nombre_modelo, unidad, pagina, carpeta, hacer)
        todos = [c for x in values(leer_registro(carpeta, pagina, unidad)["secciones"]) for c in get(x, "conceptos", Any[])]
        return println("\n", ta("En el registro de «{titulo}»: {n} conceptos por revisar."; titulo = u["titulo"],
                                n = count(c -> !get(c, "revisado", false) && !get(c, "quitado", false), todos)))
    end
    println(ta("«{titulo}»: {n} secciones por proponer · {modelo}"; titulo = u["titulo"], n = length(hacer), modelo = nombre_modelo)); flush(stdout)
    isempty(hacer) && return
    paciente(m) = ModeloAPI(m.url, m.clave, m.modelo, m.modelo_embeddings, max(m.tiempo_limite, 900.0))
    modelo = paciente(ModeloAPI(; perfil, modelo = nombre_modelo))
    ESPERAS = (30, 120, 300); fallos = 0
    for (n, s) in enumerate(hacer)
        reg = leer_registro(carpeta, pagina, unidad)        # (se relee: se puede revisar en el panel mientras tanto)
        # los conceptos ya propuestos (y no quitados) en otras secciones de este capítulo valen como requisitos
        propuestos = [c for (a, x) in reg["secciones"] if a != clave_seccion(s) for c in get(x, "conceptos", Any[]) if !get(c, "quitado", false)]
        hecho = nothing
        for intento in 0:length(ESPERAS)
            try
                hecho = proponer_seccion(modelo, nombre_modelo, unidad, pagina, s, propuestos)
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
            (fallos += 1) >= 3 && (println("\n", ta("3 secciones seguidas sin respuesta: me paro (al relanzarlo sigue donde lo dejó).")); break)
            continue
        end
        fallos = 0
        reg = leer_registro(carpeta, pagina, unidad)
        reg["secciones"][clave_seccion(s)] = hecho
        guardar_registro(carpeta, reg)
        println("    ", ta("[{n} de {total}]"; n = n, total = length(hacer))); flush(stdout)
    end
    todos = [c for x in values(leer_registro(carpeta, pagina, unidad)["secciones"]) for c in get(x, "conceptos", Any[])]
    println("\n", ta("En el registro de «{titulo}»: {n} conceptos por revisar."; titulo = u["titulo"],
                     n = count(c -> !get(c, "revisado", false) && !get(c, "quitado", false), todos)))
end

main(ARGS)
