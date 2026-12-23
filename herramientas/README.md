# Herramientas de mantenimiento del códice

Todo lo que hay que hacer para mantener el sitio se puede lanzar desde el **panel de mantenimiento**:

    julia herramientas/panel/panel.jl [puerto]   (o doble clic en herramientas/panel/panel.bat; con CODICE_NO_NAVEGADOR=1 no abre el navegador)

Abre en el navegador `http://127.0.0.1:8200` (o el primer puerto libre hasta el 8219: ver «Varios códices», abajo). Todas sus páginas llevan la misma barra (`panel/nav.js`), con el TÍTULO DEL
LIBRO encima del de la página y su nombre en clave en la pestaña del navegador (de `libro.toml`; panel.jl lo pone en nav.js al
servirlo): con varios códices abiertos, se sabe de cuál es cada panel.

Las VARIABLES DE ENTORNO del sistema empiezan por `CODICE_` (`CODICE_NO_NAVEGADOR`, `CODICE_LLM_CONFIG`,
`CODICE_LLM_GRABAR`, `CODICE_SIN_ACOMPANANTES`…). Hasta el 09-12-2026 se llamaban `IAJ_*`: las antiguas siguen
valiendo (el panel, el Scriptorium, el servidor, `Comun` y `LLM.jl` las copian a `CODICE_*` al arrancar). La
configuración personal del modelo de lenguaje se busca en `~/.codice/llm.toml` y, si no está, en la carpeta antigua,
`~/.iajulia/llm.toml`.

- **Estado** (la portada, `estado.html`): el códice como una cadena de piezas en cuatro capas (lo que escribe el autor,
  lo que se deriva solo, lo que propone un LLM y lo que se publica), con el estado de cada una, su ficha (qué es, de qué
  depende, cómo se rehace), «⟳ Poner al día», el modo «Explicar» y el recorrido «Cómo funciona». Las piezas y sus
  dependencias están en `panel/piezas.json` (y `piezas_libro.json`): al añadir una herramienta que genere algo nuevo,
  añadir también su pieza.
- La barra (`nav.js`) es de ICONOS (SVG propios, sin librerías) con una etiqueta emergente accesible: el nombre y qué es
  cada zona, al pasar el ratón o al llegar con el teclado (Tab), con el nombre como texto para los lectores de pantalla y
  la etiqueta como su descripción; se cierra con Esc. En los menús, icono, nombre y qué es. La guía de «Primeros pasos»
  enseña cada icono con su nombre (`window.iconoPanel`), y el título de cada página lleva delante el suyo, al tamaño de
  la letra («Escribir», el lápiz del ✎).
- **Contenido** (`/contenido`, `indice.html`; antes «Índice»), **Revisiones** (`/revisiones`, `revisar.html`), **Cursos**,
  **Publicar** y **Configuración**: las zonas de trabajo (abajo, cada una). «Escribir» no está en la barra: se llega
  desde «Contenido» (el ✎ de cada capítulo). Las direcciones de antes (`/indice`, `/revisar`, `/herramientas`) siguen valiendo.
- **Herramientas ▾**: «Tareas» (`/tareas`, `herramientas.html`, el panel de antes: cada tarea por separado con sus datos,
  las páginas con bloques ejecutables una a una y la documentación, que se abre en VS Code) y los editores de cada registro
  (itinerarios, autoevaluación, referencias, imágenes).
- **Ayuda ▾**: «Primeros pasos» (la tarjeta de «Estado»: `tutorial/primeros_pasos.jl`; mientras el códice solo tiene los
  capítulos de ejemplo es una bienvenida completa que no se oculta), «Presentación», «Tutorial» y «Acerca de»
  (`acerca.html`: el sistema, la versión que tiene el códice según `sistema_instalado.json`, sus licencias).
- **«Trabajando…»** (`nav.js`, para todas las páginas): si una petición al panel tarda (la primera vez que se usa cada
  parte, Julia la compila), una línea que se mueve arriba y un aviso con qué está pidiendo la página y cuánto lleva
  (los lectores de pantalla oyen solo qué hace, cuando cambia). El panel anuncia los PASOS DE SU ARRANQUE en su salida
  (`paso_arranque`, líneas «· …»), y antes de decir «Panel listo» se hace a sí mismo la primera petición, la que compila.
- **Ver ●** (antes «Libro ●», 26-11-2026): el SERVIDOR DEL LIBRO (`Julia/Servidor/arrancar.jl`, en el primer puerto libre desde el 8100) lanzado desde el panel, para
  ver el códice con sus bloques ejecutables (y el asistente) mientras se mantiene, sin otra ventana: «▶ Arrancar» (con su
  salida en directo mientras arranca), «Abrir el códice ↗», «⟳ Reiniciar» (hace falta si cambia el código del propio servidor;
  las librerías y lo regenerado se ven recargando la página) y «■ Parar». La luz: verde en marcha, ámbar arrancando, gris
  parado. Es un proceso hijo del panel (`CODICE_PANEL=1`): se para con orden, con su proceso de trabajo, y se para solo si el
  panel se cierra (aunque sea a la fuerza: se le acaba la entrada). Si ya hay un servidor de ESTE códice arrancado fuera
  del panel, se usa ese (no se puede parar desde aquí). Mientras está en marcha, los enlaces del panel a su copia de
  solo lectura (`/libro/…`) se abren en él. API `GET/POST /api/libro`; puerto fijo: `CODICE_PUERTO_LIBRO`.
- **Varios códices en el mismo ordenador** (26-11-2026): cada panel y cada servidor del códice usan un puerto libre. Se
  reconocen por un identificador de la carpeta del códice (`identificador_libro`, en `Julia/Servidor/src/configuracion.jl`;
  no enseña la ruta), que da el panel en `/quien` y el servidor en `/api/salud`. Al arrancar un panel sin puerto: si el de
  ESTE códice ya está abierto (entre 8200 y 8219), abre ese y termina; si no, toma el primer puerto libre (el panel de
  otro códice no se toca). El servidor del códice, igual entre 8100 y 8119. Los puertos libres se miran intentando escuchar
  en ellos (inmediato); solo se pregunta a los ocupados. Un panel o servidor ANTERIOR a esto no dice de qué libro es: se
  trata como de otro códice.

LAS TAREAS DEL PANEL (24-11-2026) son datos: `herramientas/panel/tareas.json` (programa, script, argumentos y
parámetros con su patrón de validación), interpretado por `tareas.jl`. Para añadir una herramienta al panel se añade
ahí (el panel valida el fichero al arrancar y no arranca si algo está mal). El ESTADO de cada pieza lo calcula
`reglas.jl` con la `regla` que declara la pieza en `piezas.json`. La BANDEJA DE REVISIÓN (`http://127.0.0.1:8200/revisar`) reúne
todo lo pendiente de revisión de los cinco registros (preguntas, resúmenes, textos de enlace, referencias, imágenes);
para editar algo, abre la página de su registro en ese elemento. «⟳ Poner al día» (en la portada, «Estado») rehace en orden lo
desfasado.

LO MISMO SIN ABRIR EL PANEL (10-12-2026), desde una terminal o pidiéndoselo a Claude Code («pon al día el códice»):

    julia --project=Julia/Servidor herramientas/panel/poner_al_dia.jl [<carpeta del códice>] [--ver] [--llm]

Le pide el plan al panel del códice (al que esté abierto o, si no hay ninguno, a uno que arranca sin navegador y cierra al
acabar), ejecuta sus pasos en orden con su salida y vuelve a pedirlo hasta que no quede nada (un paso puede desfasar
otra pieza). Hace exactamente lo que el botón, huellas incluidas. `--ver`: solo el plan; `--llm`: también los pasos con
un modelo de lenguaje (sin él, se dicen y se saltan). Al final dice lo que queda a mano (guardar, publicar) y lo que
espera revisión. Desde el repositorio del sistema sirve para cualquier códice, dándole su carpeta.

