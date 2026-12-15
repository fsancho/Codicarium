# diagramas.jl — los DIAGRAMAS del tutorial (el códice de ejemplo, «Cómo se hace un códice»)
#
#   julia --project=Julia/Servidor herramientas/libro/diagramas/diagramas.jl [nombre…]
#
# Sin nombres, los hace todos; con nombres, solo esos. Cada uno se guarda en Temas/<Capítulo>/img/<nombre>.svg, que está
# en el registro de créditos como diagrama propio con esta fuente: si el sistema cambia (una pieza nueva, otro paso),
# se cambia aquí y se vuelven a generar. Explican flujos y conexiones: qué sale de qué, quién hace cada cosa y dónde
# vive. Las coordenadas van a mano (svg.jl pone las piezas); el de las dependencias del panel, en cambio, se dibuja
# con los datos reales de herramientas/panel/piezas.json.
#
# Los colores son los de las capas de la página Estado del panel: gris, lo que escribe el autor; azul, lo que se
# deriva solo; violeta, lo que propone un modelo de lenguaje; verde, lo que se publica; el acento, el sistema.
#
# Es una herramienta PROPIA de este códice (herramientas/libro/: no viaja a otros códices).

const RAIZ = normpath(joinpath(@__DIR__, "..", "..", ".."))
include(joinpath(@__DIR__, "svg.jl"))
using JSON

destino(capitulo, nombre) = joinpath(RAIZ, "Temas", capitulo, "img", nombre * ".svg")

# ── Dónde está cada cosa: el códice por capas ─────────────────────────────────────────────────────────────────────
function codice_por_capas()
    L = Lienzo(900, 640)
    xs = [10, 240, 470, 700]; w = 190
    cabeceras = [("Lo escribe\nel autor", :fuente), ("Se deriva\nsolo", :derivada), ("Lo propone\nun modelo", :llm),
                 ("Se publica", :publicacion)]
    p = [pildora!(L, x + 15, 10, w - 30, 44, t; capa = c, tam = 13.5) for (x, (t, c)) in zip(xs, cabeceras)]
    for (i, t) in enumerate(["⟳ Poner al día", "propone", "Publicar"])
        flecha!(L, der(p[i]) .+ (4, 0), izq(p[i+1]) .- (4, 0); etiqueta = t, dy = 18, col = ACENTO, tam = 11)
    end
    for (x, (_, c)) in zip(xs, cabeceras)
        banda!(L, x, 66, w, 392; capa = c, opacidad = 0.10)
    end
    cw = w - 20
    function columna(x, cajas; capa)
        y = 78
        for (t, ls) in cajas
            b = caja!(L, x + 10, y, cw; titulo = t, lineas = ls, capa = capa, tam = 13, tam_lineas = 11.5)
            y += b.h + 9
        end
    end
    columna(xs[1], [("La configuración", ["`libro.toml"]),
                    ("Los capítulos", ["`Temas/<Cap>/index.html", "`Temas/indice.json"]),
                    ("El código", ["`Julia/Librerias/", "`Julia/Practicas/"]),
                    ("Mapa, itinerarios, cursos", ["`Mapa/conceptos.json", "`Mapa/itinerarios.json", "`Cursos/<id>/curso.json"]),
                    ("Referencias e imágenes", ["`Bibliografia/", "`referencias.json", "`img/creditos.json"])]; capa = :fuente)
    columna(xs[2], [("Resultados de los bloques", ["`index.salidas.js"]),
                    ("Secciones y anclas", ["`Mapa/secciones.json"]),
                    ("La ayuda emergente", ["`md/ayuda_julia.js"]),
                    ("El índice del asistente", ["`md/asistente_indice.js"]),
                    ("Copias para las páginas", ["`Mapa/conceptos.js", "`Cursos/cursos.js…"]),
                    ("La ficha del códice", ["`libro.json"])]; capa = :derivada)
    columna(xs[3], [("Conceptos propuestos", ["`herramientas/mapa/", "`  propuestas/"]),
                    ("Preguntas", ["de autoevaluación", "`index.preguntas.js"]),
                    ("Resúmenes", ["`Mapa/resumenes.json"]),
                    ("Textos de enlace", ["`Mapa/pegamentos.json"])]; capa = :llm)
    columna(xs[4], [("El repositorio", ["todo lo que escribes,", "en git (GitHub…)"]),
                    ("La web", ["`publicar/ →", "GitHub Pages"]),
                    ("El paquete de prácticas", ["`descargas/", "librerías, prácticas", "y el servidor"])]; capa = :publicacion)
    # (lo que propone un modelo vuelve al autor: lo revisa y lo acepta)
    flecha!(L, (xs[3] + w / 2, 458), (xs[1] + w / 2, 458); por = [(xs[3] + w / 2, 486), (xs[1] + w / 2, 486)],
            etiqueta = "Revisiones: el autor revisa y acepta (nada se publica sin revisar)", col = color(:llm), pos = 0.5, dy = 16,
            grosor = 1.8)
    # El sistema y lo de cada persona
    banda!(L, 10, 512, 600, 118; titulo = "El sistema", sub = "viene de su repositorio y se pone al día desde allí (sistema.toml)",
               capa = :sistema, opacidad = 0.07)
    pares!(L, 24, 574, [("`md/", "el estilo y los scripts de las páginas"),
                        ("`Julia/Servidor/", "el servidor que ejecuta los bloques"),
                        ("`herramientas/", "el panel y las herramientas (y el motor del mapa, Mapa/mapa.js…)")]; sep = 128)
    banda!(L, 630, 512, 260, 118; titulo = "De cada persona", sub = "fuera de git: nunca se publica", capa = :persona,
           opacidad = 0.10)
    pares!(L, 644, 574, [("`llm.toml", "tu modelo y su clave"), ("`~/.libros-vivos/", "tus códices"),
                         ("`mis_practicas/", "lo del lector")]; sep = 128)
    guardar(L, destino("Donde_Esta_Cada_Cosa", "codice_por_capas"), "El códice por capas")
