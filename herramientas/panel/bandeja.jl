#=
bandeja.jl — la BANDEJA DE REVISIÓN del panel (PLAN_PANEL.md, fase 5): todo lo que espera la revisión del autor, de
todos los registros, en una sola cola y con las mismas acciones.

Las cuatro páginas de revisión (Autoevaluación, Itinerarios, Referencias, Imágenes) tienen editores muy distintos y se
quedan como están; la bandeja hace lo FRECUENTE con la misma interfaz para todo: leer el elemento, «✓ Revisado»,
«Quitar» (si se puede) y «Editar →» (abre su editor de siempre en ese elemento). Para guardar usa las mismas funciones
que esos editores, así que los registros no cambian de forma.

Cada elemento: {tipo, clave, titulo, subtitulo, motivo, estado, contenido, editar, quitable}.
=#

# (una función, no una constante: los nombres, en el idioma del autor, que puede cambiarlo con el panel abierto)
tipos_bandeja() = Dict("concepto" => ta("Conceptos propuestos"), "pregunta" => ta("Preguntas de autoevaluación"), "resumen" => ta("Resúmenes de conceptos"),
                       "pegamento" => ta("Textos de enlace"), "referencia" => ta("Referencias"), "imagen" => ta("Imágenes"),
                       "traduccion" => ta("Traducciones propuestas"), "diapositivas" => ta("Diapositivas propuestas"),
                       "pieza" => ta("Piezas propuestas"), "ejercicio" => ta("Ejercicios propuestos"),
                       "observacion" => ta("Revisión crítica"), "docstring" => ta("Docstrings propuestos"),
                       "practica" => ta("Prácticas propuestas"))

# (el nombre de un conjunto de textos y la clave de una traducción propuesta en la bandeja: conjunto|código|texto)
nombre_conjunto(c) = c == "lector" ? ta("lo que ve el lector") : c == "autor" ? ta("el panel y las herramientas") : ta("el Scriptorium")
clave_traduccion(clave) = split(clave, '|'; limit = 3)

