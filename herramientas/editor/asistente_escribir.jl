#=
asistente_escribir.jl — EL ASISTENTE DEL AUTOR en «Escribir» (PLAN.md §10.13 c): el autor selecciona un trozo del
capítulo (o deja el cursor en un párrafo) y pide al modelo de lenguaje algo sobre él:

  · «Aclarar»: el trozo reescrito para un lector que empieza (sustituye al trozo);
  · «Un ejemplo»: un bloque !!!ejemplo que lo ilustra (va después);
  · «Revisar la redacción»: erratas, gramática y frases confusas, con los menores cambios (sustituye al trozo);
  · «Comprobar la notación»: observaciones sobre la notación del trozo frente al resto del capítulo (no cambia nada);
  · «Otra petición»: lo que el autor escriba.

La respuesta es una SUGERENCIA: se ve en un diálogo, el autor la retoca y decide si sustituye al trozo o va detrás; no
se guarda nada hasta que pulsa «Guardar» (y Ctrl+Z la deshace). Antes de enseñarla, se COMPRUEBA sin modelo: los avisos
del editor que aparecerían con ella (citas que no están en la bibliografía, referencias a etiquetas que no existen,
vallas sin cerrar…: Editor.comprobar), lo que se perdería del trozo (citas, referencias, etiquetas que pueden citar otras
partes; y en la redacción, las fórmulas), los escollos de markdeep (un $ sin pareja, < y > pegados en una fórmula, el
contenido de un bloque !!! sin sangrar) y que el código de los bloques ejecutables sea válido (sin ejecutarlo).

El modelo recibe el trozo con su sección alrededor (o el capítulo entero, para la notación), los títulos del libro, del
capítulo y de la sección, y los conceptos que el códice explica MÁS ADELANTE (del mapa: no debe darlos por sabidos).

CON CUALQUIER MODELO: el de [modelos] generar de libro.toml, o el del llm.toml. Sin modelo por la API, la página ofrece
copiar la petición para pegarla en cualquier chat y pegar aquí la respuesta, que se comprueba igual.

La petición al modelo se hace en SEGUNDO PLANO, dentro del proceso del panel (un modelo que razona puede tardar
minutos): `pedir!` devuelve un identificador y la página pregunta por él con `estado`.

Desde el panel (/api/asistente): `disponible(raiz)`, `pedir!(raiz, datos)`, `estado(id)`, `cancelar!(id)`,
`peticion(raiz, datos)` (el texto para un chat) y `comprobar(raiz, datos)` (las comprobaciones de una sugerencia retocada).
=#
isdefined(Main, :Comun) || Base.include(Main, joinpath(@__DIR__, "..", "comun", "Comun.jl"))
isdefined(Main, :SeccionesCapitulo) || Base.include(Main, joinpath(@__DIR__, "..", "comun", "secciones_capitulo.jl"))
isdefined(Main, :Editor) || Base.include(Main, joinpath(@__DIR__, "editor.jl"))

module AsistenteEscribir

using Main.Comun
using Main.SeccionesCapitulo: encabezados, conceptos_alrededor, titulo_libro, rellenar
import Main.Editor
using Random: randstring

# (el cliente de modelos del sistema, en su propio módulo: sus nombres no se mezclan con los de Comun)
module ClienteLLM
include(joinpath(@__DIR__, "..", "..", "Julia", "Servidor", "llm", "LLM.jl"))
end

const ACCIONES = ("aclarar", "ejemplo", "redaccion", "notacion", "libre")
const MAX_TROZO = 6000          # caracteres del trozo seleccionado
const MAX_SECCION = 12000       # caracteres de la sección alrededor del trozo
const MAX_CAPITULO = 12000      # caracteres del resto del capítulo, para la notación (solo títulos y párrafos con fórmulas)
const MAX_PETICION = 600        # caracteres de «Otra petición»
const MAX_CONCEPTOS = 120
const TIEMPO_LIMITE = 900.0     # segundos que se espera al modelo, como poco (o el tiempo_limite del llm.toml, si es mayor)
const ABRE, CIERRA = "⟦", "⟧"   # (dónde está el trozo dentro de su sección)