end

# ── Leer un códice: las formas de recorrerlo ──────────────────────────────────────────────────────────────────────
function recorridos()
    L = Lienzo(900, 440)
    x0, ancho_sec, ancho_cap, hueco = 196, 54, 162, 18
    xs(c, k) = x0 + (c - 1) * (ancho_cap + hueco) + (k - 0.5) * ancho_sec     # el centro de la sección k del capítulo c
    for c in 1:4
        x = x0 + (c - 1) * (ancho_cap + hueco)
        banda!(L, x, 8, ancho_cap, 372; capa = :neutra, opacidad = 0.08)
        texto!(L, x + ancho_cap / 2, 30, "Capítulo $c"; tam = 13, col = ACENTO, peso = "600", ancla = "middle")
        for k in 1:3
            texto!(L, xs(c, k), 50, "$c.$k"; tam = 11, col = GRIS, ancla = "middle")
            linea!(L, (xs(c, k), 58), (xs(c, k), 372); col = "#dfe5eb", discontinua = true)
        end
    end
    filas = [("En orden", "del principio al final", "#1d3a5f"),
             ("Un curso", "lo que elige el profesor", "#4f8f62"),
             ("Un itinerario", "solo lo necesario para algo", "#c07a1e"),
             ("El mapa", "de un concepto a lo que necesita", "#2b8a8a"),
             ("El asistente", "de una pregunta a la respuesta", "#b0453f")]
    ys = [92 + 62 * (i - 1) for i in 1:5]
    for (i, (t, d, c)) in enumerate(filas)
        texto!(L, 10, ys[i] - 2, t; tam = 14, col = c, peso = "700")
        texto!(L, 10, ys[i] + 15, d; tam = 11.5, col = GRIS, estilo = "italic")
    end
    # 1. En orden: todas, de izquierda a derecha
    c = filas[1][3]; y = ys[1]
    flecha!(L, (xs(1, 1), y), (xs(4, 3) + 22, y); col = c, grosor = 2.2)
    for cc in 1:4, k in 1:3; punto!(L, xs(cc, k), y, 6; col = c); end
    # 2. Un curso: sin el capítulo 3 ni la sección avanzada 2.3
    c = filas[2][3]; y = ys[2]
    visitas = [(1, 1), (1, 2), (1, 3), (2, 1), (2, 2), (4, 1), (4, 2), (4, 3)]
    linea!(L, (xs(1, 1), y), (xs(2, 2), y); col = c, grosor = 2.2)
    flecha!(L, (xs(2, 2), y), (xs(4, 1), y); col = c, grosor = 1.4, discontinua = true, punta = false)
    flecha!(L, (xs(4, 1), y), (xs(4, 3) + 22, y); col = c, grosor = 2.2)
    for (cc, k) in visitas; punto!(L, xs(cc, k), y, 6; col = c); end
    punto!(L, xs(2, 3), y, 5; col = "#b8c2cc", hueco = true)
    texto!(L, xs(2, 3), y + 20, "avanzada"; tam = 10, col = GRIS, ancla = "middle", estilo = "italic")
    texto!(L, xs(3, 2), y + 20, "no entra"; tam = 10, col = GRIS, ancla = "middle", estilo = "italic")
    # 3. Un itinerario: objetivo 4.2; requisitos 3.1 (completo) y 1.2 (en resumen)
    c = filas[3][3]; y = ys[3]
    flecha!(L, (xs(1, 2) + 8, y), (xs(3, 1) - 9, y); col = c, grosor = 2.2, curva = ((xs(1, 2) + 120, y - 34), (xs(3, 1) - 120, y - 34)))
    flecha!(L, (xs(3, 1) + 8, y), (xs(4, 2) - 11, y); col = c, grosor = 2.2, curva = ((xs(3, 1) + 50, y - 26), (xs(4, 2) - 50, y - 26)))
    punto!(L, xs(1, 2), y, 6; col = c, hueco = true)
    punto!(L, xs(3, 1), y, 6; col = c)
    punto!(L, xs(4, 2), y, 10; col = c, hueco = true, grosor = 2.5); punto!(L, xs(4, 2), y, 5.5; col = c)
    texto!(L, xs(1, 2), y + 21, "en resumen"; tam = 10, col = GRIS, ancla = "middle", estilo = "italic")
    texto!(L, xs(4, 2), y + 24, "objetivo"; tam = 10, col = GRIS, ancla = "middle", estilo = "italic")
    # 4. El mapa: de 4.2 hacia atrás, a sus requisitos
    c = filas[4][3]; y = ys[4]
    flecha!(L, (xs(4, 2) - 8, y), (xs(3, 1) + 9, y); col = c, grosor = 2.2, curva = ((xs(4, 2) - 50, y - 26), (xs(3, 1) + 50, y - 26)))
    flecha!(L, (xs(3, 1) - 8, y), (xs(1, 2) + 9, y); col = c, grosor = 2.2, curva = ((xs(3, 1) - 120, y - 34), (xs(1, 2) + 120, y - 34)),
            etiqueta = "", pos = 0.5)
    texto!(L, xs(2, 2), y + 20, "hacia lo que necesita"; tam = 10, col = GRIS, ancla = "middle", estilo = "italic")
    punto!(L, xs(4, 2), y, 7; col = c); punto!(L, xs(3, 1), y, 6; col = c); punto!(L, xs(1, 2), y, 6; col = c)
    # 5. El asistente: de la pregunta, directamente a donde se explica
    c = filas[5][3]; y = ys[5]
    pildora!(L, x0 - 4, y - 13, 26, 26, "?"; capa = c, tam = 15)
    flecha!(L, (x0 + 24, y), (xs(3, 1) - 9, y); col = c, grosor = 2.2, curva = ((x0 + 160, y - 40), (xs(3, 1) - 160, y - 40)))
    flecha!(L, (x0 + 24, y + 4), (xs(2, 2) - 9, y + 3); col = c, grosor = 1.6, discontinua = true,
            curva = ((x0 + 120, y + 30), (xs(2, 2) - 100, y + 30)))
    punto!(L, xs(3, 1), y, 6; col = c); punto!(L, xs(2, 2), y, 5; col = c, hueco = true)
    # Leyenda
    y = 410
    punto!(L, 206, y - 4, 6; col = ACENTO); texto!(L, 218, y, "se lee entera"; tam = 11.5, col = GRIS)
    punto!(L, 330, y - 4, 6; col = ACENTO, hueco = true); texto!(L, 342, y, "en resumen, o un resultado más"; tam = 11.5, col = GRIS)
    punto!(L, 552, y - 4, 9; col = ACENTO, hueco = true, grosor = 2.5); punto!(L, 552, y - 4, 4.5; col = ACENTO)
    texto!(L, 568, y, "el objetivo"; tam = 11.5, col = GRIS)
    texto!(L, 660, y, "(las secciones: 1.1, 1.2…)"; tam = 11.5, col = GRIS, estilo = "italic")
    guardar(L, destino("Leer_un_Codice", "recorridos"), "Las formas de recorrer un códice")
