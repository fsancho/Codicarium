#=
resumenes.jl — los RESÚMENES DE NIVEL 2 de los conceptos del mapa («lo mínimo para usarlo»: uno o dos párrafos con la
definición, la notación que se usará después y, si el texto lo trae, un ejemplo), redactados por un LLM A PARTIR DEL TEXTO
de la sección en que se explica cada concepto, para los recuadros «Antes de seguir» del curso de un itinerario
(PLAN_ITINERARIOS.md, §2: niveles de resumen).

    julia --project=. herramientas/mapa/resumenes.jl                  # los que recuerda en resumen el catálogo (Mapa/itinerarios.json)
    julia --project=. herramientas/mapa/resumenes.jl id1 id2 …        # conceptos concretos
    julia --project=. herramientas/mapa/resumenes.jl --capitulo=csp,busqueda
        # POR BLOQUES (para no saturar el servidor): todos los conceptos de esos capítulos (ids de unidad del mapa) que
        # son requisito de algún otro, es decir, los que un itinerario cualquiera puede recordar en resumen
    opciones: --forzar (rehacer los que ya tienen)   --desfasados (rehacer solo aquellos cuya sección ha cambiado)
              --limite=N (como mucho N secciones: para probar)   --modelo=… (por defecto DeepSeek V4.1 Flash; respaldo: --modelo=gemma4:31b)   --perfil=…
              --salida=fichero.json (escribir ahí en vez de en Mapa/resumenes.json: para evaluar otros modelos)
              --pedir=fichero.md y --respuestas=fichero.md (sin API: un CUADERNO con las peticiones, que responde una
              persona o un modelo en conversación; ver «sin modelo por la API», más abajo)

Una petición POR SECCIÓN (los conceptos que se explican en la misma sección se resumen juntos, con el mismo texto de
fuente). Se guarda en Mapa/resumenes.json (+ .js) con la HUELLA de la sección: si cambia el texto del capítulo, el
resumen queda «desfasado» (lo avisa la página Itinerarios del panel, donde también se revisan y retocan).
=#
include(joinpath(@__DIR__, "..", "..", "Julia", "Servidor", "llm", "LLM.jl"))   # (la copia del sistema: PLAN_PANEL.md, 6 bis)
using JSON, Dates
@isdefined(reemplazar_fichero) || include(joinpath(@__DIR__, "..", "comun", "reemplazar.jl"))

const RAIZ = normpath(joinpath(@__DIR__, "..", ".."))
const RESUMENES = Ref(joinpath(RAIZ, "Mapa", "resumenes.json"))   # (--salida=… para escribir en otro sitio)
# Elegido en la evaluación del 21-11-2026 (herramientas/mapa/evaluacion_resumenes/EVALUACION.md): tan fiel como el mejor y
# más del doble de rápido que gemma4:31b, que queda de respaldo. Revisar la coma decimal.
include(joinpath(@__DIR__, "..", "..", "Julia", "Servidor", "src", "configuracion.jl"))
const MODELO_POR_DEFECTO = dato(configuracion_libro(normpath(joinpath(@__DIR__, "..", ".."))), "modelos", "generar", "mlx-community--DeepSeek-V4.1-Flash-1017-oQ4e-mtp")   # (libro.toml)
const LONGITUD = (50, 150)                  # palabras por resumen
const MAX_FUENTE = 9000                     # caracteres del texto de la sección que se le pasan

