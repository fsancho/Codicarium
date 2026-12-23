#=
editor.jl — EL EDITOR DE CAPÍTULOS del panel (página «Escribir»; PLAN.md §3, fase 2): leer y guardar el texto de un
capítulo, comprobarlo y lo que necesitan los botones de insertar (sus etiquetas y las referencias del libro).

Un capítulo es Temas/<carpeta>/index.html (y se editan igual las OTRAS páginas del códice —la portada, las de «Recursos»,
las de los cursos—, nombradas por su ruta: herramientas/comun/paginas.jl): una CABECERA técnica (hasta la línea con <plaintext>: el charset, la carpeta
de las librerías, tema.js) y, después, el texto en markdeep. El editor solo enseña el texto; al guardar, se le vuelve a
poner la cabecera tal cual estaba, con el fin de línea del fichero.

GUARDAR, con cuidado: el texto se guarda solo si el fichero sigue siendo el que se abrió (su «huella»): si otro programa
lo ha cambiado entre medias (VS Code, Nextcloud…), se dice y no se pisa. Se escribe en un .tmp y se pone en su sitio con
`reemplazar_fichero` (CONVENCIONES §7).

COMPROBAR (avisos, no impiden guardar): los escollos conocidos de markdeep (CONVENCIONES §2: valla con un espacio al
final, <h1>–<h6> en HTML propio, una valla sin cerrar), las citas a referencias que no están en
Bibliografia/referencias.json y las referencias a etiquetas que el capítulo no define.

Desde el panel: `Editor.leer(raiz, carpeta)`, `Editor.guardar(raiz, datos)`, `Editor.comprobar(raiz, texto)`,
`Editor.ayudas(raiz, texto)`, `Editor.documento(raiz, carpeta, texto)` (para la vista previa).

    julia --project=Julia/Servidor herramientas/editor/editor.jl comprobar <carpeta>     los avisos de un capítulo
=#
isdefined(Main, :Comun) || Base.include(Main, joinpath(@__DIR__, "..", "comun", "Comun.jl"))

module Editor

using Main.Comun
using JSON, SHA

struct ErrorEditor <: Exception
    mensaje::String
end
Base.showerror(io::IO, e::ErrorEditor) = print(io, e.mensaje)

# ── El capítulo ───────────────────────────────────────────────────────────────────────────────────────────────────────
"""
La página de un capítulo (la carpeta, un nombre simple) o de OTRA página del códice (su ruta desde la raíz: la portada,
las de «Recursos»…; `ruta_pagina` de Comun, que no deja salir del códice ni tocar el sistema).
"""
function pagina(raiz, carpeta)
    rel = try ruta_pagina(raiz, carpeta) catch
        throw(ErrorEditor(ta("nombre de capítulo no válido: {carpeta}"; carpeta = carpeta)))
    end
    p = joinpath(raiz, split(rel, '/')...)
    isfile(p) || throw(ErrorEditor(ta("no existe el capítulo {carpeta} ({ruta})"; carpeta = carpeta, ruta = rel)))
    return p
end

huella_fichero(p) = bytes2hex(sha256(read(p)))[1:16]

"(cabecera, texto): la cabecera, hasta la línea con <plaintext> incluida; el texto, lo que sigue (con «\\n»)."
function partir(contenido)
    m = match(r"<plaintext>[^\n]*\n?"i, contenido)
    m === nothing && throw(ErrorEditor(ta("esta página no es un capítulo de markdeep (no tiene la línea con <plaintext>)")))
    corte = m.offset + ncodeunits(m.match) - 1
    return contenido[1:corte], contenido[nextind(contenido, corte):end]
end

"El texto de un capítulo para el editor: {carpeta, ruta (la de la página), texto, huella, cabecera} (la cabecera, solo para verla)."
function leer(raiz, carpeta)
    p = pagina(raiz, carpeta)
    contenido, _ = leer_texto(p)
    cabecera, texto = partir(contenido)
    return objeto("carpeta" => carpeta, "ruta" => ruta_pagina(raiz, carpeta), "texto" => texto, "huella" => huella_fichero(p),
                  "cabecera" => rstrip(cabecera))
end