# ── Las instrucciones al modelo (en el idioma del códice: herramientas/idiomas/modelos_<código>.toml) ──
instrucciones_base() = instrucciones_modelo("asistente_escribir", raw"""
Ayudas al AUTOR de un libro universitario (un «códice») mientras lo escribe. Te da un TROZO de un capítulo y te pide
algo sobre él. Lo que propongas es una SUGERENCIA: el autor la revisará antes de ponerla en el libro.

El libro está escrito en markdeep (Markdown con extensiones). Lo que escribas tiene que respetar su formato:
- Fórmulas en LaTeX entre dólares: $…$ en el texto y $$…$$ aparte. Dentro de una fórmula, < y > SIEMPRE con un espacio
  a cada lado ($0 < x < 1$).
- Bloques: una línea `!!!tipo:# Título` (tipos: def, teorema, lema, proposicion, corolario, observacion, ejemplo,
  ejercicio, demo, note, warn, alg) y su contenido debajo, SANGRADO con 4 espacios. Nunca escribas números de bloque,
  de figura o de sección a mano (los pone el libro): a un bloque con etiqueta se le cita con [[#etiqueta]].
- Citas bibliográficas: [@id]. Usa SOLO las que ya aparecen en el texto que te doy; nunca inventes una.
- Notas al margen: ^[texto de la nota]. Negrita **así**, cursiva *así*, código en línea `así`.
- Código que el lector ejecuta: una valla `~~~~ Julia live` (o Python, JS), el código y `~~~~` para cerrar.
- Sin HTML de títulos (<h1>…<h6>): las secciones son ## Título.
- Escribe en español, con el tono y la notación del capítulo.
- No uses conceptos que el libro explica más adelante (te doy la lista): el lector aún no los conoce.

{tarea}
""")

tarea(accion) =
    accion == "aclarar" ? instrucciones_modelo("asistente_escribir.aclarar", raw"""
LA TAREA: ACLARAR. Reescribe el TROZO para que lo entienda mejor un lector que empieza: frases más claras, el paso que
falta, la intuición antes del formalismo si ayuda. El mismo contenido y la misma notación: no añadas hechos que no
estén en el trozo o en su sección, y conserva sus fórmulas, citas, referencias y etiquetas. Algo más largo, si hace
falta, pero no el doble.

Responde SOLO con el texto nuevo, listo para sustituir al trozo: sin explicaciones antes ni después y sin envolverlo en
una valla de código.""") :
    accion == "ejemplo" ? instrucciones_modelo("asistente_escribir.ejemplo", raw"""
LA TAREA: UN EJEMPLO. Escribe UN ejemplo concreto que ilustre el TROZO, para ponerlo justo después: un bloque
`!!!ejemplo:# Título breve` con su contenido sangrado 4 espacios. Con datos pequeños, que el lector pueda seguir a
mano, y los cálculos correctos (repásalos). Solo con lo que el libro ha explicado hasta aquí. Si un bloque de código
ejecutable lo ilustra mejor que un cálculo a mano, puedes poner uno dentro del ejemplo (también sangrado).

Responde SOLO con el bloque del ejemplo: sin explicaciones antes ni después y sin envolverlo en una valla de código.""") :
    accion == "redaccion" ? instrucciones_modelo("asistente_escribir.redaccion", raw"""
LA TAREA: REVISAR LA REDACCIÓN. Corrige el TROZO: erratas, ortografía, gramática, puntuación, concordancias y frases
confusas o demasiado largas, con los MENORES cambios posibles. No cambies el contenido ni la notación, y deja IGUALES
las fórmulas, las citas, las referencias, las etiquetas, los bloques y el código. Si el trozo está bien, devuélvelo
igual.

Responde SOLO con el trozo corregido, listo para sustituir al original: sin explicaciones antes ni después y sin
envolverlo en una valla de código.""") :
    accion == "notacion" ? instrucciones_modelo("asistente_escribir.notacion", raw"""
LA TAREA: COMPROBAR LA NOTACIÓN. Compara la notación del TROZO con la del resto del capítulo (te doy su sección, con el
trozo entre ⟦ y ⟧, y del resto del capítulo, los títulos y los párrafos con fórmulas o bloques; «[…]» marca lo que se
salta): un mismo símbolo con dos significados, un mismo objeto con dos nombres o dos letras, índices o
argumentos que cambian, una fórmula que no casa con la definición que usa, un símbolo que se usa antes de definirlo.
Solo problemas de NOTACIÓN del trozo, no de estilo.

Responde con una lista: cada observación en una línea que empieza por «- », con el trozo LITERAL entre comillas «…»,
qué pasa y cómo arreglarlo. Como mucho 6, las más importantes primero. Si no hay ninguna, responde solo: Sin
observaciones.""") :
    instrucciones_modelo("asistente_escribir.libre", raw"""
LA TAREA: lo que pide el autor sobre el TROZO: «{peticion}».

Responde SOLO con el texto que propones (para sustituir al trozo o para ponerlo después, según lo que pida), listo para
el capítulo: sin explicaciones antes ni después y sin envolverlo en una valla de código. Si lo que pide no es un texto
para el libro sino una opinión o una comprobación, responde con una lista breve de observaciones.""")

