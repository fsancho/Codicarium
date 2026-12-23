#=
indice.jl — EL ÍNDICE DEL LIBRO: partes y capítulos, en orden (Temas/indice.json → la sección «Contenido» de la portada).
(En Julia desde PLAN_SISTEMA_JULIA.md, F1: hace lo mismo que indice.py.)

El orden de las partes y de los capítulos, y en qué parte está cada uno, es un DATO: Temas/indice.json. La sección
«Contenido» de la portada (index.html, entre <!-- indice:inicio --> y <!-- indice:fin -->) se GENERA desde él, con los
números de los capítulos ya puestos (correlativos en todo el libro; un capítulo con "numerado": false, como una
presentación, no lleva número). De la portada leen el orden el mapa (actualizar_mapa.py), los cursos y libro.json.

    julia --project=Julia/Servidor herramientas/indice/indice.jl                  escribe «Contenido» desde indice.json
    julia --project=Julia/Servidor herramientas/indice/indice.jl --comprobar      solo dice qué no cuadra (código 1 si algo)
    julia --project=Julia/Servidor herramientas/indice/indice.jl --desde-portada  crea indice.json desde la portada (una vez)
    julia --project=Julia/Servidor herramientas/indice/indice.jl leer             JSON para el panel: índice y carpetas
    julia --project=Julia/Servidor herramientas/indice/indice.jl guardar '<JSON>' guarda el índice (validado) y la portada

Formato de indice.json:
    {"partes": [{"titulo": "Parte I · …", "banda": false,
                 "capitulos": [{"carpeta": "Logica_Proposicional", "titulo": "Lógica Proposicional",
                                "descripcion": "…", "numerado": true}, …]}, …]}
«banda»: true = la parte se muestra como franja a todo el ancho, encima de las demás (p. ej. una introducción) o, si es
la última, debajo (p. ej. un epílogo y los apéndices); solo pueden serlo la primera y la última. Un capítulo con
"letra" (p. ej. "A") es un apéndice: lleva esa letra en lugar de un número y no cuenta en la numeración. Un capítulo es una carpeta de Temas/ con su index.html. Desde el panel: `Indice.leer(raiz)`,
`Indice.guardar(raiz, indice)`, `Indice.escribir_portada(raiz)`.
=#
isdefined(Main, :Comun) || Base.include(Main, joinpath(@__DIR__, "..", "comun", "Comun.jl"))

module Indice

using Main.Comun
using JSON

const INICIO, FIN = "<!-- indice:inicio -->", "<!-- indice:fin -->"
const TARJETA = r"<a class=\"tarjeta\" href=\"\./Temas/([^\"/]+)/?(?:index\.html)?\"><span class=\"num\">([^<]*)</span><span class=\"tit\">([^<]*)</span><span class=\"desc\">([^<]*)</span></a>"

"Un error para la página o la consola (sin traza)."
struct ErrorIndice <: Exception
    mensaje::String
end
Base.showerror(io::IO, e::ErrorIndice) = print(io, e.mensaje)

indice_json(raiz) = joinpath(raiz, "Temas", "indice.json")
portada(raiz) = joinpath(raiz, "index.html")

# ── Leer y escribir ──
leer_indice(raiz) = leer_json(indice_json(raiz))

"Las carpetas de Temas/ que son capítulos (tienen index.html), con el título de su página (su «# …»)."
function carpetas_temas(raiz)
    res = Objeto()
    for c in sort(readdir(joinpath(raiz, "Temas")))
        pagina = joinpath(raiz, "Temas", c, "index.html")
        (startswith(c, "_") || startswith(c, ".") || !isfile(pagina)) && continue
        titulo = ""
        lineas = split(replace(read(pagina, String), "\r\n" => "\n", "\r" => "\n"), '\n')
        for linea in lineas[2:min(40, length(lineas))]
            m = match(r"^#\s+(.+?)\s*$", linea)
            m === nothing || (titulo = String(m[1]); break)
        end
        res[c] = titulo
    end
    return res
end

