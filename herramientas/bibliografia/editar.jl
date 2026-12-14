#=
editar.jl — los cambios que hace el panel (página Referencias) en Bibliografia/referencias.json (en Julia desde
PLAN_SISTEMA_JULIA.md, F3: hace lo mismo que editar.py)

    julia --project=Julia/Servidor herramientas/bibliografia/editar.jl '<orden en JSON>'

Órdenes:
  {"accion": "revisar", "id": "...", "revisado": true|false, "nota_revision": "..."}
  {"accion": "guardar", "id": "...", "entrada": {...}}     sustituye la entrada (validada; conserva la revisión)
  {"accion": "nueva", "entrada": {...}}                     añade una referencia (con su id)
  {"accion": "bibtex", "id": "...", "bibtex": "@article{…}"}   sustituye sus datos bibliográficos por los del BibTeX
  {"accion": "bibtex", "bibtex": "...", "nuevo_id": "..."}   referencia nueva desde BibTeX (id: apellido + año)
Después regenera referencias.js (actualizar_bibliografia, en este proceso) y escribe en la
salida, en JSON, la entrada resultante y el informe de la actualización. Desde el panel: `EditarReferencias.editar(raiz, orden)`.
=#
isdefined(Main, :Comun) || Base.include(Main, joinpath(@__DIR__, "..", "comun", "Comun.jl"))
isdefined(Main, :ComunBibliografia) || Base.include(Main, joinpath(@__DIR__, "comun.jl"))
isdefined(Main, :Bibtex) || Base.include(Main, joinpath(@__DIR__, "bibtex.jl"))
isdefined(Main, :ActualizarBibliografia) || Base.include(Main, joinpath(@__DIR__, "actualizar_bibliografia.jl"))

module EditarReferencias

using Main.Comun
using Main.ComunBibliografia
import Main.Bibtex
import Main.ActualizarBibliografia
using JSON

const RE_ID = r"^[a-z][a-z0-9_-]*$"

struct ErrorReferencia <: Exception
    mensaje::String
end
Base.showerror(io::IO, e::ErrorReferencia) = print(io, e.mensaje)
falla(m) = throw(ErrorReferencia(m))
# (lo que Python daba como KeyError: un id que no está)
posicion(pos, id) = haskey(pos, id) ? pos[id] : falla("'$(texto_python(id))'")
repr_py(x) = x === nothing ? "None" : x isa AbstractString ? "'" * x * "'" : texto_python(x)

function validar(e)
    occursin(RE_ID, texto_python(get(e, "id", ""))) || falla(ta("id no válido (minúsculas, cifras, _ y -; p. ej. sutton2018)"))
    get(e, "type", nothing) in TIPOS ||
        falla(ta("tipo desconocido: {tipo} (p. ej. book, article-journal, paper-conference, chapter, thesis, webpage)";
                 tipo = repr_py(get(e, "type", nothing))))
    malos = [k for k in keys(e) if k != "id" && !(k in EDITABLES)]
    isempty(malos) || falla(ta("campos no admitidos: {campos}"; campos = join(malos, ", ")))
    get(e, "acceso", nothing) in (nothing, "abierto", "pago") || falla(ta("acceso debe ser «abierto» o «pago»"))
end

function editar(raiz, o)
    reg = leer_registro(raiz)
    refs = reg["referencias"]
    pos = Dict(r["id"] => k for (k, r) in enumerate(refs))
    accion = get(o, "accion", nothing)
    nota = ""
    if accion == "revisar"
        r = refs[posicion(pos, get(o, "id", nothing))]
        r["revisado"] = verdadero(get(o, "revisado", nothing))
        if haskey(o, "nota_revision")
            verdadero(o["nota_revision"]) ? (r["nota_revision"] = o["nota_revision"]) :
                                            (haskey(r, "nota_revision") && delete!(r, "nota_revision"))
        end
        resultado = r
    elseif accion == "guardar"
        k = posicion(pos, get(o, "id", nothing))
        anterior = refs[k]
        e = objeto([k2 => v for (k2, v) in o["entrada"]]...)
        e["id"] = o["id"]                                   # (el id no se cambia desde aquí)
        for c in ("revisado", "nota_revision")              # la revisión se conserva si no viene
            !haskey(e, c) && haskey(anterior, c) && (e[c] = anterior[c])
        end
        validar(e)
        refs[k] = e
        resultado = e
    elseif accion == "nueva"
        e = objeto([k2 => v for (k2, v) in o["entrada"]]...)
        validar(e)
        haskey(pos, e["id"]) && falla(ta("ya existe una referencia con id {id}"; id = e["id"]))
        push!(refs, e)
        resultado = e
    elseif accion == "bibtex"
        # BibTeX pegado desde la web: con "id", sustituye los datos bibliográficos de esa referencia (los campos que el
        # BibTeX no trae se conservan, y también acceso, notas y revisión); sin "id", es una referencia nueva con el id
        # propuesto (apellido + año) o el que se indique en "nuevo_id".
        leidas = try
            Main.Comun.Idioma.cargar!(raiz)             # (el género de las tesis, en el idioma del códice)
            Bibtex.bibtex_a_csl(texto_python(get(o, "bibtex", "")))
        catch err
            err isa Bibtex.ErrorBibtex ? falla(err.mensaje) : rethrow()
        end
        length(leidas) == 1 || falla(ta("el BibTeX debe tener exactamente una entrada (tiene {n})"; n = length(leidas)))
        b = leidas[1]
        if verdadero(get(o, "id", nothing))
            e = refs[posicion(pos, o["id"])]
            cambiados = [k for (k, v) in b if k != "id" && get(e, k, nothing) != v]
            for (k, v) in b
                k != "id" && (e[k] = v)
            end
            validar(e)
            resultado = e
            nota = isempty(cambiados) ? ta("BibTeX importado; cambiados: nada") :
                                        ta("BibTeX importado; cambiados: {campos}"; campos = join(cambiados, ", "))
        else
            verdadero(get(o, "nuevo_id", nothing)) && (b["id"] = o["nuevo_id"])
            haskey(pos, b["id"]) && falla(ta("ya existe una referencia con id {id}: elige otro (p. ej. {id}b)"; id = b["id"]))
            haskey(b, "acceso") || (b["acceso"] = verdadero(get(b, "arxiv", nothing)) ? "abierto" : "pago")
            validar(b)
            push!(refs, b)
            resultado = b
            nota = ta("referencia nueva desde BibTeX: {id}"; id = b["id"])
        end
    else
        falla(ta("acción desconocida: {accion}"; accion = repr_py(accion)))
    end
    escribir_json_bib(registro_bib(raiz), reg)
    # referencias.js y lo que depende del registro (actualizar_bibliografia.jl)
    salida = IOBuffer()
    try
        ActualizarBibliografia.actualizar(raiz; io = salida)
    catch err
        println(salida, sprint(showerror, err))
    end
    informe = String(take!(salida))
    return objeto("entrada" => resultado, "informe" => String(strip(informe)), "nota" => nota)
end

function main(args)
    try
        println(json_texto(editar(RAIZ_SISTEMA, JSON.parse(args[1]))))
    catch e
        e isa ErrorReferencia || rethrow()
        println(stderr, e.mensaje)
        return 1
    end
    return 0
end

end # module EditarReferencias

abspath(PROGRAM_FILE) == (@__FILE__) && exit(EditarReferencias.main(ARGS))
