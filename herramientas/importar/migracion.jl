#=
migracion.jl — LA MIGRACIÓN DE UN LIBRO EN LATEX A CÓDICE, como proceso guiado (la página «Migración desde LaTeX» del
panel). Sigue los pasos de herramientas/importar/DE_LATEX_A_CODICE.md y marca cada uno por lo que YA TIENE el códice
(la carpeta LaTeX/, los capítulos importados, los registros revisados, la portada, la publicación…); los pasos que son
una DECISIÓN del autor (que el importador ya convierte bien su libro, el repaso a ojo, qué hacer con el código) se
confirman a mano. Lo que no se puede deducir del códice se guarda en su registro, `herramientas/libro/migracion_latex.json`
(propio del códice: el sistema no lo toca; no se publica):

    documento, dividir, prefijo   cómo se importa (el .tex principal, relativo a la raíz; por capítulos o por secciones…)
    capitulos  [{carpeta}]        los capítulos que creó la importación, EN SU ORDEN (con «carpeta»: si se renombran en
                                  «Contenido», Capitulos.renombrar los cambia también aquí). Para regenerar los textos.
    importado, regenerado         cuándo
    regeneracion_cerrada          el primer arreglo a mano: desde entonces los textos ya no se regeneran
    prueba                        la última prueba del importador (cuántos capítulos y su informe)
    comprobacion                  la última comprobación de TODAS las páginas en el navegador (comprobar/paginas.jl)
    confirmados  {paso: fecha}    lo que el autor ha dado por hecho
    terminada                     la migración ha terminado: la tarjeta de «Estado» ya no se enseña

Desde el panel:
    MigracionLatex.estado(raiz; desfasadas, bandeja, git_cambios) -> {activa, registro, analisis, pasos, actual, …}
    MigracionLatex.editar(raiz, orden)       (empezar, confirmar, desconfirmar, opciones, excluir_latex, probar,
                                              importar, regenerar, cerrar_regeneracion, terminar, reabrir)
    MigracionLatex.apuntar_comprobacion(raiz, codigo)   (al acabar la tarea comprobar_paginas sin filtro)
Crear el códice (el paso 2) es anterior a su panel: lo hace el Scriptorium (biblioteca/biblioteca.jl, «A partir de un
libro en LaTeX»), con `MigracionLatex.preparar(destino, origen)`.
=#
isdefined(Main, :Comun) || Base.include(Main, joinpath(@__DIR__, "..", "comun", "Comun.jl"))
isdefined(Main, :ImportarLatex) || Base.include(Main, joinpath(@__DIR__, "latex.jl"))
isdefined(Main, :EditarConfiguracion) || Base.include(Main, joinpath(@__DIR__, "..", "configuracion", "editar.jl"))

module MigracionLatex

using Main.Comun
import Main.ImportarLatex
import Main.EditarConfiguracion
import Main.Capitulos
import Main.Indice
using Dates

const REGISTRO = joinpath("herramientas", "libro", "migracion_latex.json")
const LATEX = "LaTeX"
registro_ruta(raiz) = joinpath(raiz, REGISTRO)
ahora() = Dates.format(now(), "yyyy-mm-dd HH:MM")
rel(raiz, p) = replace(relpath(p, raiz), '\\' => '/')

"¿Hay migración en este códice? (su registro, o al menos la carpeta LaTeX/ con algún .tex)"
hay_latex(raiz) = isdir(joinpath(raiz, LATEX)) &&
                  any(f -> endswith(lowercase(f), ".tex"), (f for (_, _, fs) in walkdir(joinpath(raiz, LATEX)) for f in fs))

function leer(raiz)
    f = registro_ruta(raiz)
    isfile(f) && return leer_json(f)
    return objeto("descripcion" => "La migración de este códice desde LaTeX (página «Migración desde LaTeX» del panel; " *
                                   "herramientas/importar/migracion.jl). Propio del códice; no se publica.",
                  "documento" => "", "dividir" => "capitulos", "prefijo" => "", "capitulos" => Any[],
                  "confirmados" => Objeto())
end
function guardar(raiz, reg)
    f = registro_ruta(raiz)
    mkpath(dirname(f))
    escribir_texto(f * ".tmp", json_texto(reg; sangria = 1) * "\n")
    reemplazar_fichero(f * ".tmp", f)
end

"El .tex principal (relativo a la raíz): el del registro o, si no, el que tiene \\documentclass en LaTeX/."
function documento(raiz, reg = leer(raiz))
    d = get(reg, "documento", "")
    !isempty(d) && isfile(joinpath(raiz, d)) && return d
    hay_latex(raiz) || return ""
    return try rel(raiz, ImportarLatex.principal(joinpath(raiz, LATEX))) catch; "" end
end

