#=
actualizar_bibliografia.jl — valida el registro de referencias (Bibliografia/referencias.json), busca dónde se usa cada
una y escribe Bibliografia/referencias.js (window.LIBRO_REFERENCIAS), que leen las páginas (md/referencias.js). (En Julia
desde PLAN_SISTEMA_JULIA.md, F4: hace lo mismo que actualizar_bibliografia.py.)

    julia --project=Julia/Servidor herramientas/bibliografia/actualizar_bibliografia.jl

Se usa una referencia en una página si la cita ([@id], [@id, loc], [@a; @b], {@id}, {@id, loc}) o si está en la lista de
lecturas de su sección de referencias (<div class="referencias" data-lecturas="id1,id2">). Errores: ids repetidos o mal
formados, tipos desconocidos, citas a ids que no existen. Avisos: referencias sin usar y sin revisar. EJECUTARLO tras
editar el registro o las citas de un capítulo (lo hace también el panel al guardar). Escribe también las lecturas de
cada página (lecturas: {página: [ids]}, para los cursos de los itinerarios, Mapa/curso.js) y, con fuentes_mapa, las
fuentes de cada concepto del mapa (Mapa/fuentes.js). Desde Julia: `ActualizarBibliografia.actualizar(raiz; io)`.
=#
isdefined(Main, :Comun) || Base.include(Main, joinpath(@__DIR__, "..", "comun", "Comun.jl"))
isdefined(Main, :ComunBibliografia) || Base.include(Main, joinpath(@__DIR__, "comun.jl"))

module ActualizarBibliografia

using Main.Comun
using Main.ComunBibliografia

export citas_de

const RE_ID = r"^[a-z][a-z0-9_-]*$"
const RE_CITA = r"\[@([^\]\n]+)\]|\{@([^}\n]+)\}"
const RE_LECTURAS = r"class=\"referencias\"[^>]*data-lecturas=\"([^\"]*)\""
const RE_VALLA = r"^\s*(~{3,}|`{3,})"
const PRIVADOS = ("revisado", "nota_revision")           # (lo de la revisión no se publica)
const SEP = Sys.iswindows() ? "\\" : "/"

# Las páginas como las encuentra glob de Python (sin lo oculto; en cada patrón, en el orden de sus rutas)
function glob_python(raiz, patron)
    partes = split(patron, '/')
    res = String[]
    function visitar(d, rel, i)
        i > length(partes) && (isfile(d) && push!(res, rel); return)
        p = partes[i]
        if p == "**"
            visitar(d, rel, i + 1)                                   # (** puede ser «ninguna carpeta»)
            isdir(d) || return
            for n in readdir(d)
                startswith(n, ".") && continue
                isdir(joinpath(d, n)) && visitar(joinpath(d, n), isempty(rel) ? n : rel * SEP * n, i)
            end
        elseif occursin('*', p)
            isdir(d) || return
            for n in readdir(d)
                startswith(n, ".") && continue
                casa_comodin(n, p) && visitar(joinpath(d, n), isempty(rel) ? n : rel * SEP * n, i + 1)
            end
        else
            f = joinpath(d, p)
            ispath(f) && visitar(f, isempty(rel) ? p : rel * SEP * p, i + 1)
        end
    end
    visitar(raiz, "", 1)
    return sort(unique(res))
end
paginas(raiz) = vcat([glob_python(raiz, p) for p in ("Temas/*/index.html", "Compl/**/*.html",
                                                    carpeta_relativa(raiz, "proyectos") * "/index.html", "index.html")]...)

"Las claves citadas y las de la lista de lecturas (unas y otras, fuera de los bloques de código y del código en línea: un
capítulo que ENSEÑA cómo se escriben no las cita)."
function citas_de(texto)
    citadas, lecturas, valla = String[], String[], nothing
    for linea in split(texto, '\n')
        m = match(RE_VALLA, linea)
        if m !== nothing
            # Como markdeep-plus: abre cualquier valla; cierra solo una línea con SOLO la valla del mismo símbolo
            if valla === nothing
                valla = m[1]
            elseif m[1][1] == valla[1] && occursin(r"^\s*(~{3,}|`{3,})\s*$", linea)
                valla = nothing
            end
            continue
        end
        valla === nothing || continue
        sin_codigo = replace(linea, r"`[^`]*`" => "")
        for m in eachmatch(RE_LECTURAS, sin_codigo), k in split(m[1], ',')
            isempty(strip(k)) || push!(lecturas, String(strip(k)))
        end
        for c in eachmatch(RE_CITA, sin_codigo)
            for trozo in split(something(c[1], c[2]), ';')
                clave = strip(split(lstrip(strip(trozo), '@'), ',')[1])
                isempty(clave) || push!(citadas, clave)
            end
        end
    end
    return citadas, lecturas