rotulos() = instrucciones_modelo("asistente_escribir.rotulos", raw"""
Libro: «{libro}». Capítulo: «{capitulo}». Sección: «{seccion}».

Conceptos que el libro explica MÁS ADELANTE (el lector aún no los conoce: no los des por sabidos):
{despues}

{alrededor_rotulo}
<<<
{alrededor}
>>>

El TROZO:
<<<
{trozo}
>>>""")
rotulo_seccion() = instrucciones_modelo("asistente_escribir.rotulo_seccion", "Su sección (el TROZO está entre ⟦ y ⟧):")
rotulo_capitulo() = instrucciones_modelo("asistente_escribir.rotulo_capitulo", "El capítulo: la sección del TROZO (que está entre ⟦ y ⟧) y, del resto, lo que tiene notación:")
ninguno() = instrucciones_modelo("asistente_escribir.ninguno", "(ninguno)")

# ── Lo que se le manda: el trozo, con su sección (o el capítulo) alrededor ──
"Lo que llega de la página: el texto ANTES del trozo, el trozo y lo de DESPUÉS (el borrador, quizá sin guardar)."
function partes(datos)
    antes = replace(String(get(datos, "antes", "")), "\r\n" => "\n")
    trozo = replace(String(get(datos, "seleccion", "")), "\r\n" => "\n")
    despues = replace(String(get(datos, "despues", "")), "\r\n" => "\n")
    isempty(strip(trozo)) && error(ta("Selecciona el trozo del capítulo sobre el que quieres ayuda (o deja el cursor en un párrafo)."))
    length(trozo) > MAX_TROZO && error(ta("El trozo es demasiado largo para el asistente (más de {n} caracteres): selecciona uno más corto, como mucho una sección."; n = MAX_TROZO))
    return antes, trozo, despues
end

recorta_inicio(s, n) = length(s) <= n ? s : "[…]" * last(s, n)
"""
Lo de un texto que dice su NOTACIÓN: los títulos y los párrafos con fórmulas o que abren un bloque !!! (sin lo que hay
dentro de las vallas de código), separados por «[…]» donde se salta algo. Con `todo`, todos los párrafos (solo se
quita el código).
"""
function notacion_de(t; todo = false)
    res, valla, parrafo, saltado = String[], nothing, String[], false
    function cerrar!()
        isempty(parrafo) && return
        p = join(parrafo, '\n')
        if todo || occursin(r"\$|^\s*!!!|^#{1,6}\s"m, p)
            saltado && !isempty(res) && push!(res, "[…]")
            push!(res, p)
            saltado = false
        else
            saltado = true
        end
        empty!(parrafo)
    end
    for l in split(t, '\n')
        m = match(VALLA, l)
        if valla !== nothing
            (m !== nothing && m[2][1] == valla[1] && length(m[2]) >= length(valla) && m[3] === nothing) && (valla = nothing)
        elseif m !== nothing
            cerrar!(); valla = m[2]; saltado = true
        elseif isempty(strip(l))
            cerrar!()
        else
            push!(parrafo, l)
        end
    end
    cerrar!()
    return join(res, "\n\n")