# ── PASO 0: lo que se sabe de las fuentes ────────────────────────────────────────────────────────────────────────────
const MAGIA = Dict(".png" => [0x89, 0x50, 0x4e, 0x47], ".jpg" => [0xff, 0xd8], ".jpeg" => [0xff, 0xd8], ".gif" => [0x47, 0x49, 0x46],
                   ".pdf" => [0x25, 0x50, 0x44, 0x46])
"¿Empieza el fichero como lo que dice su extensión? (un .png que es una página HTML guardada con ese nombre, no)"
function imagen_de_verdad(p)
    m = get(MAGIA, lowercase(splitext(p)[2]), nothing)
    m === nothing && return true
    b = open(io -> read(io, length(m)), p)
    return b == m
end

"""
Lo que conviene saber de las fuentes antes de convertir nada (paso 0 de la guía): documento principal, clase, codificación,
cuántos capítulos y secciones, imágenes, notas, índice, referencias, TikZ, macros propias, y ficheros que engañan.
"""
function analizar(raiz, doc = documento(raiz))
    carpeta = joinpath(raiz, LATEX)
    isdir(carpeta) || return nothing
    todos = [joinpath(d, f) for (d, _, fs) in walkdir(carpeta) for f in fs]
    texs = filter(p -> endswith(lowercase(p), ".tex"), todos)
    r = objeto("documento" => doc, "texs" => [rel(raiz, p) for p in texs], "ficheros" => length(todos))
    isempty(doc) && return r
    convertidos = String[]
    tex, _ = try ImportarLatex.leer_proyecto(joinpath(raiz, doc); convertidos) catch e; (nothing, nothing) end
    tex === nothing && (r["error"] = "no se ha podido leer $doc"; return r)
    n(re) = count(_ -> true, eachmatch(re, tex))
    m = match(r"\\documentclass(?:\[[^\]]*\])?\{([^}]*)\}", tex)
    r["clase"] = m === nothing ? "" : m[1]
    m = match(r"\\usepackage\[([^\]]*)\]\{inputenc\}", tex)
    r["inputenc"] = m === nothing ? "" : m[1]
    r["no_utf8"] = length(convertidos)
    r["cuentas"] = objeto("\\chapter" => n(r"\\chapter\{"), "\\chapter*" => n(r"\\chapter\*"), "\\section" => n(r"\\section\*?\{"),
                          "\\includegraphics" => n(r"\\includegraphics"), "\\footnote" => n(r"\\footnote"),
                          "\\marginnote / marginfigure" => n(r"\\marginnote|\\begin\{marginfigure\}"), "\\index" => n(r"\\index\{"),
                          "\\label" => n(r"\\label\{"), "\\ref" => n(r"\\(?:eq|page|auto|c)?ref\{"), "\\cite" => n(r"\\cite[pt]?\*?(?:\[[^\]]*\])*\{"),
                          "tikzpicture" => n(r"\\begin\{tikzpicture\}"), "listados" => n(r"\\begin\{(?:lstlisting|verbatim|minted)\}"),
                          "fórmulas aparte" => n(r"\\begin\{(?:equation|align|gather|eqnarray)\*?\}|\$\$|\\\["))
    r["dividir_propuesto"] = r["cuentas"]["\\chapter"] + r["cuentas"]["\\chapter*"] > 0 ? "capitulos" : "secciones"
    r["macros"] = unique([String(x[1]) for x in eachmatch(r"\\(?:re)?newcommand\*?\{?\\([A-Za-z]+)\}?", tex)])
    r["entornos"] = unique([String(x[1]) for x in eachmatch(r"\\(?:re)?newenvironment\*?\{([A-Za-z]+)\}", tex)])
    # ficheros que engañan: .tex que el documento no incluye (traducciones, borradores), imágenes que no lo son, espacios
    incluidos = Set{String}([normpath(joinpath(raiz, doc))])
    function recorrer_incluidos(p, prof = 0)
        prof > 8 && return
        t = try ImportarLatex.leer_tex(p)[1] catch; return end
        for x in eachmatch(r"\\(?:input|include|subfile)\{([^}]*)\}", t)
            q = joinpath(dirname(joinpath(raiz, doc)), x[1])
            isfile(q) || (q *= ".tex")
            isfile(q) && !(normpath(q) in incluidos) && (push!(incluidos, normpath(q)); recorrer_incluidos(q, prof + 1))
        end
    end
    recorrer_incluidos(joinpath(raiz, doc))
    r["texs_fuera"] = [rel(raiz, p) for p in texs if !(normpath(p) in incluidos)]
    r["imagenes"] = count(p -> lowercase(splitext(p)[2]) in (".png", ".jpg", ".jpeg", ".gif", ".pdf", ".eps", ".svg"), todos)
    r["no_son_imagenes"] = [rel(raiz, p) for p in todos if !imagen_de_verdad(p)]
    r["con_espacios"] = [rel(raiz, p) for p in todos if occursin(' ', basename(p))]
    r["bib"] = [rel(raiz, p) for p in todos if endswith(lowercase(p), ".bib")]
    return r