# El libro, para presentárselo al modelo («de un libro de texto universitario («Título»)…»; libro.toml)
const DEL_LIBRO = let t = dato(configuracion_libro(RAIZ), "libro", "titulo", ""); isempty(t) ? "" : " («$t»)" end
const INSTRUCCIONES = replace(raw"""
Eres el editor de un libro de texto universitario{libro}, escrito en español. Cuando un curso
necesita un concepto como REQUISITO pero no estudia su sección entera, lo recuerda con un RESUMEN breve: lo mínimo para
poder usarlo en lo que viene después.

Te doy el TEXTO de una sección del libro y uno o varios conceptos que se explican en ella. Para cada concepto escribe
un resumen de entre 50 y 150 palabras que diga qué es (su definición o idea esencial), la notación que se usa para él y,
si el texto lo trae, un ejemplo muy breve.

Reglas obligatorias:
- Usa SOLO lo que dice el texto de la sección. No añadas nada que no esté en él: ni datos, ni propiedades, ni ejemplos,
  ni historia, ni opiniones.
- Respeta la notación del texto. Escribe las fórmulas en LaTeX entre signos de dólar, como el propio libro ($f(s) = g(s) + h(s)$).
- Cada resumen debe entenderse por sí solo: sin «como hemos visto», «en esta sección», «arriba» ni referencias a figuras,
  bloques de código o ejercicios.
- Estilo: claro, sobrio y directo, en impersonal o en primera persona del plural; sin listas, sin títulos, sin valoraciones
  («fundamental», «potente»…). Como mucho una *cursiva*. No empieces repitiendo el nombre del concepto con «es un…» si
  puedes decirlo mejor.
- Varía el arranque: estos resúmenes se leen seguidos, así que NO empieces con fórmulas de relleno como «Se define»,
  «Se trata de», «Se refiere a», «Se entiende por» o «Consiste en». Entra directamente en la idea: con la propia
  definición formal, con lo que hace o permite, con el problema que resuelve o con su notación.
- Escribe «satisfactible» (no «satisfacible»).
""", "{libro}" => DEL_LIBRO)

n_palabras(t) = length(split(strip(String(t))))

# Los n resúmenes de una respuesta «=== RESUMEN i ===\n texto ...» (en orden), o nothing si falta alguno o está vacío.
function leer_marcadores(texto, n)
    partes = Dict{Int, String}()
    marcas = collect(eachmatch(r"(?m)^[ \t*#]*=+\s*RESUMEN\s+(\d+)\s*=+[ \t*]*$", texto))
    for (j, m) in enumerate(marcas)
        fin = j < length(marcas) ? marcas[j + 1].offset - 1 : lastindex(texto)
        t = strip(texto[m.offset + ncodeunits(m.match):fin])
        t = strip(replace(t, r"\s*\n\s*" => " "))           # (un solo párrafo)
        isempty(t) || (partes[parse(Int, m.captures[1])] = String(t))
    end
    all(i -> haskey(partes, i), 1:n) || return nothing
    return [partes[i] for i in 1:n]
end

# ---------------------------------------------------------------- datos del mapa y texto de las secciones
const DATOS = JSON.parsefile(joinpath(RAIZ, "Mapa", "conceptos.json"))
const SECCIONES = JSON.parsefile(joinpath(RAIZ, "Mapa", "secciones.json"))
const POR_ID = Dict(c["id"] => c for c in DATOS["conceptos"])
const UNIDAD = Dict(u["id"] => u for u in DATOS["unidades"])

# (pagina, k) de la sección en que se explica un concepto, o nothing
function seccion_de(c)
    d = get(c, "definido_en", nothing)
    (d === nothing || !haskey(UNIDAD, get(d, "unidad", ""))) && return nothing
    pagina = UNIDAD[d["unidad"]]["pagina"]
    lista = get(SECCIONES, pagina, nothing)
    lista === nothing && return nothing
    k = findfirst(s -> s["ancla"] !== nothing && s["ancla"] == get(d, "ancla", nothing), lista)
    k === nothing && (k = findfirst(s -> s["titulo"] == get(d, "seccion", ""), lista))
    return k === nothing ? nothing : (pagina, k)
end