end
recorta_fin(s, n) = length(s) <= n ? s : first(s, n) * "[…]"

"""
    contexto(raiz, carpeta, antes, trozo, despues; capitulo = false) -> NamedTuple

La sección (de su «##» al siguiente) con el trozo marcado entre ⟦ y ⟧ (o el capítulo entero, si `capitulo`), recortada
alrededor del trozo; los títulos; y los conceptos que el códice explica después (del mapa).
"""
function contexto(raiz, carpeta, antes, trozo, despues; capitulo = false)
    texto = antes * trozo * despues
    lineas = split(texto, '\n')
    enc = encabezados(lineas)
    l_ini = count(==('\n'), antes) + 1                 # (la línea en que empieza el trozo, y en la que acaba)
    l_fin = l_ini + count(==('\n'), trozo)
    i_cap = findfirst(e -> e[2] == 1, enc)
    titulo_cap = i_cap === nothing ? replace(carpeta, '_' => ' ') : titulo_sin_nivel(strip(enc[i_cap][3]))
    # (la sección: el último «#» o «##» antes del trozo; acaba antes del siguiente tras el final del trozo)
    k = findlast(e -> e[2] <= 2 && e[1] <= l_ini, enc)
    seccion = k === nothing ? titulo_cap : titulo_sin_nivel(strip(enc[k][3]))
    # (la sección del trozo: de su encabezado al siguiente del mismo nivel o más)
    desde = k === nothing ? 1 : enc[k][1]
    sig = findfirst(e -> e[2] <= 2 && e[1] > l_fin, enc)
    hasta = sig === nothing ? length(lineas) : enc[sig][1] - 1
    la = split(antes, '\n')                             # (la última es el principio de la línea del trozo)
    ld = split(despues, '\n')                           # (la primera es el final de la línea del trozo)
    a = join(la[desde:end], '\n')
    d = join(ld[1:min(length(ld), hasta - l_fin + 1)], '\n')
    if capitulo                                        # (para la notación, sin el código: está en el texto)
        a, d = notacion_de(a; todo = true), notacion_de(d; todo = true)
    end
    alrededor = recorta_inicio(a, MAX_SECCION ÷ 2) * ABRE * trozo * CIERRA * recorta_fin(d, MAX_SECCION ÷ 2)
    if capitulo
        # (para la notación, además, lo del resto del capítulo donde está la notación: los títulos y los párrafos con
        #  fórmulas o que abren un bloque !!!, sin el código. Con el capítulo entero, un modelo que razona tarda
        #  minutos y se pasa del tiempo límite: medido con LLAMUS, 20-12-2026)
        resto_antes = notacion_de(join(la[1:desde-1], '\n'))
        resto_despues = notacion_de(join(ld[min(length(ld) + 1, hasta - l_fin + 2):end], '\n'))
        alrededor = recorta_inicio(resto_antes, MAX_CAPITULO ÷ 2) * (isempty(resto_antes) ? "" : "\n[…]\n\n") * alrededor *
                    (isempty(resto_despues) ? "" : "\n\n[…]\n") * recorta_fin(resto_despues, MAX_CAPITULO ÷ 2)
    end
    # (los conceptos de después: los del mapa, por la posición de la sección en Mapa/secciones.json, que empareja los
    #  encabezados en orden; con el mapa desfasado, aproximados)
    _, desp = try
        conceptos_alrededor(raiz, carpeta, (indice = k === nothing ? 0 : k,); maximo = MAX_CONCEPTOS)
    catch
        String[], String[]
    end
    return (; alrededor, seccion, capitulo = titulo_cap, despues = desp)