end

# ── El estado de cada paso ───────────────────────────────────────────────────────────────────────────────────────────
# Cada comprobación: {texto, estado}: "ok", "falta" (el paso no está hecho), "aviso" (conviene mirarlo, pero no impide
# darlo por hecho) o "info". Cada paso: {id, numero, titulo, que, comprobaciones, confirmar?, confirmado, acciones, hecho}.
c(texto, estado) = objeto("texto" => texto, "estado" => estado)
ok(cond, si, no; aviso = false) = cond ? c(si, "ok") : c(no, aviso ? "aviso" : "falta")
enlace(href, rotulo) = objeto("tipo" => "enlace", "href" => href, "rotulo" => rotulo)
tarea(id, rotulo) = objeto("tipo" => "tarea", "id" => id, "rotulo" => rotulo)
accion(id, rotulo; aviso = "") = objeto("tipo" => "accion", "accion" => id, "rotulo" => rotulo, "aviso" => aviso)

function git(raiz, args...)
    io = IOBuffer()
    p = run(pipeline(Cmd(`git -C $raiz $args`; ignorestatus = true); stdout = io, stderr = devnull))
    return p.exitcode, String(strip(String(take!(io))))
end

"La fecha (unix) del cambio más reciente de los capítulos: una comprobación anterior ya no vale."
function ultimo_cambio_temas(raiz)
    t = 0.0
    temas = joinpath(raiz, "Temas")
    isdir(temas) || return t
    for d in readdir(temas)
        p = joinpath(temas, d, "index.html")
        isfile(p) && (t = max(t, mtime(p)))
    end
    return t
end
fecha_unix(s) = try datetime2unix(DateTime(s, dateformat"yyyy-mm-dd HH:MM")) - (now() - now(UTC)).value / 1000 catch; 0.0 end