LA CONFIGURACIÓN DEL LIBRO (25-11-2026) está en `libro.toml` (raíz): título, autor, web, orígenes, carpetas del código y
el modelo de cada herramienta; sin claves (el servidor y la clave del LLM, en `llm.toml`). Tras cambiarla, la tarea
«Aplicar la configuración del códice» (`julia --project=Julia/Servidor herramientas/configuracion/aplicar.jl`) escribe el título y el autor en
las páginas (y los scripts propios del códice, `[web] scripts`, que `md/tema.js` carga en todas); lo demás la lee solo. Se edita en la página «Configuración» del panel (`/configuracion`), que también
crea, cambia y prueba tu `llm.toml` sin mostrar nunca la clave (`herramientas/configuracion/editar.jl` y `llm.jl`).

El panel solo escucha en este ordenador, solo ejecuta las tareas de su lista (con los parámetros validados) y exige una clave que se genera al arrancar. No forma parte del paquete de los alumnos (que no lleva `herramientas/`). Usa el entorno del servidor del códice (`Julia/Servidor`: HTTP y JSON).

## Las tareas, y el comando de cada una (desde la raíz)

| Sección | Tarea | Comando | Cuándo |
|---|---|---|---|
| Páginas | Regenerar las salidas de una página | `julia --project=. Julia/Servidor/guardar_resultados.jl <pág.html>` (con `CODICE_LLM_GRABAR=1` para grabar respuestas nuevas de LLM; `--ejercicios=f.json`: solo comprueba los ejercicios y escribe en `f.json` lo que da cada uno, sin tocar sus salidas) | al cambiar sus bloques o una librería que usan |
| Páginas | … las desactualizadas / todas | lo mismo, con varias páginas | tras cambiar librerías |
| Páginas | Ejecutar todas las prácticas | `julia --project=. herramientas/comprobar/ejecutar_practicas.jl [filtro]` (también las de Python, con uv, y las de JavaScript, con Node) | tras tocar una librería |
| Páginas | Comprobaciones mecánicas del texto | `julia --project=Julia/Servidor herramientas/comprobar/revision_texto.jl [filtro]` | antes de una revisión a fondo: candidatos (no corrige): cifras del texto que no salen en las salidas ni en el código (redondeadas), funciones citadas que no existen, capítulos por número, punto decimal, «satisfacible» |
| Páginas | Comprobar las páginas en el navegador | `julia --project=Julia/Servidor herramientas/comprobar/paginas.jl [carpeta]` (Node 22+ y Chrome; `paginas.mjs` hace el trabajo) | tras importar de LaTeX o un cambio grande: abre cada página DIBUJADA en Chrome sin ventana y avisa de imágenes que no cargan, referencias (`??etiqueta`, `\ref` con «???») y citas sin resolver, enlaces rotos (anclas de la misma página o de otra revisada, páginas que no existen), fórmulas que MathJax no entiende (en rojo, con la orden), marcado sin convertir en el texto visible (`!!!`, órdenes de LaTeX, `^[`, vallas) y errores y excepciones de la consola; no corrige nada; código 1 si hay avisos |
| Páginas | Proponer las diapositivas de un capítulo (LLM) | `julia --project=Julia/Servidor herramientas/presentaciones/proponer_diapositivas.jl --capitulo=<carpeta o id> [--seccion=texto] [--desfasadas] [--forzar] [--limite=N] [--modelo=…]` (sin API, un cuaderno: `--pedir=f.md` y, ya respondido, `--respuestas=f.md --modelo=<quién responde>`) | un modelo propone, por cada sección «##» (con sus subsecciones) y la introducción, sus diapositivas en el formato de una presentación (puntos breves, `[[> #etiqueta]]` para traer los bloques del capítulo, `!!!notas` para el ponente), y se comprueban (etiquetas que existen; imágenes, citas y código que están en la sección) → registro `herramientas/presentaciones/propuestas/<carpeta>.json` (no es sistema ni se publica). Se revisan en la bandeja de «Revisar» (se pueden retocar en la tarjeta); al aceptarlas van a `Temas/<carpeta>/presentacion.html` (que se crea si falta), en el orden de las secciones, y «deshacer» las saca. A prueba de cortes |
| Páginas | Buscar choques de nombres entre las librerías | `julia herramientas/comprobar/choques.jl` | al crear o ampliar una librería: tipos repetidos, métodos con la misma firma y lo que exportan los módulos (las funciones con el mismo nombre y argumentos distintos no chocan); código 1 si hay errores |
| Ayuda | Regenerar el índice de la ayuda emergente | `julia --project=. herramientas/ayuda/generar_ayuda.jl` (`--faltan`: lo que no tiene docstring, y las funciones de Julia cuyo docstring no empieza por su firma; también lee, sin ejecutarlas, las librerías de Python y JavaScript) | al cambiar docstrings (lo hacen solos guardar_resultados y empaquetar) |
| Ayuda | Proponer los docstrings que faltan (LLM) | `julia --project=Julia/Servidor herramientas/ayuda/proponer_docstrings.jl [--libreria=…] [--lenguaje=julia\|python\|javascript] [--nombre=…] [--forzar] [--limite=N] [--modelo=…] [--pedir=f \| --respuestas=f --modelo=…]`: un modelo escribe el docstring de lo que no lo tiene (y la firma de los de Julia sin ella), con el estilo de la librería; se comprueban solos (la firma y los `@param`, con la definición; el fichero, válido con él) y esperan en la bandeja (`docstrings_propuestos.json`); al aceptarlos, van a su sitio en el fichero, y «deshacer» lo devuelve como estaba | tras añadir funciones a una librería |
| Mapa | Actualizar el mapa | `julia --project=Julia/Servidor herramientas/mapa/actualizar_mapa.jl` (`--sin-anclas`: sin Chrome) | al añadir o renombrar temas o secciones; criterios en `mapa/README.md`. Al final regenera también `Mapa/secciones.json/.js` (el texto de los capítulos por secciones, con `mapa/secciones.jl`), que usa `Mapa/curso.html` para montar cursos a partir de itinerarios: repetirlo si cambia el TEXTO de un capítulo |
| Mapa | Generar el pegamento de un itinerario | `julia --project=. herramientas/mapa/pegamento.jl "o=id1,id2"` (`--catalogo`: los del catálogo `Mapa/itinerarios.json` sin pegamento, `--forzar` para rehacerlos; `--pruebas`; `--elegir`; `--modelo=` (por defecto gemma4:31b); `--perfil=`; `--solo-entrada`) | introducción, transiciones y cierre del curso de un itinerario con el LLM de `llm.toml` → `Mapa/pegamentos.json/.js` (una versión por modelo; `curso.html#…&m=modelo` elige). Evaluación de modelos en `mapa/evaluacion_pegamento/EVALUACION.md`. Revisar antes de publicar |
| Mapa | Gestionar los itinerarios | página **Itinerarios** del panel (`/itinerarios`) | el catálogo (`Mapa/itinerarios.json`: añadir, editar, ordenar, quitar) y sus textos de enlace (generar, elegir la versión publicada, retocar y marcar como revisado; `revisado` en `pegamentos.json`, lo quita `pegamento.jl` si regenera la publicada). Escribe `mapa/editar_itinerarios.jl` (conserva el formato). El panel sirve el códice en solo lectura en `/libro/…` para abrir el curso y el mapa (en modo autor) de cada itinerario |
| Mapa | Traer los enlaces a otros códices | `julia --project=Julia/Servidor herramientas/mapa/otros_codices.jl` (`--desde=<dirección o fichero>`: otro índice; `--como=<web>`: hacer como si el códice tuviera esa web, para probar) | descarga de cada biblioteca de códices del códice (`[portal] bibliotecas` de `libro.toml`; sin ella, `[portal] web` de `sistema.toml`) su índice de conceptos, `conceptos.json`, y se queda con los enlaces de este códice con otros («el mismo concepto», «relacionado»; los decide el autor del portal en la página «Conceptos comunes» del Scriptorium) → `Mapa/otros_codices.json/.js`, que el mapa enseña en la ficha de cada concepto. Solo reescribe si cambian; el panel avisa a las dos semanas sin comprobar |
| Mapa | Generar los resúmenes de nivel 2 | `julia --project=. herramientas/mapa/resumenes.jl [ids…]` (`--capitulo=csp,busqueda` = por bloques: todos los requisitos de esos capítulos; `--desfasados`, `--forzar`, `--limite=N`, `--modelo=`; por defecto DeepSeek V4.1 Flash, respaldo `gemma4:31b`: ver `herramientas/mapa/evaluacion_resumenes/EVALUACION.md`; sin API, un cuaderno: `--pedir=f.md` y, ya respondido, los mismos argumentos con `--respuestas=f.md --modelo=<quién responde>`) | «lo mínimo para usar» los conceptos que el catálogo recuerda en resumen (por defecto) → `Mapa/resumenes.json/.js`; una petición por sección, con su texto como fuente. Si se corta, relanzarlo: sigue donde lo dejó (reintenta y se para si LLAMUS cae). Se revisan en la página Itinerarios |
| Cursos | Actualizar los cursos y el manifiesto | `julia --project=Julia/Servidor herramientas/cursos/actualizar_cursos.jl` | tras editar un `curso.json`, o un tema nuevo |
| Cursos | Crear un curso nuevo | `julia --project=Julia/Servidor herramientas/cursos/nuevo_curso.jl <id> "Título" "CORTO"` | — (ver `Cursos/README.md`) |
| Ayuda | Regenerar el índice del asistente del lector | `julia --project=Julia/Servidor herramientas/asistente/indice.jl` | «Pregunta al códice» (`md/asistente.js`, fase 1 de `PLAN_ASISTENTE.md`): escribe `md/asistente_indice.js` con los conceptos (y sus resúmenes y requisitos), el texto de las secciones, las funciones de las librerías y los enunciados de ejercicios y proyectos SIN las pistas; lo llama solo `herramientas/mapa/secciones.jl`; a mano tras regenerar la ayuda |
| Ayuda | Generar los usos de funciones y conceptos para el asistente (LLM) | `julia --project=. herramientas/asistente/usos.jl [--desfasados] [--forzar] [--solo=f o c]` (sin API, un cuaderno: `--pedir=f.md` y, ya respondido, los mismos argumentos con `--respuestas=f.md --modelo=<quién responde>`) | unas líneas por función de las librerías y por concepto (algoritmo, técnica, modelo, problema, herramienta, métrica) con los problemas en que se usan, en palabras corrientes, para que la búsqueda encuentre por el problema y no solo por el método → `herramientas/asistente/usos.json` (con la huella de lo que se le pasó: desfasado si cambia el docstring o la descripción); DeepSeek V4.1 Flash por defecto; a prueba de cortes; al acabar regenera el índice |
| Ayuda | Evaluar el asistente del lector | `node herramientas/asistente/evaluar.mjs [--servidor=http://127.0.0.1:8100 --etiqueta=nombre]` | con el banco `herramientas/asistente/banco.json` (63 preguntas; las 15 «reservadas» de tipo plantear se escribieron ANTES de generar los usos y miden si la mejora se generaliza): la búsqueda (¿lo esperado entre los fragmentos?) y, con `--servidor` (el del códice en marcha, con llm.toml), las respuestas del modelo → `herramientas/asistente/evaluacion/<etiqueta>.json` para revisarlas a mano |
| Ayuda | Generar preguntas de autoevaluación (LLM) | `julia --project=. herramientas/asistente/autoevaluacion.jl --capitulo=mdp [--seccion=texto] [--desfasados] [--forzar] [--comprobar]` (sin API, dos cuadernos: `--pedir=f.md` / `--respuestas=f.md --modelo=…`, que ejecuta el código al registrarlas y deja las de opción múltiple «sin comprobar»; y el del juez, que debe responder OTRO sin ver las soluciones, `--pedir-juez=j.md` / `--respuestas-juez=j.md --juez=…`) | las preguntas «¿Lo has entendido?» del final de cada sección (fase 5 de `PLAN_ASISTENTE.md`): DeepSeek V4.1 Flash las redacta a partir del texto; las numéricas y de código se EJECUTAN con la librería del capítulo (`comprobar_codigo.jl`, en otro proceso con tiempo límite; si fallan, el modelo las corrige una vez) y las de opción múltiple las responde gemma4:31b sin ver la solución → registro `herramientas/asistente/preguntas/<carpeta>.json` (no se publica); `preguntas.jl` escribe el borrador `.js` (página en modo autor, `?autor`) y `Temas/<carpeta>/index.preguntas.js` con SOLO las revisadas. Se revisan en la página Autoevaluación del panel; `--comprobar` (sin modelo) vuelve a ejecutar el código de las editadas |
| Paquete | Generar el paquete de prácticas | `julia empaquetar.jl` | al cambiar librerías, prácticas o datos; después, publicar `descargas/` |
| Paquete | Probar el paquete de prácticas (como un alumno) | `julia --project=Julia/Servidor herramientas/publicacion/probar_paquete.jl [<códice>] [--local] [--julia=1.10] [--depot-limpio]` | descarga el paquete publicado (o el de `descargas/`, `--local`), lo arranca en una carpeta temporal y comprueba que el servidor responde con su versión, admite las peticiones de la web, ejecuta código y que responden sus acompañantes; si algo falla, enseña la salida del arranque. `--julia`: otra versión de juliaup (instalada); `--depot-limpio`: sin paquetes de Julia, como un ordenador nuevo. También en «Mantenimiento» del Scriptorium, para varios a la vez |
| Paquete | Preparar la publicación del códice | `julia --project=Julia/Servidor herramientas/publicacion/publicar.jl [--zip]` | antes de subir el códice a la web: copia a `publicar/` (en .gitignore; se rehace entera) solo lo que está en git, sin herramientas, exámenes, `_antiguos`, documentos de trabajo ni entorno (nunca `llm.toml`), más `descargas/`; avisa de cambios sin commit y, si el paquete de prácticas falta o está desfasado, lo rehace antes (`empaquetar.jl`); `--zip`: también `publicar.zip`. Se sube el CONTENIDO de `publicar/` |
| Páginas | Proponer una pieza interactiva (LLM) | `julia --project=Julia/Servidor herramientas/piezas/proponer_pieza.jl --capitulo=<carpeta o id> --que="lo que tiene que ver el lector" [--a_partir="de qué"] [--seccion=texto] [--modelo=…]` (sin API, un cuaderno: `--pedir=f.md` y, ya respondido, `--respuestas=f.md --modelo=<quién responde>`) | un modelo, con `md/piezas/GUIA.md` y el texto de la sección, propone una pieza del sistema con sus parámetros (una línea `:::pieza`) o una propia (su código con `libroPiezas.crear`); se comprueba con `comprobar_piezas.jl` y lo que falle vuelve al modelo (hasta dos veces) → `herramientas/piezas/propuestas/<id>.json` (+ `.js`, `.png`; no es sistema ni se publica). En la bandeja se ve funcionando (aislada), se retoca y se prueba; al aceptarla, la línea va al final de su sección y, si es propia, su código a `md/libro/piezas/<nombre>.js`, en `[web] scripts`; «deshacer» lo quita todo |
| Páginas | Proponer ejercicios que se corrigen solos (LLM) | `julia --project=Julia/Servidor herramientas/ejercicios/proponer_ejercicios.jl --capitulo=<carpeta o id> [--lenguaje=julia\|python\|javascript] [--seccion=texto] [--desfasadas] [--forzar] [--limite=N] [--modelo=…] [--comprobar]` (sin API, un cuaderno: `--pedir=f.md` y, ya respondido, `--respuestas=f.md --modelo=<quién responde>`) | un modelo propone, por cada sección «##» (con sus subsecciones), 1 o 2 ejercicios en el lenguaje pedido (por omisión, el principal): enunciado `!!!ejercicio`, código de partida, pruebas y solución; con el código de los bloques anteriores del capítulo (o NINGUNO, si la sección no da para uno). Se comprueba la forma y, en una página provisional (el capítulo hasta el final de la sección y el ejercicio detrás), que LA SOLUCIÓN PASA SUS PRUEBAS, con `guardar_resultados.jl --ejercicios` en el entorno del códice (todas de una vez); a las que no, se les pide una vez que lo corrijan → registro `herramientas/ejercicios/propuestas/<carpeta>.json` (no es sistema ni se publica). Se revisan en la bandeja (se pueden retocar en la tarjeta); al aceptarlos van al final de su sección, y «deshacer» los saca. `--comprobar`, vuelve a comprobar las pendientes. A prueba de cortes |
| Páginas | Proponer la práctica de un capítulo (LLM) | `julia --project=Julia/Servidor herramientas/practicas/proponer_practica.jl --capitulo=<carpeta o id> [--lenguaje=julia\|python\|javascript] [--sin-modelo] [--sin-ejecutar] [--modelo=…]` (sin API, un cuaderno: `--pedir=f.md` y, ya respondido, `--respuestas=f.md --modelo=<quién responde>`) | monta la práctica del capítulo con sus bloques (Julia, Python o JavaScript, un script de Node): una celda por bloque, en su orden, con las rutas de las librerías relativas a `<practicas>/<carpeta>/`, la cabecera «CÓMO USARLO EN VS CODE», los ejercicios, lo que usa datos de otro lenguaje y, en JavaScript, lo que solo hay en la página (el lienzo, `figura`, los controles, `import(…)`) fuera (con una nota), lo que falla a propósito (su resultado guardado es un error) en un `try` y un `compartir` que no hace nada si hace falta; en JavaScript, además, un `cargar` que carga cada librería una vez en el ámbito global, el valor de la última línea en un `console.log` (la página lo enseña solo) y, si un bloque vuelve a declarar con `const` lo que declaró otro, la primera declaración pasa a `let` y las demás a asignaciones. Un modelo solo redacta la cabecera y el título y la explicación de cada celda (de 12 en 12); con `--sin-modelo`, el título de su sección. Se comprueba la forma y, sobre todo, EJECUTÁNDOLA con `ejecutar_practicas.jl` desde su carpeta → registro `herramientas/practicas/practicas_propuestas.json` (no es sistema ni se publica). Se revisa en la bandeja (retocable); al aceptarla va a `<practicas>/<carpeta>/practica.jl` (o `practica_2.jl`…, si ya existe), y «deshacer» la borra si nadie la ha tocado |
| Páginas | Revisión crítica de un capítulo (LLM) | `julia --project=Julia/Servidor herramientas/revision/revision_critica.jl --capitulo=<carpeta o id> [--seccion=texto] [--desfasadas] [--forzar] [--limite=N] [--modelo=…]` (sin API, un cuaderno: `--pedir=f.md` y, ya respondido, `--respuestas=f.md --modelo=<quién responde>`) | un modelo lee cada sección como un colega exigente, con los conceptos del mapa que se explican antes y después y los resultados guardados de sus bloques, y responde un JSON de observaciones (lente: `lector`, `adelante`, `error`, `coherencia`, `resultados`, `cita`; el trozo LITERAL del texto, el problema y una sugerencia). Se descarta la que cita algo que no está en la sección → `herramientas/revision/observaciones/<carpeta>.json` (no es sistema ni se publica; guarda lo atendido y lo descartado). En la bandeja: «✓ Atendida» o «Quitar», con «Arreglarlo en «Escribir» →»; se marca la que ya no tiene su cita en el texto. `--desfasadas`, revisa de nuevo las secciones que han cambiado. No cambia el texto |
| Páginas | Comprobar las piezas interactivas | `julia --project=Julia/Servidor herramientas/piezas/comprobar_piezas.jl [--linea=':::pieza …' [--codigo=pieza.js] [--carpeta=Temas/X]] [--capturas=carpeta] [--json=f.json]` (Node 22+ y Chrome; `piezas/comprobar.mjs` hace el trabajo) | sin opciones, cada `:::pieza` de los capítulos y las presentaciones, montada sola en Chrome sin ventana: si se monta, si dice algo en rojo, errores de JavaScript, si dibuja algo además de los ejes, cada deslizador en sus extremos (si cambia el dibujo, si tarda) y los pasos de las que cuentan un algoritmo; con `--codigo`, además revisa el código de una pieza propia (solo lo permitido por `md/piezas/GUIA.md` §4, nombre libre) antes de abrirla; código 1 si alguna tiene un error |
| Paquete | Preparar el PDF y el EPUB del códice | `julia --project=Julia/Servidor herramientas/edicion/edicion.jl [--pdf] [--epub] [--capitulos=A,B]` | el códice entero en `descargas/<clave>.pdf` y `.epub`, como lo ve el lector: abre cada capítulo del índice en Chrome (`edicion/navegador.mjs`, con Node) y se queda con lo que imprimiría, con las fórmulas en SVG; sin opciones, los que pida `[web] edicion` de `libro.toml`. Publicar los rehace si están desfasados |
| Paquete | Preparar el códice en un USB | `julia --project=Julia/Servidor herramientas/usb/preparar_usb.jl <carpeta> [--paginas]` | para usar el códice en un ordenador ajeno (una sala) sin instalar nada: el paquete de prácticas (con los acompañantes), una copia de este Julia en `julia-portable/` y los paquetes en `depot/`, instalados y precompilados para cualquier procesador, con su `arrancar.bat` (rutas relativas, sin conexión) y `julia.bat`; `--paginas`: también las páginas (sin internet). Solo Windows; carpeta fuera de Nextcloud (unos gigas); necesita internet al prepararlo |
| LLM | Probar la conexión con el modelo | (usa `llm.toml`; no muestra la clave) | al cambiar la configuración |
| Herramientas | Construir la extensión de VS Code | `julia herramientas/vscode-markdeep/construir.jl` | al cambiarla |
| Bibliografía | Actualizar la bibliografía | `julia --project=Julia/Servidor herramientas/bibliografia/actualizar_bibliografia.jl` | tras editar `Bibliografia/referencias.json` o las citas de un capítulo (lo hace solo el guardado de la página Referencias) |
| Bibliografía | Verificar todas las referencias | `julia --project=Julia/Servidor herramientas/bibliografia/verificar.jl [ids…] [--completar]` | tras añadir referencias; `--completar` rellena desde Crossref lo que falte en las que tienen DOI |
| Git | Ver el estado | `git status --short --branch` | antes de un commit (el commit y el push, desde la terminal; ver `GIT_LEEME.md`) |