# El texto de la sección con sus subsecciones (los bloques de código largos, recortados) y su huella
function texto_seccion(pagina, k)
    lista = SECCIONES[pagina]
    n0 = lista[k]["nivel"]
    partes = [lista[k]["cuerpo"]]
    huellas = [lista[k]["huella"]]
    j = k + 1
    while j <= length(lista) && lista[j]["nivel"] > n0
        push!(partes, "#"^lista[j]["nivel"] * " " * lista[j]["titulo"] * "\n\n" * lista[j]["cuerpo"])
        push!(huellas, lista[j]["huella"])
        j += 1
    end
    texto = join(partes, "\n\n")
    # los bloques de código, a lo sumo 8 líneas (el resumen no necesita el código entero)
    texto = replace(texto, r"(?ms)^(\s*(?:~{3,}|`{3,})[^\n]*\n)(.*?)(^\s*(?:~{3,}|`{3,})\s*$)" => s -> begin
        m = match(r"(?ms)^(\s*(?:~{3,}|`{3,})[^\n]*\n)(.*?)(^\s*(?:~{3,}|`{3,})\s*$)", s)
        lineas = split(m.captures[2], '\n')
        length(lineas) <= 9 ? s : m.captures[1] * join(lineas[1:8], '\n') * "\n   …\n" * m.captures[3]
    end)
    length(texto) > MAX_FUENTE && (texto = first(texto, MAX_FUENTE) * "\n…")
    return texto, join(huellas, "")
end

function leer_resumenes()
    isfile(RESUMENES[]) || return Dict{String, Any}()
    r = JSON.parsefile(RESUMENES[])
    return r isa AbstractDict ? Dict{String, Any}(r) : Dict{String, Any}()
end
function escribir_seguro(ruta, escribir)
    tmp = ruta * ".tmp"
    open(escribir, tmp, "w")
    # En Windows, si otro programa tiene el fichero abierto (Nextcloud mientras lo sincroniza, un editor...), no se
    # puede reemplazar: se reintenta con esperas crecientes, unos 4 minutos en total, antes de rendirse
    reemplazar_fichero(tmp, ruta; espera_max = 240, io = stdout)
end
function guardar_resumenes(r)
    escribir_seguro(RESUMENES[], f -> JSON.print(f, r, 1))
    escribir_seguro(replace(RESUMENES[], ".json" => ".js"), f -> begin
        println(f, "// Generado por herramientas/mapa/resumenes.jl (copia de resumenes.json): resúmenes de nivel 2 de los conceptos")
        println(f, "window.MAPA_RESUMENES = ", JSON.json(r), ";")
    end)
end

# Los resúmenes de una sección, para el registro (con la huella de su texto: si cambia, quedan desfasados)
function resumenes_de(ids, valor, huella, nombre_modelo)
    nuevos = Dict{String, Any}()
    for (i, id) in enumerate(ids)
        t = valor[i]
        np = n_palabras(t)
        (LONGITUD[1] ≤ np ≤ LONGITUD[2]) || println("  ⚠ $(id): $np palabras")
        nuevos[id] = Dict{String, Any}("texto" => t, "modelo" => nombre_modelo, "fecha" => Dates.format(now(), "yyyy-mm-dd HH:MM"),
                                       "huella" => huella, "revisado" => false)
    end
    return nuevos
end

# ---------------------------------------------------------------- sin modelo por la API: un CUADERNO
# Las mismas peticiones, para quien no está detrás de una API: una persona, o un modelo en conversación (en los libros
# del autor del sistema, Claude en su sesión). --pedir=<fichero> escribe el cuaderno (las instrucciones, una vez; luego
# cada sección por resumir, con su marca, su huella, sus conceptos, su texto y un hueco «RESPUESTA:»); quien responde
# escribe debajo de cada sección sus resúmenes, cada uno tras su línea «=== RESUMEN n ===»; --respuestas=<fichero> los
# lee, los valida (que estén todos; la longitud, con un aviso) y los guarda con --modelo=<quién responde>. Las secciones
# se eligen igual en las dos llamadas: hay que repetir los mismos ids o --capitulo=. Si el texto de una sección ha
# cambiado entre una y otra (su huella), no se guarda: hay que pedirla de nuevo.
const MARCA = "##### SECCIÓN "
clave_cuaderno((pagina, k)) = pagina * " :: " * something(SECCIONES[pagina][k]["ancla"], SECCIONES[pagina][k]["titulo"])