end

# ── Ejecutar el código: dónde se ejecuta cada bloque ──────────────────────────────────────────────────────────────
function donde_se_ejecuta()
    L = Lienzo(900, 450)
    banda!(L, 10, 10, 545, 430; titulo = "Tu navegador", sub = "la página, en la web del códice o en tu ordenador", capa = :neutra, opacidad = 0.10)
    banda!(L, 575, 10, 315, 430; titulo = "Tu ordenador", sub = "lo que arrancas tú", capa = :persona, opacidad = 0.09)
    caja!(L, 40, 64, 228, 236; titulo = "La página del capítulo", lineas = ["(markdeep + markdeep-plus)"], capa = :fuente)
    jl = pildora!(L, 56, 128, 196, 34, "~~~~ Julia live"; capa = :sistema, claro = true, tam = 12.5)
    py = pildora!(L, 56, 188, 196, 34, "~~~~ Python live"; capa = :sistema, claro = true, tam = 12.5)
    js = pildora!(L, 56, 248, 196, 34, "~~~~ JS live"; capa = :sistema, claro = true, tam = 12.5)
    pyo = caja!(L, 330, 168, 208; titulo = "Pyodide", lineas = ["Python compilado a", "WebAssembly; los paquetes,", "la primera vez, de internet"], capa = :neutra)
    nav = caja!(L, 330, 276, 208; titulo = "El propio navegador", lineas = ["JavaScript: no descarga nada;", "el lienzo vivo, three.js"], capa = :neutra)
    sal = caja!(L, 40, 360, 498; titulo = "Los resultados guardados", lineas = ["`Temas/<Capítulo>/index.salidas.js`: lo que dio cada bloque al preparar la página"], capa = :derivada)
    srv = caja!(L, 593, 70, 280; titulo = "El servidor del códice", lineas = ["Julia, en el primer puerto libre", "entre el 8100 y el 8119;", "una sesión por página;", "`arrancar.bat` · `sh arrancar.sh`"], capa = :sistema)
    llm = caja!(L, 593, 236, 200; titulo = "Tu modelo", lineas = ["`llm.toml` (opcional):", "«¿Por qué falla?»", "y el asistente"], capa = :persona)
    paq = caja!(L, 593, 350, 280; titulo = "El paquete de prácticas", lineas = ["el servidor, las librerías, las", "prácticas y los datos"], capa = :publicacion)
    flecha!(L, der(jl), izq(srv, 0.42); etiqueta = "si está en marcha", col = ACENTO, grosor = 2, dy = -7)
    flecha!(L, izq(jl), arr(sal, 0.03); por = [(24, izq(jl)[2]), (24, 340), (arr(sal, 0.03)[1], 340)], col = color(:derivada),
            discontinua = true, grosor = 1.8)
    texto!(L, 60, 336, "si no, el resultado guardado"; tam = 11, col = color(:derivada), estilo = "italic")
    flecha!(L, der(py), izq(pyo, 0.35); col = ACENTO, grosor = 2)
    flecha!(L, der(js), izq(nav, 0.4); col = ACENTO, grosor = 2, por = [(300, 265), (300, nav.y + 0.4 * nav.h)])
    flecha!(L, arr(llm, 0.5), aba(srv, 0.36); col = GRIS)
    texto!(L, 700, 222, "lo usa"; tam = 11, col = GRIS, estilo = "italic")
    flecha!(L, arr(paq, 0.9), aba(srv, 0.9); col = GRIS)
    texto!(L, 846, 300, "lo trae"; tam = 11, col = GRIS, estilo = "italic", ancla = "middle", halo = true)
    guardar(L, destino("Ejecutar_el_Codigo", "donde_se_ejecuta"), "Dónde se ejecuta cada bloque")