"""
    estado(raiz; desfasadas = nothing, bandeja = nothing, git_cambios = nothing)

Los pasos de la migración con su estado. `desfasadas` (las piezas del panel que no están al día, sin git ni la web),
`bandeja` (lo que espera revisión) y `git_cambios` los da el panel, que es quien los sabe (para el último paso).
"""
function estado(raiz; desfasadas = nothing, bandeja = nothing, git_cambios = nothing)
    reg = leer(raiz)
    activa = isfile(registro_ruta(raiz))
    doc = documento(raiz, reg)
    conf = configuracion_libro(raiz)
    d(s, k, def = "") = dato(conf, s, k, def)
    confirmados = get(reg, "confirmados", Objeto())
    pasos = Any[]
    function paso(id, titulo, que, comprobaciones, acciones; confirmar = "")
        hecho = !any(x -> x["estado"] == "falta", comprobaciones) && (isempty(confirmar) || haskey(confirmados, id))
        push!(pasos, objeto("id" => id, "numero" => length(pasos), "titulo" => titulo, "que" => que,
                            "comprobaciones" => comprobaciones, "acciones" => acciones, "confirmar" => confirmar,
                            "confirmado" => get(confirmados, id, ""), "hecho" => hecho))
    end
    an = try analizar(raiz, doc) catch e; objeto("error" => sprint(showerror, e)) end

    # 0. Mirar las fuentes
    paso("fuentes", "Mirar las fuentes",
         "Antes de convertir nada: qué documento es el principal, cómo se divide, en qué codificación está, qué macros propias usa " *
         "y si hay ficheros que engañan. Lo que salga, apúntalo en tus notas del códice.",
         an === nothing ? [c("No hay carpeta LaTeX/ en el códice.", "falta")] :
         vcat([ok(!isempty(doc), "Documento principal: $doc", "No se encuentra el documento principal (el .tex con \\documentclass).")],
              isempty(get(an, "texs_fuera", [])) ? Any[] :
                  [c("Hay .tex que el documento no incluye (¿traducciones, borradores?): " * join(first(an["texs_fuera"], 6), ", ") *
                     (length(an["texs_fuera"]) > 6 ? "…" : ""), "aviso")],
              isempty(get(an, "no_son_imagenes", [])) ? Any[] :
                  [c("Ficheros que no son lo que dice su extensión: " * join(an["no_son_imagenes"], ", "), "aviso")],
              isempty(get(an, "con_espacios", [])) ? Any[] :
                  [c("Nombres con espacios: " * join(first(an["con_espacios"], 4), ", "), "aviso")]),
         Any[]; confirmar = "He mirado las fuentes")

    # 1. Ordenar la carpeta
    hay_git = isdir(joinpath(raiz, ".git"))
    seguidas = hay_git && !isempty(git(raiz, "ls-files", "--", LATEX)[2])
    limpias = hay_git && isempty(git(raiz, "status", "--porcelain", "--", LATEX)[2])
    sincronizada = occursin(r"nextcloud|onedrive|dropbox|google ?drive|icloud"i, raiz)
    paso("ordenar", "Ordenar la carpeta",
         "Las fuentes, tal cual, en LaTeX/ y guardadas en git: el original al que volver, que ya no se toca.",
         [ok(hay_latex(raiz), "Las fuentes están en LaTeX/.", "Falta la carpeta LaTeX/ con las fuentes."),
          ok(hay_git, "El códice tiene git.", "El códice no tiene git."),
          ok(seguidas && limpias, "LaTeX/ está guardada en git, sin cambios.",
             seguidas ? "LaTeX/ tiene cambios sin guardar en git: el original no se toca." : "LaTeX/ no está guardada en git todavía."),
          ok(!sincronizada, "Fuera de carpetas sincronizadas.", "El códice está en una carpeta sincronizada (Nextcloud, OneDrive…): su copia de seguridad debería ser git.";
             aviso = true)],
         [enlace("/publicar#repositorio", "Guardar en git (Publicar) →")])

    # 2. Crear el códice
    excl = String.(d("web", "excluir", String[]))
    excluida = any(x -> occursin(r"^LaTeX/\*{1,2}$", x), excl)
    paso("crear", "Crear el códice",
         "El sistema y el esqueleto, sin ejemplos, en la carpeta de las fuentes (el Scriptorium → «A partir de un libro en LaTeX» lo " *
         "hace todo). Las fuentes no se publican.",
         [ok(!isempty(strip(string(d("libro", "titulo")))) && !isempty(strip(string(d("libro", "autor")))),
             "Título y autor: $(d("libro", "titulo")) · $(d("libro", "autor"))", "Faltan el título o el autor (Configuración)."),
          ok(excluida, "LaTeX/ no se publica (excluida de la web).", "LaTeX/ se publicaría con la web: hay que excluirla.")],
         excluida ? [enlace("/configuracion", "Configuración →")] :
                    [accion("excluir_latex", "Excluir LaTeX/ de la web"), enlace("/configuracion", "Configuración →")])

    # 3. Probar el importador
    prueba = get(reg, "prueba", nothing)
    paso("probar", "Probar el importador, sin tocar nada",
         "La conversión sin escribir nada y el INFORME de lo que no ha sabido convertir. Lo GENERAL se arregla en el importador " *
         "(en el sistema) y se vuelve a probar; lo propio del libro, con opciones (cómo dividir, las macros de recuadro como " *
         "bloques). Apura esta fase: mientras nadie edite los capítulos, regenerarlos es gratis.",
         prueba === nothing ? [c("Todavía no se ha probado.", "falta")] :
             [c("Última prueba ($(prueba["fecha"])): $(prueba["capitulos"]) capítulos, $(length(prueba["informe"])) avisos en el informe.", "ok")],
         [accion("probar", prueba === nothing ? "Probar el importador" : "Probar otra vez")];
         confirmar = "El importador convierte bien este libro")

    # 4. Importar
    caps = [String(x["carpeta"]) for x in get(reg, "capitulos", [])]
    faltan = [x for x in caps if !isfile(joinpath(raiz, "Temas", x, "index.html"))]
    indice = try Indice.leer_indice(raiz) catch; objeto("partes" => []) end
    en_indice = [x["carpeta"] for p in indice["partes"] for x in p["capitulos"]]
    cerrada = !isempty(get(reg, "regeneracion_cerrada", ""))
    # Cerrada la regeneración, los capítulos se trabajan a mano: retirar uno (una portada, un resumen que pasa a otro
    # capítulo) es una decisión del autor, no un fallo. Se dice, pero no frena el paso.
    retirados = cerrada ? faltan : String[]
    cerrada && (faltan = String[])
    caps_vivos = setdiff(caps, retirados)
    importado = !isempty(caps) && isempty(faltan)
    paso("importar", "Importar",
         "Un capítulo por cada \\chapter (o \\section), con sus imágenes (al registro de créditos, sin revisar), su bibliografía y " *
         "los términos de \\index como semilla del mapa. Luego, en «Contenido»: nombres cortos para las carpetas (⋯ → Renombrar) " *
         "y los capítulos repartidos en partes.",
         vcat(isempty(caps) ? [c("Todavía no se ha importado.", "falta")] :
                  [ok(isempty(faltan), "$(length(caps_vivos)) capítulos importados ($(reg["importado"])" *
                                       (isempty(get(reg, "regenerado", "")) ? "" : "; regenerados el $(reg["regenerado"])") * ").",
                      "Faltan capítulos importados: " * join(faltan, ", ") * " (¿retirados?).")],
              isempty(retirados) ? Any[] : [c("Retirados después de cerrar la regeneración: " * join(retirados, ", ") * ".", "info")],
              importado && any(x -> !(x in en_indice), caps_vivos) ? [c("Hay capítulos importados fuera del índice.", "aviso")] : Any[],
              cerrada ? [c("Regeneración cerrada ($(reg["regeneracion_cerrada"])): los textos ya no se regeneran.", "info")] : Any[],
              ImportarLatex.ESTADO["en_marcha"] ? [c("Convirtiendo dibujos TikZ: $(ImportarLatex.ESTADO["hechos"]) de $(ImportarLatex.ESTADO["total"]).", "info")] : Any[]),
         vcat(isempty(caps) ? [accion("importar", "Importar el libro")] :
                  cerrada ? Any[] : [accion("regenerar", "Regenerar los textos con el importador de ahora";
                                            aviso = "Se reescriben los $(length(caps)) capítulos importados con el importador de ahora (los textos de antes, a _antiguos/). Lo que hayas cambiado a mano en ellos se pierde. ¿Seguir?")],
              [enlace("/contenido", "Contenido →")]);
         confirmar = "Carpetas con nombres cortos y capítulos repartidos en partes")

    # 5. Comprobar las páginas
    comp = get(reg, "comprobacion", nothing)
    vigente = comp !== nothing && fecha_unix(comp["fecha"]) >= ultimo_cambio_temas(raiz) - 1
    paso("comprobar", "Comprobar las páginas",
         "Antes, «Poner al día» en «Estado» (las páginas cargan ficheros que se derivan solos: el manifiesto, los créditos). " *
         "Luego, cada página en Chrome sin ventana, ya dibujada: imágenes que no cargan, referencias y citas sin resolver, enlaces rotos, " *
         "fórmulas que MathJax no entiende, marcado sin convertir, errores de JavaScript. Si un fallo es del importador, se " *
         "arregla en el sistema y se REGENERAN los textos (paso anterior); si es del libro, se corrige en el capítulo. El PRIMER " *
         "arreglo a mano cierra la regeneración. Después, el repaso a ojo, capítulo a capítulo.",
         vcat([comp === nothing ? c("Todavía no se han comprobado todas las páginas.", "falta") :
               !vigente ? c("La última comprobación ($(comp["fecha"])) es anterior a cambios en los capítulos: repítela.", "falta") :
               ok(comp["codigo"] == 0, "Comprobadas todas las páginas ($(comp["fecha"])): sin avisos.",
                  "La última comprobación ($(comp["fecha"])) dio avisos: míralos en su salida y repítela tras arreglarlos.")],
              cerrada || isempty(caps) ? Any[] : [c("Los textos aún se pueden regenerar con el importador: cierra la regeneración con el primer arreglo a mano.", "info")]),
         vcat([enlace("/", "Poner al día (Estado) →"), tarea("comprobar_paginas", "Comprobar las páginas")],
              cerrada || isempty(caps) ? Any[] : [accion("cerrar_regeneracion", "Cerrar la regeneración (voy a arreglar a mano)";
                                                         aviso = "Desde ahora los textos ya no se regenerarán con el importador. ¿Seguir?")]);
         confirmar = "He repasado los capítulos a ojo, en el navegador")

    # 6. Los registros
    creditos = let f = joinpath(raiz, "img", "creditos.json"); isfile(f) ? leer_json(f) : Objeto() end
    en_uso = [e for e in values(creditos) if get(e, "sin_uso", false) !== true]
    sin_revisar = count(e -> get(e, "revisado", false) !== true, en_uso)
    refs = let f = joinpath(raiz, "Bibliografia", "referencias.json"); isfile(f) ? get(leer_json(f), "referencias", []) : [] end
    refs_sin = count(r -> get(r, "revisado", false) !== true, refs)
    sin_desc = [x["titulo"] for p in indice["partes"] for x in p["capitulos"]
                if strip(string(get(x, "descripcion", ""))) in ("", "Importado de LaTeX")]
    paso("registros", "Los registros",
         "Cada imagen con su origen, autor y licencia (las ajenas, con la licencia COMPROBADA; las dudosas, con una nota); cada " *
         "referencia verificada; una línea de descripción por capítulo, para la portada y el índice.",
         isempty(en_indice) ? [c("Después de importar: todavía no hay capítulos.", "falta")] :
         [ok(sin_revisar == 0, "Imágenes: las $(length(en_uso)) revisadas.", "Imágenes: $sin_revisar de $(length(en_uso)) sin revisar."),
          ok(refs_sin == 0, isempty(refs) ? "Referencias: el libro no cita ninguna." : "Referencias: las $(length(refs)) revisadas.",
             "Referencias: $refs_sin de $(length(refs)) sin revisar."),
          ok(isempty(sin_desc), "Todos los capítulos tienen descripción.",
             "Capítulos sin descripción: $(length(sin_desc))" * (isempty(sin_desc) ? "" : " (" * join(first(sin_desc, 3), ", ") * (length(sin_desc) > 3 ? "…" : "") * ")."))],
         [tarea("imagenes_inventario", "Inventario de imágenes"), enlace("/imagenes", "Imágenes →"),
          tarea("bibliografia_verificar", "Verificar las referencias"), enlace("/referencias", "Referencias →"),
          enlace("/contenido", "Contenido →")])

    # 7. Lo que el códice añade
    mapa = let f = joinpath(raiz, "Mapa", "conceptos.json"); isfile(f) ? leer_json(f) : Objeto() end
    nconceptos = length(get(mapa, "conceptos", []))
    paso("anadir", "Lo que el códice añade",
         "El mapa de conceptos, propuesto capítulo a capítulo (semilla: los términos de \\index) y aceptado en «Revisiones»: mira " *
         "sobre todo los REQUISITOS (directos, nunca hacia delante). Y una decisión sobre el código del libro: bloques ejecutables, " *
         "bloques solo para leer (con su resaltado) o páginas incrustadas. Los cursos, más adelante.",
         [ok(nconceptos > 0, "Mapa de conceptos: $nconceptos conceptos.", "El mapa de conceptos está vacío."),
          c("Cursos: se añaden cuando una asignatura use el códice (página «Cursos»).", "info")],
         [enlace("/tareas#t-proponer_conceptos", "Proponer conceptos (Tareas) →"), enlace("/revisiones", "Revisiones →")];
         confirmar = "Decidido qué hacer con el código del libro")

    # 8. Portada
    portada = string(d("portal", "portada"))
    paso("portada", "Portada",
         "La de la plantilla del sistema: node herramientas/imagenes/portada/pintar.mjs herramientas/imagenes/portada/portada.html " *
         "img/portada.jpg \"siglas=…&l1=…&l3=…&autor=…&anio=…\" 300 (y el original, 900×1200, en img/portada_original.png, " *
         "excluido de la web); las dos, en los créditos. En «Configuración», la portada, el área y las palabras clave de la ficha.",
         [ok(!isempty(portada) && isfile(joinpath(raiz, portada)), "Portada: $portada", "Falta la portada ([portal] portada)."),
          ok(!isempty(strip(string(d("portal", "area")))) && !isempty(d("portal", "palabras", [])),
             "Área y palabras clave de la ficha.", "Faltan el área o las palabras clave de la ficha.")],
         [enlace("/configuracion", "Configuración →")])

    # 9. Publicar
    remoto = hay_git && git(raiz, "config", "--get", "remote.origin.url")[1] == 0
    web = !isempty(strip(string(d("web", "publicar_en")))) && !isempty(strip(string(d("web", "url"))))
    publicada = isfile(joinpath(raiz, "publicar", ".publicacion"))
    paso("publicar", "Publicar",
         "Las fuentes, en un repositorio PRIVADO; la web, en uno PÚBLICO aparte (GitHub Pages; la primera vez, en GitHub: Settings → " *
         "Pages → «Deploy from a branch», gh-pages). Y la ficha, al portal.",
         [ok(remoto, "Fuentes conectadas con GitHub.", "Las fuentes no tienen repositorio remoto."),
          ok(web, "Repositorio y dirección de la web: $(d("web", "url"))", "Faltan el repositorio de la web o su dirección (Configuración)."),
          ok(publicada, "La web se ha publicado.", "La web no se ha publicado todavía.")],
         [enlace("/publicar", "Publicar →"), enlace("/configuracion", "Configuración →")];
         confirmar = "La ficha está en el portal (o no la quiero allí)")

    # 10. Cerrar
    paso("cerrar", "Cerrar",
         "El panel sin nada desfasado, la bandeja vacía y git limpio. Tus notas de la migración se recortan (de guía de la " *
         "migración a notas del códice), y lo mejorado en el sistema se propaga a los demás códices.",
         vcat(desfasadas === nothing ? Any[] : [ok(desfasadas == 0, "El panel, sin nada desfasado.", "Hay $desfasadas piezas desfasadas en «Estado».")],
              bandeja === nothing ? Any[] : [ok(bandeja == 0, "La bandeja de revisión, vacía.", "Esperan $bandeja elementos en «Revisiones».")],
              git_cambios === nothing ? Any[] : [ok(git_cambios == 0, "Git, limpio.", "Hay $git_cambios ficheros con cambios sin guardar en git.")]),
         [enlace("/", "Estado →"), enlace("/revisiones", "Revisiones →"), enlace("/publicar", "Publicar →")];
         confirmar = "Notas recortadas y migración terminada")

    k = findfirst(p -> !p["hecho"], pasos)
    return objeto("activa" => activa, "latex" => hay_latex(raiz), "terminada" => get(reg, "terminada", ""),
                  "registro" => objeto("documento" => doc, "dividir" => get(reg, "dividir", "capitulos"), "prefijo" => get(reg, "prefijo", ""),
                                       "bloques" => ImportarLatex.bloques_del_libro(raiz), "prueba" => prueba,
                                       "regeneracion_cerrada" => get(reg, "regeneracion_cerrada", "")),
                  "analisis" => an, "pasos" => pasos, "actual" => k === nothing ? length(pasos) : k - 1,
                  "hechos" => count(p -> p["hecho"], pasos), "total" => length(pasos), "tikz" => ImportarLatex.ESTADO)