function datos_bandeja()
    elementos = Any[]
    # Conceptos propuestos para el mapa (y sus apariciones): «Aceptar» los pasa a Mapa/conceptos.json
    for x in (try pendientes_conceptos() catch; [] end)
        it = x["item"]
        es_concepto = x["tipo"] == "concepto"
        push!(elementos, Dict("tipo" => "concepto", "clave" => join([x["carpeta"], x["ancla"], x["tipo"], it["id"]], "|"),
            "titulo" => es_concepto ? it["nombre"] : ta("«{nombre}» aparece en «{seccion}»"; nombre = it["nombre"], seccion = x["seccion"]),
            "subtitulo" => x["capitulo"] * " › " * x["seccion"] * (es_concepto ? " · " * it["tipo"] : " · " * get(it, "rol", "usa")),
            "motivo" => es_concepto ? ta("concepto nuevo, propuesto") : ta("aparición propuesta"),
            "estado" => isempty(get(it, "avisos", [])) ? "revisar" : "desfasada",
            "contenido" => merge(Dict{String, Any}(it), Dict("es_concepto" => es_concepto, "seccion" => x["seccion"],
                                 "enlace" => "/libro/Temas/" * x["pagina"] * "#" * x["enlace_ancla"], "ya_no_estan" => x["ya_no_estan"])),
            "editar" => "/libro/Temas/" * x["pagina"] * "#" * x["enlace_ancla"], "editar_rotulo" => ta("Ver en el capítulo →"),
            "boton" => es_concepto ? ta("✓ Aceptar (al mapa)") : ta("✓ Aceptar"), "quitable" => true))
    end
    # Preguntas de autoevaluación (las dudosas y con fallo, primero)
    preguntas = try pendientes_preguntas() catch; [] end
    sort!(preguntas; by = x -> (get(x["pregunta"], "comprobacion_estado", "ok") == "ok" ? 1 : 0, x["carpeta"]))
    for x in preguntas
        p = x["pregunta"]
        est = get(p, "comprobacion_estado", "ok")
        push!(elementos, Dict("tipo" => "pregunta", "clave" => x["carpeta"] * "|" * x["ancla"] * "|" * p["id"],
            "titulo" => replace(x["carpeta"], '_' => ' ') * " › " * x["seccion"],
            "subtitulo" => p["tipo"] * (isempty(get(p, "nivel", "")) ? "" : " · " * p["nivel"]),
            "motivo" => est == "ok" ? ta("sin revisar") : est == "fallo" ? ta("falló la comprobación automática") :
                        est == "dudosa" ? ta("dudosa para el juez") : ta("sin comprobar"),
            "estado" => est in ("fallo",) ? "error" : est == "ok" ? "revisar" : "desfasada",
            "contenido" => p, "nota" => get(p, "comprobacion_nota", ""),
            "editar" => "/autoevaluacion?capitulo=$(HTTP.escapeuri(x["carpeta"]))&filtro=pendientes#" * x["ancla"],
            "quitable" => true))
    end
    # Resúmenes de conceptos
    for r in get(try datos_resumenes() catch; Dict() end, "resumenes", [])
        r["revisado"] && !r["desfasado"] && continue      # (uno revisado cuya sección ha cambiado: vuelve a la cola)
        push!(elementos, Dict("tipo" => "resumen", "clave" => r["id"], "titulo" => r["nombre"], "subtitulo" => r["capitulo"],
            "motivo" => r["desfasado"] ? ta("su sección ha cambiado") : ta("sin revisar"), "estado" => r["desfasado"] ? "desfasada" : "revisar",
            "contenido" => Dict("texto" => r["texto"], "descripcion" => r["descripcion"], "seccion" => r["seccion"], "enlace" => r["enlace"]),
            "editar" => "/itinerarios#res-" * r["id"], "quitable" => false))
    end
    # Textos de enlace de los itinerarios del catálogo
    for x in get(try datos_itinerarios() catch; Dict() end, "itinerarios", [])
        p = x["pegamento"]
        (p === nothing || get(p, "revisado", false) === true) && continue
        v = get(p["versiones"], p["elegido"], Dict())
        push!(elementos, Dict("tipo" => "pegamento", "clave" => x["clave"], "titulo" => x["entrada"]["titulo"],
            "subtitulo" => ta("versión «{version}»"; version = p["elegido"]), "motivo" => ta("sin revisar"), "estado" => "revisar",
            "contenido" => Dict("introduccion" => get(v, "introduccion", ""), "transiciones" => get(v, "transiciones", Dict()),
                                "cierre" => get(v, "cierre", ""), "curso" => "/libro/Mapa/curso.html#" * x["entrada"]["enlace"]),
            "editar" => "/itinerarios#it-" * x["entrada"]["id"], "quitable" => false))
    end
    # Referencias bibliográficas
    d = try datos_referencias() catch; Dict("referencias" => [], "verificacion" => Dict()) end
    for r in d["referencias"]
        get(r, "revisado", false) === true && continue
        ver = get(d["verificacion"], r["id"], Dict())
        push!(elementos, Dict("tipo" => "referencia", "clave" => r["id"], "titulo" => string(get(r, "title", r["id"])),
            "subtitulo" => r["id"], "motivo" => get(ver, "estado", "") in ("", "coincide") ? ta("sin revisar") :
                        ta("sin revisar · verificación: {estado}"; estado = ver["estado"]),
            "estado" => get(ver, "estado", "") in ("no encontrada", "error") ? "error" : "revisar",
            "contenido" => r, "verificacion" => ver, "editar" => "/referencias#r-" * r["id"], "quitable" => false))
    end
    # Imágenes
    for (ruta, e) in sort(collect(leer_creditos()); by = first)
        get(e, "revisado", false) === true && continue
        push!(elementos, Dict("tipo" => "imagen", "clave" => ruta, "titulo" => basename(ruta), "subtitulo" => dirname(ruta),
            "motivo" => ta("sin revisar"), "estado" => "revisar", "contenido" => e,
            "editar" => "/imagenes#" * ruta, "quitable" => false))
    end
    # Traducciones que ha propuesto un modelo (herramientas/idiomas/proponer_traducciones.jl): se aceptan tal cual o
    # retocadas en la propia tarjeta
    for x in (try ProponerTraducciones.pendientes(RAIZ) catch; [] end)
        push!(elementos, Dict("tipo" => "traduccion", "clave" => join([x.conjunto, x.codigo, x.clave], "|"), "titulo" => x.clave,
            "subtitulo" => ta("{conjunto} · {fichero}"; conjunto = nombre_conjunto(x.conjunto), fichero = x.fichero),
            "motivo" => ta("traducción al «{idioma}» propuesta por {modelo}"; idioma = x.codigo, modelo = x.modelo), "estado" => "revisar",
            "contenido" => Dict("original" => x.clave, "propuesta" => x.propuesta, "plural" => x.plural, "idioma" => x.codigo),
            "editar" => "", "boton" => ta("✓ Aceptar (al catálogo)"), "quitable" => true))
    end
    # Diapositivas que ha propuesto un modelo (herramientas/presentaciones/proponer_diapositivas.jl): se aceptan tal cual
    # o retocadas en la propia tarjeta, y van a la presentación del capítulo
    for x in (try ProponerDiapositivas.pendientes(RAIZ) catch; [] end)
        enlace = "/libro/Temas/" * x.carpeta * "/index.html" * (isempty(x.ancla) ? "" : "#" * x.ancla)
        push!(elementos, Dict("tipo" => "diapositivas", "clave" => x.carpeta * "|" * x.clave, "titulo" => x.titulo,
            "subtitulo" => x.capitulo, "estado" => !isempty(x.avisos) ? "error" : x.desfasada ? "desfasada" : "revisar",
            "motivo" => x.desfasada ? ta("su sección ha cambiado desde que se propusieron") : ta("propuestas por {modelo}"; modelo = x.modelo),
            "contenido" => Dict("texto" => x.texto, "avisos" => x.avisos, "enlace" => enlace,
                                "presentacion" => "/libro/Temas/" * x.carpeta * "/presentacion.html",
                                "existe" => isfile(joinpath(RAIZ, "Temas", x.carpeta, "presentacion.html"))),
            "editar" => enlace, "editar_rotulo" => ta("Ver la sección →"),
            "boton" => ta("✓ Aceptar (a la presentación)"), "quitable" => true))
    end
    # Piezas interactivas que ha propuesto un modelo (herramientas/piezas/proponer_pieza.jl): se ven funcionando en la
    # tarjeta, se aceptan tal cual o retocadas y van a su sección (y, si son propias, a md/libro/piezas/)
    for x in (try ProponerPieza.pendientes(RAIZ) catch; [] end)
        enlace = "/libro/Temas/" * x["capitulo"] * "/index.html"
        errores = get(x, "errores", [])
        push!(elementos, Dict("tipo" => "pieza", "clave" => x["id"], "titulo" => x["que"],
            "subtitulo" => x["capitulo"] * (isempty(x["seccion"]) ? "" : " · " * x["seccion"]),
            "estado" => isempty(errores) ? "revisar" : "error",
            "motivo" => x["codigo"] === nothing ? ta("una pieza del sistema, propuesta por {modelo}"; modelo = x["modelo"]) :
                                                  ta("una pieza propia, «{nombre}», propuesta por {modelo}"; nombre = something(x["nombre"], "?"), modelo = x["modelo"]),
            "contenido" => Dict("linea" => x["linea"], "codigo" => x["codigo"], "a_partir" => x["a_partir"],
                                "errores" => errores, "avisos" => get(x, "avisos", []),
                                "base" => "/libro/Temas/" * x["capitulo"] * "/", "tema" => "/libro/md/tema.js",
                                "idioma" => string(something(dato(configuracion_libro(RAIZ), "libro", "idioma", "es"), "es"))),
            "editar" => enlace, "editar_rotulo" => ta("Ver el capítulo →"),
            "boton" => ta("✓ Aceptar (al capítulo)"), "quitable" => true))
    end
    # Ejercicios que ha propuesto un modelo (herramientas/ejercicios/proponer_ejercicios.jl), ya comprobados (que la
    # solución pasa sus pruebas): se aceptan tal cual o retocados en la tarjeta y van al final de su sección
    for x in (try ProponerEjercicios.pendientes(RAIZ) catch; [] end)
        enlace = "/libro/Temas/" * x.carpeta * "/index.html" * (isempty(x.ancla) ? "" : "#" * x.ancla)
        push!(elementos, Dict("tipo" => "ejercicio", "clave" => x.carpeta * "|" * x.clave, "titulo" => x.titulo,
            "subtitulo" => x.capitulo * " · " * x.lenguaje,
            "estado" => (x.comprobacion == "falla" || !isempty(x.avisos)) ? "error" : x.desfasada ? "desfasada" : "revisar",
            "motivo" => x.desfasada ? ta("su sección ha cambiado desde que se propusieron") :
                        x.comprobacion == "pasa" ? ta("propuestos por {modelo}; la solución pasa sus pruebas"; modelo = x.modelo) :
                        x.comprobacion == "falla" ? ta("propuestos por {modelo}; la solución NO pasa sus pruebas"; modelo = x.modelo) :
                        ta("propuestos por {modelo}; sin comprobar"; modelo = x.modelo),
            "contenido" => Dict("texto" => x.texto, "avisos" => x.avisos, "comprobacion" => x.comprobacion, "enlace" => enlace),
            "editar" => enlace, "editar_rotulo" => ta("Ver la sección →"),
            "boton" => ta("✓ Aceptar (a su sección)"), "quitable" => true))
    end
    # Observaciones de la revisión crítica (herramientas/revision/revision_critica.jl): se arreglan en el texto (con
    # «Escribir») y se marcan como atendidas, o se descartan
    for x in (try RevisionCritica.pendientes(RAIZ) catch; [] end)
        enlace = "/libro/Temas/" * x.carpeta * "/index.html" * (isempty(x.ancla) ? "" : "#" * x.ancla)
        push!(elementos, Dict("tipo" => "observacion", "clave" => join([x.carpeta, x.clave, x.id], "|"),
            "titulo" => x.problema, "subtitulo" => x.capitulo * " › " * x.titulo,
            "estado" => x.desfasada ? "desfasada" : "revisar",
            "motivo" => !x.sigue ? ta("el texto citado ya no está en la sección: quizá ya está atendida") :
                        x.desfasada ? ta("su sección ha cambiado desde la revisión") : RevisionCritica.nombre_lente(x.lente),
            "contenido" => Dict("lente" => RevisionCritica.nombre_lente(x.lente), "cita" => x.cita, "problema" => x.problema,
                                "sugerencia" => x.sugerencia, "enlace" => enlace, "modelo" => x.modelo, "sigue" => x.sigue),
            "editar" => "/escribir?capitulo=" * HTTP.escapeuri(x.carpeta), "editar_rotulo" => ta("Arreglarlo en «Escribir» →"),
            "boton" => ta("✓ Atendida"), "quitable" => true))
    end
    # Docstrings que ha propuesto un modelo para las librerías (herramientas/ayuda/proponer_docstrings.jl), ya comprobados
    # (que el fichero sigue siendo válido con ellos): se aceptan tal cual o retocados y van a su sitio en el fichero
    for x in (try ProponerDocstrings.pendientes(RAIZ) catch; [] end)
        avisos = get(x, "avisos", [])
        push!(elementos, Dict("tipo" => "docstring", "clave" => x["clave"], "titulo" => x["nombre"],
            "subtitulo" => x["fichero"] * " · " * get(ProponerDocstrings.NOMBRE_LENGUAJE, x["lenguaje"], x["lenguaje"]),
            "estado" => (get(x, "comprobacion", "") == "falla" || !isempty(avisos)) ? "error" : x["desfasada"] ? "desfasada" : "revisar",
            "motivo" => x["desfasada"] ? ta("su código ha cambiado desde que se propuso") :
                        x["caso"] == "sin_firma" ? ta("su docstring no empieza por la firma; propuesto por {modelo}"; modelo = x["modelo"]) :
                        ta("sin docstring; propuesto por {modelo}"; modelo = x["modelo"]),
            "contenido" => Dict("texto" => x["texto"], "codigo" => x["codigo"], "avisos" => avisos, "lenguaje" => x["lenguaje"],
                                "comprobacion" => get(x, "comprobacion", ""), "fichero" => x["fichero"], "caso" => x["caso"]),
            "editar" => "", "boton" => ta("✓ Aceptar (a la librería)"), "quitable" => true))
    end
    # Prácticas montadas con los bloques de un capítulo (herramientas/practicas/proponer_practica.jl), con las
    # explicaciones de un modelo y ya ejecutadas: se aceptan tal cual o retocadas y van a la carpeta de las prácticas
    for x in (try ProponerPractica.pendientes(RAIZ) catch; [] end)
        avisos = get(x, "avisos", [])
        push!(elementos, Dict("tipo" => "practica", "clave" => x["clave"], "titulo" => x["capitulo"],
            "subtitulo" => x["fichero"] * " · " * get(ProponerPractica.NOMBRE_LENGUAJE, x["lenguaje"], x["lenguaje"]),
            "estado" => (get(x, "comprobacion", "") == "falla" || !isempty(avisos)) ? "error" : x["desfasada"] ? "desfasada" : "revisar",
            "motivo" => x["desfasada"] ? ta("los bloques de su capítulo han cambiado desde que se propuso") :
                        ta("{n} celdas; explicaciones de {modelo}"; n = get(x, "celdas", 0), modelo = x["modelo"]),
            "contenido" => Dict("texto" => x["texto"], "avisos" => avisos, "comprobacion" => get(x, "comprobacion", ""),
                                "salida" => get(x, "salida", ""), "fichero" => x["fichero"], "existe" => x["existe"],
                                "lenguaje" => x["lenguaje"],
                                "enlace" => "/libro/Temas/" * x["carpeta"] * "/index.html"),
            "editar" => "/libro/Temas/" * x["carpeta"] * "/index.html", "editar_rotulo" => ta("Ver el capítulo →"),
            "boton" => ta("✓ Aceptar (a las prácticas)"), "quitable" => true))
    end
    tipos = tipos_bandeja()
    cuentas = Dict(t => count(x -> x["tipo"] == t, elementos) for t in keys(tipos))
    return Dict("elementos" => elementos, "cuentas" => cuentas, "tipos" => tipos)