## Imágenes y sus créditos

`img/creditos.json` es el registro de las imágenes que usan las páginas (una entrada por imagen: páginas, contexto, tipo, origen, autor, fuente, licencia, acción, nota, la propuesta de una preclasificación automática y si el autor la ha revisado). Se revisa desde la página **Imágenes** del panel (miniaturas, filtros, «Guardar como revisada»).

- `julia --project=Julia/Servidor herramientas/imagenes/inventario.jl`: añade al registro las imágenes nuevas (sin tocar lo clasificado) y marca las que ya no se usan; las infografías «de un vistazo» entran como propias. No cuenta las imágenes escritas como código (ejemplos entre vallas o en `…`) ni las de las páginas que el códice no publica (`[web] excluir`).
- `julia --project=Julia/Servidor herramientas/imagenes/fusionar_propuestas.jl`: incorpora las propuestas de una preclasificación (`herramientas/imagenes/propuestas_*.json`).
- `herramientas/imagenes/editar.jl`: lo usa el panel para guardar (conserva el orden y el formato del fichero).
- `node herramientas/imagenes/portada/pintar.mjs herramientas/imagenes/portada/portada.html img/portada.jpg "siglas=…&l1=…&l2=…&l3=…&autor=…&anio=…" 300`:
  una PORTADA como un códice antiguo (pergamino, marco, capitular iluminada con las siglas, letras de la época), con
  Chrome, para la ficha del códice en el portal: se publica la reducida (JPEG de 300×400, unos 20 KB) y el original
  (sin el ancho: PNG de 900×1200, `img/portada_original.png`) se guarda sin publicar (`[web] excluir`). Las dos, como
  propias en `img/creditos.json`, con los parámetros en su nota (así se pueden rehacer).
