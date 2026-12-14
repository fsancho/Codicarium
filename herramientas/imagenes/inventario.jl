#=
inventario.jl — el registro de créditos de las imágenes del libro (img/creditos.json) (en Julia desde
PLAN_SISTEMA_JULIA.md, F3: hace lo mismo que inventario.py)

    julia --project=Julia/Servidor herramientas/imagenes/inventario.jl           (desde la raíz)

Recorre las páginas del libro, apunta cada imagen que usan (local; las externas, aparte) con las páginas en que aparece
y su CONTEXTO (texto alternativo y líneas cercanas), y la añade al registro si no estaba. Lo ya clasificado NO se toca:
se puede ejecutar cuantas veces haga falta. Las imágenes que ya no usa ninguna página se marcan con "sin_uso": true.
Se salta lo que git ignora (.gitignore): p. ej. la copia de otro proyecto dentro del libro, o publicar/; y las páginas
que el códice no publica (`[web] excluir` de libro.toml: sus imágenes no son del códice).
No cuenta las imágenes escritas como CÓDIGO (en un bloque entre vallas, ``` o ~~~, o en `…`): son ejemplos de cómo se
pone una imagen, no imágenes de la página.
La portada del códice (`[portal] portada` de libro.toml) y su original (`…_original.png`) cuentan como en uso.

Cada entrada (clave = ruta desde la raíz):
  paginas, contexto              dónde se usa (lo rellena este programa)
  tipo                           infografia, retrato, foto, grafica, diagrama, animacion, figura_libro, captura, logo,
                                 ilustracion, otro
  origen                         propia, propia_notebooklm, ajena_libre, ajena, desconocido
  autor, fuente, licencia        si es ajena (fuente = URL o referencia)
  accion                         mantener, atribuir, sustituir, regenerar_julia, redibujar, buscar_commons
  nota                           texto libre
  propuesta                      la preclasificación automática (orientativa)
  revisado                       true cuando el autor la ha confirmado (desde el panel)

Las infografías «de un vistazo» (del autor, generadas con NotebookLM a partir del texto) se marcan directamente como
propias y revisadas. Desde Julia: `Inventario.inventario(raiz; io)`.
=#
isdefined(Main, :Comun) || Base.include(Main, joinpath(@__DIR__, "..", "comun", "Comun.jl"))

module Inventario

using Main.Comun

const EXCLUIR = ("_antiguos", "archivar", "examenes", ".git", "herramientas", "descargas")
# (el texto alternativo puede ocupar varias líneas y llevar corchetes: «![Figura [x]: una leyenda⏎larga](img/a.png)»;
# con «.*?», una leyenda en dos líneas no se veía y su imagen salía «sin uso»; hasta dos niveles de corchetes: una cita
# a un bloque en la leyenda, «…según el Ejemplo [[##ex-x]]», también)
const IMAGEN = r"!\[((?:[^\[\]]|\[(?:[^\[\]]|\[[^\[\]]*\])*\])*)\]\(([^)\s]+\.(?:png|jpe?g|gif|webp|svg))(?:\s[^)]*)?\)|<img[^>]*src=\"([^\"]+)\"[^>]*>"i
const SEP = Sys.iswindows() ? "\\" : "/"

# Como os.path.normpath + «/»: «Temas/X/../img/a.png» → «Temas/img/a.png»
norm(p) = replace(normpath(p), '\\' => '/')

# Lo que git ignora en el libro (rutas desde la raíz, con «/»; las carpetas, acabadas en «/»). Sin git, nada.
function ignorado_por_git(raiz)
    salida = IOBuffer()
    p = try
        run(pipeline(Cmd(`git -C $raiz ls-files -z --others --ignored --exclude-standard --directory`; ignorestatus = true);
                     stdout = salida, stderr = devnull))
    catch
        return String[]
    end
    p.exitcode == 0 || return String[]
    return [String(x) for x in split(String(take!(salida)), '\0') if !isempty(x)]
end

# Las páginas como las encuentra glob('**/*.html', recursive=True) de Python: sin carpetas ocultas, con el separador del
# sistema, en el orden de esas rutas; sin lo que git ignora
function paginas(raiz)
    res = String[]
    ignorado = ignorado_por_git(raiz)
    fuera(r) = (r = replace(r, '\\' => '/'); any(i -> r == i || r * "/" == i || (endswith(i, "/") && startswith(r, i)), ignorado))
    function visitar(d, rel)
        for n in readdir(d)
            startswith(n, ".") && continue
            f, r = joinpath(d, n), isempty(rel) ? n : rel * SEP * n
            fuera(r) && continue
            isdir(f) ? visitar(f, r) : (endswith(n, ".html") && push!(res, r))
        end
    end
    visitar(raiz, "")
    return sort(res)
end

# El texto sin el CÓDIGO: los bloques entre vallas (``` o ~~~, de 3 o más, también sangrados) y el código en línea
# (`…`, ``…``) se vuelven espacios. Cada trozo ocupa lo mismo en bytes y los saltos de línea se quedan: las posiciones
# de lo demás no cambian. Una imagen en un ejemplo de código («![Figura [x]: …](img/x.png)», para enseñar cómo se pone)
# no es una imagen de la página. Una valla sin cerrar llega hasta el final, como en markdeep.
const VALLA = r"^[ \t]*(`{3,}|~{3,})"
const CODIGO_EN_LINEA = r"(`+)[^`\n][^\n]*?\1"
en_blanco(x) = " "^ncodeunits(x)
function sin_codigo(texto)
    lineas = split(texto, '\n')
    valla = ""                                         # la valla abierta («~~~~», «```»…) o "" fuera de un bloque
    for (i, l) in enumerate(lineas)
        if isempty(valla)
            m = match(VALLA, l)
            if m === nothing
                lineas[i] = replace(l, CODIGO_EN_LINEA => en_blanco)
            else
                valla = m[1]; lineas[i] = en_blanco(l)
            end
        else
            m = match(VALLA, l)
            # (cierra una valla del mismo carácter, al menos tan larga, sola en su línea)
            m !== nothing && m[1][1] == valla[1] && length(m[1]) >= length(valla) &&
                isempty(strip(l[m.offset + ncodeunits(m.match):end])) && (valla = "")
            lineas[i] = en_blanco(l)
        end
    end
    return join(lineas, '\n')