end

# Marcar un elemento como revisado (o quitarlo, si se puede), con la función de su editor de siempre
function marcar_bandeja(orden)
    tipo, clave, accion = String(orden["tipo"]), String(orden["clave"]), String(get(orden, "accion", "revisado"))
    accion in ("revisado", "quitar") || error(ta("acción no válida"))
    accion == "quitar" && !(tipo in ("pregunta", "concepto", "traduccion", "diapositivas", "pieza", "ejercicio", "observacion", "docstring", "practica")) && error(ta("eso no se puede quitar desde la bandeja"))
    if tipo == "concepto"
        carpeta, ancla, cual, id = split(clave, '|'; limit = 4)
        return editar_conceptos(Dict("accion" => accion == "quitar" ? "quitar" : "aceptar",
                                "carpeta" => carpeta, "ancla" => ancla, "tipo" => cual, "id" => id))
    elseif tipo == "pregunta"
        carpeta, ancla, id = split(clave, '|'; limit = 3)
        return editar_pregunta(Dict("carpeta" => carpeta, "ancla" => ancla, "id" => id,
                                    "cambios" => accion == "quitar" ? Dict("quitada" => true) : Dict("revisado" => true)))
    elseif tipo == "resumen"
        r = findfirst(x -> x["id"] == clave, datos_resumenes()["resumenes"])
        r === nothing && error(ta("no encuentro ese resumen"))
        texto = datos_resumenes()["resumenes"][r]["texto"]
        return editar_itinerarios(Dict("objeto" => "resumen", "accion" => "guardar", "id" => clave, "texto" => texto, "revisado" => true))
    elseif tipo == "pegamento"
        return editar_itinerarios(Dict("objeto" => "pegamento", "accion" => "revisado", "clave" => clave, "valor" => true))
    elseif tipo == "referencia"
        return editar_referencia(Dict("accion" => "revisar", "id" => clave, "revisado" => true))
    elseif tipo == "imagen"
        return guardar_credito(clave, Dict("revisado" => true))
    elseif tipo == "traduccion"                       # (con «valor», la traducción retocada en la tarjeta)
        conjunto, codigo, texto = clave_traduccion(clave)
        return accion == "quitar" ? ProponerTraducciones.quitar!(RAIZ, conjunto, codigo, texto) :
                                    ProponerTraducciones.aceptar!(RAIZ, conjunto, codigo, texto, get(orden, "valor", nothing))
    elseif tipo == "diapositivas"                     # (con «valor», las diapositivas retocadas en la tarjeta)
        carpeta, cual = split(clave, '|'; limit = 2)
        return accion == "quitar" ? ProponerDiapositivas.quitar!(RAIZ, carpeta, cual) :
                                    ProponerDiapositivas.aceptar!(RAIZ, carpeta, cual, get(orden, "valor", nothing))
    elseif tipo == "pieza"                            # (con «valor», la línea y el código retocados en la tarjeta)
        return accion == "quitar" ? ProponerPieza.quitar!(RAIZ, clave) : ProponerPieza.aceptar!(RAIZ, clave, get(orden, "valor", nothing))
    elseif tipo == "ejercicio"                        # (con «valor», los ejercicios retocados en la tarjeta)
        carpeta, cual = split(clave, '|'; limit = 2)
        return accion == "quitar" ? ProponerEjercicios.quitar!(RAIZ, carpeta, cual) :
                                    ProponerEjercicios.aceptar!(RAIZ, carpeta, cual, get(orden, "valor", nothing))
    elseif tipo == "observacion"                      # (atendida o descartada: se arregla en el texto, no aquí)
        carpeta, cual, id = split(clave, '|'; limit = 3)
        return RevisionCritica.marcar!(RAIZ, carpeta, cual, id, accion == "quitar" ? "descartada" : "atendida")
    elseif tipo == "docstring"                        # (con «valor», el docstring retocado en la tarjeta)
        return accion == "quitar" ? ProponerDocstrings.quitar!(RAIZ, clave) :
                                    ProponerDocstrings.aceptar!(RAIZ, clave, get(orden, "valor", nothing))
    elseif tipo == "practica"                         # (con «valor», la práctica retocada en la tarjeta)
        return accion == "quitar" ? ProponerPractica.quitar!(RAIZ, clave) :
                                    ProponerPractica.aceptar!(RAIZ, clave, get(orden, "valor", nothing))
    end
    error(ta("tipo desconocido: {tipo}"; tipo = tipo))
