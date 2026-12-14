#=
repositorio.jl — el REPOSITORIO desde el panel: ver qué se va a guardar, guardar (commit + push) y traer lo del otro
ordenador (PLAN_PANEL.md, fase 6; en Julia desde PLAN_SISTEMA_JULIA.md, F2: hace lo mismo que repositorio.py). Lo usa
la página «Publicar» del panel (`Repositorio.estado(raiz)`, `guardar`, `subir`, `traer`).

    julia --project=Julia/Servidor herramientas/repositorio/repositorio.jl estado [--red]     JSON: rama, commits por
                        subir/bajar (--red: antes pregunta a GitHub, git fetch), ficheros que entrarían en el commit,
                        BLOQUEOS y avisos, y su «huella»
    julia --project=Julia/Servidor herramientas/repositorio/repositorio.jl guardar '<JSON>'   {mensaje, huella}: commit + push
    julia --project=Julia/Servidor herramientas/repositorio/repositorio.jl subir              push de los commits ya hechos
    julia --project=Julia/Servidor herramientas/repositorio/repositorio.jl traer              el `git al-dia` de GIT_LEEME.md

GUARDAR, con cuidado:
  1. pregunta a GitHub (fetch): si hay commits del otro ordenador sin traer, se para ANTES del commit;
  2. la lista de ficheros tiene que ser la que vio el autor (la «huella»): si ha cambiado algo entre medias, se para;
  3. se para si algún fichero parece llevar un SECRETO (llm.toml, .env, claves privadas, «sk-…», tokens de GitHub…) o
     pasa de 95 MB (GitHub no admite más de 100);
  4. git add -A, commit con el mensaje del autor y push, NUNCA forzado (si GitHub lo rechaza, se dice y ya está; si
     falla la red, se reintenta con HTTP/1.1).
TRAER (al llegar al otro ordenador, cuando Nextcloud ya ha sincronizado los ficheros): fetch y `git reset origin/main`,
que pone al día el HISTORIAL sin tocar los ficheros. Solo si este ordenador no tiene commits que no estén en GitHub (si
los tiene, se para: habría que guardarlos o resolverlo a mano).
=#
isdefined(Main, :Comun) || Base.include(Main, joinpath(@__DIR__, "..", "comun", "Comun.jl"))

module Repositorio

using Main.Comun
using SHA, JSON, Printf

# Lo que NUNCA se guarda: por el nombre y por el contenido (patrones de credenciales conocidos, de confianza alta)
const NOMBRES_SECRETOS = r"(^|/)(llm\.toml(\.(?!([a-z]{2,3}\.)?ejemplo$)[^/]+)?|\.env(\..*)?|id_(rsa|ed25519|ecdsa)|.*\.pem|.*\.p12|.*\.pfx|credentials.*\.json|.*secret.*\.json)$"i
# (qué parece, en el idioma del autor al decirlo: ta_luego aquí, ta_dato al usarlo)
const CONTENIDO_SECRETO = [
    (r"-----BEGIN [A-Z ]*PRIVATE KEY-----", ta_luego("una clave privada")),
    (r"\bsk-[A-Za-z0-9_-]{20,}", ta_luego("una clave de API («sk-…»)")),
    (r"\bgh[pousr]_[A-Za-z0-9]{30,}|\bgithub_pat_[A-Za-z0-9_]{30,}", ta_luego("un token de GitHub")),
    (r"\bAKIA[0-9A-Z]{16}\b", ta_luego("una clave de AWS")),
    (r"\bxox[baprs]-[A-Za-z0-9-]{20,}", ta_luego("un token de Slack")),
    (r"\bBearer\s+[A-Za-z0-9._~+/-]{30,}", ta_luego("una cabecera «Bearer» con su token"))]
const LIMITE_GITHUB = 95 * 1024 * 1024
const GRANDE = 20 * 1024 * 1024

struct ErrorRepositorio <: Exception
    mensaje::String
end
Base.showerror(io::IO, e::ErrorRepositorio) = print(io, e.mensaje)

"Una orden de git en la raíz (sin abrir nada interactivo): (código, salida y errores juntos)."
function git(raiz, args...; red = nothing, entrada = nothing)
    previo = red == :http1 ? ["-c", "http.version=HTTP/1.1"] : String[]
    salida = IOBuffer()
    cmd = Cmd(`git -C $raiz $previo $args`; ignorestatus = true, env = merge(Dict(ENV), Dict("GIT_TERMINAL_PROMPT" => "0")))
    p = run(pipeline(cmd; stdin = entrada === nothing ? devnull : IOBuffer(entrada), stdout = salida, stderr = salida))
    return p.exitcode, String(strip(String(take!(salida))))
