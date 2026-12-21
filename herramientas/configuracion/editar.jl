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
# (las etiquetas y ayudas, con ta_luego: se traducen al idioma del autor al mandarlas a la página, en leer)
const ESQUEMA = [
    ("libro", ta_luego("Libro"), [
        ("titulo", "texto", ta_luego("Título"), ta_luego("El de la portada y la barra superior de todas las páginas."), nothing),
        ("subtitulo", "texto", ta_luego("Subtítulo"), ta_luego("Bajo el título de la portada (puede llevar HTML sencillo, como <br>)."), nothing),
        ("autor", "texto", ta_luego("Autor"), "", nothing),
        ("autor_url", "url", ta_luego("Enlace del autor"), "", URL),
        ("anio", "texto", ta_luego("Año"), ta_luego("El del © en el pie de todas las páginas."), raw"^[0-9]{4}(-[0-9]{2,4})?$"),
        ("afiliacion", "texto", ta_luego("Afiliación"), ta_luego("Bajo el autor, en la portada."), nothing),
        ("idioma", "texto", ta_luego("Idioma"), ta_luego("Código del idioma (es, en…)."), raw"^[a-z]{2}(-[A-Z]{2})?$"),
        ("nombre_clave", "texto", ta_luego("Nombre en clave"), ta_luego("El del paquete de prácticas (carpeta y .zip) y el de las variables de entorno."), raw"^[A-Za-z][A-Za-z0-9_-]*$"),
        ("licencia_textos", "texto", ta_luego("Licencia de los textos"), "", nothing),
        ("licencia_codigo", "texto", ta_luego("Licencia del código"), "", nothing),
        ("edicion", "texto", ta_luego("Edición"), ta_luego("Para el manifiesto libro.json."), nothing)]),
    ("web", ta_luego("Web"), [
        ("url", "url", ta_luego("Dónde se publica"), ta_luego("El paquete de prácticas abre esta web al arrancar el servidor."), URL),
        ("publicar_en", "url", ta_luego("Repositorio de la web (GitHub Pages)"), ta_luego("Si el repositorio del códice es PRIVADO (GitHub Pages pediría un plan de pago), la web se publica en ESTE otro repositorio de GitHub, público y solo para ella (p. ej. https://github.com/usuario/mi-libro-web): las fuentes siguen privadas. Vacío = en el propio repositorio del códice. Cambia la dirección de la web: ponla también en «Dónde se publica»."), raw"^https://github\.com/[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+?(\.git)?/?$"),
        ("origenes", "lista_url", ta_luego("Orígenes permitidos"), ta_luego("Webs a las que el servidor del códice deja ejecutar código (además de él mismo y de la web del códice), separadas por comas."), URL),
        ("excluir", "lista", ta_luego("Lo que no se publica"), ta_luego("Además de lo que nunca se publica (herramientas, notas de trabajo…): comodines desde la raíz, separados por comas."), raw"^[A-Za-z0-9_.*/ -]+$"),
        ("scripts", "lista", ta_luego("Scripts propios del códice"), ta_luego("Se cargan en TODAS las páginas, tras los del sistema (p. ej. los widgets de otro proyecto): rutas .js desde la raíz, separadas por comas. Después, «Aplicar la configuración del códice»."), raw"^(?!.*\.\.)[A-Za-z0-9_][A-Za-z0-9_./-]*\.js$"),
        ("glosario", "texto", ta_luego("Glosario emergente"), ta_luego("Los términos del mapa de conceptos se marcan en el texto y, al pasar por ellos, su definición en un globo. «no» para quitarlo. Después, «Aplicar la configuración del códice»."), raw"^(sí|si|no|true|false)?$"),
        ("estilos", "lista", ta_luego("Estilos propios del códice"), ta_luego("Hojas de estilo que se cargan en TODAS las páginas, DESPUÉS de las del sistema: pueden cambiar sus variables (colores, anchos, letras) o cualquier regla. Rutas .css desde la raíz, en md/libro/ (la carpeta del códice que el sistema no toca), separadas por comas."), raw"^(?!.*\.\.)[A-Za-z0-9_][A-Za-z0-9_./-]*\.css$"),
        ("edicion", "lista", ta_luego("PDF y EPUB del códice"), ta_luego("«pdf», «epub» o los dos, separados por comas: el códice entero en PDF (para imprimirlo) y en EPUB (para un lector de libros electrónicos), que la portada ofrece para descargar. Los prepara la tarea «Preparar el PDF y el EPUB del códice» (con Node y Chrome) y se rehacen al publicar. Vacío = sin ellos. Después, «Aplicar la configuración del códice»."), raw"^(pdf|epub)$")]),
    ("estilo", ta_luego("Aspecto"), [
        ("acento", "texto", ta_luego("Color de acento"), ta_luego("El de la barra superior, los títulos, los enlaces destacados, la portada y el mapa (p. ej. #1d3a5f, el del sistema). Vacío = el del sistema. Para cambiar más cosas, «Estilos propios del códice»."), Aplicar.PATRON_COLOR),
        ("acento_suave", "texto", ta_luego("Color de acento suave"), ta_luego("Líneas finas y bordes, del mismo tono. Vacío = el acento aclarado."), Aplicar.PATRON_COLOR)]),
    ("codigo", ta_luego("Código"), [
        ("lenguaje", "texto", ta_luego("Lenguaje"), "", raw"^[a-z]+$"),
        ("librerias", "ruta", ta_luego("Carpeta de las librerías"), "", raw"^[A-Za-z0-9_./-]+$"),
        ("practicas", "ruta", ta_luego("Carpeta de las prácticas"), "", raw"^[A-Za-z0-9_./-]+$"),
        ("proyectos", "ruta", ta_luego("Carpeta de los proyectos"), "", raw"^[A-Za-z0-9_./-]+$")]),
    # (una subtabla de [codigo]: en libro.toml, [codigo.python]; la página la ve como una sección más)
    ("codigo.python", ta_luego("Código de Python"), [
        ("librerias", "ruta", ta_luego("Carpeta de las librerías de Python"), ta_luego("Donde se buscan los import de sus bloques. Vacío = Python/Librerias."), raw"^[A-Za-z0-9_./-]+$"),
        ("paquetes", "lista", ta_luego("Paquetes de Python"), ta_luego("Los que usan los bloques de Python, separados por comas (p. ej. numpy, pandas, dowhy). Con el servidor del códice y uv, se instalan solos la primera vez y valen todos; sin él, los bloques se ejecutan en el navegador (Pyodide), solo con los paquetes que funcionan allí."), raw"^[A-Za-z0-9_.\[\]<>=!~-]+$"),
        ("python", "texto", ta_luego("Versión de Python"), ta_luego("La que usa el servidor del códice (con uv). Vacío = 3.12."), raw"^[0-9]+\.[0-9]+(\.[0-9]+)?$"),
        ("solo_servidor", "lista", ta_luego("Módulos que solo funcionan con el servidor"), ta_luego("Los que el navegador (Pyodide) no puede instalar, con el nombre con que se importan (p. ej. dowhy, causallearn, torch), separados por comas. En una página cuyos bloques de Python importan alguno, sin el servidor del códice se ven sus resultados guardados y «Ejecutar» pide el servidor, en vez de intentarlo en el navegador. Después, «Aplicar la configuración del códice»."), raw"^[A-Za-z_][A-Za-z0-9_.]*$")]),
    ("modelos", ta_luego("Modelos de cada herramienta"), [
        ("generar", "modelo", ta_luego("Generar"), ta_luego("Resúmenes, usos y preguntas de autoevaluación. Vacío = el del llm.toml."), raw"^[A-Za-z0-9_.:/-]*$"),
        ("juez", "modelo", ta_luego("Juez"), ta_luego("Segunda opinión de las preguntas de opción múltiple."), raw"^[A-Za-z0-9_.:/-]*$"),
        ("pegamento", "modelo", ta_luego("Textos de enlace"), ta_luego("De los itinerarios."), raw"^[A-Za-z0-9_.:/-]*$"),
        ("asistente", "modelo", ta_luego("Asistente"), ta_luego("«Pregunta al libro» y «¿Por qué falla?» (la variable CODICE_ASISTENTE_MODELO manda)."), raw"^[A-Za-z0-9_.:/-]*$")]),
    ("portal", ta_luego("Ficha en el portal"), [
        ("bibliotecas", "lista_url", ta_luego("Bibliotecas de códices"), ta_luego("Las webs de las bibliotecas de códices en las que quieres que esté (p. ej. https://codicarium.eu/), separadas por comas. Vacío = la del sistema. En «Publicar», el estado en cada una y la solicitud para entrar."), URL),
        ("area", "lista", ta_luego("Áreas"), ta_luego("Las materias del códice, para agruparlo en el portal de códices: sale en el grupo de cada una. Una o dos (p. ej. Informática, Matemáticas), separadas por comas; para los matices, las palabras clave."), raw"^[^,\"\\]+$"),
        ("palabras", "lista", ta_luego("Palabras clave"), ta_luego("Para buscarlo en el portal, separadas por comas."), raw"^[^,\"\\]+$"),
        ("portada", "ruta", ta_luego("Imagen de portada"), ta_luego("Una imagen del códice para su ficha (ruta desde la raíz, p. ej. img/portada.png). Vacío = sin imagen."), raw"^(?!.*\.\.)[A-Za-z0-9_][A-Za-z0-9_./-]*\.(png|jpg|jpeg|webp|svg)$")]),
    ("cita", ta_luego("Cómo se cita"), [
        ("apellidos", "texto", ta_luego("Apellidos del autor"), ta_luego("Para citarlo («García López, A.»): lo que va delante en «Autor» es el nombre. Vacío = todo menos la primera palabra."), nothing),
        ("orcid", "texto", ta_luego("ORCID del autor"), ta_luego("Su identificador de investigador (0000-0000-0000-0000), si lo tiene: va en CITATION.cff."), raw"^((https://orcid\.org/)?[0-9]{4}-[0-9]{4}-[0-9]{4}-[0-9]{3}[0-9X])?$"),
        ("doi", "texto", ta_luego("DOI del códice"), ta_luego("El de Zenodo que vale para TODAS las versiones (el «concept DOI», p. ej. 10.5281/zenodo.1234567): sale en la cita y en CITATION.cff. Cómo conseguirlo, en el tutorial («Publicar»). Después, «Aplicar la configuración del códice»."), raw"^(10\.[0-9]{4,9}/\S+)?$")]),
    ("asistente", ta_luego("Asistente del lector"), [
        ("descripcion", "texto", ta_luego("Cómo se presenta el códice"), ta_luego("«Eres el asistente del libro «<título>», <esto>.»"), nothing),
        ("lectores", "texto", ta_luego("Sobre sus lectores"), ta_luego("Se añade a las instrucciones de «¿Por qué falla?»."), nothing)]),
    ("anotaciones", ta_luego("Anotaciones públicas"), [
        ("hypothesis", "texto", ta_luego("Anotaciones con Hypothesis"), ta_luego("«sí» para ofrecer a los lectores anotaciones públicas y de grupo con Hypothesis (hypothes.is, un servicio externo, abierto y gratuito): un botón «💬 Anotaciones» en la barra, que no carga nada de fuera hasta que el lector lo acepta. El grupo de cada curso, en su página de «Cursos». Vacío o «no» = sin ellas. Después, «Aplicar la configuración del códice»."), raw"^(sí|si|no|true|false)?$")]),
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
    valores = configuracion_libro(raiz)
    # (las subtablas, como «codigo.python», también con su nombre de sección: así las lee la página)
    for (s, _, _) in ESQUEMA
        occursin('.', s) || continue
        v = valores
        for parte in split(s, '.')
            v = v isa AbstractDict ? get(v, String(parte), nothing) : nothing
        end
        v isa AbstractDict && (valores = merge(valores, Dict(s => v)))
    end
    objeto("esquema" => [objeto("id" => s, "nombre" => ta_dato(n),
                                "campos" => [objeto("clave" => k, "tipo" => t, "etiqueta" => ta_dato(e), "ayuda" => ta_dato(a)) for (k, t, e, a, _) in cs])
                         for (s, n, cs) in ESQUEMA],
           "valores" => valores, "existe" => isfile(joinpath(raiz, "libro.toml")))
end

"Los cambios, limpios y validados (o un ErrorValidacion que dice cuál falla)."
function validar(cambios)
    limpios = Objeto()
    campos = Dict(s => Dict(c[1] => c for c in cs) for (s, _, cs) in ESQUEMA)
    for (seccion, valores) in cambios
        haskey(campos, seccion) || throw(ErrorValidacion(ta("sección desconocida: {seccion}"; seccion = seccion)))
        for (clave, v) in valores
            haskey(campos[seccion], clave) || throw(ErrorValidacion(ta("dato desconocido: {seccion}.{clave}"; seccion = seccion, clave = clave)))
            _, tipo, etiqueta, _, patron = campos[seccion][clave]
            if tipo in ("lista_url", "lista")
                v = [strip(texto_python(x)) for x in (v isa AbstractVector ? v : split(texto_python(v), ',')) if !isempty(strip(texto_python(x)))]
                for x in v
                    occursin(Regex(patron), x) || throw(ErrorValidacion(ta("{etiqueta}: «{valor}» no es válido"; etiqueta = ta_dato(etiqueta), valor = x)))
                end
                v = String.(v)
            else
                v = String(strip(texto_python(v)))
                (occursin('\n', v) || occursin('\r', v)) && throw(ErrorValidacion(ta("{etiqueta}: sin saltos de línea"; etiqueta = ta_dato(etiqueta))))
                !isempty(v) && patron !== nothing && !occursin(Regex(patron), v) &&
                    throw(ErrorValidacion(ta("{etiqueta}: «{valor}» no es válido"; etiqueta = ta_dato(etiqueta), valor = v)))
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