"La página entera con este texto (la cabecera del fichero + el texto): para la vista previa, sin guardar nada."
function documento(raiz, carpeta, texto)
    contenido, _ = leer_texto(pagina(raiz, carpeta))
    cabecera, _ = partir(contenido)
    endswith(cabecera, "\n") || (cabecera *= "\n")
    return cabecera * replace(texto, "\r\n" => "\n")
end

"""
Guarda el texto de un capítulo: {carpeta, texto, huella}. Si el fichero ya no tiene esa huella (lo ha cambiado otro
programa), no lo pisa salvo con `forzar: true`. Devuelve {huella, avisos}.
"""
function guardar(raiz, datos)
    carpeta = String(get(datos, "carpeta", ""))
    texto = replace(String(get(datos, "texto", "")), "\r\n" => "\n")
    p = pagina(raiz, carpeta)
    get(datos, "forzar", false) === true || huella_fichero(p) == get(datos, "huella", "") ||
        throw(ErrorEditor("CAMBIADO FUERA: el capítulo se ha modificado fuera del editor desde que lo abriste. " *
                          "Para no perder nada, copia lo tuyo, vuelve a abrirlo y pégalo; o guarda encima si estás seguro."))
    contenido, fin = leer_texto(p)
    cabecera, _ = partir(contenido)
    endswith(cabecera, "\n") || (cabecera *= "\n")
    tmp = p * ".tmp"
    escribir_texto(tmp, cabecera * texto; fin)
    reemplazar_fichero(tmp, p)
    return objeto("ok" => true, "huella" => huella_fichero(p), "avisos" => comprobar(raiz, texto))
end

# ── Recorrer el texto: fuera y dentro del código ──────────────────────────────────────────────────────────────────────
const VALLA = r"^([ \t]*)(~{3,}|`{3,})(.*)$"

"""
Las líneas del texto con lo que hace falta para comprobarlo: [(n, línea, en_codigo)], más los avisos de las vallas
(una valla con espacio al final; una sin cerrar).
"""
function lineas_y_vallas(texto)
    res, avisos = Tuple{Int, String, Bool}[], Any[]
    abierta = nothing                                   # (carácter, longitud, línea) de la valla abierta
    for (n, l) in enumerate(split(texto, '\n'))
        linea = String(l)
        m = match(VALLA, linea)
        if abierta === nothing && m !== nothing
            if occursin(r"\S[ \t]+$", linea)
                push!(avisos, aviso(n, "aviso", ta("La valla del bloque de código acaba en un espacio: markdeep no la reconoce. Quita el espacio del final.")))
            end
            abierta = (m[2][1], length(m[2]), n)
            push!(res, (n, linea, true))
        elseif abierta !== nothing
            if m !== nothing && m[2][1] == abierta[1] && length(m[2]) >= abierta[2] && isempty(strip(m[3]))
                abierta = nothing
            end
            push!(res, (n, linea, true))
        else
            push!(res, (n, linea, false))
        end
    end
    abierta === nothing ||
        push!(avisos, aviso(abierta[3], "error", ta("Este bloque de código no se cierra: falta su valla final ({valla}). Todo lo que sigue se verá como código.";
                                                    valla = abierta[1]^abierta[2])))
    return res, avisos
end

aviso(n, tipo, mensaje) = objeto("linea" => n, "tipo" => tipo, "mensaje" => mensaje)

"La línea sin el código en línea (`…`): lo que va entre comillas invertidas no cuenta."
sin_codigo(l) = replace(l, r"(`+).*?\1" => "")

const DEFINE = r"^[ \t]*!!![ \t]*([A-Za-z]+)[ \t]*:[ \t]*#([^\s#]+)[ \t]*(.*)$"
const LEYENDA = r"\[(Figura|Listado|Tabla|Ecuación|Diagrama|Figure|Listing|Table|Equation|Diagram)[ \t]+\[([^\]]+)\][ \t]*:[ \t]*([^\]]*)"
const LLAMA = r"\[\[##?([^\]\s]+)\]\]|\$\^\{#([^}\s]+)\}\$"

