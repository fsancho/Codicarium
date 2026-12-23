#=
primeros_pasos.jl — LOS PRIMEROS PASOS de un códice, para la tarjeta de la página «Estado» del panel (PLAN.md §3, fase 3:
el tutorial dentro del panel, para el primer día). Cada paso se marca SOLO, por lo que ya tiene el códice (no se guarda
nada aparte):
  1. un capítulo propio: alguno que no sea el de ejemplo, o el de ejemplo ya cambiado (sin contar su cabecera ni la
     lista de referencias, que reescriben las herramientas);
  2. una imagen: alguna en el registro de créditos (img/creditos.json) que no sea de las del códice de ejemplo;
  3. una versión guardada: algún commit que no sea de los automáticos (crear el códice, la primera puesta al día, poner
     al día el sistema);
  4. conectado con GitHub: tiene repositorio remoto (origin);
  5. publicado: la rama gh-pages en GitHub, o al menos publicar/ preparada.
Un códice que ya los ha dado todos no enseña la tarjeta. Mientras el códice no tenga ningún capítulo propio (solo los de
ejemplo), la tarjeta es la BIENVENIDA: completa (cada paso con su explicación, cómo está organizado el panel y, si el
códice lo tiene, el capítulo de muestra) y no se puede ocultar.

Desde el panel: `PrimerosPasos.estado(raiz)` → {pasos: [{id, titulo, hecho, que, enlace, rotulo}], hechos, total,
bienvenida, muestrario} (muestrario: la carpeta del capítulo de muestra del códice de ejemplo, si lo tiene; si no, "").
=#
isdefined(Main, :Comun) || Base.include(Main, joinpath(@__DIR__, "..", "comun", "Comun.jl"))
isdefined(Main, :Plantilla) || Base.include(Main, joinpath(@__DIR__, "..", "nuevo_libro", "plantilla.jl"))

module PrimerosPasos

using Main.Comun
import Main.Comun.Idioma
using Main.Plantilla

function git(raiz, args...)
    salida = IOBuffer()
    p = run(pipeline(Cmd(`git -C $raiz $args`; ignorestatus = true); stdout = salida, stderr = devnull))
    return p.exitcode, String(strip(String(take!(salida))))
end

"El texto de un capítulo que cuenta para saber si ha cambiado: sin la cabecera, sin la línea de las referencias, sin espacios."
cuerpo(p) = cuerpo_de(read(p, String))
function cuerpo_de(texto)
    t = replace(texto, "\r\n" => "\n")
    i = findfirst(r"<plaintext>[^\n]*\n"i, t)
    t = i === nothing ? t : t[last(i) + 1:end]
    t = join(filter(l -> !occursin("class=\"referencias\"", l), split(t, '\n')), "\n")
    return replace(t, r"\s+" => " ")
end

"¿Es `texto` la plantilla con sus huecos ({{librerias}}…, que nuevo_libro.jl rellena al crear el códice) rellenados?"
function igual_a_plantilla(texto, plantilla)
    trozos = split(plantilla, r"\{\{\w+\}\}")
    esc(s) = replace(s, r"([\\.^$|?*+()\[\]{}])" => s"\\\1")
    return occursin(Regex("^" * join(esc.(trozos), ".*?") * "\$", "s"), texto)
end

"""
El capítulo `c` de la plantilla tal como lo escribió nuevo_libro.jl en un códice de `idioma` (plantilla.jl: su
variante, sus textos {{t:…}} y sus nombres), con los datos del autor como huecos {{dato}}; `nothing` si no viene de la
plantilla.
"""
function capitulo_de_plantilla(raiz, c, idioma, pares)
    original = original_de(c, pares)
    for d in (first(first(lenguajes_codigo(raiz))) == "javascript" ? "esqueleto_javascript" : "esqueleto", "ejemplo")
        f = fichero_de_plantilla(joinpath(raiz, "herramientas", "nuevo_libro", d, "Temas", original), "index.html", idioma)
        f === nothing && continue
        # (los huecos de los textos, {librerias}, también como huecos)
        texto = replace(traducir_textos(read(f, String), Dict{String, String}()), r"(?<!\{)\{(\w+)\}(?!\})" => s"{{\1}}")
        return renombrar(texto, pares)
    end
    return nothing
end