end
function git_ok(raiz, args...)
    codigo, salida = git(raiz, args...)
    codigo == 0 || throw(ErrorRepositorio("git " * join(first(args, 2), " ") * ": " * first(salida, 300)))
    return salida
end

"git fetch (con un reintento por HTTP/1.1: la red de casa a veces corta HTTP/2)."
function preguntar_github(raiz)
    codigo, salida = git(raiz, "fetch", "-q", "origin")
    codigo == 0 || ((codigo, salida) = git(raiz, "fetch", "-q", "origin"; red = :http1))
    codigo == 0 || throw(ErrorRepositorio(ta("no se ha podido consultar GitHub (git fetch): {error}"; error = first(salida, 200))))
end

"(por_bajar, por_subir) frente a la rama remota que sigue la actual; nothing si no sigue ninguna."
function cuentas(raiz)
    codigo, salida = git(raiz, "rev-list", "--left-right", "--count", "@{u}...HEAD")
    codigo == 0 || return nothing
    a, b = split(salida)
    return parse(Int, a), parse(Int, b)
end

"Lo que entraría en el commit (lo mismo que haría `git add -A`): [{estado, ruta, bytes}], ordenado por ruta."
function ficheros(raiz)
    salida = IOBuffer()
    run(pipeline(Cmd(`git -C $raiz status --porcelain=v1 -z -uall`; ignorestatus = true); stdout = salida, stderr = devnull))
    trozos = split(String(take!(salida)), '\0')
    res, i = Any[], 1
    while i <= length(trozos)
        t = trozos[i]
        i += 1
        length(t) < 4 && continue
        xy, ruta = t[1:2], String(t[4:end])
        (occursin('R', xy) || occursin('C', xy)) && (i += 1)   # (renombrado: la ruta de origen viene en el trozo siguiente)
        estado = xy == "??" || occursin('A', xy) ? "nuevo" : occursin('D', xy) ? "borrado" : occursin('R', xy) ? "renombrado" : "cambiado"
        completo = joinpath(raiz, ruta)
        push!(res, objeto("estado" => estado, "ruta" => ruta, "bytes" => isfile(completo) ? filesize(completo) : 0))
    end
    return sort(res; by = f -> f["ruta"])
end

huella(lista) = bytes2hex(sha256(json_texto([[f["estado"], f["ruta"], f["bytes"]] for f in lista]; solo_ascii = true)))[1:16]

"(bloqueos, avisos): lo que impide guardar y lo que conviene mirar."
function revisar(raiz, lista)
    bloqueos, avisos = String[], String[]
    for f in lista
        f["estado"] == "borrado" && continue
        ruta = f["ruta"]
        if occursin(NOMBRES_SECRETOS, ruta)
            push!(bloqueos, ta("{ruta}: por su nombre, puede llevar claves (añádelo a .gitignore si es tuyo)"; ruta = ruta))
            continue
        end
        if f["bytes"] > LIMITE_GITHUB
            push!(bloqueos, ta("{ruta}: {mb} MB (GitHub no admite ficheros de más de 100 MB)"; ruta = ruta, mb = @sprintf("%.0f", f["bytes"] / 1e6)))
            continue
        end
        f["bytes"] > GRANDE && push!(avisos, ta("{ruta}: {mb} MB (¿tiene que estar en el repositorio?)"; ruta = ruta, mb = @sprintf("%.0f", f["bytes"] / 1e6)))
        if f["bytes"] <= 5 * 1024 * 1024
            texto = try read(joinpath(raiz, ruta), String) catch; nothing end
            if texto !== nothing && isvalid(texto)                # (binario: no se mira por dentro)
                texto = replace(texto, "\r\n" => "\n", "\r" => "\n")
                for (patron, que) in CONTENIDO_SECRETO
                    m = match(patron, texto)
                    if m !== nothing
                        linea = count(==('\n'), SubString(texto, 1, prevind(texto, m.offset))) + 1
                        push!(bloqueos, ta("{ruta}, línea {linea}: parece {que}"; ruta = ruta, linea = linea, que = ta_dato(que)))   # (sin el texto: sería enseñar la clave)
                        break
                    end
                end
            end
        end
        occursin(r"conflicted copy|\(conflicto", ruta) && push!(avisos, ta("{ruta}: es una copia de conflicto de Nextcloud (resuélvela a mano)"; ruta = ruta))
    end
    return bloqueos, avisos