"Las etiquetas que define el texto: [{etiqueta, tipo, titulo, linea}]."
function etiquetas(texto)
    lineas, _ = lineas_y_vallas(texto)
    res = Any[]
    for (n, l, codigo) in lineas
        codigo && continue
        m = match(DEFINE, l)
        m === nothing || push!(res, objeto("etiqueta" => m[2], "tipo" => lowercase(m[1]), "titulo" => strip(m[3]), "linea" => n))
        for c in eachmatch(LEYENDA, sin_codigo(l))
            push!(res, objeto("etiqueta" => c[2], "tipo" => lowercase(c[1]), "titulo" => strip(c[3]), "linea" => n))
        end
    end
    return res
end

# ── Las referencias del libro ─────────────────────────────────────────────────────────────────────────────────────────
function leer_referencias(raiz)
    f = joinpath(raiz, "Bibliografia", "referencias.json")
    isfile(f) || return nothing
    return get(leer_json(f), "referencias", Any[])
end

"Las referencias, para el botón «Cita»: [{id, texto}] («Autor (año). Título»)."
function referencias(raiz)
    refs = something(leer_referencias(raiz), Any[])
    res = Any[]
    for r in refs
        haskey(r, "id") || continue
        autores = [string(get(a, "family", get(a, "literal", ""))) for a in get(r, "author", get(r, "editor", Any[])) if a isa AbstractDict]
        quien = isempty(autores) ? "" : length(autores) > 2 ? autores[1] * " et al." : join(autores, " y ")
        partes = get(get(r, "issued", Dict()), "date-parts", Any[])
        anio = !isempty(partes) && !isempty(partes[1]) ? string(partes[1][1]) : ""
        push!(res, objeto("id" => r["id"], "texto" => strip("$quien ($anio). $(get(r, "title", ""))")))
    end
    return sort(res; by = x -> lowercase(x["texto"]))
end

const CITA = r"\[-?(@[^\]]*)\]|\{@([^}\s]+)\}"
const ID_CITA = r"@([A-Za-z0-9_][\w:\-]*(?:\.[\w:\-]+)*)"

# ── Comprobar ─────────────────────────────────────────────────────────────────────────────────────────────────────────
"Los avisos del texto de un capítulo: [{linea, tipo («error» o «aviso»), mensaje}], por línea."
function comprobar(raiz, texto)
    texto = replace(texto, "\r\n" => "\n")
    lineas, avisos = lineas_y_vallas(texto)
    definidas = Set(e["etiqueta"] for e in etiquetas(texto))
    refs = leer_referencias(raiz)
    ids = refs === nothing ? nothing : Set(string(r["id"]) for r in refs if haskey(r, "id"))
    for (n, l, codigo) in lineas
        codigo && continue
        s = sin_codigo(l)
        occursin(r"<h[1-6][\s>]"i, s) &&
            push!(avisos, aviso(n, "aviso", ta("Un <h1>…<h6> en HTML propio: markdeep lo toma como una sección y rompe la maqueta. Usa # para las secciones.")))
        for m in eachmatch(LLAMA, s)
            e = something(m[1], m[2])
            e in definidas || push!(avisos, aviso(n, "aviso", ta("La etiqueta «{etiqueta}» no está definida en este capítulo (se define con !!!tipo:#{etiqueta} o en la leyenda de una figura)."; etiqueta = e)))
        end
        ids === nothing && continue
        for m in eachmatch(CITA, s)
            grupo = m[1] !== nothing ? m[1] : "@" * m[2]
            for c in eachmatch(ID_CITA, grupo)
                c[1] in ids || push!(avisos, aviso(n, "aviso", ta("La cita «@{id}» no está en las referencias del libro (página Referencias del panel)."; id = c[1])))
            end
        end
    end
    return sort(avisos; by = a -> a["linea"])
end