function escribir_cuaderno(fichero, orden, grupos, argumentos)
    io = IOBuffer()
    println(io, "# Cuaderno de resúmenes de nivel 2\n")
    println(io, "Escribe DEBAJO de cada «RESPUESTA:» los resúmenes de esa sección, cada uno precedido de su línea ",
            "«=== RESUMEN n ===» (n, el número del concepto en su lista). Después:\n",
            "    resumenes.jl $(join(argumentos, ' ')) --respuestas=<este fichero> --modelo=<quién responde>\n")
    println(io, INSTRUCCIONES)
    for s in orden
        texto, huella = texto_seccion(s...)
        titulo = SECCIONES[s[1]][s[2]]["titulo"]
        println(io, "\n\n", MARCA, clave_cuaderno(s), " — «", titulo, "»\n")
        println(io, "HUELLA: ", huella, "\n\nCONCEPTOS:")
        for (i, id) in enumerate(grupos[s])
            println(io, "  $i. $(POR_ID[id]["nombre"]) ($id): $(get(POR_ID[id], "descripcion", ""))")
        end
        println(io, "\nTEXTO DE LA SECCIÓN «$titulo»:\n<<<\n", texto, "\n>>>\n\nRESPUESTA:\n")
    end
    write(fichero, String(take!(io)))
    println("Cuaderno con $(length(orden)) secciones ($(sum(length(grupos[s]) for s in orden; init = 0)) conceptos): $fichero")
end

"Las respuestas de un cuaderno: clave de la sección → (huella, lo escrito tras su «RESPUESTA:»)."
function leer_cuaderno(fichero)
    texto = replace(read(fichero, String), "\r" => "")
    respuestas = Dict{String, Tuple{String, String}}()
    for trozo in split(texto, MARCA)[2:end]
        clave = strip(first(split(first(split(trozo, '\n')), " — ")))
        h = match(r"(?m)^HUELLA: *(\S*)", trozo)
        k = findlast("\nRESPUESTA:", trozo)
        respuestas[clave] = (h === nothing ? "" : String(h.captures[1]), k === nothing ? "" : String(strip(trozo[last(k)+1:end])))
    end
    return respuestas
end

function registrar_cuaderno(fichero, orden, grupos, nombre_modelo)
    respuestas = leer_cuaderno(fichero)
    hechas = 0
    for s in orden
        titulo = SECCIONES[s[1]][s[2]]["titulo"]
        huella_pedida, texto = get(respuestas, clave_cuaderno(s), ("", ""))
        isempty(texto) && (println("  · «$titulo»: sin respuesta en el cuaderno"); continue)
        _, huella = texto_seccion(s...)
        huella_pedida == huella || (println("  ✗ «$titulo»: su texto ha cambiado desde que se pidió (pídela de nuevo)"); continue)
        ids = grupos[s]
        valor = leer_marcadores(texto, length(ids))
        valor === nothing && (println("  ✗ «$titulo»: faltan resúmenes o marcadores ($(length(ids)) esperados)"); continue)
        r = leer_resumenes()
        merge!(r, resumenes_de(ids, valor, huella, nombre_modelo))
        guardar_resumenes(r)
        hechas += 1
        println("  ✓ «$titulo» ($(length(ids)) concepto(s))")
    end
    println("\nGuardadas: $hechas de $(length(orden)) secciones · resúmenes en total: $(length(leer_resumenes()))")
end

