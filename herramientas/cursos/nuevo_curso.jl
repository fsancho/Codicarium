#=
nuevo_curso.jl — crea el esqueleto de un curso nuevo que usa el códice
(En Julia desde PLAN_SISTEMA_JULIA.md, F1: hace lo mismo que nuevo_curso.py.)

    julia --project=Julia/Servidor herramientas/cursos/nuevo_curso.jl <id> ["Título del curso"] ["CORTO"]

    p. ej.:  … nuevo_curso.jl asig-2026-27 "Asignatura" "ASIG 26/27"

Crea Cursos/<id>/ con:
  - curso.json: los datos del curso con valores de ejemplo y un itinerario de ejemplo (TODO el códice, bloque a bloque,
    para que solo haya que QUITAR capítulos);
  - index.html: la página del curso, con su itinerario y unas pestañas de información (objetivos, organización,
    evaluación) para rellenar.
No toca nada si la carpeta ya existe. Después: editar los dos ficheros y actualizar los cursos (actualizar_cursos).
Formato completo en Cursos/README.md. Desde el panel: `NuevoCurso.crear(raiz, id, titulo, corto)`.
=#
isdefined(Main, :Comun) || Base.include(Main, joinpath(@__DIR__, "..", "comun", "Comun.jl"))

module NuevoCurso

using Main.Comun
using Main.Comun.Idioma: t
import Main.Comun.Idioma

struct ErrorCurso <: Exception
    mensaje::String
end
Base.showerror(io::IO, e::ErrorCurso) = print(io, e.mensaje)

"""
    crear(raiz, id, titulo = "Título del curso", corto = uppercase(id); io = stdout)

Crea Cursos/<id>/ (curso.json e index.html) y dice en `io` qué hacer después; un ErrorCurso si el id no vale o la
carpeta ya existe.
"""
function crear(raiz, id, titulo = "Título del curso", corto = uppercase(id); io = stdout)
    occursin(r"^[a-z0-9][a-z0-9-]*$", id) ||
        throw(ErrorCurso(ta("El id \"{id}\" no vale: solo minúsculas, cifras y guiones (p. ej. asig-2026-27)."; id = id)))
    carpeta = joinpath("Cursos", id)                        # (como os.path.join de Python: con «\» en Windows)
    ispath(joinpath(raiz, carpeta)) && throw(ErrorCurso(ta("{carpeta} ya existe: no se toca nada."; carpeta = carpeta)))

    Idioma.cargar!(raiz)       # (los textos de muestra del curso, en el idioma del códice)
    # El itinerario de ejemplo: todo el códice, bloque a bloque (se quitan los capítulos que no entren)
    libro = leer_json(joinpath(raiz, "libro.json"))
    itinerario = [objeto("titulo" => b["titulo"], "unidades" => [u["id"] for u in libro["unidades"] if u["bloque"] == b["id"]])
                  for b in libro["bloques"]]
    curso = objeto("id" => id, "titulo" => titulo, "corto" => corto,
                   "titulacion" => t("Titulación (curso, cuatrimestre)"), "institucion" => t("Departamento - Universidad"),
                   "periodo" => "2026-27", "estado" => "en preparación", "profesores" => [t("Nombre del profesor")],
                   "descripcion" => t("Una frase sobre el curso."), "itinerario" => itinerario)
    pagina = """<meta charset="utf-8" lang="$(Idioma.idioma())"><script>(window.markdeepOptions ||=[]).push({main_nav: {align: 'none'}});</script><script src="../../md/tema.js" markdeep="2"></script><plaintext>
<link rel="stylesheet" href="../../md/index.css">

# $titulo

<div class="portada-sub">$(curso["titulacion"]) · $(curso["institucion"]) · $(curso["periodo"])</div>

<div class="curso-libro">$(t("Este curso sigue un itinerario por el códice {codice}: los temas, las librerías, las prácticas, los ejercicios y los proyectos son los del códice. Aquí están el itinerario del curso y su información práctica.";
                               codice = "<a href=\"../../index.html\"><em>$(libro["titulo"])</em></a>"))</div>

## $(t("Itinerario"))

<div class="curso-itinerario" data-curso="$id"></div>

## $(t("El curso"))

<div class="tab-index">
<input name="tab-index" type="radio" id="tab-1" class="input" checked="checked" />
<label for="tab-1" class="label">$(t("Objetivos"))</label>
<div class="panel">
$(t("Los objetivos del curso."))
</div>
<input name="tab-index" type="radio" id="tab-2" class="input" />
<label for="tab-2" class="label">$(t("Organización"))</label>
<div class="panel">
$(t("Profesores, horarios, aulas y calendario."))
</div>
<input name="tab-index" type="radio" id="tab-3" class="input" />
<label for="tab-3" class="label">$(t("Evaluación"))</label>
<div class="panel">
$(t("Cómo se evalúa el curso."))
</div>
</div>
"""
    mkpath(joinpath(raiz, carpeta))
    escribir_texto(joinpath(raiz, carpeta, "curso.json"), json_texto(curso; sangria = 1) * "\n")
    escribir_texto(joinpath(raiz, carpeta, "index.html"), pagina)
    println(io, ta("Creado {carpeta}/ (curso.json e index.html)."; carpeta = carpeta))
    println(io, ta("Ahora:"))
    println(io, ta("  1. edita {carpeta}/curso.json: datos del curso, estado (\"en curso\" para que salga bajo el título de la"; carpeta = carpeta))
    println(io, ta("     portada) y el itinerario (trae TODO el códice: quita los temas que no entren; ids en libro.json);"))
    println(io, ta("  2. edita {carpeta}/index.html: título, subtítulo y las pestañas de información;"; carpeta = carpeta))
    println(io, "  3. julia --project=Julia/Servidor herramientas/cursos/actualizar_cursos.jl")
    return carpeta
end

function main(args)
    if isempty(args)
        println("uso: nuevo_curso.jl <id> [\"Título del curso\"] [\"CORTO\"]")
        return 1
    end
    try
        crear(RAIZ_SISTEMA, args[1], length(args) > 1 ? args[2] : "Título del curso", length(args) > 2 ? args[3] : uppercase(args[1]))
    catch e
        e isa ErrorCurso || rethrow()
        println(stderr, e.mensaje)
        return 1
    end
    return 0
end

end # module NuevoCurso

abspath(PROGRAM_FILE) == (@__FILE__) && exit(NuevoCurso.main(ARGS))