- `julia --project=Julia/Servidor herramientas/imagenes/aplicar_cambios.jl`: tras sustituir imágenes, pasa el inventario y aplica los `herramientas/imagenes/cambios_*.json` (imágenes propias nuevas, atribuciones de las ajenas libres); los aplicados quedan en `imagenes/aplicados/`.
- `julia --project=Julia/Servidor herramientas/imagenes/generar_creditos.jl`: los créditos VISIBLES de las imágenes de terceros (las de acción «atribuir»): `img/creditos.js`, que lee `md/creditos.js` en cada página para poner «Imagen: autor · licencia» bajo la imagen (o en su leyenda), y la lista de `LICENCIA.md` (entre las marcas `<!-- creditos:... -->`). Lo llaman solos `editar.jl` (el panel) y `aplicar_cambios.jl`.
- Las figuras propias de cada tema se generan con su `Temas/<Tema>/img/figuras.jl` (`julia --project=. Temas/<Tema>/img/figuras.jl`): repetirlo si cambia una librería que usa.

## Referencias bibliográficas

`Bibliografia/referencias.json` es el registro de las referencias del códice, en **CSL-JSON** (el formato de Zotero, Pandoc y Quarto), con campos propios: `acceso` (abierto | pago), `url_abierta` (versión legal gratuita), `nota` (para el lector, en «Para saber más»; `notas_por_capitulo` = {carpeta del capítulo: nota} la cambia en un capítulo concreto) y, de la revisión, `revisado` y `nota_revision` (no se publican). En los capítulos se cita en estilo **autor-año**: `[@id]`, `[@id, cap. 7]`, `[@a; @b]` (entre paréntesis) y `{@id}`, `{@id, loc}` (en el texto); al final de cada capítulo, `## Referencias` + `<div class="referencias" data-lecturas="id1,id2"></div>` (las lecturas recomendadas). `md/markdeep-plus.js` marca las citas y `md/referencias.js` escribe el texto, los enlaces y las listas («Fuentes» = lo citado; «Para saber más» = las lecturas que no se citan).