# ---------------------------------------------------------------- generar los de una sección
function generar_seccion(modelo, nombre_modelo, (pagina, k), ids)
    texto, huella = texto_seccion(pagina, k)
    titulo = SECCIONES[pagina][k]["titulo"]
    conceptos = [Dict("numero" => i, "nombre" => POR_ID[id]["nombre"], "descripcion" => get(POR_ID[id], "descripcion", ""))
                 for (i, id) in enumerate(ids)]
    # La respuesta NO se pide en JSON: dentro de una cadena JSON, el LaTeX de las fórmulas se rompe si el modelo no
    # duplica las barras (\land es un escape no válido y, peor, \neg o \forall son escapes VÁLIDOS: salto de línea +
    # «eg», salto de página + «orall»). Cada resumen va tras una línea «=== RESUMEN n ===»: texto tal cual.
    formato = "Responde SOLO con los resúmenes, cada uno precedido de una línea con su marcador y sin nada más:\n" *
              join(["=== RESUMEN $i ===\n(resumen de «$(POR_ID[id]["nombre"])», un solo párrafo)" for (i, id) in enumerate(ids)], "\n")
    instruccion = INSTRUCCIONES * "\nCONCEPTOS (JSON):\n" * JSON.json(conceptos, 1) *
                  "\n\nTEXTO DE LA SECCIÓN «$titulo»:\n<<<\n" * texto * "\n>>>"
    t0 = time()
    mensajes = [sistema(formato), usuario(instruccion)]
    valor, intentos = nothing, 0
    for intento in 1:3
        intentos = intento
        r = responder(modelo, mensajes; temperatura = 0.0)
        valor = leer_marcadores(r.texto, length(ids))
        valor === nothing || break
        push!(mensajes, asistente(r.texto))
        push!(mensajes, usuario("Falta algún resumen o algún marcador. Repite la respuesta completa: $(length(ids)) " *
                                "resumen(es), cada uno tras su línea «=== RESUMEN n ===»."))
    end
    segundos = round(time() - t0; digits = 1)
    valor === nothing && (println("  ✗ «$titulo»: respuesta sin los $(length(ids)) resúmenes tras $intentos intentos"); return Dict{String, Any}())
    nuevos = resumenes_de(ids, valor, huella, nombre_modelo)
    println("  ✓ «$titulo» ($(length(ids)) concepto(s)): $(segundos) s, $intentos intento(s)")
    flush(stdout)
    return nuevos
end