end

# Deshacer (para probar la bandeja sin dejar rastro, y por si se marca algo sin querer)
function desmarcar_bandeja(tipo, clave, accion = "revisado")
    if tipo == "concepto"                            # (deshacer «aceptar» lo saca del mapa; deshacer «quitar», lo devuelve)
        carpeta, ancla, cual, id = split(clave, '|'; limit = 4)
        return editar_conceptos(Dict("accion" => "deshacer", "carpeta" => carpeta, "ancla" => ancla,
                                                         "tipo" => cual, "id" => id))
    elseif tipo == "pregunta"                            # (se deshace solo lo que se hizo: revisarla o quitarla)
        carpeta, ancla, id = split(clave, '|'; limit = 3)
        return editar_pregunta(Dict("carpeta" => carpeta, "ancla" => ancla, "id" => id,
                                    "cambios" => accion == "quitar" ? Dict("quitada" => false) : Dict("revisado" => false)))
    elseif tipo == "resumen"
        r = datos_resumenes()["resumenes"][findfirst(x -> x["id"] == clave, datos_resumenes()["resumenes"])]
        return editar_itinerarios(Dict("objeto" => "resumen", "accion" => "guardar", "id" => clave, "texto" => r["texto"], "revisado" => false))
    elseif tipo == "pegamento"
        return editar_itinerarios(Dict("objeto" => "pegamento", "accion" => "revisado", "clave" => clave, "valor" => false))
    elseif tipo == "referencia"
        return editar_referencia(Dict("accion" => "revisar", "id" => clave, "revisado" => false))
    elseif tipo == "imagen"
        return guardar_credito(clave, Dict("revisado" => false))
    elseif tipo == "traduccion"
        return ProponerTraducciones.deshacer!(RAIZ, clave_traduccion(clave)...)
    elseif tipo == "diapositivas"
        return ProponerDiapositivas.deshacer!(RAIZ, split(clave, '|'; limit = 2)...)
    elseif tipo == "pieza"
        return ProponerPieza.deshacer!(RAIZ, clave)
    elseif tipo == "ejercicio"
        return ProponerEjercicios.deshacer!(RAIZ, split(clave, '|'; limit = 2)...)
    elseif tipo == "observacion"
        return RevisionCritica.marcar!(RAIZ, split(clave, '|'; limit = 3)..., nothing)
    elseif tipo == "docstring"
        return ProponerDocstrings.deshacer!(RAIZ, clave)
    elseif tipo == "practica"
        return ProponerPractica.deshacer!(RAIZ, clave)
    end
    error(ta("tipo desconocido: {tipo}"; tipo = tipo))
end