- `julia --project=Julia/Servidor herramientas/bibliografia/actualizar_bibliografia.jl`: valida el registro, busca dónde se usa cada referencia y escribe `Bibliografia/referencias.js` (lo que leen las páginas; también las lecturas de cada página, para la lista de referencias de los cursos de los itinerarios) y, con `fuentes_mapa.jl`, `Mapa/fuentes.js` (las referencias citadas en la sección de cada concepto: «Fuentes» en su ficha del mapa; lo llama también `herramientas/mapa/secciones.jl`). Errores: ids mal formados o repetidos, citas a ids que no existen.
- `julia --project=Julia/Servidor herramientas/bibliografia/verificar.jl`: compara cada referencia con Crossref (DOI), arXiv u OpenLibrary (ISBN o título) y, si ninguno la encuentra, con Semantic Scholar (que cubre artículos sin DOI, actas y preprints, y SUGIERE el DOI que falta o un PDF abierto; sin clave usa la API pública, de límite compartido: con una clave gratuita en `CODICE_S2_CLAVE` el límite es propio); comprueba también sus enlaces → `Bibliografia/verificacion.json`. Con `--completar`, rellena desde Crossref lo que falte (basta con poner el DOI): así los autores y las páginas no se escriben de memoria.
- `herramientas/bibliografia/editar.jl`: lo usa el panel para guardar.
- `herramientas/bibliografia/bibtex.jl`: convierte BibTeX (Google Scholar, DBLP, ACM, arXiv, las editoriales) en CSL-JSON (acentos de LaTeX, partículas de apellido, arXiv, DOI como URL). En el panel: «Pegar BibTeX» en cada referencia (sustituye sus datos bibliográficos y conserva acceso, notas y revisión) y en «＋ Nueva referencia» (id propuesto: apellido + año). Útil sobre todo para las que la verificación no encuentra.
- La **revisión a mano** se hace en la página **Referencias** del panel: registro frente a lo encontrado, campo a campo; enlaces y su código HTTP; atajos de búsqueda (Scholar, doi.org, WorldCat, OpenLibrary); «✓ Revisada» con nota, «↻ Verificar», «Completar desde el DOI», «✎ Editar» y «＋ Nueva referencia». NINGUNA referencia debe publicarse sin revisar.

## Las carpetas

- `panel/`: el panel (`panel.jl`, sus páginas `*.html` con la barra `nav.js`, y `panel.bat`).
- `ayuda/`: el índice de la ayuda emergente de las librerías (`md/ayuda_julia.js`) y los docstrings que propone un modelo
  (`proponer_docstrings.jl`).
- `mapa/`: el mantenimiento del mapa de conceptos (Julia; Node y Chrome para leer las anclas, opcionales).
- `cursos/`: el registro de cursos y el manifiesto del códice, y el esqueleto de un curso nuevo.
- LAS HERRAMIENTAS DEL SISTEMA ESTÁN EN JULIA (PLAN_SISTEMA_JULIA.md, terminado el 26-11-2026): cada una, en el entorno
  del sistema (`julia --project=Julia/Servidor …`); el sistema ya NO necesita Python (las versiones antiguas, en
  `herramientas/_antiguos/python/`, con el banco de pruebas de la migración). Ya en Julia (F1): configuración
  (`aplicar.jl`, `editar.jl`, `llm.jl`), índice (`indice.jl`), copias (`comprobar/copiar.jl`) y cursos
  (`actualizar_cursos.jl`, `nuevo_curso.jl`, `editar_curso.jl`); el panel las carga en su proceso.
- `comun/`: la base común de las herramientas del sistema en Julia (`Comun.jl`: configuración, JSON igual que el de
  Python, texto con su fin de línea, comodines, HTML). PLAN_SISTEMA_JULIA.md. Y `secciones_capitulo.jl`: lo común a las herramientas
  en las que un modelo trabaja sección a sección sobre un capítulo (sus unidades, sus líneas en el fuente, el cuaderno y el registro).
- `comprobar/`: ejecutar todas las prácticas, las comprobaciones mecánicas del texto, los choques de nombres y las
  páginas dibujadas en el navegador (`paginas.jl` + `paginas.mjs`). `comprobar/equivalencia/`: el banco de pruebas de la migración a Julia
  (`equivalencia.jl <casos.json>`: la herramienta nueva hace lo mismo que la antigua en tres libros de prueba).
- `piezas/`: comprobar las piezas interactivas en Chrome (`comprobar_piezas.jl` + `comprobar.mjs`) y que un modelo
  proponga una (`proponer_pieza.jl`; sus propuestas, en `piezas/propuestas/`); PLAN.md §10.12.
- `ejercicios/`: que un modelo proponga ejercicios que se corrigen solos, comprobados al ejecutarlos (`proponer_ejercicios.jl`;
  sus propuestas, en `ejercicios/propuestas/`); PLAN.md §10.13.
- `practicas/`: montar la práctica de un capítulo con sus bloques, con las explicaciones de un modelo y comprobada al
  ejecutarla (`proponer_practica.jl`; sus propuestas, en `practicas/practicas_propuestas.json`); PLAN.md §10.13.
- `buscar/`: la página «Buscar» del panel (`buscar.jl`): conceptos, funciones y texto, sin modelo; y una pregunta libre al
  modelo del autor, con sus fuentes; PLAN.md §10.13.
- `revision/`: la revisión crítica de un capítulo por un modelo (`revision_critica.jl`; sus observaciones, en
  `revision/observaciones/`); PLAN.md §10.13.
- `imagenes/`: el registro de créditos de las imágenes.
- `bibliografia/`: el registro de referencias bibliográficas, su verificación y su validación.
- `vscode-markdeep/`: la extensión de VS Code para editar las páginas.
- `editor/`: el editor de capítulos de la página «Escribir» del panel (desde «Contenido», el ✎ de cada capítulo) (leer, guardar con cuidado, comprobar) y su asistente (`asistente_escribir.jl`).
- `configuracion/`: libro.toml (leerlo, editarlo y aplicar lo estático) y llm.toml (la página «Configuración»).
- `nuevo_libro/`: crear un códice nuevo con este sistema (`nuevo_libro.jl`, su `esqueleto/` y, con `--ejemplo`, el códice de
  ejemplo de `ejemplo/`), ponerle al día el sistema (`actualizar_sistema.jl`) y traer de él los arreglos del sistema
  (`devolver_al_sistema.jl`).
