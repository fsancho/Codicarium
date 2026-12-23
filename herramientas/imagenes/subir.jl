#=
subir.jl — AÑADIR UNA IMAGEN a un capítulo desde el editor del panel (página «Escribir», botón «Imagen»; PLAN.md §3,
fase 2): guarda el fichero en Temas/<capítulo>/img/ (o en el img/ junto a otra página del códice: la portada, las de
«Recursos»…; herramientas/comun/paginas.jl) y lo apunta en el registro de créditos (img/creditos.json) con lo
que ha dicho el autor (de quién es, de dónde sale, con qué licencia), revisado: es su declaración (CONVENCIONES §5:
cada imagen en el registro; las ajenas, de licencia comprobada). Después pone al día los créditos visibles.

Desde el panel: `SubirImagen.subir(raiz, datos)` y `SubirImagen.del_capitulo(raiz, carpeta)` (las que ya tiene).
`datos`: {carpeta, nombre, datos (el fichero en base64), tipo, origen, autor, fuente, licencia, nota}.
=#
isdefined(Main, :Comun) || Base.include(Main, joinpath(@__DIR__, "..", "comun", "Comun.jl"))
isdefined(Main, :GenerarCreditos) || Base.include(Main, joinpath(@__DIR__, "generar_creditos.jl"))

module SubirImagen

using Main.Comun
import Main.GenerarCreditos
using JSON, Base64, Unicode

struct ErrorImagen <: Exception
    mensaje::String
end
Base.showerror(io::IO, e::ErrorImagen) = print(io, e.mensaje)

const EXTENSIONES = Set([".png", ".jpg", ".jpeg", ".gif", ".webp", ".svg"])
const MAXIMO = 15 * 1024 * 1024                 # (una imagen de un libro no necesita más; y el repositorio lo agradece)
const TIPOS = Set(["infografia", "retrato", "foto", "grafica", "diagrama", "animacion", "figura_libro", "captura", "logo",
                   "ilustracion", "otro"])
const ORIGENES = Set(["propia", "propia_notebooklm", "ajena_libre", "ajena"])

"(la carpeta de la página, desde la raíz y con «/»; la página): `Temas/<capítulo>` o la de otra página del códice."
function pagina_y_carpeta(raiz, carpeta)
    rel = try ruta_pagina(raiz, carpeta) catch
        throw(ErrorImagen(ta("nombre de capítulo no válido: {carpeta}"; carpeta = carpeta)))
    end
    isfile(joinpath(raiz, rel)) || throw(ErrorImagen(ta("no existe el capítulo {carpeta}"; carpeta = carpeta)))
    d = dirname(rel)
    return isempty(d) ? "" : d * "/", rel
end

"Un nombre de fichero seguro: sin tildes ni espacios, solo letras, números, «_», «-» y «.», con su extensión en minúsculas."
function nombre_seguro(nombre)
    base, ext = splitext(basename(String(nombre)))
    ext = lowercase(ext)
    ext in EXTENSIONES || throw(ErrorImagen(ta("tipo de imagen no admitido ({extension}): PNG, JPG, GIF, WebP o SVG"; extension = ext)))
    base = Unicode.normalize(base; stripmark = true)
    base = replace(base, r"\s+" => "_", r"[^A-Za-z0-9_\-.]" => "", r"_+" => "_")
    base = strip(base, ['_', '.', '-'])
    isempty(base) && (base = "imagen")
    return first(base, 80) * (ext == ".jpeg" ? ".jpg" : ext)
end

"El primer nombre libre en la carpeta: figura.png, figura-2.png, figura-3.png…"
function libre(dir, nombre)
    base, ext = splitext(nombre)
    candidato, i = nombre, 1
    while isfile(joinpath(dir, candidato))
        i += 1
        candidato = "$base-$i$ext"
    end
    return candidato
end

"¿Los primeros bytes son de una imagen de ese tipo? (no basta con la extensión)"
function parece_imagen(bytes, ext)
    empieza(firma) = length(bytes) >= length(firma) && bytes[1:length(firma)] == firma
    ext == ".png" && return empieza(UInt8[0x89, 0x50, 0x4e, 0x47])
    ext == ".jpg" && return empieza(UInt8[0xff, 0xd8, 0xff])
    ext == ".gif" && return empieza(Vector{UInt8}("GIF8"))
    ext == ".webp" && return length(bytes) > 12 && bytes[1:4] == Vector{UInt8}("RIFF") && bytes[9:12] == Vector{UInt8}("WEBP")
    if ext == ".svg"
        t = String(bytes[1:min(end, 2000)])
        occursin(r"<script|on[a-z]+\s*="i, String(bytes)) && throw(ErrorImagen(ta("el SVG lleva código (script u on…=): no se admite")))
        return occursin("<svg", t)
    end
    return false
