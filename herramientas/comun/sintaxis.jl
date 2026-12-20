# sintaxis.jl — ¿es un texto código VÁLIDO (que se puede leer, sin ejecutarlo) en su lenguaje? Lo usan las herramientas
# que ponen código propuesto por un modelo en un fichero o en una página: el docstring de una librería
# (ayuda/proponer_docstrings.jl), el código de partida de un ejercicio (ejercicios/proponer_ejercicios.jl).
# Solo Base: Julia, con Meta.parseall; JavaScript, con `node --check`; Python, con `ast.parse` (si hay Python).

"""
    codigo_valido(texto, lenguaje) -> (true | false | nothing, error)

Si `texto` es código válido en `lenguaje` ("julia", "python" o "javascript"): `true`, `false` (con el error) o
`nothing` si no se puede comprobar (sin Node, sin Python, u otro fallo que no es de sintaxis). No ejecuta nada. En
JavaScript, un código con `await` en su primer nivel se comprueba dentro de una función asíncrona, como lo ejecuta la
página.
"""
function codigo_valido(texto, lenguaje)
    if lenguaje == "julia"
        e = try Meta.parseall(texto) catch err; return false, sprint(showerror, err) end
        malo = findfirst(x -> x isa Expr && x.head in (:error, :incomplete), e.args)
        malo === nothing && return true, ""
        # (el error, legible: «línea 1, columna 13: Expected `)`», del ParseError que lleva dentro)
        x = e.args[malo]
        m = isempty(x.args) ? "" : x.args[1]
        msg = m isa Exception ? sprint(showerror, m) : string(m)
        donde, que = match(r"Error @ [^\n]*?:(\d+):(\d+)", msg), match(r"──\s*(.+)$"m, msg)
        que === nothing || (msg = (donde === nothing ? "" : "$(donde[1]):$(donde[2]): ") * strip(que[1]))
        return false, first(strip(msg), 200)
    end
    lenguaje in ("python", "javascript") || return nothing, ""
    f = tempname() * (lenguaje == "python" ? ".py" : ".js")
    function comprobar(t)
        write(f, t)
        if lenguaje == "javascript"
            Sys.which("node") === nothing && return nothing, ""
            orden = `node --check $f`
        else
            py = something(Sys.which("python3"), Sys.which("python"), Some(nothing))
            py === nothing && return nothing, ""
            orden = `$py -c "import ast, sys; ast.parse(open(sys.argv[1], encoding='utf-8').read())" $f`
        end
        err = IOBuffer()
        ok = success(pipeline(orden; stdout = devnull, stderr = err))
        ok && return true, ""
        s = String(take!(err))
        # (otro fallo, que no es de sintaxis —el Python de la tienda de Windows, que no es Python—: sin comprobar)
        occursin(r"SyntaxError|IndentationError|TabError", s) || return nothing, ""
        linea = something(findlast(l -> occursin(r"Error", l), split(strip(s), '\n')), 1)
        return false, first(strip(split(strip(s), '\n')[linea]), 200)
    end
    try
        ok, error = comprobar(texto)
        if ok === false && lenguaje == "javascript" && occursin("await", error)
            ok, error = comprobar("(async () => {\n" * texto * "\n})();")
        end
        return ok, error
    finally
        rm(f; force = true)
    end
end