end

function estado(raiz = RAIZ_SISTEMA; red::Bool = false)
    red && preguntar_github(raiz)
    lista = ficheros(raiz)
    bloqueos, avisos = revisar(raiz, lista)
    c = cuentas(raiz)
    rama = git_ok(raiz, "rev-parse", "--abbrev-ref", "HEAD")
    _, ultimo = git(raiz, "log", "-1", "--date=format:%d-%m-%Y %H:%M", "--format=%h|%cd|%s")
    if count(==('|'), ultimo) >= 2                          # (el resumen, cortado: los mensajes de este códice son largos)
        h, fecha, asunto = split(ultimo, '|'; limit = 3)
        ultimo = "$h · $fecha · " * (length(asunto) > 140 ? first(asunto, 140) * "…" : asunto)
    end
    c !== nothing && c[1] > 0 && push!(bloqueos, ta("hay {n} commit(s) del otro ordenador sin traer: «Traer lo del otro ordenador» primero"; n = c[1]))
    return objeto("rama" => rama, "remoto" => c !== nothing, "por_bajar" => c === nothing ? 0 : c[1],
                  "por_subir" => c === nothing ? 0 : c[2], "ultimo" => ultimo, "ficheros" => lista, "huella" => huella(lista),
                  "bloqueos" => bloqueos, "avisos" => avisos, "consultado_github" => red)
end

function guardar(raiz, orden)
    mensaje = String(strip(texto_python(get(orden, "mensaje", ""))))
    isempty(mensaje) && throw(ErrorRepositorio(ta("falta el mensaje del commit")))
    length(mensaje) > 5000 && throw(ErrorRepositorio(ta("el mensaje es demasiado largo")))
    pasos = String[]
    remoto = cuentas(raiz) !== nothing
    if remoto
        preguntar_github(raiz)
        push!(pasos, ta("GitHub consultado"))
    end
    e = estado(raiz; red = false)
    e["huella"] == get(orden, "huella", nothing) ||
        throw(ErrorRepositorio(ta("la lista de ficheros ha cambiado desde que la viste: vuelve a mirarla antes de guardar")))
    isempty(e["bloqueos"]) || throw(ErrorRepositorio(ta("no se guarda:") * "\n- " * join(e["bloqueos"], "\n- ")))
    isempty(e["ficheros"]) && throw(ErrorRepositorio(ta("no hay nada que guardar")))
    git_ok(raiz, "add", "-A")
    # (el mensaje entra por la entrada estándar: no pasa por la línea de órdenes)
    codigo, salida = git(raiz, "commit", "-q", "-F", "-"; entrada = mensaje)
    codigo == 0 || throw(ErrorRepositorio("git commit: " * first(salida, 400)))
    commit = git_ok(raiz, "log", "-1", "--format=%h")
    push!(pasos, ta("commit {commit} con {n} ficheros"; commit = commit, n = length(e["ficheros"])))
    if !remoto
        push!(pasos, ta("sin repositorio remoto: el commit queda solo en este ordenador"))
        return objeto("ok" => true, "commit" => commit, "pasos" => pasos, "subido" => false)
    end
    return empujar(raiz, commit, pasos)
end

"git push, NUNCA forzado; si falla la red, otra vez por HTTP/1.1."
function empujar(raiz, commit, pasos)
    salida = ""
    for intento in (nothing, :http1, :http1)
        codigo, salida = git(raiz, "push", "-q"; red = intento)
        if codigo == 0
            push!(pasos, ta("subido a GitHub (push)"))
            return objeto("ok" => true, "commit" => commit, "pasos" => pasos, "subido" => true)
        end
        (occursin("rejected", salida) || occursin("non-fast-forward", salida)) && break   # (no es la red: NUNCA se fuerza)
    end
    push!(pasos, ta("el push ha fallado: {error} (el commit está hecho; vuelve a intentarlo luego)"; error = first(salida, 300)))
    return objeto("ok" => true, "commit" => commit, "pasos" => pasos, "subido" => false)
end

