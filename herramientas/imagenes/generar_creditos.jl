#=
generar_creditos.jl — los créditos VISIBLES de las imágenes ajenas, a partir del registro (en Julia desde
PLAN_SISTEMA_JULIA.md, F3: hace lo mismo que generar_creditos.py)

    julia --project=Julia/Servidor herramientas/imagenes/generar_creditos.jl        (desde la raíz)

Lee img/creditos.json y, para cada imagen que hay que atribuir (accion "atribuir", o de origen ajeno con autor o licencia
anotados), escribe:

  - img/creditos.js: window.LIBRO_CREDITOS = {ruta: {autor, fuente, licencia, url_licencia}}. Lo lee md/creditos.js en
    cada página: pone «Imagen: autor · licencia» bajo la imagen (en su leyenda, si la tiene) y en su texto emergente.
  - LICENCIA.md: la lista de las imágenes de terceros, por página, entre las marcas <!-- creditos:inicio --> y
    <!-- creditos:fin --> (lo de fuera no se toca).

Lo llaman solos aplicar_cambios y editar (el panel), así que normalmente no hace falta ejecutarlo a mano. Avisa de las
imágenes a atribuir a las que les falta el autor o la licencia. Desde Julia: `GenerarCreditos.principal(raiz; io)`.
=#
isdefined(Main, :Comun) || Base.include(Main, joinpath(@__DIR__, "..", "comun", "Comun.jl"))

module GenerarCreditos

using Main.Comun
using Main.Comun.Idioma: t
import Main.Comun.Idioma

const INICIO, FIN = "<!-- creditos:inicio -->", "<!-- creditos:fin -->"

"La página de la licencia, si es una de Creative Commons o el dominio público CC0 (en el idioma del códice)."
function url_licencia(licencia)
    l = uppercase(licencia)
    startswith(l, "CC0") && return "https://creativecommons.org/publicdomain/zero/1.0/deed." * Idioma.idioma()
    m = match(r"^CC (BY(?:-NC)?(?:-SA|-ND)?) (\d\.\d)(?: ([A-Z]{2}))?", l)
    if m !== nothing
        return "https://creativecommons.org/licenses/$(lowercase(m[1]))/$(m[2])/" * (m[3] === nothing ? "" : lowercase(m[3]) * "/") * "deed." * Idioma.idioma()
    end
    startswith(l, "MIT") && return "https://opensource.org/license/mit"
    return ""
end

"Un párrafo en líneas de hasta `ancho` caracteres (palabra a palabra), como se escribe en LICENCIA.md."
function partir(texto, ancho = 100)
    lineas, linea = String[], ""
    for p in split(texto)
        if isempty(linea)
            linea = p
        elseif length(linea) + 1 + length(p) <= ancho
            linea *= " " * p
        else
            push!(lineas, linea); linea = p
        end
    end
    isempty(linea) || push!(lineas, linea)
    return lineas
end

a_atribuir(e) = get(e, "accion", nothing) == "atribuir" ||
                (get(e, "origen", nothing) in ("ajena", "ajena_libre") && (verdadero(get(e, "autor", nothing)) || verdadero(get(e, "licencia", nothing))))

function principal(raiz = RAIZ_SISTEMA; io = stdout)
    Idioma.cargar!(raiz)      # (la lista de LICENCIA.md es del códice: en su idioma)
    registro = leer_json(joinpath(raiz, "img", "creditos.json"))
    creditos, incompletas = Pair{String, Any}[], String[]
    for (ruta, e) in registro
        (!a_atribuir(e) || verdadero(get(e, "sin_uso", nothing))) && continue
        autor, licencia = strip(get(e, "autor", "")), strip(get(e, "licencia", ""))
        (isempty(autor) || isempty(licencia)) && push!(incompletas, ruta)
        fuente = strip(get(e, "fuente", ""))
        push!(creditos, ruta => objeto("autor" => autor, "fuente" => startswith(fuente, "http") ? fuente : "",
                                       "licencia" => licencia, "url_licencia" => url_licencia(licencia),
                                       "paginas" => get(e, "paginas", [])))
    end

    # 1. img/creditos.js (sin las páginas: la página ya sabe dónde está)
    datos = Objeto()
    for (r, c) in sort(creditos; by = first)
        datos[r] = objeto([k => v for (k, v) in c if k != "paginas"]...)
    end
    escribir_texto(joinpath(raiz, "img", "creditos.js"),
                   "// Créditos de las imágenes de terceros. NO EDITAR: lo genera\n" *
                   "// herramientas/imagenes/generar_creditos.jl a partir de img/creditos.json\n" *
                   "window.LIBRO_CREDITOS = " * json_texto(datos; sangria = 1) * ";\n")

    # 2. LICENCIA.md: la lista, por página
    por_pagina = Dict{String, Vector{Any}}()
    for (ruta, c) in creditos, p in (isempty(c["paginas"]) ? [t("(sin página)")] : c["paginas"])
        push!(get!(por_pagina, p, Any[]), (ruta, c))
    end
    lineas = [INICIO, "", "### " * t("Imágenes de terceros"), "",
              partir(t("Las imágenes que no son del autor, con su autoría, su fuente y su licencia (la misma información aparece bajo cada imagen en la página). Las demás figuras son propias: muchas se generan con los scripts `img/figuras.jl` de cada tema, con las librerías del libro. Esta lista la genera `herramientas/imagenes/generar_creditos.jl` a partir de `img/creditos.json`."))..., ""]
    for pagina in sort(collect(keys(por_pagina)))
        append!(lineas, ["**$pagina**", ""])
        for (ruta, c) in sort(por_pagina[pagina]; by = first)
            autor = isempty(c["autor"]) ? t("autor sin identificar") : c["autor"]
            enlace = replace(c["fuente"], "(" => "%28", ")" => "%29")     # los paréntesis romperían el enlace
            autor = isempty(c["fuente"]) ? autor : "[$autor]($enlace)"
            lic = isempty(c["licencia"]) ? t("licencia sin comprobar") : c["licencia"]
            lic = isempty(c["url_licencia"]) ? lic : "[$lic]($(c["url_licencia"]))"
            push!(lineas, "- `$(basename(ruta))`: $autor · $lic")
        end
        push!(lineas, "")
    end
    push!(lineas, FIN)
    bloque = join(lineas, "\n")
    licencia = joinpath(raiz, "LICENCIA.md")
    texto, salto = leer_texto(licencia)
    a, b = findfirst(INICIO, texto), findfirst(FIN, texto)
    texto = a !== nothing && b !== nothing ? texto[1:prevind(texto, first(a))] * bloque * texto[nextind(texto, last(b)):end] :
                                             rstrip(texto, '\n') * "\n\n" * bloque * "\n"
    escribir_texto(licencia, texto; fin = salto)

    println(io, ta("{n} imágenes con crédito visible (img/creditos.js, LICENCIA.md)"; n = length(creditos)))
    isempty(incompletas) || println(io, "  ", ta("sin autor o sin licencia ({n}): {rutas}"; n = length(incompletas), rutas = join(incompletas, ", ")))
    return length(creditos)
end

main(args) = (principal(); 0)

end # module GenerarCreditos

abspath(PROGRAM_FILE) == (@__FILE__) && exit(GenerarCreditos.main(ARGS))