end

function actualizar(raiz = RAIZ_SISTEMA; io = stdout)
    errores, avisos = String[], String[]
    registro = leer_registro(raiz)
    refs = Objeto()
    for r in get(registro, "referencias", [])
        i = get(r, "id", "")
        if !occursin(RE_ID, i)
            push!(errores, ta("id no válido: «{id}» (minúsculas, cifras, _ y -; p. ej. sutton2018)"; id = i))
        elseif haskey(refs, i)
            push!(errores, ta("id repetido: {id}"; id = i))
        end
        get(r, "type", nothing) in TIPOS || push!(errores, ta("{id}: tipo desconocido «{tipo}»"; id = i, tipo = texto_python(get(r, "type", nothing))))
        verdadero(get(r, "title", nothing)) || push!(errores, ta("{id}: sin título (si tiene DOI: verificar.jl --completar)"; id = i))
        verdadero(anio(r)) || push!(avisos, ta("{id}: sin año"; id = i))
        get(r, "acceso", nothing) in ("abierto", "pago", nothing) || push!(errores, ta("{id}: acceso debe ser «abierto» o «pago»"; id = i))
        refs[i] = r
    end
    uso, lecturas_de = Objeto(), Objeto()
    for rel_os in paginas(raiz)
        rel = replace(rel_os, '\\' => '/')
        texto = replace(read(joinpath(raiz, rel_os), String), "\r\n" => "\n", "\r" => "\n")
        citadas, lecturas = citas_de(texto)
        isempty(lecturas) || (lecturas_de[rel] = lecturas)
        for k in vcat(citadas, lecturas)
            if !haskey(refs, k)
                push!(errores, ta("{pagina}: cita una referencia que no existe: {id}"; pagina = rel, id = k))
            else
                lista = get!(uso, k, String[])
                rel in lista || push!(lista, rel)
            end
        end
    end
    for i in keys(refs)
        haskey(uso, i) || push!(avisos, ta("{id}: no la usa ninguna página"; id = i))
    end
    ver = leer_verificacion(raiz)
    sin_revisar = [i for (i, r) in refs if !verdadero(get(r, "revisado", nothing))]
    publico = Objeto()
    for (i, r) in refs
        publico[i] = objeto([k => v for (k, v) in r if !(k in PRIVADOS)]...)
    end
    escribir_texto(joinpath(raiz, "Bibliografia", "referencias.js"),
        "// Generado por herramientas/bibliografia/actualizar_bibliografia.jl a partir de referencias.json: no editar a mano.\n" *
        "window.LIBRO_REFERENCIAS = " * json_texto(objeto("referencias" => publico, "uso" => uso, "lecturas" => lecturas_de)) * ";\n")
    Base.invokelatest(getfield(getfield(Main, :FuentesMapa), :principal), raiz; io)   # (fuentes_mapa.jl: se carga al final de este fichero)
    verificadas = count(i -> get(get(ver, i, Objeto()), "estado", nothing) == "coincide", keys(refs))
    println(io, ta("Referencias: {n} · usadas: {usadas} · sin revisar: {sin_revisar} · verificadas automáticamente: {verificadas}";
                   n = length(refs), usadas = length(uso), sin_revisar = length(sin_revisar), verificadas = verificadas))
    println(io, "\n", ta("AVISOS ({n})"; n = length(avisos)))
    foreach(a -> println(io, "  ", a), avisos)
    println(io, "\n", ta("ERRORES ({n})"; n = length(errores)))
    foreach(e -> println(io, "  ", e), errores)
    return errores
end

main(args) = isempty(actualizar()) ? 0 : 1

end # module ActualizarBibliografia

# (fuentes_mapa usa citas_de de aquí y aquí se usa fuentes_mapa: se carga después del módulo, antes de ejecutar nada)
isdefined(Main, :FuentesMapa) || Base.include(Main, joinpath(@__DIR__, "fuentes_mapa.jl"))

abspath(PROGRAM_FILE) == (@__FILE__) && exit(ActualizarBibliografia.main(ARGS))
