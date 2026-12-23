#=
nuevo_libro.jl — crea un LIBRO NUEVO (PLAN_PANEL.md, fase 6 bis, punto 3; en Julia desde PLAN_SISTEMA_JULIA.md, F2: hace
lo mismo que nuevo_libro.py)

    julia --project=Julia/Servidor herramientas/nuevo_libro/nuevo_libro.jl <carpeta> --titulo "…" --autor "…" [opciones]

Opciones: --subtitulo, --autor-url, --afiliacion, --anio, --idioma (el del códice: es, en…; con él salen su libro.toml, el
lang de sus páginas y los textos {{t:…}} del esqueleto, traducidos con los catálogos de md/idiomas/), --clave (nombre en clave: el del paquete de prácticas),
--web (dónde se publicará), --lenguaje (julia, o javascript: un códice cuyo código es SOLO JavaScript, que se ejecuta en el
navegador sin instalar nada: otro capítulo, otra librería y otro «Empieza aquí» de muestra, esqueleto_javascript/, y sin
paquete de prácticas), --librerias / --practicas / --proyectos (carpetas del código, dentro de Julia/ o de Javascript/), --git
(hace además «git init» y un primer commit), --ejemplo (un EJEMPLO PEQUEÑO, herramientas/nuevo_libro/ejemplo, encima del
esqueleto: dos capítulos, «Primer capítulo» y «Medias», una librería con dos funciones y tres conceptos con un requisito
entre capítulos y un itinerario; «Julia y JavaScript juntos», con su librería Espacio.jl; y el Muestrario, en un apéndice.
El tutorial completo es el códice de ejemplo del repositorio del sistema, «Cómo se hace un códice»).
Para MIGRAR un códice anterior: --carpeta-existente (la carpeta ya tiene contenido: se añade todo SIN sobrescribir nada),
--sin-ejemplos (sin capítulo, librería ni práctica de ejemplo; Temas/indice.json, con los capítulos que haya en Temas/) e
--ignorar "A,B" (carpetas que git no debe ver, p. ej. una copia de otro proyecto).

Qué hace:
  1. Copia el SISTEMA de este códice: los ficheros que sistema.toml dice que son sistema, y solo los que git ve (nunca
     lo que .gitignore deja fuera, como llm.toml).
  2. Pone el ESQUELETO (herramientas/nuevo_libro/esqueleto): libro.toml con los datos dados, una portada, un capítulo
     de ejemplo con un bloque ejecutable, una librería y una práctica de ejemplo, y los registros vacíos (mapa,
     itinerarios, cursos, referencias, créditos de las imágenes). En el esqueleto, «{{dato}}» se sustituye por su
     valor («{{sistema}}», por el nombre del sistema, de sistema.toml) y las carpetas __librerias__ y __practicas__ toman el nombre que diga libro.toml.
  3. Aplica la configuración (aplicar.jl del códice nuevo: título y datos en md/tema.js y la portada).
Después: el entorno de Julia (Pkg.instantiate) y el panel del códice nuevo; lo dice al terminar (y su LEEME.md).
=#
isdefined(Main, :Comun) || Base.include(Main, joinpath(@__DIR__, "..", "comun", "Comun.jl"))
isdefined(Main, :SistemaLibro) || Base.include(Main, joinpath(@__DIR__, "sistema_libro.jl"))
isdefined(Main, :Plantilla) || Base.include(Main, joinpath(@__DIR__, "plantilla.jl"))

module NuevoLibro

using Main.Comun
using Main.Comun.Idioma: t
import Main.Comun.Idioma
using Main.SistemaLibro
import Main.SistemaLibro: herramienta_del_libro
using Main.Plantilla
using Dates, Unicode

const ESQUELETO = joinpath(@__DIR__, "esqueleto")
# (--lenguaje javascript: en el sitio de lo que el esqueleto tiene de Julia)
const ESQUELETO_JAVASCRIPT = joinpath(@__DIR__, "esqueleto_javascript")
const DE_JULIA = ("Julia/empieza.", "Temas/Primer_Capitulo/", "__librerias__/", "__practicas__/")
const EJEMPLO = joinpath(@__DIR__, "ejemplo")        # (--ejemplo: encima del esqueleto)