end

"""
    mensajes(raiz, datos) -> (sistema, usuario)

Las instrucciones y el mensaje para el modelo. `datos`: {carpeta, accion, antes, seleccion, despues, peticion}.
"""
function mensajes(raiz, datos)
    accion = String(get(datos, "accion", ""))
    accion in ACCIONES || error(ta("acción desconocida: {accion}"; accion = accion))
    carpeta = String(get(datos, "carpeta", ""))
    Editor.pagina(raiz, carpeta)                        # (que sea un capítulo de verdad)
    antes, trozo, despues = partes(datos)
    peticion = strip(String(get(datos, "peticion", "")))
    accion == "libre" && isempty(peticion) && error(ta("Escribe qué quieres que haga el asistente con el trozo."))
    length(peticion) > MAX_PETICION && (peticion = first(peticion, MAX_PETICION))
    c = contexto(raiz, carpeta, antes, trozo, despues; capitulo = accion == "notacion")
    sistema = rellenar(instrucciones_base(); tarea = rellenar(tarea(accion); peticion))
    usuario = rellenar(rotulos(); libro = titulo_libro(raiz), capitulo = c.capitulo, seccion = c.seccion,
                       despues = isempty(c.despues) ? ninguno() : join(c.despues, "\n"),
                       alrededor_rotulo = accion == "notacion" ? rotulo_capitulo() : rotulo_seccion(),
                       alrededor = c.alrededor, trozo = trozo)
    return sistema, usuario
end

"El texto para pegar en un chat (sin modelo por la API): las instrucciones y el mensaje, juntos."
peticion(raiz, datos) = (s = mensajes(raiz, datos); objeto("texto" => s[1] * "\n\n---\n\n" * s[2]))

# ── La respuesta ──
"""
    limpiar(texto) -> String

La sugerencia sin lo que suelen añadir los modelos: una valla que la envuelve entera (```markdown … ```), las marcas
⟦ ⟧ si las repite, las líneas en blanco de los extremos.
"""
function limpiar(texto)
    t = replace(strip(String(texto)), "\r\n" => "\n", ABRE => "", CIERRA => "")
    m = match(r"^(`{3,}|~{3,})[ \t]*(markdown|md|markdeep|text|texto|none)?[ \t]*\n(.*)\n\1[ \t]*$"si, t)
    m !== nothing && (t = m[3])
    # (las líneas en blanco de los extremos, pero no la sangría de la primera línea: el contenido de un bloque la lleva)
    return String(rstrip(replace(t, r"^(?:[ \t]*\n)+" => "")))
end

# ── Las comprobaciones (sin modelo) ──
const CITA = r"@([A-Za-z0-9_][\w:\-]*(?:\.[\w:\-]+)*)"
const REFERENCIA = r"\[\[##?([^\]\s]+)\]\]"
const ETIQUETA = r"^[ \t]*!!![ \t]*[A-Za-z]+[ \t]*:[ \t]*#([^\s#]+)"m
const VALLA = r"^([ \t]*)(~{3,}|`{3,})[ \t]*([A-Za-z][\w+-]*)?[^\n]*$"

"Las líneas fuera de las vallas de código, sin el código en línea (lo que cuenta como texto)."
function solo_texto(t)
    fuera, valla = String[], nothing
    for l in split(t, '\n')
        m = match(VALLA, l)
        if m !== nothing && (valla === nothing || (m[2][1] == valla[1] && length(m[2]) >= length(valla)))
            valla = valla === nothing ? m[2] : nothing
            continue
        end
        valla === nothing && push!(fuera, replace(l, r"(`+).*?\1" => ""))
    end
    return join(fuera, '\n')
