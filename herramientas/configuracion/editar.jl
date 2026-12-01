#=
editar.jl — editar libro.toml desde el panel (página «Configuración»; PLAN_PANEL.md, fase 6 bis; en Julia desde
PLAN_SISTEMA_JULIA.md, F1: hace lo mismo que editar.py)

    julia --project=Julia/Servidor herramientas/configuracion/editar.jl leer               → JSON: {esquema, valores, existe}
    julia --project=Julia/Servidor herramientas/configuracion/editar.jl guardar '<JSON>'   → {seccion: {clave: valor}}
                                                       validado; escribe libro.toml y aplica lo estático (aplicar.jl)

Al guardar se cambia SOLO la línea de cada dato (con su comentario final), así que los comentarios del fichero se
conservan; un dato que no está se añade al final de su sección (y una sección que no está, al final del fichero).
Después se comprueba que libro.toml sigue siendo un TOML válido (si no, no se escribe). Desde el panel:
`EditarConfiguracion.leer(raiz)` y `EditarConfiguracion.guardar(raiz, cambios)`.
=#
isdefined(Main, :Comun) || Base.include(Main, joinpath(@__DIR__, "..", "comun", "Comun.jl"))
isdefined(Main, :Aplicar) || Base.include(Main, joinpath(@__DIR__, "aplicar.jl"))

module EditarConfiguracion

using Main.Comun
import Main.Aplicar
using TOML, JSON