toml_cadena(v) = replace(string(v), "\\" => "\\\\", "\"" => "\\\"")

# ── Los argumentos (como argparse: los mismos nombres, valores por defecto y códigos de salida) ──
const CON_VALOR = ["titulo", "autor", "subtitulo", "autor-url", "afiliacion", "anio", "idioma", "clave", "web", "lenguaje", "librerias",
                   "practicas", "proyectos", "ignorar"]
const BANDERAS = ["git", "ejemplo", "carpeta-existente", "sin-ejemplos"]
struct ErrorArgumentos <: Exception
    mensaje::String
end
function leer_argumentos(args)
    o = Dict{String, Any}("subtitulo" => "", "autor-url" => "", "afiliacion" => "", "anio" => string(year(today())), "idioma" => "es",
                          "clave" => "", "web" => "", "lenguaje" => "julia", "librerias" => "Julia/Librerias", "practicas" => "Julia/Practicas",
                          "proyectos" => "Julia/Proyectos", "ignorar" => "")
    foreach(b -> o[b] = false, BANDERAS)
    posicionales = String[]
    i = 1
    while i <= length(args)
        a = args[i]
        if startswith(a, "--")
            nombre, valor = occursin('=', a) ? split(a[3:end], '='; limit = 2) : (a[3:end], nothing)
            if nombre in BANDERAS && valor === nothing
                o[nombre] = true
            elseif nombre in CON_VALOR
                if valor === nothing
                    i < length(args) || throw(ErrorArgumentos(ta("--{opcion} necesita un valor"; opcion = nombre)))
                    i += 1; valor = args[i]
                end
                o[nombre] = String(valor)
            else
                throw(ErrorArgumentos(ta("opción desconocida: {opcion}"; opcion = a)))
            end
        else
            push!(posicionales, a)
        end
        i += 1
    end
    length(posicionales) == 1 || throw(ErrorArgumentos(ta("hace falta UNA carpeta")))
    for r in ("titulo", "autor")
        haskey(o, r) || throw(ErrorArgumentos(ta("falta --{opcion}"; opcion = r)))
    end
    o["carpeta"] = posicionales[1]
    return o
end