"¿Tiene el códice un capítulo propio? (uno que no viene con el códice nuevo, o uno de esos ya cambiado)"
function capitulo_propio(raiz)
    temas = joinpath(raiz, "Temas")
    isdir(temas) || return false
    idioma = Idioma.cargar!(raiz)
    pares = nombres(idioma)
    for c in readdir(temas)
        p = joinpath(temas, c, "index.html")
        isfile(p) || continue
        plantilla = capitulo_de_plantilla(raiz, c, idioma, pares)
        plantilla === nothing && return true
        igual_a_plantilla(cuerpo(p), cuerpo_de(plantilla)) || return true
    end
    return false
end

"La carpeta del capítulo de muestra del códice de ejemplo (herramientas/nuevo_libro/ejemplo/Temas/), en español."
const MUESTRARIO = "Muestrario"

const AUTOMATICOS = r": libro nuevo \(sistema \+ esqueleto\)$|^Libro nuevo, puesto al día$|^Sistema al día|^Versión guardada antes de poner al día"

function estado(raiz = RAIZ_SISTEMA)
    hay_git = isdir(joinpath(raiz, ".git"))
    creditos = joinpath(raiz, "img", "creditos.json")
    # (las imágenes que trae el códice de ejemplo no cuentan)
    del_ejemplo = joinpath(raiz, "herramientas", "nuevo_libro", "ejemplo", "img", "creditos.json")
    pares = nombres(Idioma.idioma_del_libro(raiz))
    ajenas = isfile(del_ejemplo) ? Set(renombrar(k, pares) for k in keys(leer_json(del_ejemplo))) : Set{String}()
    imagen = isfile(creditos) && any(k -> !(k in ajenas), keys(leer_json(creditos)))
    _, asuntos = hay_git ? git(raiz, "log", "--format=%s", "-n", "200") : (1, "")
    version = any(a -> !isempty(a) && !occursin(AUTOMATICOS, a), split(asuntos, '\n'))
    remoto = hay_git && git(raiz, "config", "--get", "remote.origin.url")[1] == 0
    publicado = isfile(joinpath(raiz, "publicar", ".publicacion")) ||
                (remoto && git(raiz, "rev-parse", "--verify", "-q", "refs/remotes/origin/gh-pages")[1] == 0)
    pasos = [
        objeto("id" => "capitulo", "titulo" => ta("Escribe tu primer capítulo"), "hecho" => capitulo_propio(raiz),
               "que" => ta("Cambia el capítulo de ejemplo por el tuyo, o crea uno nuevo («＋ Capítulo nuevo»), en «Contenido». El ✎ de cada capítulo lo abre para escribir: el texto y, al lado, cómo se verá."),
               "enlace" => "/contenido", "rotulo" => ta("Contenido →")),
        objeto("id" => "imagen", "titulo" => ta("Añade una imagen"), "hecho" => imagen,
               "que" => ta("Al escribir un capítulo (✎ en «Contenido»), el botón «Imagen»: se guarda en el capítulo y se apunta de quién es (sus créditos)."),
               "enlace" => "/escribir", "rotulo" => ta("Escribir →")),
        objeto("id" => "version", "titulo" => ta("Guarda una versión"), "hecho" => version,
               "que" => ta("Al escribir un capítulo, «Guardar versión…»: una copia de todo el códice tal como está, a la que podrás volver desde «Historial»."),
               "enlace" => "/escribir", "rotulo" => ta("Escribir →")),
        objeto("id" => "github", "titulo" => ta("Conéctalo con GitHub"), "hecho" => remoto,
               "que" => ta("Una copia en internet de tu códice (y lo que permite publicarlo gratis). En «Publicar», «Conectar con GitHub»."),
               "enlace" => "/publicar#repositorio", "rotulo" => ta("Publicar →")),
        objeto("id" => "publicar", "titulo" => ta("Publícalo"), "hecho" => publicado,
               "que" => ta("En «Publicar»: en GitHub Pages con un botón, o preparando la carpeta para tu propio servidor."),
               "enlace" => "/publicar", "rotulo" => ta("Publicar →"))]
    muestra = renombrar(MUESTRARIO, pares)          # (con su nombre en el idioma del códice)
    muestrario = isfile(joinpath(raiz, "Temas", muestra, "index.html")) ? muestra : ""
    return objeto("pasos" => pasos, "hechos" => count(p -> p["hecho"], pasos), "total" => length(pasos),
                  "bienvenida" => !pasos[1]["hecho"], "muestrario" => muestrario)
end

end # module