function main(args)
    forzar = "--forzar" in args
    desfasados = "--desfasados" in args
    limite = typemax(Int); perfil = nothing; nombre_modelo = MODELO_POR_DEFECTO
    pedir = nothing; respuestas = nothing
    capitulos = String[]
    for a in args
        startswith(a, "--capitulo=") && append!(capitulos, split(a[12:end], ','; keepempty = false))
        startswith(a, "--limite=") && (limite = parse(Int, a[10:end]))
        startswith(a, "--perfil=") && (perfil = a[10:end])
        startswith(a, "--modelo=") && (nombre_modelo = a[10:end])
        startswith(a, "--salida=") && (RESUMENES[] = abspath(a[10:end]))      # (p. ej. para comparar modelos)
        startswith(a, "--pedir=") && (pedir = a[9:end])
        startswith(a, "--respuestas=") && (respuestas = a[14:end])
    end
    ids = filter(a -> !startswith(a, "--"), args)
    if !isempty(capitulos)
        malos = filter(u -> !haskey(UNIDAD, u), capitulos)
        isempty(malos) || error("capítulos desconocidos: $(join(malos, ", ")) (ids de unidad: $(join(sort(collect(keys(UNIDAD))), ", ")))")
        requisitos = Set(r["id"] for c in DATOS["conceptos"] for r in get(c, "requisitos", []))
        de_capitulos = [c["id"] for c in DATOS["conceptos"] if c["unidad"] in capitulos && c["id"] in requisitos]
        println("Conceptos de $(join(capitulos, ", ")) que son requisito de otro: ", length(de_capitulos))
        append!(ids, de_capitulos)
    end
    if isempty(ids)
        ids = JSON.parse(read(`node $(joinpath(@__DIR__, "plan_curso.mjs")) --resumidos-catalogo`, String))
        println("Conceptos que el catálogo recuerda en resumen: ", length(ids))
    end
    hechos = leer_resumenes()
    # (con --desfasados, también los resúmenes ya guardados de conceptos que el catálogo no recuerda hoy: si su sección
    # ha cambiado, se rehacen igual)
    desfasados && !forzar && append!(ids, setdiff(keys(hechos), ids))
    filter!(id -> haskey(POR_ID, id), ids)
    # Agrupar por sección y quedarse con lo que hay que hacer
    grupos = Dict{Tuple{String, Int}, Vector{String}}()
    sin_seccion = String[]
    for id in ids
        s = seccion_de(POR_ID[id])
        s === nothing && (push!(sin_seccion, id); continue)
        _, huella = texto_seccion(s...)
        ya = get(hechos, id, nothing)
        hacer = ya === nothing || forzar || (desfasados && get(ya, "huella", "") != huella)
        hacer && push!(get!(grupos, s, String[]), id)
    end
    isempty(sin_seccion) || println("Sin sección en el mapa (se quedan con su descripción): ", join(sin_seccion, ", "))
    orden = sort(collect(keys(grupos)); by = s -> (get(Dict(u["pagina"] => u["orden"] for u in DATOS["unidades"]), s[1], 999), s[2]))
    pendientes = length(orden)
    orden = first(orden, min(limite, length(orden)))
    println("Secciones por resumir: ", length(orden), " (", sum(length(grupos[s]) for s in orden; init = 0), " conceptos) con ", nombre_modelo,
            pendientes > length(orden) ? " · pendientes en total: $pendientes secciones, $(sum(length, values(grupos))) conceptos" : "")
    isempty(orden) && return
    # Sin API: el cuaderno (las mismas secciones, con los mismos argumentos salvo --pedir, --respuestas y --modelo)
    argumentos = filter(a -> !any(p -> startswith(a, p), ("--pedir=", "--respuestas=", "--modelo=")), args)
    pedir === nothing || return escribir_cuaderno(pedir, orden, grupos, argumentos)
    respuestas === nothing || return registrar_cuaderno(respuestas, orden, grupos, nombre_modelo)
    modelo = ModeloAPI(; perfil, modelo = nombre_modelo)
    # A PRUEBA DE CORTES: cada sección se guarda en cuanto termina (y una nueva ejecución salta lo ya hecho, así que
    # basta con volver a lanzarla); si falla la conexión, se reintenta con esperas crecientes; y si fallan
    # MAX_FALLOS secciones seguidas (el servidor se ha caído), se para limpiamente en lugar de seguir fallando.
    ESPERAS = (30, 120, 300)                   # segundos antes de cada reintento
    MAX_FALLOS = 4
    fallos_seguidos = 0; hechas = 0; fallidas = 0
    for (n, s) in enumerate(orden)
        titulo = SECCIONES[s[1]][s[2]]["titulo"]
        nuevos = Dict{String, Any}()
        for intento in 0:length(ESPERAS)
            try
                nuevos = generar_seccion(modelo, nombre_modelo, s, grupos[s])
                break
            catch err
                msg = sprint(showerror, err)
                if intento < length(ESPERAS)
                    println("  … «$titulo»: $(first(msg, 160)) → reintento en $(ESPERAS[intento + 1]) s"); flush(stdout)
                    sleep(ESPERAS[intento + 1])
                else
                    println("  ✗ «$titulo»: $(first(msg, 200))"); flush(stdout)
                end
            end
        end
        if isempty(nuevos)
            fallidas += 1; fallos_seguidos += 1
            if fallos_seguidos >= MAX_FALLOS
                println("
$MAX_FALLOS secciones seguidas sin respuesta: me paro. Vuelve a lanzarlo más tarde y seguirá donde lo dejó.")
                break
            end
            continue
        end
        fallos_seguidos = 0; hechas += 1
        r = leer_resumenes()                       # (se relee: así se puede revisar en el panel mientras tanto)
        merge!(r, nuevos)
        guardar_resumenes(r)
        println("    [$n de $(length(orden))]"); flush(stdout)
    end
    println("
Hechas: $hechas secciones · fallidas: $fallidas · resúmenes guardados en total: $(length(leer_resumenes()))")
end

main(ARGS)