end
citas(t) = Set(m[1] for g in eachmatch(r"\[-?(@[^\]]*)\]|\{(@[^}\s]+)\}", solo_texto(t)) for m in eachmatch(CITA, something(g[1], g[2])))
referencias(t) = Set(m[1] for m in eachmatch(REFERENCIA, solo_texto(t)))
etiquetas(t) = Set(m[1] for m in eachmatch(ETIQUETA, solo_texto(t)))
"Las fórmulas del texto (entre dólares, sueltas o dobles), en orden."
function formulas(t)
    s = replace(solo_texto(t), "\\\$" => "")
    return [strip(something(m[1], m[2])) for m in eachmatch(r"\$\$(.+?)\$\$|\$([^\$\n]+?)\$"s, s)]
end
"¿Queda un dólar sin pareja? (sin los escapados ni los de las fórmulas dobles completas)"
dolar_suelto(t) = isodd(count(==('$'), replace(replace(solo_texto(t), "\\\$" => ""), r"\$\$.+?\$\$"s => "")))
"Las fórmulas con < o > pegados a algo (markdeep y el navegador los toman por una etiqueta HTML)."
pegados(t) = Set(f for f in formulas(t) if occursin(r"[^\s\\]<|<[^\s=]|[^\s\\-]>|>[^\s=]", f))
"Los bloques !!! cuyo contenido (la línea siguiente que no está en blanco) no va sangrado."
function sin_sangria(t)
    lineas = split(solo_texto(t), '\n')
    res = String[]
    for (i, l) in enumerate(lineas)
        m = match(r"^([ \t]*)!!!", l)
        m === nothing && continue
        j = findnext(x -> !isempty(strip(x)), lineas, i + 1)
        j === nothing && continue
        length(match(r"^[ \t]*", lineas[j]).match) <= length(m[1]) && push!(res, strip(l))
    end
    return res
end
"Los bloques de código de la sugerencia que no son código válido: [(lenguaje, error)] (sin ejecutarlos)."
function codigo_invalido(t)
    res, valla, lenguaje, cuerpo, sangria = Tuple{String, String}[], nothing, "", String[], 0
    for l in split(t, '\n')
        m = match(VALLA, l)
        if valla === nothing
            m === nothing && continue
            valla, lenguaje, cuerpo, sangria = m[2], lowercase(something(m[3], "")), String[], length(m[1])
        elseif m !== nothing && m[2][1] == valla[1] && length(m[2]) >= length(valla) && m[3] === nothing
            leng = lenguaje == "js" ? "javascript" : lenguaje
            if leng in ("julia", "python", "javascript")
                ok, err = codigo_valido(join(cuerpo, '\n'), leng)
                ok === false && push!(res, (leng, first(string(err), 300)))
            end
            valla = nothing
        else
            push!(cuerpo, replace(l, Regex("^[ \\t]{0,$sangria}") => ""))     # (sin la sangría de su valla)
        end
    end
    return res
end