end

# ── El código ejecutable: los lenguajes juntos ────────────────────────────────────────────────────────────────────
function lenguajes_juntos()
    L = Lienzo(900, 450)
    jl = caja!(L, 20, 110, 250; titulo = "Julia", lineas = ["en el servidor del códice", "`compartir(:datos, x)"], capa = :sistema)
    py = caja!(L, 325, 110, 250; titulo = "Python", lineas = ["en el navegador (Pyodide)", "`compartir(\"datos\", x)", "`compartido[\"datos\"]"], capa = :neutra)
    js = caja!(L, 630, 110, 250; titulo = "JavaScript", lineas = ["en el navegador", "`compartir(\"datos\", x)", "`compartido.datos"], capa = :neutra)
    piz = caja!(L, 300, 270, 300; titulo = "Lo compartido de la página", lineas = ["números, cadenas, listas, diccionarios;", "una matriz, como lista de filas"], capa = :fuente, centrar = true)
    sal = caja!(L, 20, 350, 250; titulo = "`index.salidas.js", lineas = ["lo que compartió Julia,", "guardado con su resultado"], capa = :derivada)
    flecha!(L, aba(jl, 0.7), izq(piz, 0.3); curva = ((aba(jl, 0.7)[1], 250), (240, izq(piz, 0.3)[2])), col = ACENTO, grosor = 2,
            etiqueta = "compartir", pos = 0.45, dx = 34)
    flecha!(L, aba(py, 0.5), arr(piz, 0.5); col = ACENTO, grosor = 2, doble = true, etiqueta = "compartir · compartido", dx = 70, dy = 4)
    flecha!(L, aba(js, 0.3), der(piz, 0.3); curva = ((aba(js, 0.3)[1], 250), (660, der(piz, 0.3)[2])), col = ACENTO, grosor = 2,
            doble = true, etiqueta = "compartir · compartido", pos = 0.45, dx = 70)
    flecha!(L, aba(jl, 0.3), arr(sal, 0.3); col = color(:derivada), grosor = 1.8, etiqueta = "se guarda", dx = 34, dy = 4, ancla = "middle")
    flecha!(L, der(sal, 0.6), izq(piz, 0.8); col = color(:derivada), discontinua = true, grosor = 1.8,
            etiqueta = "sin servidor (la web publicada)", pos = 0.5, dy = 26)
    # De JavaScript y de Python, a Julia
    flecha!(L, arr(js, 0.5), arr(jl, 0.5); curva = ((arr(js, 0.5)[1], 14), (arr(jl, 0.5)[1], 14)), col = color(:llm), grosor = 2,
            etiqueta = "julia(código, variables) → una promesa con el valor", pos = 0.5, dy = -6)
    flecha!(L, arr(py, 0.4), arr(jl, 0.75); curva = ((arr(py, 0.4)[1], 66), (arr(jl, 0.75)[1], 66)), col = color(:llm), grosor = 1.8,
            etiqueta = "await julia(…)", pos = 0.5, dy = -6)
    guardar(L, destino("Codigo_Ejecutable", "lenguajes_juntos"), "Los lenguajes juntos")