end

"""
Guarda la imagen y la registra. Devuelve {ruta (desde la raíz), relativa (desde la página: ./img/…), nombre}.
"""
function subir(raiz, datos)
    base, pagina = pagina_y_carpeta(raiz, String(get(datos, "carpeta", "")))
    dir = joinpath(raiz, base * "img")
    nombre = nombre_seguro(get(datos, "nombre", ""))
    bytes = try base64decode(String(get(datos, "datos", ""))) catch; throw(ErrorImagen(ta("el fichero no ha llegado bien"))) end
    isempty(bytes) && throw(ErrorImagen(ta("el fichero está vacío")))
    length(bytes) > MAXIMO && throw(ErrorImagen(ta("la imagen pasa de 15 MB: redúcela antes de añadirla")))
    parece_imagen(bytes, splitext(nombre)[2]) ||
        throw(ErrorImagen(ta("el fichero no parece una imagen {tipo}"; tipo = uppercase(splitext(nombre)[2][2:end]))))
    # lo que dice el autor
    origen = String(get(datos, "origen", ""))
    origen in ORIGENES || throw(ErrorImagen(ta("di de quién es la imagen (tuya o de otra persona)")))
    tipo = String(get(datos, "tipo", "otro"))
    tipo in TIPOS || (tipo = "otro")
    campo(k) = String(strip(texto_python(get(datos, k, ""))))
    autor, fuente, licencia = campo("autor"), campo("fuente"), campo("licencia")
    if startswith(origen, "ajena")
        (isempty(autor) || isempty(fuente) || isempty(licencia)) &&
            throw(ErrorImagen(ta("una imagen de otra persona necesita su autor, de dónde sale (dirección o referencia) y su licencia")))
    end
    # el fichero (nunca encima de otro) …
    mkpath(dir)
    nombre = libre(dir, nombre)
    destino = joinpath(dir, nombre)
    write(destino * ".tmp", bytes)
    reemplazar_fichero(destino * ".tmp", destino)
    # … y su entrada en el registro (con el orden de campos de inventario.jl)
    ruta = base * "img/$nombre"
    fichero = joinpath(raiz, "img", "creditos.json")
    registro = isfile(fichero) ? leer_json(fichero) : Objeto()
    registro[ruta] = objeto("tipo" => tipo, "origen" => origen, "autor" => startswith(origen, "propia") && isempty(autor) ?
                                string(dato(configuracion_libro(raiz), "libro", "autor", "")) : autor,
                            "fuente" => fuente, "licencia" => licencia,
                            "accion" => startswith(origen, "propia") ? "mantener" : "atribuir", "nota" => campo("nota"),
                            "revisado" => true, "paginas" => [pagina], "contexto" => Any[])
    mkpath(dirname(fichero))
    escribir_texto(fichero * ".tmp", json_texto(registro; sangria = 1) * "\n")
    reemplazar_fichero(fichero * ".tmp", fichero)
    try GenerarCreditos.principal(raiz; io = devnull) catch end     # (los créditos visibles: si fallan, la imagen ya está)
    return objeto("ruta" => ruta, "relativa" => "./img/$nombre", "nombre" => nombre)
end

"Las imágenes que ya tiene un capítulo (en su img/): [{nombre, relativa, registrada, origen}]."
function del_capitulo(raiz, carpeta)
    base, _ = pagina_y_carpeta(raiz, carpeta)
    dir = joinpath(raiz, base * "img")
    isdir(dir) || return Any[]
    fichero = joinpath(raiz, "img", "creditos.json")
    registro = isfile(fichero) ? leer_json(fichero) : Objeto()
    res = Any[]
    for f in sort(readdir(dir))
        lowercase(splitext(f)[2]) in EXTENSIONES || continue
        e = get(registro, base * "img/$f", nothing)
        push!(res, objeto("nombre" => f, "relativa" => "./img/$f", "registrada" => e !== nothing,
                          "origen" => e === nothing ? "" : string(get(e, "origen", ""))))
    end
    return res
end

end # module