end

# Las páginas que otra INCRUSTA (<div class="incrustado" data-src="…">, md/incrustados.js): un simulador, una
# aplicación… son páginas ajenas, no texto del libro (la de NetLogo Web lleva todo su JavaScript, con textos que
# parecían imágenes). Rutas normalizadas desde la raíz, como las de las imágenes.
const INCRUSTADO = r"<div\b[^>]*\bclass=\"incrustado\"[^>]*>"
function incrustadas(raiz, lista)
    res = Set{String}()
    for pagina in lista
        texto = read(joinpath(raiz, pagina), String)
        for m in eachmatch(INCRUSTADO, texto)
            s = match(r"\bdata-src=\"([^\"]+)\"", m.match)
            s === nothing && continue
            src = s[1]
            (startswith(src, "http:") || startswith(src, "https:") || startswith(src, "//")) && continue
            push!(res, norm(joinpath(dirname(replace(pagina, '\\' => '/')), split(src, ['?', '#'])[1])))
        end
    end
    return res
end

function inventario(raiz = RAIZ_SISTEMA; io = stdout)
    usos = Pair{String, Any}[]                         # ruta => {paginas, contexto, vistazo, alt} (en orden de aparición)
    indice_usos = Dict{String, Int}()
    externas = Pair{String, Vector{String}}[]
    no_publicadas = String[string(x) for x in dato(configuracion_libro(raiz), "web", "excluir", String[])]
    lista = [p for p in paginas(raiz) if !any(x -> occursin(x, p), EXCLUIR) &&
                                         !casa_algun_comodin(replace(p, '\\' => '/'), no_publicadas)]
    ajenas = incrustadas(raiz, lista)
    for pagina in lista
        norm(pagina) in ajenas && continue
        bytes = read(joinpath(raiz, pagina))
        texto = isvalid(String, bytes) ? String(bytes) : String(filter(isvalid, collect(String(bytes))))   # (errors='ignore')
        texto = replace(texto, "\r\n" => "\n")
        lineas = split(texto, '\n')
        # (en el texto entero, no línea a línea: una imagen con la leyenda en dos líneas no se veía)
        inicios = [1; [i + 1 for i in findall(==('\n'), texto)]]       # dónde empieza cada línea
        for m in eachmatch(IMAGEN, sin_codigo(texto))  # (las posiciones son las mismas que en `texto`)
            n = searchsortedlast(inicios, m.offset); linea = lineas[n]
            begin
                alt, src = something(m[1], ""), something(m[2], m[3])
                if startswith(src, "http:") || startswith(src, "https:") || startswith(src, "data:")
                    i = findfirst(p -> p.first == src, externas)
                    i === nothing ? push!(externas, src => [norm(pagina)]) : push!(externas[i].second, norm(pagina))
                    continue
                end
                ruta = norm(joinpath(dirname(replace(pagina, '\\' => '/')), replace(src, '\\' => '/')))
                # Dentro de un bloque «!!!... de un vistazo ...»: la imagen va sangrada, justo debajo de su título
                vistazo = (startswith(linea, " ") || startswith(linea, "\t")) &&
                          any(l -> occursin(r"^\s*!!!.*de un vistazo"i, l), lineas[max(1, n - 3):n-1])
                ctx = join([strip(x) for x in lineas[max(1, n - 2):min(length(lineas), n + 2)] if !isempty(strip(x))], " ")
                ctx = first(replace(ctx, r"\s+" => " "), 400)
                k = get(indice_usos, ruta, 0)
                if k == 0
                    push!(usos, ruta => Dict{String, Any}("paginas" => String[], "contexto" => String[], "vistazo" => false, "alt" => ""))
                    k = indice_usos[ruta] = length(usos)
                end
                u = usos[k].second
                norm(pagina) in u["paginas"] || push!(u["paginas"], norm(pagina))
                length(u["contexto"]) < 2 && push!(u["contexto"], ctx)
                isempty(u["alt"]) && (u["alt"] = alt)
                u["vistazo"] = u["vistazo"] || vistazo
            end
        end
    end

    fichero = joinpath(raiz, "img", "creditos.json")
    cfg = configuracion_libro(raiz)                    # las imágenes propias: del autor, con la licencia de los textos
    autor, licencia = dato(cfg, "libro", "autor", ""), dato(cfg, "libro", "licencia_textos", "")
    registro = isfile(fichero) ? leer_json(fichero) : Objeto()
    nuevas = 0
    for (ruta, u) in usos
        e = get(registro, ruta, nothing)
        if e === nothing
            nuevas += 1
            e = objeto("tipo" => "", "origen" => "desconocido", "autor" => "", "fuente" => "", "licencia" => "",
                       "accion" => "", "nota" => "", "propuesta" => Objeto(), "revisado" => false)
            if u["vistazo"]
                for (k, v) in ("tipo" => "infografia", "origen" => "propia_notebooklm", "autor" => autor,
                               "licencia" => licencia, "accion" => "mantener",
                               "nota" => "Infografía «de un vistazo», generada con NotebookLM a partir del texto del tema.",
                               "revisado" => true)
                    e[k] = v
                end
            end
            registro[ruta] = e
        end
        e["paginas"] = u["paginas"]
        e["contexto"] = u["contexto"]
        e["alt"] = u["alt"]
        e["existe"] = ispath(joinpath(raiz, ruta))
        haskey(e, "sin_uso") && delete!(e, "sin_uso")
    end
    # La portada del códice (la ficha del portal, `[portal] portada` de libro.toml) y su original sin reducir
    # (`img/portada_original.png`, que se guarda sin publicar) no salen en ninguna página, pero se usan: nunca «sin uso»
    portada = String(dato(cfg, "portal", "portada", ""))
    del_libro = isempty(portada) ? String[] :
                [norm(portada), norm(joinpath(dirname(portada), splitext(basename(portada))[1] * "_original.png"))]
    sin_uso, borradas = 0, String[]
    for ruta in collect(keys(registro))
        haskey(indice_usos, ruta) && continue
        if ruta in del_libro && ispath(joinpath(raiz, ruta))
            haskey(registro[ruta], "sin_uso") && delete!(registro[ruta], "sin_uso")
            continue
        end
        if !ispath(joinpath(raiz, ruta))                    # el fichero ya no existe: fuera del registro
            push!(borradas, ruta); delete!(registro, ruta)
        else
            registro[ruta]["sin_uso"] = true; sin_uso += 1
        end
    end
    isempty(borradas) || println(io, ta("{n} imágenes borradas: fuera del registro"; n = length(borradas)))

    ordenado = Objeto()
    for k in sort(collect(keys(registro)))
        ordenado[k] = registro[k]
    end
    escribir_texto(fichero, json_texto(ordenado; sangria = 1) * "\n")
    revisadas = count(e -> verdadero(get(e, "revisado", nothing)), values(ordenado))
    println(io, ta("{n} imágenes en uso ({nuevas} nuevas en el registro), {sin_uso} sin uso, {revisadas} revisadas";
                   n = length(usos), nuevas = nuevas, sin_uso = sin_uso, revisadas = revisadas))
    isempty(externas) || println(io, ta("externas (enlazadas, no en el registro): {lista}"; lista = join(first(first.(externas), 5), ", ")))
    return ordenado
end

main(args) = (inventario(); 0)

end # module Inventario

abspath(PROGRAM_FILE) == (@__FILE__) && exit(Inventario.main(ARGS))