"Crea el códice (todo lo de la cabecera) y lo cuenta en `io`."
function crear(o; io = stdout, raiz = RAIZ_SISTEMA)
    destino = abspath(o["carpeta"])
    dentro = relpath(destino, raiz)
    (dentro == "." || !(startswith(dentro, "..") || isabspath(dentro))) &&
        throw(ErrorLibro(ta("La carpeta del códice nuevo no puede estar dentro de este códice.")))
    if ispath(destino) && !isempty(readdir(destino)) && !o["carpeta-existente"]
        throw(ErrorLibro(ta("{carpeta} no está vacía: el códice nuevo se crea en una carpeta vacía (o que no exista); para añadir el sistema a una carpeta con contenido (migrar un códice), --carpeta-existente.";
                            carpeta = destino)))
    end
    o["ejemplo"] && o["sin-ejemplos"] && throw(ErrorLibro(ta("--ejemplo y --sin-ejemplos no van juntos.")))
    lenguaje = lowercase(strip(string(get(o, "lenguaje", "julia"))))
    lenguaje in ("julia", "javascript") || throw(ErrorLibro(ta("--lenguaje: julia o javascript")))
    o["ejemplo"] && lenguaje != "julia" && throw(ErrorLibro(ta("--ejemplo es un códice de Julia: no va con --lenguaje {lenguaje}."; lenguaje = lenguaje)))
    # (en una carpeta existente, nada se sobrescribe: lo que ya esté se respeta y se avisa)
    respetados = String[]
    function libre(d)
        if o["carpeta-existente"] && ispath(d)
            push!(respetados, replace(relpath(d, destino), '\\' => '/'))
            return false
        end
        return true
    end
    # (sin ejemplos: lo que no se pone del esqueleto)
    es_ejemplo(rel) = o["sin-ejemplos"] && (startswith(rel, "Temas/Primer_Capitulo/") || rel == "Temas/indice.json" ||
                                            startswith(rel, "__librerias__/") || startswith(rel, "__practicas__/"))
    base = lenguaje == "javascript" ? "Javascript" : "Julia"
    for k in ("librerias", "practicas", "proyectos")
        v = replace(strip(o[k], '/'), '\\' => '/')
        v == "Julia/" * uppercasefirst(k) && (v = base * "/" * uppercasefirst(k))       # (la de siempre, la de su lenguaje)
        (occursin(Regex("^$base/[A-Za-z0-9_-]+\$"), v) && v != "Julia/Servidor") ||
            throw(ErrorLibro(ta("--{opcion}: una carpeta dentro de {base}/ (p. ej. {base}/Librerias), distinta de Julia/Servidor"; opcion = k, base = base)))
        o[k] = v
    end
    clave = !isempty(o["clave"]) ? o["clave"] :
            replace(join([uppercasefirst(p) for p in first(split(Unicode.normalize(o["titulo"]; stripmark = true)), 3)]),
                    r"[^A-Za-z0-9]" => "")      # (sin las tildes: «Álgebra…» → AlgebraParaCuriosos)
    isempty(clave) && (clave = "Libro")
    occursin(r"^[A-Za-z][A-Za-z0-9_-]*$", clave) || throw(ErrorLibro(ta("--clave: letras, cifras, _ y - (empezando por letra)")))
    idioma = String(strip(string(get(o, "idioma", "es"))))
    occursin(r"^[a-z]{2,3}$", idioma) || throw(ErrorLibro(ta("--idioma: el código del idioma (es, en, fr…)")))
    Idioma.cargar!(raiz; codigo = idioma)          # (para los textos {{t:…}} del esqueleto)
    web = o["web"]
    !isempty(web) && !occursin(r"^https?://\S+$", web) && throw(ErrorLibro(ta("--web: una dirección que empiece por http:// o https://")))
    origen_web = isempty(web) ? "" : match(r"^(https?://[^/]+)", web)[1]

    # Los datos que se escriben en el esqueleto ({{dato}})
    enlace = isempty(o["autor-url"]) ? o["autor"] : "<a href=\"$(o["autor-url"])\">$(o["autor"])</a>"
    practica = joinpath(o["practicas"], "Primer_Capitulo")
    datos = Dict{String, String}("titulo" => o["titulo"], "subtitulo" => o["subtitulo"], "autor" => o["autor"],
        "autor_url" => o["autor-url"], "autor_enlace" => enlace, "afiliacion" => o["afiliacion"], "anio" => o["anio"],
        "clave" => clave, "web" => web, "origenes" => isempty(origen_web) ? "" : "\"$origen_web\"",
        "librerias" => o["librerias"], "practicas" => o["practicas"], "proyectos" => o["proyectos"],
        "idioma" => idioma, "sistema" => nombre_sistema(raiz),
        "lenguaje" => lenguaje, "lenguaje_nombre" => lenguaje == "javascript" ? "JavaScript" : "Julia",
        "cargar" => idioma == "es" ? "cargar" : "load",
        "empieza" => lenguaje == "javascript" ? t("El código del libro se ejecuta en tu navegador, sin instalar nada") :
                                                t("Instala Julia y el paquete de prácticas"),
        "ruta_librerias" => replace(relpath(o["librerias"], practica), '\\' => '/'))
    en_toml = Dict(k => toml_cadena(v) for (k, v) in datos)
    en_toml["origenes"] = datos["origenes"]

    # 1. El sistema
    sistema = ficheros_sistema(raiz)
    for f in sistema
        d = joinpath(destino, f)
        libre(d) || continue
        copiar_con_fecha(joinpath(raiz, f), d)
    end
    # (y el registro de lo instalado: con él, actualizar_sistema sabrá qué cambia luego el autor y qué el sistema)
    escribir_registro(destino, sistema, raiz)
    println(io, ta("1. Sistema: {n} ficheros copiados (según sistema.toml)."; n = length(sistema)))

    # 2. El esqueleto (y, con --ejemplo, el códice de ejemplo encima), en el idioma del códice: sus VARIANTES, sus textos
    #    {{t:…}} y sus NOMBRES (plantilla.jl)
    codigos = codigos_idioma()
    pares = nombres(idioma)
    function poner(carpeta)
        n = 0
        for (dir, _, ficheros) in recorrer(carpeta), f in ficheros
            origen = joinpath(dir, f)
            rel = replace(relpath(origen, carpeta), '\\' => '/')
            es_ejemplo(rel) && continue
            carpeta == ESQUELETO && lenguaje == "javascript" && any(p -> startswith(rel, p), DE_JULIA) && continue
            v = variante(rel, codigos)
            if v !== nothing                                  # (una variante: solo la del idioma del códice, y con el nombre del original)
                v[2] == idioma || continue
                rel = v[1] * v[3]
            elseif fichero_de_plantilla(carpeta, rel, idioma) != joinpath(carpeta, rel)
                continue                                      # (el original, si hay variante en el idioma del códice)
            end
            rel = renombrar(replace(rel, "__librerias__" => o["librerias"], "__practicas__" => o["practicas"]), pares)
            rel == "gitignore" && (rel = ".gitignore")
            d = joinpath(destino, rel)
            libre(d) || continue
            texto = replace(read(origen, String), "\r\n" => "\n", "\r" => "\n")
            valores = rel == "libro.toml" ? en_toml : datos
            # ({{t:Texto}}: el texto, en el idioma del códice, con los datos como huecos, {librerias}; la comprobación de
            #  traducciones los busca en el esqueleto)
            #  (y los NOMBRES de la plantilla, antes de poner los datos del autor, que no se tocan)
            texto = renombrar(traducir_textos(texto, datos), pares)
            texto = replace(texto, r"\{\{(\w+)\}\}" => m -> get(valores, m[3:end-2], m))
            escribir_texto(d, texto)
            n += 1
        end
        return n
    end
    n = poner(ESQUELETO) + (lenguaje == "javascript" ? poner(ESQUELETO_JAVASCRIPT) : 0)
    for vacia in vcat(["descargas"], o["sin-ejemplos"] ? [o["librerias"], o["practicas"]] : String[])
        mkpath(joinpath(destino, vacia))
    end
    if o["sin-ejemplos"]
        # el índice, con los capítulos que ya haya en Temas/ (en orden alfabético: se ordenan luego en la página «Contenido»)
        temas = joinpath(destino, "Temas")
        caps = isdir(temas) ? sort([c for c in readdir(temas) if isfile(joinpath(temas, c, "index.html"))]) : String[]
        indice = objeto("descripcion" => t("El ÍNDICE del códice: partes y capítulos, en orden. La sección «Contenido» de la portada se genera desde aquí (herramientas/indice/indice.jl; en el panel, página «Contenido»)."),
                        "partes" => [objeto("titulo" => t("Capítulos"), "capitulos" => [objeto("carpeta" => c, "titulo" => replace(c, '_' => ' '),
                                                                                         "descripcion" => "", "numerado" => true) for c in caps])])
        escribir_texto(joinpath(temas, "indice.json"), json_texto(indice; sangria = 1) * "\n")
        isempty(caps) || herramienta_del_libro(destino, "herramientas", "indice", "indice.jl")
        println(io, "   ", ta("Sin ejemplos: el índice, con los {n} capítulos que hay en Temas/ (ordénalos en la página «Contenido»)."; n = length(caps)))
    end
    if !isempty(o["ignorar"])
        open(joinpath(destino, ".gitignore"), "a") do f
            write(f, "\n# Carpetas que no son del códice (copias de otros proyectos…)\n" *
                     join([strip(strip(x), '/') * "/\n" for x in split(o["ignorar"], ',') if !isempty(strip(x))]))
        end
    end
    isempty(respetados) || println(io, "   ", ta("Respetados (ya existían, no se han tocado): {n} ficheros: {lista}"; n = length(respetados),
                                                   lista = join(first(respetados, 6), ", ") * (length(respetados) > 6 ? " …" : "")))
    println(io, o["sin-ejemplos"] ? ta("2. Esqueleto: {n} ficheros (libro.toml, portada, registros vacíos; sin los ejemplos)."; n = n) :
            ta("2. Esqueleto: {n} ficheros (libro.toml, portada, un capítulo, una librería y una práctica de ejemplo, registros vacíos)."; n = n))
    if o["ejemplo"]
        n = poner(EJEMPLO)
        salida = IOBuffer()
        bien = herramienta_del_libro(destino, "herramientas", "indice", "indice.jl"; io = salida)   # (la portada, con los dos)
        println(io, "   ", ta("Libro de ejemplo: {n} ficheros más (un segundo capítulo que se apoya en el primero, otra función en la librería, su práctica, tres conceptos en el mapa, un itinerario, «Julia y JavaScript juntos» y un apéndice, «Muestrario», con todo lo que puede llevar un capítulo)."; n = n) *
                    (bien ? "" : "\n   " * ta("¡Ojo! {herramienta} ha fallado:"; herramienta = "indice.jl") * "\n" * String(take!(salida))))
    end

    # 3. La configuración aplicada (con las herramientas del códice nuevo)
    salida = IOBuffer()
    bien = herramienta_del_libro(destino, "herramientas", "configuracion", "aplicar.jl"; io = salida)
    println(io, bien ? ta("3. Configuración aplicada.") : "3. " * ta("¡Ojo! {herramienta} ha fallado:"; herramienta = "aplicar.jl") * "\n" * String(take!(salida)))

    if o["git"]
        run(pipeline(`git -C $destino init -q`; stdout = devnull, stderr = devnull))
        # (la rama, «main», como en GitHub, sea cual sea la de git en este ordenador; así, y no con «init -b», vale
        # también para un git anterior a 2.28)
        run(pipeline(`git -C $destino symbolic-ref HEAD refs/heads/main`; stdout = devnull, stderr = devnull))
        run(pipeline(`git -C $destino add -A`; stdout = devnull, stderr = devnull))   # (sin los avisos de fin de línea)
        # (quien no ha configurado git —nombre y correo— también puede: el commit lleva entonces el autor del códice)
        tiene(k) = success(pipeline(`git -C $destino config $k`; stdout = devnull, stderr = devnull))
        quien = tiene("user.name") && tiene("user.email") ? String[] :
                ["-c", "user.name=$(o["autor"])", "-c", "user.email=autor@libro.local"]
        run(pipeline(`git -C $destino $quien commit -q -m $("$(o["titulo"]): libro nuevo (sistema + esqueleto)")`;
                     stdout = devnull, stderr = devnull))
        println(io, ta("4. Repositorio de git creado, con un primer commit."))
    end

    println(io, "\n", ta("Libro nuevo en {carpeta}. Para empezar (desde esa carpeta):"; carpeta = destino))
    println(io, "   julia --project=. -e \"using Pkg; Pkg.instantiate()\"     ", ta("(el entorno de Julia, una vez)"))
    println(io, "   julia herramientas/panel/panel.jl                      ", ta("(el panel; luego, la página «Configuración»)"))
    println(io, ta("Más en su LEEME.md."))
    return destino
end

function main(args)
    o = try
        leer_argumentos(args)
    catch e
        e isa ErrorArgumentos || rethrow()
        println(stderr, "nuevo_libro.jl: error: ", e.mensaje)
        return 2
    end
    try
        crear(o)
    catch e
        e isa ErrorLibro || rethrow()
        println(stderr, e.mensaje)
        return 1
    end
    return 0
end

end # module NuevoLibro

abspath(PROGRAM_FILE) == (@__FILE__) && exit(NuevoLibro.main(ARGS))