# ── Las MARCAS para editar sobre la página (prototipo): en la copia de la vista previa, cada bloque lleva una marca
#    invisible, <span data-l="N"></span> (N: su primera línea en el texto), que markdeep deja pasar tal cual. Al hacer
#    doble clic en la página, la marca anterior dice de qué líneas sale lo que se ve. Solo donde no cambia nada:
#      · párrafo: al principio; título y elemento de lista: tras «## » o la viñeta (al final de la línea podría caer dentro
#        de una fórmula que sigue en la línea siguiente); bloque !!!: al principio de su primera línea de contenido (en
#        la del título cambiaría el título), con el número de la línea del !!!;
#      · nada dentro del código ni de las fórmulas $$, ni en las líneas sangradas (son la continuación de un bloque), ni
#        en tablas, HTML, imágenes solas (markdeep las vuelve figuras), leyendas «[Listado…]», citas «>», «:::», reglas.
#    Lo que no lleva marca se edita junto con el bloque anterior.
const LISTA = r"^((?:[-*+]|\d+[.)])[ \t]+)(?=\S)"
const TITULO = r"^(#{1,6}[ \t]+)"
const REGLA = r"^([-*_])([ \t]*\1){2,}[ \t]*$"
function marcar(texto)
    lineas = split(replace(texto, "\r\n" => "\n"), '\n')
    res = String[]
    valla, mates, tras_vacia = nothing, false, true
    pendiente = 0                                            # (la línea de un !!! cuya marca va en su primera línea de contenido)
    for (n, l) in enumerate(lineas)
        linea = String(l)
        if pendiente > 0 && !isempty(strip(linea))
            p = pendiente
            pendiente = 0
            sangria = match(r"^([ \t]+)(?=[^\s~`$|<!\[>:])", linea)   # (contenido sangrado y que empieza por texto,
            if sangria !== nothing && !occursin(LISTA, linea[ncodeunits(sangria[1]) + 1:end])   # no por una lista)
                push!(res, sangria[1] * "<span data-l=\"$p\"></span>" * linea[ncodeunits(sangria[1]) + 1:end])
                tras_vacia = false
                continue
            end
        end
        m = match(VALLA, linea)
        if valla !== nothing                                 # (dentro de un bloque de código)
            m !== nothing && m[2][1] == valla[1] && length(m[2]) >= valla[2] && isempty(strip(m[3])) && (valla = nothing)
            push!(res, linea); tras_vacia = false; continue
        elseif m !== nothing
            valla = (m[2][1], length(m[2]))
            push!(res, linea); tras_vacia = false; continue
        elseif mates                                         # (dentro de una fórmula $$ … $$ de varias líneas)
            occursin("\$\$", linea) && (mates = false)
            push!(res, linea); tras_vacia = false; continue
        end
        s = strip(linea)
        if isempty(s)
            push!(res, linea); tras_vacia = true; continue
        end
        titulo, bloque = occursin(r"^#{1,6}[ \t]", linea), startswith(linea, "!!!")
        empieza = (tras_vacia || titulo || bloque) && !occursin(r"^[ \t]", linea)
        tras_vacia = false
        if startswith(s, "\$\$") && count("\$\$", s) == 1
            mates = true
        end
        marca = "<span data-l=\"$n\"></span>"
        if bloque && empieza
            pendiente = n
            push!(res, linea)
        elseif !empieza || mates || startswith(s, "\$\$") || occursin(REGLA, s) || s[1] in ('|', '<', '[', '!', '>', ':')
            push!(res, linea)
        elseif (t = match(titulo ? TITULO : LISTA, linea)) !== nothing
            push!(res, t[1] * marca * linea[ncodeunits(t[1]) + 1:end])
        else
            push!(res, marca * linea)
        end
    end
    return join(res, '\n')
end

"Lo que usan los botones de insertar: {etiquetas, referencias}."
ayudas(raiz, texto) = objeto("etiquetas" => etiquetas(replace(texto, "\r\n" => "\n")), "referencias" => referencias(raiz))

function main(args)
    length(args) == 2 && args[1] == "comprobar" || (println("uso: editor.jl comprobar <carpeta>"); return 2)
    avisos = comprobar(RAIZ_SISTEMA, leer(RAIZ_SISTEMA, args[2])["texto"])
    isempty(avisos) && println(ta("Sin avisos."))
    foreach(a -> println(ta("línea {n} [{tipo}]: {mensaje}"; n = a["linea"], tipo = a["tipo"], mensaje = a["mensaje"])), avisos)
    return isempty(avisos) ? 0 : 1
end

end # module

abspath(PROGRAM_FILE) == (@__FILE__) && exit(Editor.main(ARGS))