"El índice limpio y validado (o un ErrorIndice que dice qué falla)."
function validar(indice)
    (indice isa AbstractDict && get(indice, "partes", nothing) isa AbstractVector && !isempty(indice["partes"])) ||
        throw(ErrorIndice(ta("el índice necesita al menos una parte")))
    vistas, partes = Set{String}(), Any[]
    for (i, p) in enumerate(indice["partes"])
        titulo = String(strip(texto_python(get(p, "titulo", ""))))
        (isempty(titulo) || occursin('<', titulo) || occursin('\n', titulo)) && throw(ErrorIndice(ta("la parte {i} necesita un título (sin HTML)"; i = i)))
        banda = get(p, "banda", false) === true
        banda && 1 < i < length(indice["partes"]) && throw(ErrorIndice(ta("«{parte}»: solo la PRIMERA y la ÚLTIMA parte pueden ser una franja"; parte = titulo)))
        caps = Any[]
        for c in get(p, "capitulos", [])
            carpeta = String(strip(texto_python(get(c, "carpeta", ""))))
            occursin(r"^[A-Za-z0-9_-]+$", carpeta) || throw(ErrorIndice(ta("«{parte}»: carpeta no válida: «{carpeta}»"; parte = titulo, carpeta = carpeta)))
            carpeta in vistas && throw(ErrorIndice(ta("el capítulo {carpeta} está dos veces"; carpeta = carpeta)))
            push!(vistas, carpeta)
            tit, desc = String(strip(texto_python(get(c, "titulo", "")))), String(strip(texto_python(get(c, "descripcion", ""))))
            isempty(tit) && throw(ErrorIndice(ta("{carpeta}: falta el título de la tarjeta"; carpeta = carpeta)))
            for x in (tit, desc)
                (occursin('\n', x) || occursin(r"</?(a|span|div)\b", x)) &&
                    throw(ErrorIndice(ta("{carpeta}: el título y la descripción van sin saltos de línea ni etiquetas a/span/div"; carpeta = carpeta)))
            end
            cap = objeto("carpeta" => carpeta, "titulo" => tit, "descripcion" => desc,
                         "numerado" => get(c, "numerado", true) !== false)
            letra = String(strip(texto_python(something(get(c, "letra", ""), ""))))
            if !isempty(letra)
                occursin(r"^[A-Z]{1,2}$", letra) || throw(ErrorIndice(ta("{carpeta}: la letra de un apéndice es una o dos mayúsculas («{letra}»)"; carpeta = carpeta, letra = letra)))
                cap["letra"] = letra
            end
            push!(caps, cap)
        end
        push!(partes, banda ? objeto("titulo" => titulo, "banda" => true, "capitulos" => caps) :
                              objeto("titulo" => titulo, "capitulos" => caps))
    end
    limpio = Objeto()
    for (k, v) in indice
        k == "partes" || (limpio[k] = v)
    end
    limpio["partes"] = partes
    return limpio
end

escribir_indice(raiz, indice) = escribir_texto(indice_json(raiz), json_texto(indice; sangria = 1) * "\n")

# ── La sección «Contenido» de la portada ──
"El HTML de las tarjetas (con los números correlativos), como lo maqueta md/index.css."
function html_contenido(indice, nl = "\n")
    n = 0
    function tarjeta(c)
        num = ""
        if verdadero(get(c, "letra", nothing))
            num = c["letra"]                            # un apéndice: su letra, sin contar
        elseif verdadero(get(c, "numerado", true))
            n += 1
            num = string(n)
        end
        return "<a class=\"tarjeta\" href=\"./Temas/$(c["carpeta"])/\"><span class=\"num\">$num</span>" *
               "<span class=\"tit\">$(c["titulo"])</span><span class=\"desc\">$(c["descripcion"])</span></a>"
    end
    lineas = String[]
    partes = collect(indice["partes"])
    if !isempty(partes) && verdadero(get(partes[1], "banda", false))
        p = partes[1]
        append!(lineas, ["<div class=\"intro-banda\">", "<div class=\"bloque-tit\">$(p["titulo"])</div>", "<div class=\"intro-tarjetas\">"])
        append!(lineas, [tarjeta(c) for c in p["capitulos"]]); append!(lineas, ["</div>", "</div>"])
        partes = partes[2:end]
    end
    final = nothing                                     # una franja al final (p. ej. el epílogo y los apéndices)
    if !isempty(partes) && verdadero(get(partes[end], "banda", false))   # (también si es la única que queda tras la primera)
        final = partes[end]
        partes = partes[1:end-1]
    end
    if !isempty(partes)                                 # (si todas son franjas, no hay columnas)
        push!(lineas, "<div class=\"temario\">")
        for p in partes
            push!(lineas, "<div class=\"bloque\"><div class=\"bloque-tit\">$(p["titulo"])</div>")
            append!(lineas, [tarjeta(c) for c in p["capitulos"]]); push!(lineas, "</div>")
        end
        push!(lineas, "</div>")
    end
    if final !== nothing
        append!(lineas, ["<div class=\"intro-banda final-banda\">", "<div class=\"bloque-tit\">$(final["titulo"])</div>", "<div class=\"intro-tarjetas\">"])
        append!(lineas, [tarjeta(c) for c in final["capitulos"]]); append!(lineas, ["</div>", "</div>"])
    end
    return join(lineas, nl)