- `idiomas/`: los textos del sistema en otros idiomas (diseno/PLAN_IDIOMAS.md): `traducciones.jl` comprueba, por idioma,
  qué textos de `t('…')` del sistema (los scripts de `md/`, el servidor, el mapa, las herramientas que escriben páginas
  y los `{{t:…}}` del esqueleto) faltan en su catálogo (`md/idiomas/<código>.js`) y cuáles sobran (`--estricto`: sale
  con 1 si falta algo), y con `--fusionar <idioma> <fragmento.json>…` añade traducciones al catálogo (en el orden del
  código). En el panel, la pieza «Traducciones» (lo mismo, en la página «Estado») y su tarea. Mira tres CONJUNTOS,
  cada uno con su catálogo: lo que ve el lector (`md/idiomas/`), el panel y las herramientas (`herramientas/idiomas/`:
  `t()` de las páginas del panel, `ta()`/`tna()`/`ta_luego()` de Julia y los textos de `tareas.json` y `piezas.json`) y
  el Scriptorium (`biblioteca/idiomas/`, solo en el repositorio del sistema): `--fusionar [autor|scriptorium] <idioma>
  [--sin-huerfanas] <fragmento.json>…`. Y las instrucciones a los modelos de cada idioma
  (`herramientas/idiomas/modelos_<código>.toml`, que lee `Comun.instrucciones_modelo`). Las que faltan las PROPONE un
  modelo (`proponer_traducciones.jl [--conjunto=…] [--idioma=…] [--limite=N] [--modelo=…]`; en el panel, «Proponerlas
  (LLM)» en la pieza «Traducciones»): por tandas, con un glosario de las que ya hay, a prueba de cortes; esperan en
  `herramientas/idiomas/propuestas.json` (no es sistema) y se aceptan, retocadas si hace falta, en la bandeja de «Revisar».
- `importar/`: traer material hecho en LaTeX (`latex.jl`, y `tikz.mjs` para los dibujos TikZ).
- `tutorial/`: el tutorial para otros autores (`index.html`: hacer un códice con este sistema, con el códice de ejemplo) y
  los «Primeros pasos» de la página «Estado» del panel (`primeros_pasos.jl`: cada paso se marca solo, por lo que ya tiene
  el códice).
- `CONVENCIONES.md`: las convenciones generales de un códice hecho con este sistema (las importa el `CLAUDE.md` de cada
  códice nuevo; cuando cambie una convención general, se cambia aquí).

## Publicar, el repositorio y los cursos

La página «Publicar» del panel (`/publicar`) reúne la lista previa, GUARDAR en el repositorio (commit + push, con
`herramientas/repositorio/repositorio.jl`: enseña los ficheros, bloquea los que parecen llevar claves y se para si hay
commits del otro ordenador; «Traer lo del otro ordenador» es el `git al-dia` de GIT_LEEME.md) y PUBLICAR, en uno de
estos destinos:
- **GitHub Pages** (tarea «github_pages», `herramientas/publicacion/github_pages.jl`): 

  contenido a la rama `gh-pages` del repositorio del códice (con un repositorio de git temporal: el del códice no se toca;
  solo sube lo que ha cambiado). La web queda en `https://<usuario>.github.io/<repositorio>/`; la primera vez hay que
  activar GitHub Pages en el repositorio (lo dice, con el enlace). Si la web de `libro.toml` no es esa, la página ofrece
  ponerla.
- **Un servidor propio**: prepara `publicar/` (y su zip, que se descarga desde la página) para subirlo a mano.
- **Las bibliotecas** de códices (sin cuentas): la página «Publicar» dice si la ficha del códice (`libro.json`, en su web) se
  lee y si el códice ya está en cada una de sus bibliotecas (`[portal] bibliotecas` de `libro.toml`; sin ella, el portal
  del sistema, `[portal]` de `sistema.toml`); si no, deja rellena la solicitud para entrar en el repositorio de cada una
  (`publicacion/portal.jl`). Cada biblioteca se genera con el motor del repositorio del sistema (`portal/motor/`).

La zona «Cursos» (`/cursos`) edita los datos y el itinerario de cada curso (`herramientas/cursos/editar_curso.jl`)
y crea cursos nuevos; al guardar, actualiza el registro y el manifiesto.

## Escribir los capítulos (sin VS Code)

La página «Escribir» del panel (`/escribir`; desde «Contenido», el ✎ de cada capítulo) edita el texto de un capítulo con la
VISTA PREVIA al lado (la página tal como la verá el lector, dibujada por markdeep en un iframe con el borrador: ruta
`/vista/…` del panel; los bloques ejecutables usan el servidor del códice si está en marcha y, si no, sus resultados
guardados). La primera línea técnica del capítulo no se enseña: al guardar se le vuelve a poner. Botones para insertar
secciones, bloques `!!!` (numerados o no), código ejecutable, notas al margen, citas (de `Bibliografia/referencias.json`)
y referencias a las etiquetas del capítulo. Al escribir y al guardar, los AVISOS: escollos de markdeep (valla con un
espacio al final, `<h1>`…`<h6>`, valla sin cerrar), citas que no están en las referencias y etiquetas que no existen.
Guardar no pisa un capítulo que otro programa haya cambiado entre medias. «Guardar versión» es un commit LOCAL de todo el
códice (sin subir nada; con las comprobaciones de secretos de «Publicar») y «Historial», las versiones del capítulo, para
ver una y recuperarla. Por dentro: `herramientas/editor/editor.jl` (y, para las versiones, `repositorio.jl`).
Las dos barras son de ICONOS (como en los editores habituales; trazos propios, como los del panel en `nav.js`): el
nombre de cada botón (el que se usa en esta ayuda: «Imagen», «LaTeX…», «Avanzada»…) sale al pasar el ratón. En
`escribir.html`, cada botón lleva su nombre y `data-ico`; `ponerIconos()` lo cambia por el icono al cargar.

Dos modos: «Texto y vista» (el texto completo y la página al lado: para escribir y crear páginas) y «Sobre la página»
(solo la página; doble clic en un párrafo, título, lista o bloque abre su fuente en una caja encima: para retocar; el
«＋» que sale al pasar el ratón por un bloque, en su esquina de abajo a la izquierda, añade un párrafo nuevo tras él). El
segundo pide la vista con `?marcas=1`: cada bloque lleva una marca invisible con su línea (`Editor.marcar`), solo donde
no cambia lo que se ve (comprobado con todos los capítulos de dos códices).

«Imagen»: sube una imagen a `Temas/<capítulo>/img/` y la apunta en `img/creditos.json` con lo que dice el autor (suya, o
ajena con autor, fuente y licencia, obligatorios), revisada; o inserta una que el capítulo ya tiene
(`herramientas/imagenes/subir.jl`).

«Asistente»: sobre el trozo seleccionado (o el párrafo del cursor), el modelo del autor (`[modelos] generar` de
`libro.toml`, o el del `llm.toml`) lo aclara, propone un ejemplo, revisa la redacción o la notación, o hace otra
petición. Recibe el trozo con su sección (para la notación, además, los títulos y los párrafos con fórmulas o bloques del resto
del capítulo) y los conceptos que el códice explica
más adelante (del mapa). La respuesta es una sugerencia retocable que se comprueba sin modelo: los avisos de
`Editor.comprobar` que añadiría, las citas, referencias y etiquetas que se perderían del trozo (y, al revisar la
redacción, sus fórmulas), un `$` sin pareja, `<` o `>` pegados en una fórmula, un bloque `!!!` sin sangrar y el código
de sus bloques (`codigo_valido`). Solo entra en el texto con «Ponerla en el texto» (Ctrl+Z la quita). La petición va en
segundo plano, en el proceso del panel (`/api/asistente`); sin modelo por la API, la página da la petición para
copiarla a un chat y comprueba igual la respuesta pegada. Por dentro: `herramientas/editor/asistente_escribir.jl`.

    julia --project=Julia/Servidor herramientas/editor/editor.jl comprobar <carpeta>    los avisos de un capítulo

## Buscar en el códice