end

# ── Crear un códice: el sistema y los códices ─────────────────────────────────────────────────────────────────────
function sistema_y_codices()
    L = Lienzo(900, 436)
    sis = caja!(L, 20, 70, 270; titulo = "El repositorio del sistema", lineas = [
        "`sistema.toml`: qué es sistema", "`md/` · `Julia/Servidor/`", "`herramientas/` · `Mapa/mapa.js`…", "",
        "y el códice de ejemplo, este", "tutorial: todo cambio del sistema", "se prueba aquí antes de llevarlo"], capa = :sistema, grueso = 1.5)
    nombres = ["Inteligencia Artificial", "Lógica Informática", "Tu códice"]
    cods = Caja[]
    for (i, n) in enumerate(nombres)
        y = 14 + (i - 1) * 112
        b = caja!(L, 600, y, 280, 96; titulo = n, capa = :neutra, franja = false)
        caja!(L, 612, y + 34, 124, 50; titulo = "su contenido", lineas = ["lo que escribes"], capa = :fuente, tam = 12, tam_lineas = 11)
        caja!(L, 744, y + 34, 124, 50; titulo = "su copia del", lineas = ["sistema"], capa = :sistema, tam = 12, tam_lineas = 11)
        push!(cods, b)
    end
    for (i, b) in enumerate(cods)
        a = der(sis, 0.18 + 0.1 * i)
        flecha!(L, a, izq(b, 0.62); col = ACENTO, grosor = 2, curva = ((450, a[2]), (470, b.y + 0.62 * b.h)))
    end
    texto!(L, 445, 116, "actualizar_sistema.jl"; tam = 12, col = ACENTO, fuente = MONO, ancla = "middle", halo = true)
    texto!(L, 445, 132, "«Poner al día el sistema»"; tam = 11.5, col = ACENTO, estilo = "italic", ancla = "middle", halo = true)
    flecha!(L, izq(cods[3], 0.92), aba(sis, 0.7); curva = ((470, cods[3].y + 0.92 * 96), (aba(sis, 0.7)[1], 330)), col = color(:llm),
            discontinua = true, grosor = 1.8)
    texto!(L, 430, 330, "devolver_al_sistema.jl"; tam = 12, col = color(:llm), fuente = MONO, ancla = "middle", halo = true)
    texto!(L, 430, 346, "un arreglo hecho trabajando en un códice"; tam = 11.5, col = color(:llm), estilo = "italic", ancla = "middle", halo = true)
    caja!(L, 20, 366, 860; titulo = "El Scriptorium", lineas = ["tu lista de códices (`~/.libros-vivos/`): los crea, los abre y pone al día el sistema de cada uno.",
                     "Si un fichero del sistema cambió en los dos sitios, deja la versión nueva al lado (`*.sistema-nuevo`) para decidir a mano."], capa = :persona, tam = 12.5, tam_lineas = 11.5)
    guardar(L, destino("Crear_un_Codice", "sistema_y_codices"), "El sistema y los códices")
end

# ── Mapa de conceptos: del texto al mapa ──────────────────────────────────────────────────────────────────────────
function del_texto_al_mapa()
    L = Lienzo(900, 420)
    xs = [21, 257, 493, 729]; w = 150
    a = caja!(L, xs[1], 20, w; titulo = "Los capítulos", lineas = ["`Temas/…/index.html"], capa = :fuente)
    b = caja!(L, xs[2], 20, w; titulo = "Las secciones", lineas = ["`secciones.json"], capa = :derivada)
    c = caja!(L, xs[3], 20, w; titulo = "Propuestas", lineas = ["`propuestas/"], capa = :llm)
    d = caja!(L, xs[4], 20, w; titulo = "Revisiones", lineas = ["el autor acepta,", "corrige o descarta"], capa = :fuente)
    flecha!(L, der(a, 0.4), izq(b, 0.4); etiqueta = "Actualizar\nel mapa", dy = 20, tam = 11)
    flecha!(L, der(b, 0.4), izq(c, 0.4); etiqueta = "un modelo,\nsección a sección", dy = 20, tam = 11, col = color(:llm))
    flecha!(L, der(c, 0.4), izq(d, 0.4); etiqueta = "a la\nbandeja", dy = 20, tam = 11)
    m = caja!(L, 600, 150, 280; titulo = "El mapa de conceptos", lineas = ["`Mapa/conceptos.json", "cada concepto, en UNA sección; sus", "requisitos directos (necesario o", "recomendable), cada uno con su porqué"], capa = :fuente, grueso = 1.5)
    flecha!(L, aba(d), (aba(d)[1], m.y); etiqueta = "acepta", dx = 28, dy = 4)
    texto!(L, 590, 238, "o a mano, en el JSON"; tam = 11, col = GRIS, estilo = "italic", ancla = "end")
    texto!(L, 21, 160, "Un concepto es una idea con nombre que el códice EXPLICA,"; tam = 12, col = GRIS, estilo = "italic")
    texto!(L, 21, 178, "en una sección; si otra la usa, es una aparición."; tam = 12, col = GRIS, estilo = "italic")
    salidas = [("El mapa", ["buscar, enfocar,", "explorar paso a paso"], :publicacion),
               ("Itinerarios y cursos", ["los requisitos de", "algo, en orden"], :publicacion),
               ("El asistente", ["«qué necesito", "para…»"], :derivada),
               ("Otros códices", ["el mismo concepto,", "o uno relacionado"], :persona)]
    for (i, (t, ls, cp)) in enumerate(salidas)
        o = caja!(L, xs[i], 330, w; titulo = t, lineas = ls, capa = cp)
        p = aba(m, 0.12 + 0.25 * (i - 1))
        flecha!(L, p, arr(o, 0.5); curva = ((p[1], 300), (arr(o)[1], 270)), col = ACENTO, grosor = 1.8, doble = i == 4)
    end
    guardar(L, destino("Mapa_de_Conceptos", "del_texto_al_mapa"), "Del texto al mapa de conceptos")