end

"(texto actual, texto nuevo) de la portada; error si no encuentra dónde va el índice."
function portada_nueva(raiz, indice)
    texto = read(portada(raiz), String)
    nl = occursin("\r\n", texto) ? "\r\n" : "\n"
    bloque = INICIO * nl * html_contenido(indice, nl) * nl * FIN
    a, b = findfirst(INICIO, texto), findfirst(FIN, texto)
    if a !== nothing && b !== nothing
        return texto, texto[1:prevind(texto, first(a))] * bloque * texto[nextind(texto, last(b)):end]
    end
    # (la primera vez: lo que hay entre «## Contenido» y la sección siguiente)
    m = match(r"(?s)(## (?:Contenido|Temario|Contents)[ \t]*\r?\n\r?\n)(.*?)(\r?\n\r?\n## )", texto)
    m === nothing && throw(ErrorIndice(ta("index.html: no encuentro la sección «## Contenido» (ni las marcas del índice)")))
    ini = m.offsets[2]
    return texto, texto[1:prevind(texto, ini)] * bloque * texto[ini+ncodeunits(m[2]):end]
end

"""
Lo que no cuadra: (problemas, carpetas sin capítulo en el índice, aviso de la portada). El aviso de que la portada no
coincide con el índice va también en los problemas (el último); aparte, para reconocerlo sin mirar su texto (que va en
el idioma del autor): `nothing` si coincide.
"""
function comprobar(raiz, indice)
    problemas = String[]
    carpetas = carpetas_temas(raiz)
    en_indice = [c["carpeta"] for p in indice["partes"] for c in p["capitulos"]]
    for c in en_indice
        haskey(carpetas, c) || push!(problemas, ta("el índice tiene {carpeta}, pero no existe Temas/{carpeta}/index.html"; carpeta = c))
    end
    sueltas = [c for c in keys(carpetas) if !(c in en_indice)]
    actual, nueva = portada_nueva(raiz, indice)
    aviso_portada = actual == nueva ? nothing : ta("la sección «Contenido» de la portada no coincide con Temas/indice.json")
    aviso_portada === nothing || push!(problemas, aviso_portada)
    return problemas, sueltas, aviso_portada
end

"El índice que describe la portada actual (para crear indice.json la primera vez)."
function desde_portada(raiz)
    texto = replace(read(portada(raiz), String), "\r\n" => "\n", "\r" => "\n")
    m = match(r"(?s)## (?:Contenido|Temario|Contents)[ \t]*\n(.*?)\n## ", texto)
    m === nothing && throw(ErrorIndice(ta("index.html: no encuentro la sección «## Contenido»")))
    partes = Any[]
    for trozo in split(m[1], "<div class=\"bloque-tit\">")[2:end]
        titulo = String(strip(split(trozo, "</div>"; limit = 2)[1]))
        caps = [objeto("carpeta" => t[1], "titulo" => t[3], "descripcion" => t[4], "numerado" => strip(t[2]) != "")
                for t in eachmatch(TARJETA, trozo)]
        banda = isempty(partes) && startswith(lstrip(m[1]), "<div class=\"intro-banda\">")   # (la franja va primero)
        push!(partes, banda ? objeto("titulo" => titulo, "banda" => true, "capitulos" => caps) :
                              objeto("titulo" => titulo, "capitulos" => caps))
    end
    return objeto("descripcion" => "El ÍNDICE del libro: partes y capítulos, en orden. La sección «Contenido» de la portada se genera " *
                                   "desde aquí (herramientas/indice/indice.jl; en el panel, página «Contenido»).", "partes" => partes)
