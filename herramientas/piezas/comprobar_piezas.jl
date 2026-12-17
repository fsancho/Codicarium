#=
comprobar_piezas.jl — COMPROBAR LAS PIEZAS INTERACTIVAS (PLAN.md §10.12 b): que cada pieza de las páginas del códice
(o una que se propone) se monta, no da errores y hace algo. Dos partes:

  - SIN NAVEGADOR, el código de una pieza propia (`revisar_codigo`): que sea UNA llamada a libroPiezas.crear o
    libroPiezas.registrar, que su nombre no sea el de una pieza del sistema y que no use nada fuera de lo permitido
    (md/piezas/GUIA.md, §4: nada de fetch, eval, localStorage, cookies, import, temporizadores sin fin…).
  - EN CHROME (comprobar.mjs, con Node): cada pieza, sola en una página de prueba con todo lo del códice, se mira: si
    se monta, si dice algo en rojo, los errores de JavaScript, si dibuja algo además de los ejes, qué hace cada
    deslizador en sus extremos (si cambia el dibujo, si da errores, si tarda) y, si cuenta un algoritmo, sus pasos.

    julia --project=Julia/Servidor herramientas/piezas/comprobar_piezas.jl
          todas las piezas de los capítulos y las presentaciones del códice (Temas/*/*.html)
    julia --project=Julia/Servidor herramientas/piezas/comprobar_piezas.jl --linea=':::pieza …' [--codigo=pieza.js]
          [--carpeta=Temas/<Capítulo>] [--capturas=<carpeta>] [--json=<salida.json>]
          una línea (y, con --codigo, la pieza propia que usa, aunque aún no esté en el códice)

--capturas deja una imagen de cada pieza; --json, el resultado entero (lo usa proponer_pieza.jl). Sale con 1 si alguna
tiene un ERROR (no se monta, aviso rojo, errores de JavaScript, código no permitido); los AVISOS (un deslizador que no
cambia nada, uno lento, un lienzo sin nada de color) no cuentan como error. Necesita Node, Chrome y conexión (como el
PDF y el EPUB); sin ellos, solo la revisión del código. Desde el panel: tarea «Comprobar las piezas interactivas».
=#
isdefined(Main, :Comun) || Base.include(Main, joinpath(@__DIR__, "..", "comun", "Comun.jl"))

module ComprobarPiezas

using Main.Comun

const RE_PIEZA = r"^[ \t]*:::(?:pieza|widget)[ \t]+([A-Za-z_\u00C0-\u024F][\w\u00C0-\u024F-]*)(.*)$"
const RE_VALLA = r"^[ \t]*(~{3,}|`{3,})"
const LENTO_MS = 100                     # (un deslizador que tarda más en redibujar se nota al moverlo)

# Lo que el código de una pieza no puede usar (md/piezas/GUIA.md, §4): se ejecuta en el navegador de cada lector
const PROHIBIDO = [
    r"\bfetch\s*\(" => "fetch", r"XMLHttpRequest" => "XMLHttpRequest", r"\beval\s*\(" => "eval",
    r"\bnew\s+Function\b" => "new Function", r"(?<![\w.])Function\s*\(" => "Function(…)",
    r"\blocalStorage\b" => "localStorage", r"\bsessionStorage\b" => "sessionStorage", r"\bindexedDB\b" => "indexedDB",
    r"document\s*\.\s*cookie" => "document.cookie", r"\bimport\s*\(" => "import(…)", r"^\s*import\s"m => "import",
    r"\brequire\s*\(" => "require", r"\bWebSocket\b" => "WebSocket", r"\bEventSource\b" => "EventSource",
    r"sendBeacon" => "navigator.sendBeacon", r"window\s*\.\s*open\b" => "window.open", r"\blocation\s*\." => "location",
    r"(?<![\w.])(parent|top|opener)\s*\." => "parent/top/opener", r"\bpostMessage\b" => "postMessage",
    r"\bsetInterval\b" => "setInterval", r"document\s*\.\s*write" => "document.write",
    r"\.\s*(outerHTML|innerHTML)\s*=" => "innerHTML = …", r"insertAdjacentHTML" => "insertAdjacentHTML",
    r"<\s*script"i => "<script", r"\bcookieStore\b" => "cookieStore", r"\bnavigator\s*\.\s*clipboard" => "navigator.clipboard",
]

"Las piezas del sistema (el CATALOGO y los ALIAS de md/piezas.js): una pieza propia no puede llamarse igual."
function piezas_del_sistema(raiz)
    texto = read(joinpath(raiz, "md", "piezas.js"), String)
    nombres = String[]
    for nombre_lista in ("CATALOGO", "ALIAS")
        m = match(Regex("var $nombre_lista = \\{([^}]*)\\}"), texto)
        m === nothing && continue
        for c in eachmatch(r"'?([A-Za-z_]\w*)'?\s*:", m.captures[1])
            push!(nombres, c.captures[1])
        end
    end
    return unique(nombres)
end

"""
    revisar_codigo(raiz, codigo) -> (nombre, errores::Vector{String})

El código de una pieza propia, sin ejecutarlo: su nombre (el de libroPiezas.crear/registrar) y lo que tiene mal.
"""
function revisar_codigo(raiz, codigo::AbstractString)
    errores = String[]
    # (sin los comentarios: lo que se nombra en uno no cuenta)
    sin = replace(replace(codigo, r"/\*.*?\*/"s => " "), r"(?<![:\"'\\])//[^\n]*" => " ")
    llamadas = collect(eachmatch(r"libroPiezas\s*\.\s*(crear|registrar)\s*\(\s*(['\"])([^'\"]+)\2", sin))
    nombre = isempty(llamadas) ? nothing : llamadas[1].captures[3]
    if isempty(llamadas)
        push!(errores, ta("No hay ninguna llamada a libroPiezas.crear('nombre', {…}) (o libroPiezas.registrar)."))
    elseif length(llamadas) > 1
        push!(errores, ta("Hay {n} llamadas a libroPiezas: una pieza por fichero."; n = length(llamadas)))
    end
    if nombre !== nothing
        occursin(r"^[a-z_][a-z0-9_]*$", nombre) ||
            push!(errores, ta("El nombre «{nombre}» tiene que ir en minúsculas, sin espacios ni tildes."; nombre))
        lowercase(nombre) in lowercase.(piezas_del_sistema(raiz)) &&
            push!(errores, ta("Ya hay una pieza del sistema que se llama «{nombre}»: elige otro nombre."; nombre))
    end
    for (re, que) in PROHIBIDO
        occursin(re, sin) && push!(errores, ta("Usa {que}, que una pieza no puede usar (md/piezas/GUIA.md, §4)."; que))
    end
    return nombre, errores
end

"""
    lineas_de_piezas(raiz) -> [(fichero, número de línea, línea)]

Las líneas `:::pieza …` de los capítulos y las presentaciones (Temas/*/*.html), fuera de las vallas de código (las que
se MUESTRAN como ejemplo no se montan), como las reconoce md/markdeep-plus.js. La de una `tabla` sin datos lleva
detrás la tabla que la sigue (la pieza trabaja sobre ella).
"""
function lineas_de_piezas(raiz)
    salida = Tuple{String, Int, String}[]
    temas = joinpath(raiz, "Temas")
    isdir(temas) || return salida
    for carpeta in sort(readdir(temas)), f in (isdir(joinpath(temas, carpeta)) ? sort(readdir(joinpath(temas, carpeta))) : String[])
        endswith(lowercase(f), ".html") || continue
        valla = nothing
        lineas = readlines(joinpath(temas, carpeta, f))
        for (i, l) in enumerate(lineas)
            m = match(RE_VALLA, l)
            if m !== nothing
                if valla === nothing
                    valla = m.captures[1]
                elseif first(m.captures[1]) == first(valla) && occursin(r"^[ \t]*(~{3,}|`{3,})[ \t]*$", l)
                    valla = nothing
                end
            elseif valla === nothing && (m = match(RE_PIEZA, l)) !== nothing
                texto = strip(l)
                if lowercase(m.captures[1]) in ("tabla", "table") && !occursin(r"\b(datos|data)\s*=", m.captures[2])
                    j = i + 1
                    while j <= length(lineas) && isempty(strip(lineas[j])); j += 1; end
                    tabla = String[]
                    while j <= length(lineas) && !isempty(strip(lineas[j])); push!(tabla, strip(lineas[j])); j += 1; end
                    texto *= "\n\n" * join(tabla, "\n")
                end
                push!(salida, (joinpath("Temas", carpeta, f), i, texto))
            end
        end
    end
    return salida
end

function node()
    n = Sys.which("node")
    n === nothing && error(ta("Hace falta Node (https://nodejs.org) para comprobar las piezas en Chrome."))
    return n
end

"""
    comprobar(raiz, pruebas) -> Vector

Cada prueba, (id, linea, codigo, carpeta, captura), montada en Chrome (comprobar.mjs); con su veredicto: `errores` y
`avisos` (textos para el autor) y `ok` (sin errores).
"""
function comprobar(raiz, pruebas::Vector; io = stdout)
    idioma = dato(configuracion_libro(raiz), "libro", "idioma", "es")
    lista = [objeto("id" => p.id, "linea" => p.linea, "codigo" => p.codigo === nothing ? nothing : abspath(p.codigo),
                    "carpeta" => abspath(p.carpeta), "idioma" => isempty(idioma) ? "es" : idioma,
                    "captura" => p.captura === nothing ? nothing : abspath(p.captura)) for p in pruebas]
    entrada, salida = tempname() * "-piezas.json", tempname() * "-piezas-resultado.json"
    write(entrada, json_texto(lista))
    try
        run(pipeline(`$(node()) $(joinpath(@__DIR__, "comprobar.mjs")) $raiz $entrada $salida`; stdout = io, stderr = io))
        return [veredicto(r) for r in leer_json(salida)]
    finally
        rm(entrada; force = true); rm(salida; force = true)
    end
end

"Los errores y avisos de lo que ha visto Chrome en una pieza."
function veredicto(r)
    errores, avisos = String[], String[]
    if !r["montada"]
        push!(errores, ta("No se ha montado (¿falta el fichero de la pieza en [web] scripts de libro.toml?)."))
    end
    r["aviso"] === nothing || push!(errores, ta("Dice: «{aviso}»"; aviso = r["aviso"]))
    for e in r["errores"]
        push!(errores, ta("Error de JavaScript ({fase}): {texto}"; fase = e["fase"], texto = e["texto"]))
    end
    if r["montada"] && r["aviso"] === nothing && r["lienzos"] > 0 && r["color"] == 0
        push!(avisos, ta("No dibuja nada de color: solo se ven los ejes (¿se sale de lo que se ve, o los valores iniciales no dan nada?)."))
    end
    for s in r["deslizadores"]
        s["cambia"] || r["lienzos"] == 0 || push!(avisos, ta("Mover el deslizador «{nombre}» no cambia el dibujo."; nombre = s["nombre"]))
        s["ms"] > LENTO_MS && push!(avisos, ta("El deslizador «{nombre}» tarda {ms} ms en redibujar: irá a saltos."; nombre = s["nombre"], ms = s["ms"]))
    end
    fo = get(r, "formulas", nothing)
    if fo !== nothing
        for m in fo["malas"]
            push!(errores, ta("Una fórmula TeX tiene un error: {error}"; error = m))
        end
        for c in fo["crudas"]
            push!(avisos, ta("Una fórmula se ha quedado sin dibujar (¿sin conexión para MathJax, o TeX mal escrito?): {texto}"; texto = c))
        end
    end
    get(r, "tabla", nothing) == 0 && push!(avisos, ta("La tabla no tiene ninguna fila."))
    an = get(r, "animacion", nothing)
    an !== nothing && !an["cambia"] && push!(avisos, ta("Al animarla (▶), el dibujo no cambia."))
    r["fallos"] = errores
    r["avisos"] = avisos
    r["ok"] = isempty(errores)
    return r
end

function informe(io, r, donde)
    marca = !r["ok"] ? "✗" : isempty(r["avisos"]) ? "✓" : "⚠"
    extra = String[]
    isempty(r["deslizadores"]) || push!(extra, tna(length(r["deslizadores"]), "{n} deslizador", "{n} deslizadores"))
    r["pasos"] === nothing || push!(extra, tna(r["pasos"], "{n} paso", "{n} pasos"))
    println(io, "$marca $donde", isempty(extra) ? "" : "  ($(join(extra, ", ")))")
    for e in r["fallos"]; println(io, "    ✗ ", e); end
    for a in r["avisos"]; println(io, "    ⚠ ", a); end
    r["captura"] === nothing || println(io, "    ", ta("captura: {ruta}"; ruta = r["captura"]))
end

function opcion(args, nombre)
    i = findfirst(a -> startswith(a, "--$nombre="), args)
    return i === nothing ? nothing : String(split(args[i], '='; limit = 2)[2])
end

function main(args)
    raiz = RAIZ_SISTEMA
    linea, codigo, carpeta = opcion(args, "linea"), opcion(args, "codigo"), opcion(args, "carpeta")
    capturas, json = opcion(args, "capturas"), opcion(args, "json")
    capturas === nothing || mkpath(capturas)
    errores_codigo = String[]
    if codigo !== nothing
        isfile(codigo) || (println(ta("No encuentro {fichero}"; fichero = codigo)); return 2)
        nombre, errores_codigo = revisar_codigo(raiz, read(codigo, String))
        println(isempty(errores_codigo) ? "✓ " * ta("El código de la pieza «{nombre}» solo usa lo permitido."; nombre = something(nombre, "?")) :
                                          "✗ " * ta("El código de la pieza:"))
        for e in errores_codigo; println("    ✗ ", e); end
        # (con algo prohibido no se abre en el navegador)
        isempty(errores_codigo) || (json === nothing || write(json, json_texto(objeto("codigo" => errores_codigo, "piezas" => Any[]))); return 1)
        linea === nothing && nombre !== nothing && (linea = ":::pieza $nombre")
    end
    pruebas = if linea !== nothing
        [(id = "1", linea = linea, codigo = codigo, carpeta = something(carpeta === nothing ? nothing : joinpath(raiz, carpeta), raiz),
          captura = capturas === nothing ? nothing : joinpath(capturas, "pieza.png"))]
    else
        [(id = "$f:$i", linea = l, codigo = nothing, carpeta = joinpath(raiz, dirname(f)),
          captura = capturas === nothing ? nothing : joinpath(capturas, replace("$(dirname(f))_$(splitext(basename(f))[1])_$i.png", r"[\\/]" => "_")))
         for (f, i, l) in lineas_de_piezas(raiz)]
    end
    if isempty(pruebas)
        println(ta("No hay ninguna pieza en las páginas del códice."))
        return 0
    end
    println(tna(length(pruebas), "Comprobando {n} pieza en Chrome…", "Comprobando {n} piezas en Chrome…"))
    resultados = comprobar(raiz, pruebas)
    for (p, r) in zip(pruebas, resultados)
        primera = first(split(p.linea, '\n'))
        informe(stdout, r, linea !== nothing ? primera : "$(replace(p.id, '\\' => '/'))  $(first(primera, 70))$(length(primera) > 70 ? "…" : "")")
    end
    malas = count(r -> !r["ok"], resultados)
    con_avisos = count(r -> r["ok"] && !isempty(r["avisos"]), resultados)
    println()
    println(ta("{bien} bien, {avisos} con avisos, {mal} con errores."; bien = length(resultados) - malas - con_avisos, avisos = con_avisos, mal = malas))
    json === nothing || write(json, json_texto(objeto("codigo" => errores_codigo, "piezas" => resultados)))
    return malas > 0 ? 1 : 0
end

end # module

abspath(PROGRAM_FILE) == (@__FILE__) && exit(ComprobarPiezas.main(ARGS))