"""
    comprobar(raiz, datos) -> {avisos}

Las comprobaciones de una sugerencia (`propuesta`) para el trozo (`seleccion`, entre `antes` y `despues`), puesta como
dice `modo` («sustituir» o «insertar»): lo que el editor avisaría de nuevo con ella, lo que se pierde del trozo y los
escollos de markdeep. Solo lo NUEVO: lo que ya tenía el capítulo no se cuenta.
"""
function comprobar(raiz, datos)
    antes, trozo, despues = partes(datos)
    propuesta = replace(String(get(datos, "propuesta", "")), "\r\n" => "\n")
    modo = String(get(datos, "modo", "sustituir"))
    accion = String(get(datos, "accion", ""))
    avisos = String[]
    isempty(strip(propuesta)) && return objeto("avisos" => [ta("La sugerencia está vacía.")])
    sustituye = modo == "sustituir"
    nuevo = sustituye ? antes * propuesta * despues : antes * trozo * "\n\n" * propuesta * "\n\n" * despues
    # (lo que el editor avisaría de NUEVO: por su mensaje, que no lleva la línea, que cambia)
    cuenta(avs) = (d = Dict{String, Int}(); for a in avs; d[a["mensaje"]] = get(d, a["mensaje"], 0) + 1; end; d)
    viejos = cuenta(Editor.comprobar(raiz, antes * trozo * despues))
    for (m, n) in cuenta(Editor.comprobar(raiz, nuevo))
        n > get(viejos, m, 0) && push!(avisos, m)
    end
    # (lo que se pierde del trozo, si lo sustituye)
    if sustituye
        for c in sort(collect(setdiff(citas(trozo), citas(propuesta))))
            push!(avisos, ta("Se pierde la cita @{id} del trozo original."; id = c))
        end
        for r in sort(collect(setdiff(referencias(trozo), referencias(propuesta))))
            push!(avisos, ta("Se pierde la referencia [[#{etiqueta}]] del trozo original."; etiqueta = r))
        end
        for e in sort(collect(setdiff(etiquetas(trozo), etiquetas(propuesta))))
            push!(avisos, ta("Desaparece la etiqueta #{etiqueta}, que pueden citar otras partes del códice."; etiqueta = e))
        end
        if accion == "redaccion"
            for f in unique(setdiff(formulas(trozo), formulas(propuesta)))
                push!(avisos, ta("Cambia la fórmula «{formula}»: al revisar la redacción, las fórmulas deberían quedar igual."; formula = f))
            end
        end
    end
    # (los escollos de markdeep que trae la sugerencia y no tenía el trozo)
    dolar_suelto(propuesta) && !dolar_suelto(trozo) &&
        push!(avisos, ta("Hay un signo de dólar sin pareja: una fórmula sin cerrar."))
    for f in sort(collect(setdiff(pegados(propuesta), pegados(trozo))))
        push!(avisos, ta("En la fórmula «{formula}», < o > van pegados a algo: markdeep la rompe. Pon un espacio a cada lado."; formula = f))
    end
    for b in setdiff(sin_sangria(propuesta), sin_sangria(trozo))
        push!(avisos, ta("El contenido del bloque «{bloque}» no está sangrado: markdeep lo dejaría vacío. Sangra su contenido con 4 espacios."; bloque = b))
    end
    for (leng, err) in codigo_invalido(propuesta)
        push!(avisos, ta("El código de {lenguaje} de la sugerencia no es válido: {error}"; lenguaje = leng, error = err))
    end
    return objeto("avisos" => unique(avisos))
end

# ── El modelo ──
"El modelo de las herramientas del autor: [modelos] generar de libro.toml, o el del llm.toml."
nombre_modelo(raiz) = string(something(dato(configuracion_libro(raiz), "modelos", "generar", ""), ""))

"""
    disponible(raiz) -> {modelo, nombre, destino}

¿Hay un modelo por la API? (una dirección en el llm.toml o en el entorno); su nombre y el servidor al que van las
peticiones (nunca la clave).
"""
function disponible(raiz)
    c = try
        ClienteLLM.configuracion_llm()
    catch
        nothing
    end
    url = c === nothing ? "" : strip(string(c.url))
    m = match(r"^[a-zA-Z][a-zA-Z0-9+.-]*://(?:[^@/]*@)?([^/:?#]+)", url)
    nombre = nombre_modelo(raiz)
    return objeto("modelo" => !isempty(url), "nombre" => isempty(nombre) && c !== nothing ? string(c.modelo) : nombre,
                  "destino" => m === nothing ? "" : String(m[1]))
end

# Las peticiones en marcha: identificador → {estado («pensando», «hecho», «error»), inicio, y su resultado o su error}
const TRABAJOS = Dict{String, Dict{String, Any}}()
const CERROJO = ReentrantLock()
const MAX_TRABAJOS = 20