end

# ── Para el panel ──
"""
El índice, las carpetas de Temas/, las que no están en el índice y los problemas (página «Contenido»); en «portada», el
problema que dice que la portada no coincide con el índice (o `nothing`), para reconocerlo sin mirar su texto.
"""
function leer(raiz = RAIZ_SISTEMA)
    indice = leer_indice(raiz)
    problemas, sueltas, aviso_portada = comprobar(raiz, indice)
    return objeto("indice" => indice, "carpetas" => carpetas_temas(raiz), "sueltas" => sueltas, "problemas" => problemas,
                  "portada" => aviso_portada)
end

# La portada solo se escribe si cambia (sin contar los fines de línea, que git puede haber cambiado en la copia de
# trabajo): reescribirla igual la haría más reciente que lo que se deriva de ella (los cursos y el manifiesto del
# códice) y el panel lo daría por desfasado tras cada «actualizar el sistema», que la regenera
function escribir_portada_si_cambia(raiz, nueva)
    ruta = portada(raiz)
    isfile(ruta) && replace(read(ruta, String), "\r\n" => "\n") == replace(nueva, "\r\n" => "\n") && return false
    write(ruta, nueva)
    return true
end

"Guarda el índice (validado) y reescribe la portada."
function guardar(raiz, datos)
    indice = validar(datos)
    carpetas = carpetas_temas(raiz)
    faltan = [c["carpeta"] for p in indice["partes"] for c in p["capitulos"] if !haskey(carpetas, c["carpeta"])]
    isempty(faltan) || throw(ErrorIndice(ta("no existen en Temas/: {carpetas}"; carpetas = join(faltan, ", "))))
    _, nueva = portada_nueva(raiz, indice)
    escribir_indice(raiz, indice)
    escribir_portada_si_cambia(raiz, nueva)
    return objeto("ok" => true)
end

"Escribe (o solo comprueba) la sección «Contenido»: (problemas, avisos)."
function escribir_portada(raiz = RAIZ_SISTEMA; comprobar_solo::Bool = false)
    indice = validar(leer_indice(raiz))
    problemas, sueltas, aviso_portada = comprobar(raiz, indice)
    avisos = [ta("Temas/{carpeta} no está en el índice"; carpeta = c) for c in sueltas]
    if !comprobar_solo
        _, nueva = portada_nueva(raiz, indice)
        escribir_portada_si_cambia(raiz, nueva)
        problemas = [x for x in problemas if x != aviso_portada]
    end
    return problemas, avisos
end

function main(args)
    orden = isempty(args) ? "" : args[1]
    try
        if orden == "--desde-portada"
            isfile(indice_json(RAIZ_SISTEMA)) && (println(stderr, ta("Temas/indice.json ya existe: no se sobrescribe.")); return 1)
            escribir_indice(RAIZ_SISTEMA, validar(desde_portada(RAIZ_SISTEMA)))
            println(ta("Temas/indice.json creado a partir de la portada."))
        elseif orden == "leer"
            println(json_texto(leer()))
        elseif orden == "guardar"
            guardar(RAIZ_SISTEMA, JSON.parse(args[2]))
            println(json_texto(objeto("ok" => true)))
        elseif orden in ("", "--comprobar")
            problemas, avisos = escribir_portada(RAIZ_SISTEMA; comprobar_solo = orden == "--comprobar")
            orden == "" && println(ta("Portada escrita desde Temas/indice.json."))
            foreach(x -> println("  - ", x), problemas)
            foreach(x -> println("  · ", x), avisos)
            orden == "--comprobar" && isempty(problemas) && isempty(avisos) && println(ta("El índice y la portada coinciden."))
            return isempty(problemas) ? 0 : 1
        else
            println("uso: indice.jl [--comprobar | --desde-portada | leer | guardar '<JSON>']")
            return 2
        end
    catch e
        e isa ErrorIndice || rethrow()
        println(stderr, e.mensaje)
        return 1
    end
    return 0
end

end # module Indice

abspath(PROGRAM_FILE) == (@__FILE__) && exit(Indice.main(ARGS))
