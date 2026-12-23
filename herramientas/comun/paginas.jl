# paginas.jl — LAS PÁGINAS QUE ESCRIBE EL AUTOR (dentro del módulo Comun): los capítulos (Temas/<carpeta>/index.html) y
# las OTRAS páginas de markdeep del códice, las que no son capítulos: la portada, las de «Recursos» (los ejercicios
# propuestos, «Empieza aquí», los proyectos…), las de los cursos… Las edita el autor desde el panel («Contenido» →
# «Otras páginas» y «Escribir») igual que un capítulo.
#
# Las herramientas del editor identifican una página por lo que el panel llama su «carpeta»: el nombre de la carpeta de
# Temas/ si es un capítulo (`Busqueda`), o la RUTA de la página desde la raíz si es otra (`Compl/Ejercicios/index.html`,
# `Julia/empieza.html`). `ruta_pagina` pasa de una cosa a la otra, y comprueba que la ruta es de verdad una de esas
# páginas (nada fuera del códice, nada del sistema).

# (lo que no es del autor, o no se escribe a mano: el sistema, lo que se genera, lo retirado; y Temas/, que son los
#  capítulos y van aparte)
const CARPETAS_NO_PAGINAS = Set(["Temas", "md", "herramientas", "Mapa", "publicar", "descargas", "portal", "biblioteca",
                                 "pruebas", "diseno", "node_modules", "Bibliografia", "img"])

"¿Parece una página de markdeep del códice? (carga md/tema.js y tiene la línea con <plaintext>)"
function pagina_markdeep(fichero)
    isfile(fichero) || return false
    cabeza = String(open(io -> read(io, 2000), fichero))
    return occursin("md/tema.js", cabeza) && occursin(r"<plaintext>"i, cabeza)
end

"¿Es `rel` (una ruta desde la raíz, con «/») una de las otras páginas del códice?"
function es_otra_pagina(raiz, rel::AbstractString)
    (endswith(lowercase(rel), ".html") && !startswith(rel, "/") && !occursin('\\', rel) && !occursin(':', rel)) || return false
    partes = split(rel, '/')
    any(p -> isempty(p) || p in (".", "..") || startswith(p, "_") || startswith(p, "."), partes) && return false
    length(partes) > 1 && (partes[1] in CARPETAS_NO_PAGINAS || (partes[1] == "Julia" && get(partes, 2, "") == "Servidor")) && return false
    return pagina_markdeep(joinpath(raiz, partes...))
end

"""
    ruta_pagina(raiz, carpeta) -> String

La ruta, desde la raíz, de la página que el editor llama `carpeta`: `Temas/<carpeta>/index.html` si es el nombre de un
capítulo (no comprueba que exista); la misma ruta si es la de otra página del códice. Si no es ninguna de las dos, un
error.
"""
function ruta_pagina(raiz, carpeta::AbstractString)
    occursin(r"^[A-Za-z0-9_][A-Za-z0-9_.\-]*$", carpeta) && !occursin("..", carpeta) && !endswith(lowercase(carpeta), ".html") &&
        return "Temas/$carpeta/index.html"
    es_otra_pagina(raiz, carpeta) && return String(carpeta)
    error(ta("no es un capítulo ni una página del códice: {carpeta}"; carpeta = carpeta))
end

"El título de una página de markdeep (su «# »), o nada."
function titulo_pagina(fichero)
    # (con open…do, que lo cierra siempre: `eachline(fichero)` lo deja ABIERTO si se sale antes del final, y en Windows
    #  un fichero abierto no se puede reemplazar al guardar)
    open(fichero) do io
        dentro = false
        for l in eachline(io)
            dentro || (occursin(r"<plaintext>"i, l) && (dentro = true); continue)
            startswith(l, "# ") && return titulo_sin_nivel(strip(l[3:end]))
        end
        return nothing
    end
end

"Las páginas a las que lleva la sección «Recursos» de la portada (el bloque `<div class=\"recursos\">`), en su orden."
function paginas_recursos(raiz)
    f = joinpath(raiz, "index.html")
    isfile(f) || return String[]
    m = match(r"<div class=\"recursos\">(.*?)</div>\s*$"ms, read(f, String))
    m === nothing && return String[]
    res = String[]
    for h in eachmatch(r"href=\"([^\"]+)\"", m[1])
        r = replace(h[1], r"[#?].*$" => "", r"^\./" => "")
        (isempty(r) || occursin("://", r) || startswith(r, "/")) && continue
        r = replace(r, "%20" => " ")
        endswith(r, "/") && (r *= "index.html")
        !endswith(lowercase(r), ".html") && isdir(joinpath(raiz, r)) && (r *= "/index.html")
        r in res || push!(res, r)
    end
    return res
end

"""
    otras_paginas(raiz) -> [{ruta, titulo, recurso}]

Las páginas de markdeep del códice que no son capítulos: la portada, las de «Recursos» (en su orden; `recurso` = true)
y las demás (por su ruta). Se buscan fuera de las carpetas del sistema y de lo retirado.
"""
function otras_paginas(raiz)
    encontradas = String[]
    function buscar(dir, rel, nivel)
        nivel > 5 && return
        for n in sort(readdir(dir))
            (startswith(n, ".") || startswith(n, "_")) && continue
            r = isempty(rel) ? n : rel * "/" * n
            p = joinpath(dir, n)
            if isdir(p) && !islink(p)
                (nivel == 0 && n in CARPETAS_NO_PAGINAS) || r == "Julia/Servidor" || buscar(p, r, nivel + 1)
            elseif endswith(lowercase(n), ".html") && es_otra_pagina(raiz, r)
                push!(encontradas, r)
            end
        end
    end
    buscar(raiz, "", 0)
    recursos = [r for r in paginas_recursos(raiz) if r in encontradas]
    orden = vcat(filter(==("index.html"), encontradas), recursos, filter(r -> r != "index.html" && !(r in recursos), encontradas))
    return [objeto("ruta" => r, "titulo" => r == "index.html" ? ta("Portada") :
                                          something(titulo_pagina(joinpath(raiz, r)), r),
                   "recurso" => r in recursos) for r in orden]
end
