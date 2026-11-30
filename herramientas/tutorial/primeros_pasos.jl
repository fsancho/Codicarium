#=
primeros_pasos.jl — LOS PRIMEROS PASOS de un libro, para la tarjeta de la página «Estado» del panel (PLAN.md §3, fase 3:
el tutorial dentro del panel, para el primer día). Cada paso se marca SOLO, por lo que ya tiene el libro (no se guarda
nada aparte):
  1. un capítulo propio: alguno que no sea el de ejemplo, o el de ejemplo ya cambiado (sin contar su cabecera ni la
     lista de referencias, que reescriben las herramientas);
  2. una imagen: alguna en el registro de créditos (img/creditos.json);
  3. una versión guardada: algún commit que no sea de los automáticos (crear el libro, la primera puesta al día, poner
     al día el sistema);
  4. conectado con GitHub: tiene repositorio remoto (origin);
  5. publicado: la rama gh-pages en GitHub, o al menos publicar/ preparada.
Un libro que ya los ha dado todos no enseña la tarjeta.

Desde el panel: `PrimerosPasos.estado(raiz)` → {pasos: [{id, titulo, hecho, que, enlace, rotulo}], hechos, total}.
=#
isdefined(Main, :Comun) || Base.include(Main, joinpath(@__DIR__, "..", "comun", "Comun.jl"))

module PrimerosPasos

using Main.Comun

function git(raiz, args...)
    salida = IOBuffer()
    p = run(pipeline(Cmd(`git -C $raiz $args`; ignorestatus = true); stdout = salida, stderr = devnull))
    return p.exitcode, String(strip(String(take!(salida))))
end

"El texto de un capítulo que cuenta para saber si ha cambiado: sin la cabecera, sin la línea de las referencias, sin espacios."
function cuerpo(p)
    t = replace(read(p, String), "\r\n" => "\n")
    i = findfirst(r"<plaintext>[^\n]*\n"i, t)
    t = i === nothing ? t : t[last(i) + 1:end]
    t = join(filter(l -> !occursin("class=\"referencias\"", l), split(t, '\n')), "\n")
    return replace(t, r"\s+" => " ")
end

"¿Es `texto` la plantilla con sus huecos ({{librerias}}…, que nuevo_libro.jl rellena al crear el libro) rellenados?"
function igual_a_plantilla(texto, plantilla)
    trozos = split(plantilla, r"\{\{\w+\}\}")
    esc(s) = replace(s, r"([\\.^$|?*+()\[\]{}])" => s"\\\1")
    return occursin(Regex("^" * join(esc.(trozos), ".*?") * "\$", "s"), texto)
end

"¿Tiene el libro un capítulo propio? (uno que no viene con el libro nuevo, o uno de esos ya cambiado)"
function capitulo_propio(raiz)
    temas = joinpath(raiz, "Temas")
    isdir(temas) || return false
    plantillas = [joinpath(raiz, "herramientas", "nuevo_libro", d, "Temas") for d in ("esqueleto", "ejemplo")]
    for c in readdir(temas)
        p = joinpath(temas, c, "index.html")
        isfile(p) || continue
        modelo = findfirst(d -> isfile(joinpath(d, c, "index.html")), plantillas)
        modelo === nothing && return true
        igual_a_plantilla(cuerpo(p), cuerpo(joinpath(plantillas[modelo], c, "index.html"))) || return true
    end
    return false
end

const AUTOMATICOS = r": libro nuevo \(sistema \+ esqueleto\)$|^Libro nuevo, puesto al día$|^Sistema al día|^Versión guardada antes de poner al día"

function estado(raiz = RAIZ_SISTEMA)
    hay_git = isdir(joinpath(raiz, ".git"))
    creditos = joinpath(raiz, "img", "creditos.json")
    imagen = isfile(creditos) && !isempty(leer_json(creditos))
    _, asuntos = hay_git ? git(raiz, "log", "--format=%s", "-n", "200") : (1, "")
    version = any(a -> !isempty(a) && !occursin(AUTOMATICOS, a), split(asuntos, '\n'))
    remoto = hay_git && git(raiz, "config", "--get", "remote.origin.url")[1] == 0
    publicado = isfile(joinpath(raiz, "publicar", ".publicacion")) ||
                (remoto && git(raiz, "rev-parse", "--verify", "-q", "refs/remotes/origin/gh-pages")[1] == 0)
    pasos = [
        objeto("id" => "capitulo", "titulo" => "Escribe tu primer capítulo", "hecho" => capitulo_propio(raiz),
               "que" => "Cambia el capítulo de ejemplo por el tuyo, o crea uno nuevo en «Índice» (＋ Capítulo nuevo). En «Escribir» tienes el texto y, al lado, cómo se verá.",
               "enlace" => "/escribir", "rotulo" => "Escribir →"),
        objeto("id" => "imagen", "titulo" => "Añade una imagen", "hecho" => imagen,
               "que" => "En «Escribir», el botón «Imagen»: se guarda en el capítulo y se apunta de quién es (sus créditos).",
               "enlace" => "/escribir", "rotulo" => "Escribir →"),
        objeto("id" => "version", "titulo" => "Guarda una versión", "hecho" => version,
               "que" => "En «Escribir», «Guardar versión…»: una copia de todo el libro tal como está, a la que podrás volver desde «Historial».",
               "enlace" => "/escribir", "rotulo" => "Escribir →"),
        objeto("id" => "github", "titulo" => "Conéctalo con GitHub", "hecho" => remoto,
               "que" => "Una copia en internet de tu libro (y lo que permite publicarlo gratis). En «Publicar», «Conectar con GitHub».",
               "enlace" => "/publicar#repositorio", "rotulo" => "Publicar →"),
        objeto("id" => "publicar", "titulo" => "Publícalo", "hecho" => publicado,
               "que" => "En «Publicar»: en GitHub Pages con un botón, o preparando la carpeta para tu propio servidor.",
               "enlace" => "/publicar", "rotulo" => "Publicar →")]
    return objeto("pasos" => pasos, "hechos" => count(p -> p["hecho"], pasos), "total" => length(pasos))
end

end # module