end

# ── Las órdenes de la página ─────────────────────────────────────────────────────────────────────────────────────────
const PASOS_CONFIRMABLES = ("fuentes", "probar", "importar", "comprobar", "anadir", "publicar", "cerrar")

"Las macros de recuadro como bloques, en libro.toml: `[importar] bloques = { act = \"actividad\" }` (vacío: sin ninguna)."
function poner_bloques!(raiz, bloques::AbstractDict)
    for (k, v) in bloques
        (occursin(r"^[A-Za-z]+$", k) && occursin(r"^[a-z][a-z0-9]*$", v)) ||
            throw(ArgumentError("bloque no válido: $k=$v (la macro o el entorno, solo letras; el tipo de bloque, en minúsculas)"))
    end
    f = joinpath(raiz, "libro.toml")
    lineas = split(replace(read(f, String), "\r\n" => "\n"), '\n')
    nueva = "bloques = { " * join(["$k = \"$v\"" for (k, v) in sort(collect(bloques))], ", ") * " }"
    ini = findfirst(l -> strip(l) == "[importar]", lineas)
    if ini === nothing
        isempty(bloques) && return
        while !isempty(lineas) && isempty(strip(lineas[end])); pop!(lineas); end
        append!(lineas, ["", "[importar]", "# Las macros y entornos de recuadro de LaTeX que se importan como bloques !!! (herramientas/importar/latex.jl)", nueva, ""])
    else
        fin = something(findnext(l -> occursin(r"^\s*\[", l), lineas, ini + 1), length(lineas) + 1)
        k = findfirst(i -> occursin(r"^\s*bloques\s*=", lineas[i]), ini+1:fin-1)
        k === nothing ? insert!(lineas, ini + 1, nueva) : (lineas[ini + k] = nueva)
    end
    escribir_texto(f * ".tmp", join(lineas, '\n'))
    reemplazar_fichero(f * ".tmp", f)