"Subir los commits ya hechos (sin ficheros nuevos): pregunta antes a GitHub y no sube si hay algo por traer."
function subir(raiz = RAIZ_SISTEMA)
    cuentas(raiz) === nothing && throw(ErrorRepositorio(ta("esta rama no sigue ninguna rama remota: no hay adónde subir")))
    preguntar_github(raiz)
    bajar, por_subir = cuentas(raiz)
    bajar > 0 && throw(ErrorRepositorio(ta("hay {n} commit(s) del otro ordenador sin traer: tráelos primero"; n = bajar)))
    por_subir == 0 && return objeto("ok" => true, "pasos" => [ta("nada que subir")], "subido" => true)
    return empujar(raiz, git_ok(raiz, "log", "-1", "--format=%h"), [ta("{n} commit(s) por subir"; n = por_subir)])
end

function traer(raiz = RAIZ_SISTEMA)
    cuentas(raiz) === nothing && throw(ErrorRepositorio(ta("esta rama no sigue ninguna rama remota: no hay nada que traer")))
    preguntar_github(raiz)
    bajar, por_subir = cuentas(raiz)
    bajar == 0 && return objeto("ok" => true, "pasos" => [ta("nada que traer: el historial ya está al día")], "cambios" => length(ficheros(raiz)))
    git(raiz, "merge-base", "--is-ancestor", "HEAD", "@{u}")[1] == 0 ||
        throw(ErrorRepositorio(ta("este ordenador tiene {aqui} commit(s) que no están en GitHub y GitHub tiene {alli} que no están aquí: no se puede traer sin perder historia. Resuélvelo a mano (o pregunta).";
                                  aqui = por_subir, alli = bajar)))
    git_ok(raiz, "reset", "-q", "@{u}")                     # (SIN --hard: los ficheros no se tocan)
    quedan = ficheros(raiz)
    return objeto("ok" => true, "pasos" => [ta("traídos {n} commit(s): el historial está al día (los ficheros no se han tocado)"; n = bajar)],
                  "cambios" => length(quedan),
                  "nota" => isempty(quedan) ? "" : ta("Quedan {n} ficheros con cambios: trabajo que no llegó a tener commit en el otro sitio (o que Nextcloud aún no ha terminado de sincronizar).";
                                                      n = length(quedan)))
end

# ── VERSIONES (el editor del panel, «Guardar versión»): un commit en este ordenador, sin subir nada, para quien no sabe
#    de git; y el historial de un fichero, para volver a una versión anterior ──
"Si git no sabe quién es el autor (user.name / user.email), los del códice (libro.toml), para que el commit no falle."
function identidad(raiz)
    tiene(clave) = git(raiz, "config", clave)[1] == 0
    tiene("user.name") && tiene("user.email") && return String[]
    autor = string(dato(configuracion_libro(raiz), "libro", "autor", ""))
    isempty(strip(autor)) && (autor = "Autor del códice")
    return ["-c", "user.name=$autor", "-c", "user.email=autor@libro.local"]
end

"""
Guarda una VERSIÓN: todo lo cambiado, en un commit local con el mensaje del autor (sin push: subir es «Publicar»). Con
las mismas comprobaciones que «Guardar» (nada de secretos ni ficheros enormes).
"""
function guardar_version(raiz, mensaje)
    mensaje = String(strip(texto_python(mensaje)))
    isempty(mensaje) && throw(ErrorRepositorio(ta("escribe qué has cambiado (unas palabras bastan)")))
    length(mensaje) > 5000 && throw(ErrorRepositorio(ta("el mensaje es demasiado largo")))
    isdir(joinpath(raiz, ".git")) || throw(ErrorRepositorio(ta("este códice no tiene control de versiones (git): no se pueden guardar versiones")))
    lista = ficheros(raiz)
    isempty(lista) && throw(ErrorRepositorio(ta("no hay nada nuevo que guardar: la última versión ya lo tiene todo")))
    bloqueos, _ = revisar(raiz, lista)
    isempty(bloqueos) || throw(ErrorRepositorio(ta("no se guarda:") * "\n- " * join(bloqueos, "\n- ")))
    git_ok(raiz, "add", "-A")
    codigo, salida = git(raiz, identidad(raiz)..., "commit", "-q", "-F", "-"; entrada = mensaje)
    codigo == 0 || throw(ErrorRepositorio("git commit: " * first(salida, 400)))
    return objeto("ok" => true, "commit" => git_ok(raiz, "log", "-1", "--format=%h"), "ficheros" => length(lista))
end