end

# ── Los modelos de lenguaje: nada se publica sin revisar ──────────────────────────────────────────────────────────
function ciclo_revision()
    L = Lienzo(900, 400)
    w, y = 158, 120; xs = [10 + (i - 1) * (w + 22) for i in 1:5]
    t = caja!(L, xs[1], y, w; titulo = "El texto", lineas = ["de una sección,", "con su huella"], capa = :fuente)
    p = caja!(L, xs[2], y, w; titulo = "El modelo propone", lineas = ["conceptos, preguntas,", "resúmenes, textos", "de enlace"], capa = :llm)
    c = caja!(L, xs[3], y, w; titulo = "Se comprueba", lineas = ["las preguntas se", "ejecutan; otro modelo", "las responde (juez)"], capa = :llm)
    r = caja!(L, xs[4], y, w; titulo = "Revisiones", lineas = ["el autor lee, corrige", "y marca revisado"], capa = :fuente, grueso = 1.5)
    u = caja!(L, xs[5], y, w; titulo = "Se publica", lineas = ["solo lo revisado"], capa = :publicacion)
    for (a, b) in ((t, p), (p, c), (c, r), (r, u)); flecha!(L, der(a), izq(b); col = ACENTO, grosor = 2); end
    m = caja!(L, xs[2] - 10, 14, w + 20; titulo = "Tu modelo", lineas = ["`llm.toml; [modelos] elige", "uno para cada tarea"], capa = :persona)
    flecha!(L, aba(m), arr(p); col = GRIS)
    # el bucle: si el texto cambia, lo propuesto queda desfasado
    flecha!(L, aba(t, 0.5), aba(r, 0.35); por = [(aba(t)[1], 290), (aba(r, 0.35)[1], 290)], col = color(:derivada), discontinua = true,
            grosor = 1.8, etiqueta = "si el texto cambia, su huella ya no coincide: lo propuesto queda DESFASADO y se rehace solo eso", pos = 0.5, dy = 18)
    caja!(L, 10, 330, 430; titulo = "A prueba de cortes", lineas = ["cada sección se guarda al terminar: si se corta, se relanza y sigue"], capa = :neutra, tam = 12.5, tam_lineas = 11.5)
    caja!(L, 460, 330, 430; titulo = "Sin API, si hace falta", lineas = ["las peticiones van a un CUADERNO que responde una persona o un chat"], capa = :neutra, tam = 12.5, tam_lineas = 11.5)
    guardar(L, destino("Modelos_de_Lenguaje", "ciclo_revision"), "Nada se publica sin revisar")
end