end

"Añade LaTeX/* a lo que no se publica (`[web] excluir`)."
function excluir_latex!(raiz)
    excl = String.(dato(configuracion_libro(raiz), "web", "excluir", String[]))
    any(x -> occursin(r"^LaTeX/\*{1,2}$", x), excl) && return
    EditarConfiguracion.escribir(raiz, EditarConfiguracion.validar(Dict("web" => Dict("excluir" => vcat(excl, ["LaTeX/*"])))))
end

function opciones_de(reg)
    dividir = get(reg, "dividir", "capitulos")
    dividir in ("capitulos", "secciones", "no") || (dividir = "capitulos")
    return dividir, String(get(reg, "prefijo", ""))
end

function editar(raiz, orden)
    a = String(get(orden, "accion", ""))
    reg = leer(raiz)
    if a == "empezar"
        hay_latex(raiz) || throw(ArgumentError("no hay carpeta LaTeX/ con las fuentes en el códice"))
        reg["documento"] = documento(raiz, reg)
        guardar(raiz, reg)
    elseif a in ("confirmar", "desconfirmar")
        p = String(get(orden, "paso", ""))
        p in PASOS_CONFIRMABLES || throw(ArgumentError("paso no válido: $p"))
        a == "confirmar" ? (reg["confirmados"][p] = ahora()) : delete!(reg["confirmados"], p)
        p == "cerrar" && (a == "confirmar" ? (reg["terminada"] = ahora()) : delete!(reg, "terminada"))
        guardar(raiz, reg)
    elseif a == "opciones"
        doc = String(get(orden, "documento", reg["documento"]))
        isempty(doc) || (startswith(doc, LATEX * "/") && endswith(lowercase(doc), ".tex") && !occursin("..", doc) &&
                         isfile(joinpath(raiz, doc))) || throw(ArgumentError("documento no válido: $doc"))
        dividir = String(get(orden, "dividir", "capitulos"))
        dividir in ("capitulos", "secciones", "no") || throw(ArgumentError("dividir: capitulos, secciones o no"))
        prefijo = strip(String(get(orden, "prefijo", "")))
        occursin(r"^([A-Za-z][A-Za-z0-9_]{0,19})?$", prefijo) || throw(ArgumentError("prefijo: letras sin tilde, números y «_»"))
        reg["documento"], reg["dividir"], reg["prefijo"] = doc, dividir, prefijo
        if haskey(orden, "bloques")
            b = Dict{String, String}()
            for x in split(String(orden["bloques"]), r"[,;\s]+"; keepempty = false)
                occursin('=', x) || throw(ArgumentError("bloques: macro=tipo, separados por comas (p. ej. act=actividad)"))
                k, v = split(x, '='; limit = 2)
                b[strip(k, '\\')] = v
            end
            poner_bloques!(raiz, b)
        end
        guardar(raiz, reg)
    elseif a == "excluir_latex"
        excluir_latex!(raiz)
    elseif a == "probar"
        doc = documento(raiz, reg)
        isempty(doc) && throw(ArgumentError("no se encuentra el documento principal"))
        dividir, _ = opciones_de(reg)
        r = ImportarLatex.probar(joinpath(raiz, doc); dividir, bloques = ImportarLatex.bloques_del_libro(raiz))
        reg["prueba"] = objeto("fecha" => ahora(), "capitulos" => length(r["capitulos"]),
                               "titulos" => [x["titulo"] for x in r["capitulos"]], "informe" => r["informe"])
        guardar(raiz, reg)
        return objeto("ok" => true, "prueba" => r)
    elseif a == "importar"
        isempty(get(reg, "capitulos", [])) || throw(ArgumentError("el libro ya está importado: para rehacer los textos, «Regenerar»"))
        doc = documento(raiz, reg)
        isempty(doc) && throw(ArgumentError("no se encuentra el documento principal"))
        dividir, prefijo = opciones_de(reg)
        r = ImportarLatex.importar(raiz, joinpath(raiz, doc); dividir, prefijo, segundo_plano = true)
        reg["documento"] = doc
        reg["capitulos"] = [objeto("carpeta" => x["carpeta"]) for x in r["capitulos"]]
        reg["importado"] = ahora()
        guardar(raiz, reg)
        return r
    elseif a == "regenerar"
        isempty(get(reg, "regeneracion_cerrada", "")) || throw(ArgumentError("la regeneración está cerrada: los textos ya se arreglan a mano"))
        caps = [String(x["carpeta"]) for x in get(reg, "capitulos", [])]
        isempty(caps) && throw(ArgumentError("todavía no se ha importado"))
        dividir, _ = opciones_de(reg)
        r = ImportarLatex.regenerar(raiz, joinpath(raiz, documento(raiz, reg)), caps; dividir, segundo_plano = true)
        reg["regenerado"] = ahora()
        delete!(reg, "comprobacion")               # (las páginas han cambiado: hay que comprobarlas otra vez)
        guardar(raiz, reg)
        return r
    elseif a == "cerrar_regeneracion"
        reg["regeneracion_cerrada"] = ahora()
        guardar(raiz, reg)
    else
        throw(ArgumentError("acción desconocida: $a"))
    end
    return objeto("ok" => true)