# El ESQUEMA: lo que se puede editar, con su tipo y una explicación (la página monta el formulario con él)
const URL = raw"^https?://[^\s\"\\]+$"
const ESQUEMA = [
    ("libro", "Libro", [
        ("titulo", "texto", "Título", "El de la portada y la barra superior de todas las páginas.", nothing),
        ("subtitulo", "texto", "Subtítulo", "Bajo el título de la portada (puede llevar HTML sencillo, como <br>).", nothing),
        ("autor", "texto", "Autor", "", nothing),
        ("autor_url", "url", "Enlace del autor", "", URL),
        ("anio", "texto", "Año", "El del © en el pie de todas las páginas.", raw"^[0-9]{4}(-[0-9]{2,4})?$"),
        ("afiliacion", "texto", "Afiliación", "Bajo el autor, en la portada (se cambia a mano en index.html: aquí solo se comprueba).", nothing),
        ("idioma", "texto", "Idioma", "Código del idioma (es, en…).", raw"^[a-z]{2}(-[A-Z]{2})?$"),
        ("nombre_clave", "texto", "Nombre en clave", "El del paquete de prácticas (carpeta y .zip) y el de las variables de entorno.", raw"^[A-Za-z][A-Za-z0-9_-]*$"),
        ("licencia_textos", "texto", "Licencia de los textos", "", nothing),
        ("licencia_codigo", "texto", "Licencia del código", "", nothing),
        ("edicion", "texto", "Edición", "Para el manifiesto libro.json.", nothing)]),
    ("web", "Web", [
        ("url", "url", "Dónde se publica", "El paquete de prácticas abre esta web al arrancar el servidor.", URL),
        ("publicar_en", "url", "Repositorio de la web (GitHub Pages)", "Si el repositorio del códice es PRIVADO (GitHub Pages pediría un plan de pago), la web se publica en ESTE otro repositorio de GitHub, público y solo para ella (p. ej. https://github.com/usuario/mi-libro-web): las fuentes siguen privadas. Vacío = en el propio repositorio del códice. Cambia la dirección de la web: ponla también en «Dónde se publica».", raw"^https://github\.com/[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+?(\.git)?/?$"),
        ("origenes", "lista_url", "Orígenes permitidos", "Webs a las que el servidor del códice deja ejecutar código (además de él mismo), separadas por comas.", URL),
        ("excluir", "lista", "Lo que no se publica", "Además de lo que nunca se publica (herramientas, notas de trabajo…): comodines desde la raíz, separados por comas.", raw"^[A-Za-z0-9_.*/ -]+$"),
        ("scripts", "lista", "Scripts propios del códice", "Se cargan en TODAS las páginas, tras los del sistema (p. ej. los widgets de otro proyecto): rutas .js desde la raíz, separadas por comas. Después, «Aplicar la configuración del códice».", raw"^(?!.*\.\.)[A-Za-z0-9_][A-Za-z0-9_./-]*\.js$"),
        ("estilos", "lista", "Estilos propios del códice", "Hojas de estilo que se cargan en TODAS las páginas, DESPUÉS de las del sistema: pueden cambiar sus variables (colores, anchos, letras) o cualquier regla. Rutas .css desde la raíz, en md/libro/ (la carpeta del códice que el sistema no toca), separadas por comas.", raw"^(?!.*\.\.)[A-Za-z0-9_][A-Za-z0-9_./-]*\.css$")]),
    ("estilo", "Aspecto", [
        ("acento", "texto", "Color de acento", "El de la barra superior, los títulos, los enlaces destacados, la portada y el mapa (p. ej. #1d3a5f, el del sistema). Vacío = el del sistema. Para cambiar más cosas, «Estilos propios del códice».", Aplicar.PATRON_COLOR),
        ("acento_suave", "texto", "Color de acento suave", "Líneas finas y bordes, del mismo tono. Vacío = el acento aclarado.", Aplicar.PATRON_COLOR)]),
    ("codigo", "Código", [
        ("lenguaje", "texto", "Lenguaje", "", raw"^[a-z]+$"),
        ("librerias", "ruta", "Carpeta de las librerías", "", raw"^[A-Za-z0-9_./-]+$"),
        ("practicas", "ruta", "Carpeta de las prácticas", "", raw"^[A-Za-z0-9_./-]+$"),
        ("proyectos", "ruta", "Carpeta de los proyectos", "", raw"^[A-Za-z0-9_./-]+$")]),
    ("modelos", "Modelos de cada herramienta", [
        ("generar", "modelo", "Generar", "Resúmenes, usos y preguntas de autoevaluación. Vacío = el del llm.toml.", raw"^[A-Za-z0-9_.:/-]*$"),
        ("juez", "modelo", "Juez", "Segunda opinión de las preguntas de opción múltiple.", raw"^[A-Za-z0-9_.:/-]*$"),
        ("pegamento", "modelo", "Textos de enlace", "De los itinerarios.", raw"^[A-Za-z0-9_.:/-]*$"),
        ("asistente", "modelo", "Asistente", "«Pregunta al libro» y «¿Por qué falla?» (la variable IAJ_ASISTENTE_MODELO manda).", raw"^[A-Za-z0-9_.:/-]*$")]),
    ("portal", "Ficha en el portal", [
        ("area", "lista", "Áreas", "Las materias del códice, para agruparlo en el portal de códices: sale en el grupo de cada una. Una o dos (p. ej. Informática, Matemáticas), separadas por comas; para los matices, las palabras clave.", raw"^[^,\"\\]+$"),
        ("palabras", "lista", "Palabras clave", "Para buscarlo en el portal, separadas por comas.", raw"^[^,\"\\]+$"),
        ("portada", "ruta", "Imagen de portada", "Una imagen del códice para su ficha (ruta desde la raíz, p. ej. img/portada.png). Vacío = sin imagen.", raw"^(?!.*\.\.)[A-Za-z0-9_][A-Za-z0-9_./-]*\.(png|jpg|jpeg|webp|svg)$")]),
    ("asistente", "Asistente del lector", [
        ("descripcion", "texto", "Cómo se presenta el códice", "«Eres el asistente del libro «<título>», <esto>.»", nothing),
        ("lectores", "texto", "Sobre sus lectores", "Se añade a las instrucciones de «¿Por qué falla?».", nothing)]),
]

"Un error para la página (sin traza)."
struct ErrorValidacion <: Exception
    mensaje::String
end
Base.showerror(io::IO, e::ErrorValidacion) = print(io, e.mensaje)

toml_valor(v) = v isa AbstractVector ? "[" * join(toml_valor.(v), ", ") * "]" :
                "\"" * replace(texto_python(v), "\\" => "\\\\", "\"" => "\\\"") * "\""

"Lo que se puede editar y los valores de ahora (para la página)."
function leer(raiz = RAIZ_SISTEMA)
    objeto("esquema" => [objeto("id" => s, "nombre" => n,
                                "campos" => [objeto("clave" => k, "tipo" => t, "etiqueta" => e, "ayuda" => a) for (k, t, e, a, _) in cs])
                         for (s, n, cs) in ESQUEMA],
           "valores" => configuracion_libro(raiz), "existe" => isfile(joinpath(raiz, "libro.toml")))
end