# ── El panel: qué se rehace si cambias una librería (de herramientas/panel/piezas.json) ──────────────────────────────
function si_cambias_libreria(origen = "librerias")
    piezas = JSON.parsefile(joinpath(RAIZ, "herramientas", "panel", "piezas.json"))
    piezas = piezas isa AbstractDict ? piezas["piezas"] : piezas
    deps(p) = [d for d in something(get(p, "depende_de", nothing), [])]
    # Lo que depende, directa o indirectamente, del origen; cada pieza, en la columna de su camino más largo desde él
    nivel = Dict(origen => 0); cambio = true
    while cambio
        cambio = false
        for p in piezas
            ds = [nivel[d] for d in deps(p) if haskey(nivel, d)]
            isempty(ds) && continue
            n = maximum(ds) + 1
            if get(nivel, p["id"], -1) < n && p["id"] != origen
                nivel[p["id"]] = n; cambio = true
            end
        end
    end
    porid = Dict(p["id"] => p for p in piezas)
    ncol = maximum(values(nivel)) + 1
    cols = [[p["id"] for p in piezas if get(nivel, p["id"], -1) == k] for k in 0:ncol-1]
    # (orden dentro de cada columna: por el baricentro de sus vecinos, unas pasadas a un lado y a otro)
    pos = Dict(id => i for c in cols for (i, id) in enumerate(c))
    hijos(id) = [p["id"] for p in piezas if haskey(nivel, p["id"]) && id in deps(p)]
    padres(id) = [d for d in deps(porid[id]) if haskey(nivel, d)]
    media(v, def) = isempty(v) ? def : sum(pos[x] / length(cols[nivel[x]+1]) for x in v) / length(v)
    for _ in 1:4
        for k in ncol-1:-1:1
            sort!(cols[k]; by = id -> media(hijos(id), pos[id] / length(cols[k])))
            foreach(((i, id),) -> pos[id] = i, enumerate(cols[k]))
        end
        for k in 2:ncol
            sort!(cols[k]; by = id -> media(padres(id), pos[id] / length(cols[k])))
            foreach(((i, id),) -> pos[id] = i, enumerate(cols[k]))
        end
    end
    w, hueco, alto_caja, paso = 180, 60, 40, 54
    maxn = maximum(length.(cols))
    alto = 70 + maxn * paso + 70
    L = Lienzo(10 + ncol * w + (ncol - 1) * hueco + 10, alto)
    cabeceras = ["Cambias", "Se rehace", "Y después", "Y al final", "…"]
    cajas = Dict{String,Caja}()
    for (k, c) in enumerate(cols)
        x = 10 + (k - 1) * (w + hueco)
        pildora!(L, x + 30, 10, w - 60, 28, cabeceras[min(k, end)]; capa = :sistema, tam = 12.5, claro = k > 1)
        y0 = 60 + (maxn - length(c)) * paso / 2
        for (i, id) in enumerate(c)
            p = porid[id]; es = id == origen
            cajas[id] = caja!(L, x, y0 + (i - 1) * paso, w, alto_caja; titulo = p["nombre"], capa = Symbol(p["capa"]), tam = 12.5,
                              grueso = es ? 2.5 : 1, borde = es ? ACENTO : BORDE)
        end
    end
    for p in piezas
        haskey(nivel, p["id"]) || continue
        for d in deps(p)
            haskey(nivel, d) || continue
            a, b = cajas[d], cajas[p["id"]]
            pa, pb = der(a), izq(b)
            flecha!(L, pa, pb; curva = ((pa[1] + 40, pa[2]), (pb[1] - 40, pb[2])), col = "#8796a5", grosor = 1.4)
        end
    end
    # La leyenda: el color de cada capa, como en la página Estado
    y = alto - 26; x = 10
    for (t, c) in (("lo escribe el autor", :fuente), ("se deriva solo", :derivada), ("lo propone un modelo (solo si se marca)", :llm), ("se publica", :publicacion))
        push!(L.partes, "<rect x=\"$(x)\" y=\"$(y - 10)\" width=\"14\" height=\"12\" rx=\"3\" fill=\"$(color(c))\"/>")
        texto!(L, x + 20, y, t; tam = 11.5, col = GRIS)
        x += 30 + 6.3 * length(t)
    end
    guardar(L, destino("Panel_y_Mantenimiento", "si_cambias_" * (origen == "librerias" ? "libreria" : origen)), "Lo que se rehace si cambia una pieza")
end