"Las versiones guardadas de un fichero (ruta desde la raíz), de la más reciente a la más antigua: [{commit, fecha, mensaje}]."
function historial(raiz, ruta; maximo = 50)
    ruta_valida(raiz, ruta)
    codigo, salida = git(raiz, "log", "-n", string(maximo), "--date=format:%d-%m-%Y %H:%M", "--format=%h%x1f%cd%x1f%s", "--", ruta)
    codigo == 0 || return Any[]
    res = Any[]
    for l in split(salida, '\n')
        p = split(l, '\x1f')
        length(p) == 3 && push!(res, objeto("commit" => p[1], "fecha" => p[2], "mensaje" => p[3]))
    end
    return res
end

"El contenido de un fichero en una versión guardada (con «\\n»)."
function version(raiz, ruta, commit)
    ruta_valida(raiz, ruta)
    occursin(r"^[0-9a-f]{4,40}$", commit) || throw(ErrorRepositorio(ta("versión no válida: {version}"; version = commit)))
    codigo, salida = git(raiz, "show", "$commit:$ruta")
    codigo == 0 || throw(ErrorRepositorio(ta("esa versión no tiene el fichero {ruta}"; ruta = ruta)))
    return replace(salida, "\r\n" => "\n")
end

"""
CONECTAR el códice con un repositorio remoto vacío (p. ej. uno recién creado en github.com/new), sin terminal: lo pone
como `origin` y sube la rama actual (`push -u`). Si la subida falla (sin permiso, sin red, el repositorio no está vacío),
quita el remoto para poder volver a intentarlo, y lo dice.
"""
function conectar(raiz, url)
    url = String(strip(texto_python(url)))
    occursin(r"^(https://[\w.\-]+/[\w.\-]+/[\w.\-]+?(\.git)?/?|git@[\w.\-]+:[\w.\-]+/[\w.\-]+?(\.git)?)$", url) ||
        throw(ErrorRepositorio(ta("eso no parece la dirección de un repositorio (p. ej. https://github.com/usuario/mi-libro.git)")))
    isdir(joinpath(raiz, ".git")) || throw(ErrorRepositorio(ta("este códice no tiene control de versiones (git)")))
    git(raiz, "config", "--get", "remote.origin.url")[1] == 0 &&
        throw(ErrorRepositorio(ta("el códice ya está conectado a un repositorio remoto (origin)")))
    git(raiz, "rev-parse", "HEAD")[1] == 0 || throw(ErrorRepositorio(ta("guarda antes una primera versión: no hay nada que subir")))
    rama = git_ok(raiz, "rev-parse", "--abbrev-ref", "HEAD")
    git_ok(raiz, "remote", "add", "origin", url)
    salida = ""
    for intento in (nothing, :http1)
        codigo, salida = git(raiz, "push", "-q", "-u", "origin", rama; red = intento)
        codigo == 0 && return objeto("ok" => true, "pasos" => [ta("conectado a {url}"; url = url), ta("subida la rama {rama}"; rama = rama)], "subido" => true)
    end
    git(raiz, "remote", "remove", "origin")
    throw(ErrorRepositorio(ta("no se ha podido subir al repositorio: {error}\n(¿existe, está VACÍO —sin README— y tienes permiso? Se ha deshecho la conexión: puedes volver a intentarlo)";
                              error = first(salida, 400))))
end

function ruta_valida(raiz, ruta)
    (isempty(ruta) || occursin("..", ruta) || isabspath(ruta) || occursin('\\', ruta) || startswith(ruta, "-")) &&
        throw(ErrorRepositorio(ta("ruta no válida: {ruta}"; ruta = ruta)))
end

function main(args)
    orden = isempty(args) ? "" : args[1]
    try
        if orden == "estado"
            println(json_texto(estado(RAIZ_SISTEMA; red = "--red" in args)))
        elseif orden == "guardar"
            println(json_texto(guardar(RAIZ_SISTEMA, JSON.parse(args[2]))))
        elseif orden == "subir"
            println(json_texto(subir()))
        elseif orden == "traer"
            println(json_texto(traer()))
        else
            println("uso: repositorio.jl estado [--red] | guardar '<JSON>' | subir | traer")
            return 2
        end
    catch e
        e isa ErrorRepositorio || rethrow()
        println(stderr, e.mensaje)
        return 1
    end
    return 0
end

end # module Repositorio

abspath(PROGRAM_FILE) == (@__FILE__) && exit(Repositorio.main(ARGS))