La página «Buscar» del panel (en la barra, la lupa) encuentra, SIN MODELO: los conceptos del mapa por su nombre, sus
alias o su descripción (dónde se explican, qué necesitan, qué conceptos los piden y dónde aparecen); las funciones y los
tipos de las librerías, del índice de la ayuda (su firma, su docstring y quién los usa: las secciones de los capítulos,
las prácticas y las demás librerías); y las secciones de los capítulos que tienen todas las palabras (sin distinguir
mayúsculas ni acentos; «entre comillas», una frase exacta), con un fragmento y los enlaces a la sección y a «Escribir».
Para una PREGUNTA LIBRE («¿dónde explico…?», «¿lo uso antes de explicarlo?»), el modelo del autor recibe las secciones
que más tienen que ver con ella, numeradas y con el número de su capítulo, y responde citándolas con [n]: la página
enlaza cada cita con su sección y avisa de las que no están entre las fuentes. Va en segundo plano (`/api/buscar`); sin
modelo por la API, la petición se copia para un chat y la respuesta pegada se enlaza igual. Lee `Mapa/secciones.json`
(«Actualizar el mapa» lo pone al día), `Mapa/conceptos.json` y `md/ayuda_julia.js`. Por dentro: `herramientas/buscar/buscar.jl`.

## Material hecho en LaTeX

El camino entero, de un libro en LaTeX a un códice publicado (crear el códice, importar, comprobar, registros, mapa,
portada y publicación), con las órdenes y lo aprendido con los primeros, está en
[`importar/DE_LATEX_A_CODICE.md`](importar/DE_LATEX_A_CODICE.md). Aquí, el importador.

**Como proceso guiado.** Scriptorium → «＋ Crear un códice nuevo» → «A partir de un libro en LaTeX» crea el códice sin
ejemplos, COPIA las fuentes a `LaTeX/` (el original no se toca), las excluye de la web y las guarda en git. Después, en
el panel, «Herramientas» → «Migración desde LaTeX» (`/migracion`; en «Estado», mientras dura, una tarjeta en lugar de
los primeros pasos) recorre los pasos de la guía. Cada paso se marca solo por lo que ya tiene el códice; los que son una
decisión del autor se confirman. Lleva sus propias acciones:
- el análisis de las fuentes: documento principal, clase, codificación, recuento, macros propias y ficheros que engañan;
- las opciones del importador (documento, cómo dividir, prefijo, las macros de recuadro en `[importar] bloques`);
- «Probar» (la conversión sin escribir nada, con su informe) e «Importar» (una sola vez);
- «Regenerar», que reescribe los capítulos importados con el importador de ahora, aunque se hayan renombrado, y deja los
  textos de antes en `_antiguos/`;
- «Cerrar la regeneración», que es el primer arreglo a mano;
- botones para las tareas que ya existían.

La comprobación de TODAS las páginas se apunta sola al terminar. Por dentro, `importar/migracion.jl` y su registro en el
códice, `herramientas/libro/migracion_latex.json`, que no se publica. Un códice que ya tenía `LaTeX/` puede empezar la
migración desde la página.