# ── Publicar: del ordenador a la web ──────────────────────────────────────────────────────────────────────────────
function publicar()
    L = Lienzo(900, 470)
    banda!(L, 10, 10, 280, 450; titulo = "Tu ordenador", capa = :persona, opacidad = 0.09)
    banda!(L, 310, 10, 580, 450; titulo = "Internet", capa = :publicacion, opacidad = 0.07)
    cod = caja!(L, 28, 50, 244; titulo = "El códice", lineas = ["su carpeta, con git"], capa = :fuente)
    p1 = pildora!(L, 38, 140, 224, 34, "① Lista previa"; capa = :sistema, claro = true)
    p2 = pildora!(L, 38, 200, 224, 34, "② Guardar (commit + push)"; capa = :sistema)
    p3 = pildora!(L, 38, 320, 224, 34, "③ Publicar"; capa = :sistema)
    flecha!(L, aba(cod), arr(p1); col = GRIS)
    flecha!(L, aba(p1), arr(p2); col = GRIS)
    flecha!(L, aba(p2), arr(p3); col = GRIS)
    rep = caja!(L, 330, 50, 260; titulo = "El repositorio", lineas = ["GitHub (o similar): la historia,", "la copia de seguridad"], capa = :publicacion)
    web = caja!(L, 330, 168, 260; titulo = "La web", lineas = ["GitHub Pages (rama `gh-pages`);", "la prepara `publicar.jl` en", "`publicar/`: páginas, salidas, mapa…"], capa = :publicacion)
    paq = caja!(L, 330, 300, 260; titulo = "El paquete de prácticas", lineas = ["lo hace `empaquetar.jl` en", "`descargas/`; va con la web, y su", "versión avisa al lector"], capa = :publicacion)
    lec = caja!(L, 640, 200, 230; titulo = "El lector", lineas = ["lee la web; descarga el", "paquete y arranca el", "servidor para ejecutar Julia"], capa = :neutra)
    por = caja!(L, 640, 360, 230; titulo = "El portal", lineas = ["lee la ficha del códice", "`libro.json` y lo presenta"], capa = :sistema)
    flecha!(L, der(p2), izq(rep, 0.6); col = ACENTO, grosor = 2, curva = ((300, 217), (300, rep.y + 0.6 * rep.h)))
    flecha!(L, der(p3, 0.4), izq(web, 0.6); col = ACENTO, grosor = 2, curva = ((300, 330), (300, web.y + 0.6 * web.h)), )
    flecha!(L, der(p3, 0.6), izq(paq, 0.5); col = ACENTO, grosor = 2)
    flecha!(L, der(web), izq(lec, 0.3); col = GRIS)
    flecha!(L, der(paq), izq(lec, 0.8); col = GRIS)
    flecha!(L, aba(web, 0.85), izq(por, 0.4); col = GRIS, discontinua = true, curva = ((aba(web, 0.85)[1], 420), (600, izq(por, 0.4)[2])), etiqueta = "la ficha", pos = 0.75, dy = -8)
    guardar(L, destino("Publicar", "del_ordenador_a_la_web"), "Del ordenador a la web")
end

# ── Una biblioteca de códices: cómo se conectan ───────────────────────────────────────────────────────────────────
function biblioteca()
    L = Lienzo(900, 470)
    nombres = ["Inteligencia Artificial", "Lógica Informática", "Fractales"]
    cods = [caja!(L, 10, 30 + (i - 1) * 108, 240; titulo = n * " · su web", lineas = ["`libro.json`: su ficha", "`Mapa/`: sus conceptos"], capa = :publicacion) for (i, n) in enumerate(nombres)]
    acc = caja!(L, 330, 120, 230; titulo = "La acción de la biblioteca", lineas = ["cada día, y al cambiar su", "lista: el motor recoge las", "fichas publicadas"], capa = :sistema)
    web = caja!(L, 640, 70, 250; titulo = "codicarium.eu", lineas = ["Bibliotheca: las fichas", "Index rerum: los conceptos", "de todos, con sus enlaces", "De codicibus: el sistema"], capa = :publicacion, grueso = 1.5)
    con = caja!(L, 330, 300, 260; titulo = "Conceptos comunes", lineas = ["en el Scriptorium, el", "bibliotecario decide: el mismo", "concepto, o relacionado", "`conceptos_comunes.json`"], capa = :persona)
    for b in cods
        flecha!(L, der(b), izq(acc, 0.5); col = GRIS, curva = ((290, b.y + b.h / 2), (300, acc.y + acc.h / 2)))
    end
    flecha!(L, der(acc), izq(web, 0.5); col = ACENTO, grosor = 2, curva = ((600, acc.y + acc.h / 2), (600, web.y + web.h / 2)))
    texto!(L, 598, 96, "lo genera"; tam = 11.5, col = ACENTO, estilo = "italic", ancla = "middle")
    texto!(L, 598, 111, "y lo publica"; tam = 11.5, col = ACENTO, estilo = "italic", ancla = "middle")
    flecha!(L, arr(con, 0.5), aba(acc, 0.5); col = ACENTO, grosor = 1.8)
    flecha!(L, aba(web, 0.5), aba(cods[3], 0.5); por = [(765, 450), (130, 450)], col = color(:derivada), discontinua = true, grosor = 1.8,
            etiqueta = "Traer los enlaces: el mapa de cada códice enseña los mismos conceptos y los relacionados de los demás", pos = 0.5, dy = -8)
    guardar(L, destino("Biblioteca_de_Codices", "biblioteca"), "Cómo se conectan los códices de una biblioteca")
end

const DIAGRAMAS = ["codice_por_capas" => codice_por_capas, "recorridos" => recorridos, "donde_se_ejecuta" => donde_se_ejecuta,
                   "lenguajes_juntos" => lenguajes_juntos, "sistema_y_codices" => sistema_y_codices,
                   "del_texto_al_mapa" => del_texto_al_mapa, "ciclo_revision" => ciclo_revision,
                   "si_cambias_libreria" => si_cambias_libreria, "del_ordenador_a_la_web" => publicar, "biblioteca" => biblioteca]

function main(pedidos)
    desconocidos = setdiff(pedidos, first.(DIAGRAMAS))
    isempty(desconocidos) || error("No hay diagramas con esos nombres: $(join(desconocidos, ", "))")
    for (nombre, f) in DIAGRAMAS
        (isempty(pedidos) || nombre in pedidos) && f()
    end
end

main(ARGS)