end

"Al acabar la tarea «Comprobar las páginas» sin filtro (todas): su resultado (0, sin avisos; 1, con avisos)."
function apuntar_comprobacion(raiz, codigo)
    isfile(registro_ruta(raiz)) || return
    codigo in (0, 1) || return
    reg = leer(raiz)
    reg["comprobacion"] = objeto("fecha" => ahora(), "codigo" => codigo)
    guardar(raiz, reg)
end

"""
    preparar(destino, origen) -> String

Para el Scriptorium, tras crear un códice nuevo (sin ejemplos) a partir de un libro en LaTeX: COPIA la carpeta `origen`
(las fuentes; nunca se mueven ni se cambian) a `destino/LaTeX/`, la excluye de la web, empieza el registro de la migración
y lo guarda todo en git como «las fuentes, tal cual». Devuelve el documento principal.
"""
function preparar(destino, origen)
    isdir(origen) || throw(ArgumentError("no existe la carpeta de las fuentes: $origen"))
    any(f -> endswith(lowercase(f), ".tex"), (f for (_, _, fs) in walkdir(origen) for f in fs)) ||
        throw(ArgumentError("en $origen no hay ningún .tex"))
    tam = sum(filesize(joinpath(d, f)) for (d, _, fs) in walkdir(origen) for f in fs; init = 0)
    tam > 1_000_000_000 && throw(ArgumentError("las fuentes ocupan más de 1 GB: copia a mano solo lo que haga falta"))
    lat = joinpath(destino, LATEX)
    ispath(lat) && throw(ArgumentError("ya hay una carpeta LaTeX/ en el códice"))
    mkpath(lat)
    for (d, dirs, fs) in walkdir(origen)
        filter!(x -> !(x in (".git", ".svn")), dirs)
        for f in fs
            o = joinpath(d, f)
            dst = joinpath(lat, relpath(o, origen))
            mkpath(dirname(dst))
            cp(o, dst)
        end
    end
    excluir_latex!(destino)
    reg = leer(destino)
    reg["documento"] = documento(destino, reg)
    guardar(destino, reg)
    return reg["documento"]
end

end # module