"""
    pedir!(raiz, datos) -> {id}

Pide la sugerencia al modelo en segundo plano. `datos`: los de `mensajes` y `modo` (cómo se pondrá: «sustituir» o
«insertar», para comprobarla). Se sabe cómo va con `estado(id)`.
"""
function pedir!(raiz, datos)
    sistema, usuario = mensajes(raiz, datos)
    nombre = nombre_modelo(raiz)
    m = ClienteLLM.ModeloAPI(; modelo = isempty(nombre) ? nothing : nombre)
    # (con su propio tiempo límite, más holgado: va en segundo plano y el autor sigue escribiendo; un modelo que razona
    #  tarda unos 5 minutos en comprobar la notación —medido con LLAMUS, 20-12-2026—, más que los 300 s habituales)
    modelo = ClienteLLM.ModeloAPI(m.url, m.clave, m.modelo, m.modelo_embeddings, max(m.tiempo_limite, TIEMPO_LIMITE))
    id = randstring(12)
    lock(CERROJO) do
        # (las viejas fuera: se guardan las últimas)
        if length(TRABAJOS) >= MAX_TRABAJOS
            for k in first(sort(collect(keys(TRABAJOS)); by = k -> TRABAJOS[k]["inicio"]), length(TRABAJOS) - MAX_TRABAJOS + 1)
                delete!(TRABAJOS, k)
            end
        end
        TRABAJOS[id] = Dict{String, Any}("estado" => "pensando", "inicio" => time(), "modelo" => modelo.modelo)
    end
    @async begin
        r = try
            respuesta = ClienteLLM.responder(modelo, [ClienteLLM.sistema(sistema), ClienteLLM.usuario(usuario)]; temperatura = 0.3)
            texto = limpiar(respuesta.texto)
            avisos = String(get(datos, "accion", "")) == "notacion" ? String[] :
                     comprobar(raiz, merge(Dict{String, Any}(datos), Dict{String, Any}("propuesta" => texto)))["avisos"]
            Dict{String, Any}("estado" => "hecho", "propuesta" => texto, "avisos" => avisos,
                              "segundos" => round(respuesta.segundos; digits = 1))
        catch e
            msg = first(sprint(showerror, e), 800)
            # (un modelo que razona puede pasarse del tiempo límite: se dice qué hacer)
            occursin(r"timed out|Timeout"i, msg) &&
                (msg = ta("El modelo ha tardado más de {n} minutos, el tiempo límite: vuelve a pedirlo, con un trozo más corto, o aumenta tiempo_limite en el llm.toml."; n = round(Int, modelo.tiempo_limite / 60)) * " (" * first(msg, 200) * ")")
            Dict{String, Any}("estado" => "error", "error" => msg)
        end
        lock(CERROJO) do
            haskey(TRABAJOS, id) && merge!(TRABAJOS[id], r)
        end
    end
    return objeto("id" => id, "modelo" => modelo.modelo)
end

"Cómo va una petición: {estado, segundos, y propuesta y avisos, o error}."
function estado(id)
    e = lock(CERROJO) do
        get(TRABAJOS, id, nothing)
    end
    e === nothing && error(ta("Esa petición al asistente ya no existe (¿se ha reiniciado el panel?)."))
    r = Dict{String, Any}(k => v for (k, v) in e if k != "inicio")
    e["estado"] == "pensando" && (r["segundos"] = round(Int, time() - e["inicio"]))
    return r
end

"Olvida una petición (la respuesta, si llega, ya no se usa)."
cancelar!(id) = (lock(CERROJO) do; delete!(TRABAJOS, id); end; objeto("ok" => true))

"""
    responder_a(raiz, datos) -> {propuesta, avisos}

Sin modelo por la API: la respuesta que el autor ha pegado de un chat (`respuesta`), limpia y comprobada como la del
modelo.
"""
function responder_a(raiz, datos)
    texto = limpiar(String(get(datos, "respuesta", "")))
    avisos = String(get(datos, "accion", "")) == "notacion" ? String[] :
             comprobar(raiz, merge(Dict{String, Any}(datos), Dict{String, Any}("propuesta" => texto)))["avisos"]
    return objeto("propuesta" => texto, "avisos" => avisos)
end

end # module