"Los cambios, limpios y validados (o un ErrorValidacion que dice cuál falla)."
function validar(cambios)
    limpios = Objeto()
    campos = Dict(s => Dict(c[1] => c for c in cs) for (s, _, cs) in ESQUEMA)
    for (seccion, valores) in cambios
        haskey(campos, seccion) || throw(ErrorValidacion("sección desconocida: $seccion"))
        for (clave, v) in valores
            haskey(campos[seccion], clave) || throw(ErrorValidacion("dato desconocido: $seccion.$clave"))
            _, tipo, etiqueta, _, patron = campos[seccion][clave]
            if tipo in ("lista_url", "lista")
                v = [strip(texto_python(x)) for x in (v isa AbstractVector ? v : split(texto_python(v), ',')) if !isempty(strip(texto_python(x)))]
                for x in v
                    occursin(Regex(patron), x) || throw(ErrorValidacion("$etiqueta: «$x» no es válido"))
                end
                v = String.(v)
            else
                v = String(strip(texto_python(v)))
                (occursin('\n', v) || occursin('\r', v)) && throw(ErrorValidacion("$etiqueta: sin saltos de línea"))
                !isempty(v) && patron !== nothing && !occursin(Regex(patron), v) &&
                    throw(ErrorValidacion("$etiqueta: «$v» no es válido"))
            end
            get!(limpios, seccion, Objeto())[clave] = v
        end
    end
    return limpios
end

"Escribe los cambios en libro.toml (solo las líneas de cada dato, con su comentario)."
function escribir(raiz, cambios)
    fichero = joinpath(raiz, "libro.toml")
    # (como editar.py: se lee con los fines de línea convertidos a «\n», y así se escribe)
    texto = isfile(fichero) ? replace(read(fichero, String), "\r\n" => "\n", "\r" => "\n") :
                              "# libro.toml — la configuración de este códice\n"
    lineas = split(texto, '\n')
    for (seccion, valores) in cambios
        ini = findfirst(l -> strip(l) == "[$seccion]", lineas)
        if ini === nothing
            append!(lineas, ["", "[$seccion]"])
            ini = length(lineas)
        end
        fin = something(findfirst(i -> occursin(r"^\s*\[", lineas[i]), ini+1:length(lineas)) |> (j -> j === nothing ? nothing : ini + j), length(lineas) + 1)
        for (clave, v) in valores
            nueva = "$clave = $(toml_valor(v))"
            patron = Regex("^\\s*" * replace(clave, r"([^A-Za-z0-9_])" => s"\\\1") * "\\s*=")
            k = findfirst(i -> occursin(patron, lineas[i]), ini+1:fin-1)
            if k === nothing
                # al final de la sección (antes de las líneas en blanco que la separan de la siguiente)
                pos = fin
                while pos - 1 > ini && strip(lineas[pos-1]) == ""
                    pos -= 1
                end
                insert!(lineas, pos, nueva)
                fin += 1
            else
                k = ini + k
                # se conserva el comentario final de la línea (lo que va tras un # fuera de comillas)
                m = match(r"^(\s*[^=]+=\s*(?:\"(?:[^\"\\]|\\.)*\"|\[[^\]]*\]|[^#]*?))(\s+#.*)?$", lineas[k])
                comentario = m !== nothing && m[2] !== nothing ? m[2] : ""
                lineas[k] = nueva * comentario
            end
        end
    end
    nuevo = join(lineas, "\n")
    try
        TOML.parse(nuevo)                                   # (si no es válido, no se escribe)
    catch e
        throw(ErrorValidacion(sprint(showerror, e)))
    end
    write(fichero, nuevo)
end

"Valida, escribe libro.toml y aplica lo estático: (ok, aplicado)."
function guardar(raiz, cambios)
    escribir(raiz, validar(cambios))
    hecho = Aplicar.revisar(raiz; escribir = true)              # lo estático (título y autor en las páginas), al día
    return objeto("ok" => true, "aplicado" => hecho)
end

function main(args)
    orden = isempty(args) ? "" : args[1]
    if orden == "leer"
        println(json_texto(leer()))
    elseif orden == "guardar"
        try
            println(json_texto(guardar(RAIZ_SISTEMA, JSON.parse(args[2]))))
        catch e
            e isa ErrorValidacion || rethrow()
            println(stderr, e.mensaje)
            return 1
        end
    else
        println("uso: editar.jl leer | guardar '<JSON>'")
        return 2
    end
    return 0
end

end # module EditarConfiguracion

abspath(PROGRAM_FILE) == (@__FILE__) && exit(EditarConfiguracion.main(ARGS))