Para quien ya tiene apuntes o un libro en LaTeX: `herramientas/importar/latex.jl` lo convierte al markdeep de los códices.
No pretende dejarlo perfecto, sino pasar lo gordo para repasarlo después en el editor; lo que no sabe convertir lo deja tal
cual y lo dice en un informe. Convierte las secciones (ver «Dividir», abajo), los enunciados (theorem, lemma,
proposition, corollary, definition, example, exercise, remark, principle…, y los de `\newtheorem`, por su título; uno de
tipo desconocido, como un tipo propio con el nombre de su título) en bloques numerados con su etiqueta
(`!!!teorema:#etiqueta`, `!!!lema`, `!!!proposicion`, `!!!corolario`, `!!!principio`, `!!!observacion`, `!!!def`…), `proof` en
`!!!demo`, `algorithm` en `!!!alg` (el pseudocódigo de algorithm2e, como texto sangrado en español: «**para cada** …
**hacer**»), las fórmulas (las ecuaciones con `\label` se numeran con `\tag` y `\eqref` las cita por su número), las listas,
las figuras (con sus subfiguras: las imágenes una al lado de otra y sus leyendas, «(a) …; (b) …», en la de la figura) y
las tablas (booktabs, `\multicolumn`, `\makecell`, `\parbox`; con su cabecera y la alineación de sus columnas) con su
leyenda, las notas al pie (al margen), las citas (`\cite`, `\citep`, `\citet`, con ids del
registro en minúsculas), `\ref` (a bloques, figuras y tablas: `[[##etiqueta]]`; a secciones: un enlace con su título y
el ancla que markdeep le da; dentro de una fórmula, donde no cabe un enlace, el número), las observaciones (`remark`,
`rem`…: `!!!note`, numeradas, «Nota N», solo si llevan `\label`, para que se puedan citar),
las macros de `\newcommand`, los acentos y las comillas. La bibliografía (`.bib` o `thebibliography`) va al registro de
referencias, y las imágenes a sus créditos, sin revisar. Los dibujos `tikzpicture` se hacen SVG con `tikz.mjs` (TikZJax
en Chrome, sin instalar LaTeX; varios a la vez, con un límite de tiempo por dibujo; necesita Node 22+, Chrome e
internet): su fuente queda al lado (`img/tikz-N.tex`) y los que no salen (los de miles de coordenadas, o con pgfplots)
muestran un recuadro «Dibujo TikZ sin convertir». Al guardar cada SVG, `letras_tex.mjs` pone cada signo de TeX en su
casilla de la letra incrustada (TikZJax los escribe en Unicode, y el navegador dibujaba otros: «0▷5» por «0.5», «`» por
`\big(`…); los SVG hechos antes se reparan con `node herramientas/importar/letras_tex.mjs Temas/*/img/tikz-*.svg`.

También (02-12-2026, al importar un libro hecho con tufte-book en latin9):
- los `.tex` que no están en UTF-8 se leen como latin1 (o latin9, si su `inputenc` lo dice), y el informe lo avisa;
- las notas de tufte-book (`\marginnote`, `\sidenote`, con todos sus `[opcionales]`, como `\footnote[][-.5cm]{…}`) y
  `\marginpar`, al margen; una nota que lleva un recuadro deja el recuadro en el texto; `marginfigure` es una figura
  (su `\linewidth`, el del margen, en px) y `fullwidth`, su texto;
- las imágenes sueltas (`\includegraphics` fuera de una figura, también en `\centerline{…}` o `\center{…}`), sin
  extensión en el `.tex` (se busca la suya); `width=4cm` (cm, mm, in, pt) → px; cada capítulo copia SOLO sus imágenes,
  y si en uno dos de carpetas distintas se llaman igual, la segunda lleva delante el nombre de su carpeta;
- las **macros o entornos de recuadro** propios de un libro, como bloques: `--bloque act=actividad` (o, para el panel,
  `[importar] bloques = { act = "actividad" }` en `libro.toml`): `\act{…}` → `!!!actividad:#` («Actividad 3», con su
  contador; un tipo nuevo necesita su estilo en `md/libro/`); `"note: Actividad"`, sin número;
- `\index`: fuera del texto, y sus términos por capítulo, con sus niveles («control › slider») y las veces que
  aparecen, a `Mapa/terminos_importados.json`, por la página de cada capítulo (`Temas/<carpeta>/index.html`: así
  «Renombrar la carpeta» la cambia también allí); es la semilla del mapa de conceptos y no se publica;
- `\chapter*` (un prólogo) y lo de antes del primer `\chapter`: capítulos sin número en el índice;
- un listado o una fórmula de varias líneas dentro de una lista o de un bloque conserva la sangría en todas sus líneas;
- un bloque `!!!` dentro de un elemento de lista (una actividad en un `\item`) sale detrás del elemento y la lista
  sigue con su número (markdeep no admite bloques en una lista: se veía «!!!actividad:#» como texto);
- un `\marginnote` (o `\marginpar`) que es un párrafo entero, `!!!side:`: al margen, sin número ni llamada, como en
  tufte; dentro de una frase, una nota en línea más;
- la negrita o la cursiva pegadas a una letra (`\textbf{R}ed`), `<b>`/`<i>`: markdeep no reconoce `**R**ed`;
- (06-12-2026) un `\vspace{…}` DENTRO de una fórmula (tras una tabla `array`) se quita: MathJax no lo conoce y lo
  escribía en rojo (lo encontró `comprobar/paginas.jl`).

**Dividir** el documento en capítulos del códice (`--dividir`; en el panel, la opción «Dividir»):
- `capitulos` (lo normal): un capítulo por cada `\chapter`, con la misma jerarquía (`\section` → `##`,
  `\subsection` → `###`…); lo de antes del primer `\chapter`, otro con el título del documento.
- `secciones`: un capítulo por cada `\section`, y la jerarquía sube un nivel (`\subsection` → `##`…). Si hay `\chapter`,
  cada uno es una PARTE nueva del índice (tras la elegida) con sus secciones, y lo que tiene antes de su primera sección,
  un capítulo con su título. Para unos apuntes `article` largos, un capítulo por sección.
- `no`: todo en un capítulo (los `\chapter`, `##`, y las `\section` un nivel por debajo).
Al dividir, un `\ref` a otro capítulo es un enlace a su página, con el número que el bloque tendrá allí
(`../Capitulo/index.html#mdp-etiqueta`); a una sección que es un capítulo entero, un enlace a su página con su título.
La carpeta de cada capítulo sale de su título, con un **prefijo** opcional (`--prefijo T1_`; en el panel, «Carpetas»:
`T1_Introduccion`); si ya existe, o se repite en el mismo documento (dos «Introducción»), se numera (`Introduccion_2`) y el
informe lo dice. Todas se eligen antes de crear ninguna, y luego se pueden cambiar en «Contenido» («⋯ → Renombrar la
carpeta…», que cambia sus rutas en todo el códice).

Desde el panel: «LaTeX…» en la barra de «Escribir» (pegar un trozo: se convierte y se inserta al cursor) y «＋ Importar
de LaTeX…» en «Contenido» (un `.tex`, o un `.zip` con el proyecto entero: capítulos nuevos en la parte elegida; los
dibujos, en segundo plano).

    julia --project=Julia/Servidor herramientas/importar/latex.jl documento.tex [--dividir secciones]                     lo convierte (a la pantalla)
    julia --project=Julia/Servidor herramientas/importar/latex.jl documento.tex [--dividir secciones] [--prefijo T1_] [--bloque act=actividad]… --importar <códice>  capítulos nuevos en un códice
    julia --project=Julia/Servidor herramientas/importar/latex.jl --tikz <códice> <capítulo>        reintenta los dibujos sin convertir

## El índice del códice

El orden de las partes y de los capítulos está en `Temas/indice.json`; `julia --project=Julia/Servidor herramientas/indice/indice.jl` escribe con
él la sección «Contenido» de la portada (las tarjetas, con los números de los capítulos). Lo normal es cambiarlo en la
página «Contenido» del panel (arrastrando), que lo guarda, reescribe la portada y pone al día el mapa y los cursos. Un
capítulo nuevo (una carpeta de `Temas/` con su `index.html`) aparece allí como «fuera del índice». Desde la misma página,
«＋ Capítulo nuevo» lo crea (carpeta propuesta desde el título, esqueleto con la cabecera de los demás capítulos) y lo pone
en una parte; el menú «⋯» de cada capítulo RENOMBRA su carpeta (antes enseña el plan: las rutas que cambian en los
ficheros del contenido —nunca en los del sistema— y las carpetas del capítulo y de sus prácticas; el identificador del
capítulo en el mapa no cambia) o lo RETIRA (fuera del índice; sus carpetas, a `_antiguos/`; dice quién lo enlazaba y si
tenía conceptos en el mapa). `herramientas/indice/capitulos.jl`. La primera y la
última parte pueden ser franjas a todo el ancho (introducción; epílogo y apéndices), y un capítulo con `"letra"` (A, B…)
es un apéndice: lleva su letra en vez de un número y no cuenta en la numeración.

## Sistema y contenido; un códice nuevo

`sistema.toml` (raíz) dice qué ficheros son SISTEMA (lo que mantiene y publica cualquier códice: `md/`, el servidor,
el motor del mapa, el panel y estas herramientas) y cuáles, dentro de esas carpetas, son de ESTE códice. Lo propio de
este códice en el panel está en `panel/piezas_libro.json` y `panel/tareas_libro.json`. Las carpetas del código se leen
de libro.toml (`[codigo]`): ninguna herramienta debe escribir `Julia/IALib` a mano (usar `carpeta_codigo`).

    julia --project=Julia/Servidor herramientas/nuevo_libro/nuevo_libro.jl <carpeta vacía> --titulo "…" --autor "…" [--web URL] [--idioma en] [--lenguaje javascript] [--git]

copia el sistema, pone el esqueleto (portada, un capítulo con un bloque ejecutable, una librería y una práctica de
ejemplo, registros vacíos) y aplica la configuración. Con `--idioma` (por omisión, `es`), el códice nace en ese idioma:
su `libro.toml`, el `lang` de sus páginas y los textos del esqueleto marcados `{{t:…}}`, traducidos con los catálogos
de `md/idiomas/` (un texto nuevo del esqueleto que el lector vea, también con `{{t:…}}`). Un fichero del esqueleto o
del ejemplo puede tener al lado su VARIANTE en un idioma (`LEEME.en.md`, `index.en.html`), que se copia con el nombre del
original; y los NOMBRES de la plantilla (las carpetas de los capítulos de ejemplo, los ids que salen de ellas, las
librerías y funciones de ejemplo) se cambian según `nuevo_libro/nombres.toml` (`Primer_Capitulo` → `First_Chapter`…).
Las dos cosas, en `nuevo_libro/plantilla.jl`, que usa también la tarjeta «Primeros pasos» para reconocer los capítulos
de ejemplo. Con `--lenguaje javascript`, un códice cuyo código es SOLO JavaScript: carpetas `Javascript/…` y, en el sitio
de lo que el esqueleto tiene de Julia, lo de `esqueleto_javascript/` (el capítulo, la librería, la práctica y un «Empieza
aquí» que no manda instalar nada). Un códice así (`solo_navegador`, en `Julia/Servidor/src/configuracion.jl`: ese
lenguaje, ningún otro y sin servidores acompañantes) no tiene paquete de prácticas: ni se hace ni se publica. Para MIGRAR un códice anterior (la carpeta ya tiene sus capítulos
en `Temas/`): `--carpeta-existente` (no sobrescribe nada de lo que haya), `--sin-ejemplos` (sin capítulo, librería ni
práctica de ejemplo; el índice, con los capítulos que encuentre) e `--ignorar "Carpeta1,Carpeta2"` (a `.gitignore`).
Primer caso: «Lógica Computacional» (25-11-2026). Para ACTUALIZAR el sistema de un códice ya creado (desde el
repositorio del sistema):

    julia --project=Julia/Servidor herramientas/nuevo_libro/actualizar_sistema.jl <carpeta del otro códice>            (la lista)
    julia --project=Julia/Servidor herramientas/nuevo_libro/actualizar_sistema.jl <carpeta del otro códice> --aplicar  (hacerlo; exige git limpio)

No toca el contenido ni lo que el autor de ese códice haya cambiado del sistema: si los dos han cambiado un fichero, deja
la versión nueva al lado (`*.sistema-nuevo`). Después, en esa carpeta: `julia --project=. -e "using Pkg;
Pkg.instantiate()"` y el panel. El servidor del códice y las herramientas con modelo de lenguaje usan la copia de
LLM.jl de `Julia/Servidor/llm/` (en este códice, igual que la de las librerías: la tarea «Copiar LLM.jl…»).

Al revés: si se ha arreglado algo del sistema trabajando en un códice, se DEVUELVE al repositorio del sistema (desde él):

    julia --project=Julia/Servidor herramientas/nuevo_libro/devolver_al_sistema.jl <carpeta del códice>            (la lista)
    julia --project=Julia/Servidor herramientas/nuevo_libro/devolver_al_sistema.jl <carpeta del códice> --aplicar  (hacerlo)

Trae los ficheros del sistema que el códice cambió y el sistema no (los que cambiaron los dos se dejan al lado, como
`*.del-libro`, para juntarlos a mano) y apunta en el registro del códice que los tiene al día. Después, commit en el
repositorio del sistema y `actualizar_sistema.jl` a los demás libros.
