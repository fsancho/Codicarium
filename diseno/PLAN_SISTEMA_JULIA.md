# Plan: el sistema, todo en Julia

Documento de trabajo (no se publica). Abierto el 25-11-2026. Al cerrar una casilla, marcarla (`[x]`) con la fecha y lo
que se decidió.

## 0. Por qué

El núcleo del libro es markdeep + Julia + JavaScript, y Julia tiene que estar instalado en todos los ordenadores que lo
usan (autor, otros autores, alumnos). Sin embargo, la mitad de las herramientas del sistema se escribieron en Python: no
fue una decisión de diseño, sino costumbre al escribir cada herramienta de tratar ficheros (texto, JSON, TOML). Eso
obliga a cualquier autor a instalar Python (en Windows no viene de serie), mezcla dos lenguajes en el sistema y lo
aleja del lenguaje que enseña el libro.

El único argumento a favor de Python, que arranca al instante y un proceso de Julia tarda unos segundos, desaparece si
las herramientas se ejecutan DENTRO del proceso del panel, que ya es Julia y está siempre en marcha: serán más rápidas
que hoy.

DECISIÓN (25-11-2026, el autor): migrar a Julia todo lo que hoy es Python, por fases, con el mismo resultado.

## 1. Situación de partida

En `herramientas/` (sin el esqueleto, el libro de ejemplo ni las evaluaciones): 31 ficheros de Python (~4500 líneas),
23 de Julia (~3900) y 3 de Node (~200). Ya están en Julia: el panel (`panel.jl`, `reglas.jl`, `tareas.jl`,
`bandeja.jl`, `huellas.jl`), el servidor y el ejecutor, la ayuda, todo lo que usa el LLM, la búsqueda de choques y la
ejecución de las prácticas. De las 33 tareas del panel, 15 lanzan Python, y el panel llama además a Python desde
`panel.jl` y `bandeja.jl` (`PYTHON`, `python_biblio`, `python_preguntas`, `python_configuracion`, `python_indice`,
`python_repositorio`, `python_conceptos`, los editores de imágenes e itinerarios).

| Grupo | Ficheros (líneas) | Quién los usa |
|---|---|---|
| Configuración | `configuracion/libro.py` (46), `aplicar.py` (105), `editar.py` (141), `llm.py` (156) | panel (página «Configuración»), tarea, nuevo_libro, actualizar_sistema |
| Índice | `indice/indice.py` (213) | panel (página «Índice»), tarea, nuevo_libro |
| Copias | `comprobar/copiar.py` (53) | tareas `copias` |
| Cursos | `cursos/actualizar_cursos.py` (115), `nuevo_curso.py` (97), `editar_curso.py` (142) | panel (página «Cursos»), tareas |
| Libros | `nuevo_libro/nuevo_libro.py` (211), `actualizar_sistema.py` (165) | el autor (línea de órdenes), tutorial |
| Publicar | `publicacion/publicar.py` (136), `repositorio/repositorio.py` (244) | panel (página «Publicar»), tarea |
| Imágenes | `imagenes/inventario.py` (100), `editar.py` (34), `generar_creditos.py` (109), `aplicar_cambios.py` (46), `fusionar_propuestas.py` (31) | panel (página «Imágenes»), tareas |
| Mapa | `mapa/actualizar_mapa.py` (254), `secciones.py` (117), `editar_itinerarios.py` (173), `conceptos_propuestos.py` (251) | panel, bandeja, tareas, proponer_conceptos.jl |
| Asistente | `asistente/indice.py` (236), `preguntas.py` (187) | panel, bandeja, tareas, usos.jl |
| Bibliografía | `bibliografia/comun.py` (113), `bibtex.py` (173), `editar.py` (113), `actualizar_bibliografia.py` (116), `fuentes_mapa.py` (91), `verificar.py` (391) | panel (página «Referencias»), tareas |
| Texto | `comprobar/revision_texto.py` (154) | tarea |

Bibliotecas de Python que usan: json, re, os/shutil, tomllib, datetime, hashlib, fnmatch, subprocess, zipfile, html
(unescape), unicodedata, difflib (SequenceMatcher), urllib + xml (verificar.py), argparse.

## 2. Cómo será

- **Entorno**: el del SISTEMA, `Julia/Servidor` (HTTP, JSON y la biblioteca estándar), NO el del libro. Así una
  herramienta no depende de los paquetes de un libro concreto (el libro de lógica tendrá otro `Project.toml`).
- **Un fichero por herramienta, con dos usos**: funciones que el panel carga una vez (`include`) y llama en su propio
  proceso (editores, páginas del panel: sin arrancar nada), y una orden para la línea de órdenes con la MISMA interfaz
  que hoy (`julia --project=Julia/Servidor herramientas/indice/indice.jl …`), para las tareas, el autor y Claude. Las
  tareas largas siguen siendo procesos aparte (salida en directo, se pueden parar).
- **Código común** en `herramientas/comun/` (y lo que ya está en `Julia/Servidor/src/configuracion.jl`): leer y escribir
  JSON con el formato de hoy, escribir texto conservando el fin de línea (CRLF/LF), comodines tipo `fnmatch`, rutas
  desde la raíz con «/», el `.js` que acompaña a cada registro (`window.X = …`).
- **Mismos ficheros, mismo formato**: los registros (`*.json`), sus copias `.js` y las páginas generadas deben salir
  IGUALES byte a byte que con Python, para que la migración no deje ningún cambio en git.

## 3. Decisiones (casillas)

- [x] **D1. JSON.** HECHO (25-11-2026): `Comun.json_texto` (formatos `sangria = 1`, por defecto, `compacto`,
      `solo_ascii`) y `leer_json` (JSON.jl 1.x conserva el orden y los tipos); `JSON = "1"` fijado. Los 300 registros y
      copias `.js` que escriben hoy las herramientas de Python se reescriben IGUALES byte a byte (LF y CRLF). Python escribe con `json.dumps(…, ensure_ascii=False, indent=1)` y conserva el orden de las claves.
      Propuesta: leer con JSON.jl 1.x (comprobar que conserva el orden: `JSON.Object`) y un ESCRITOR propio pequeño
      que reproduzca exactamente ese formato (sangría, separadores, escapes, números). Fijar `JSON = "1"` en el
      `[compat]` de `Julia/Servidor` (hoy admite 0.21, que no conserva el orden).
- [x] **D2. TOML.** Aceptada (se aplica en F1 con `libro.toml` y `llm.toml`). Leer con la biblioteca estándar (`TOML`); las ediciones de `libro.toml` y `llm.toml`, por texto
      (como hoy), para conservar comentarios y orden. La clave de `llm.toml` nunca sale del fichero (mismo contrato que
      `llm.py`).
- [x] **D3. Zip** Aceptada (F2). (`publicar.py --zip`): como `empaquetar.jl`, con el `tar -a` de Windows y `zip` en el resto.
- [x] **D4. Red** Aceptada (F4). (`verificar.py`: Crossref, arXiv, OpenLibrary, Semantic Scholar): `Downloads` (estándar, como LLM.jl);
      el XML de arXiv, con expresiones regulares (solo se leen unos campos).
- [x] **D5. Parecido de títulos** Aceptada (F3). (`comun.py`, `difflib.SequenceMatcher.ratio`): reimplementar el MISMO algoritmo
      (Ratcliff-Obershelp con la heurística «junk» de difflib) y comprobarlo con todos los pares de `verificacion.json`;
      si no da exactamente lo mismo, se dice y se decide.
- [x] **D6. `html.unescape`** HECHO (25-11-2026): `Comun.desescapar_html`, con las 252 entidades de HTML 4
      (`comun/entidades_html.jl`, generado una vez desde Python) y las numéricas; en los libros solo aparecen `&shy;` y
      `&lt;`. Las de HTML 5 que no están en HTML 4, y las escritas sin «;», se dejan como están. (`actualizar_cursos.py`, `actualizar_mapa.py`): función propia con las entidades que de
      verdad aparecen (comprobar cuáles) o la de HTTP.jl si la tiene.
- [x] **D7. Expresiones regulares.** COMPROBADO (25-11-2026): en Julia `\w` y `\b` son Unicode, como en Python
      (PCRE2 con UCP). Lo demás se cubre al comparar cada herramienta. Python (`re`, Unicode) y Julia (PCRE2): comprobar `\w`, `\b`, mayúsculas y
      minúsculas con tildes, y los grupos con nombre; cada traducción se cubre con la comparación de resultados.
- [x] **D8. Lo que se queda en Node** Aceptada.: `mapa/anclas.mjs` (lee los ids que markdeep genera al dibujar, con Chrome),
      `mapa/plan_curso.mjs` (usa `Mapa/plan_curso.js`, compartido con el navegador) y `asistente/evaluar.mjs` (prueba
      el asistente como lo usa la página). Son opcionales y solo de la copia del autor; se documentan así.
- [x] **D9. Retirar Python** Aceptada (F5).: cuando todo esté migrado y comprobado, los `.py` se archivan (no se borran sin
      confirmarlo), el panel pierde `PYTHON` y el tipo de tarea `"python"` (y `tareas.jl` lo rechaza), y se quita
      Python de la documentación (README, CONVENCIONES, tutorial, LEEME del esqueleto, CLAUDE.md) y de `sistema.toml`.

## 4. Criterio de equivalencia (antes de retirar cada `.py`)

Banco de pruebas en el scratchpad, con TRES libros: un clon de este, un clon del de lógica (librerías en subcarpetas,
capítulos en otro orden) y el libro de ejemplo (`nuevo_libro.py --ejemplo`).

1. **Generadores** (índice, cursos, créditos, secciones, mapa, índice del asistente, bibliografía): se ejecutan la
   versión en Python y la de Julia sobre copias idénticas y se comparan todos los ficheros escritos (`git diff
   --no-index`): tienen que ser IGUALES.
2. **Editores** (configuración, cursos, itinerarios, imágenes, conceptos propuestos, preguntas, referencias): una
   secuencia de órdenes en un JSON (aceptar, quitar, deshacer, editar, errores de validación…) aplicada con las dos
   versiones a clones limpios; mismos ficheros y mismas respuestas JSON al panel.
3. **Libros y publicación** (`nuevo_libro`, `actualizar_sistema`, `publicar`, `repositorio`): en libros de prueba, como
   se probaron el 25-11-2026 (incluido el repositorio con dos clones y un remoto local: secretos, ficheros grandes,
   cambios del otro ordenador). Mismo árbol de ficheros resultante.
4. **El panel**, de prueba en 8201/8202 (nunca 8200 ni 8100): mismo estado de todas las piezas con los dos.

El banco se guarda mientras dure la migración (`herramientas/comprobar/equivalencia/`) y se archiva al terminar.

## 5. Fases

Cada fase termina con commit, push y `actualizar_sistema.py --aplicar` en el libro de lógica (con su git limpio). Hasta
la fase 5 conviven las dos versiones: el panel usa la de Julia de lo ya migrado.

- [x] **F0. Base común** HECHA (25-11-2026): módulo `herramientas/comun/Comun.jl` (configuración, JSON, texto con su
      fin de línea, comodines como `fnmatchcase`, rutas, HTML; cada herramienta migrada será un MÓDULO que lo usa);
      `herramientas/comprobar/equivalencia/`: `prueba_comun.jl` (+ `referencia_comun.py`: 6024 números, 5 formatos,
      44 comodines × 1131 ficheros, entidades, y los registros reales: todo igual) y el banco `equivalencia.jl`
      (casos en JSON; libros de prueba iaic, logica y ejemplo, preparados una vez, en limpio con git; probado con
      `casos_banco.json`). Valores por defecto de `libro.toml`: añadido `[web] scripts` en configuracion.jl, que en F1
      queda como única fuente. Plan original de F0:: `herramientas/comun/` (JSON con el formato de hoy, texto con su fin de línea, comodines),
      D1-D2, D6-D7, y el banco de pruebas (§4). Unificar los valores por defecto de `libro.toml`, que hoy están dos
      veces (`CONFIGURACION_POR_DEFECTO` en configuracion.jl y `POR_DEFECTO` en libro.py).
- [x] **F1. Lo que usa cualquier autor** HECHA (25-11-2026): `configuracion/aplicar.jl`, `editar.jl`, `llm.jl`,
      `indice/indice.jl`, `comprobar/copiar.jl`, `cursos/actualizar_cursos.jl`, `nuevo_curso.jl`, `editar_curso.jl` (cada
      una, un módulo; `libro.py` lo sustituye Comun). Banco: `casos_f1.json`, 48 casos × 3 libros = 138 comprobaciones,
      TODAS iguales (errores de validación, CRLF/LF, ficheros creados, cambiados y borrados; llm con una carpeta personal
      falsa). El panel las carga en su proceso (páginas Configuración, Índice y Cursos; reglas de configuración e índice)
      y las tareas usan el tipo nuevo `julia_sistema` (entorno Julia/Servidor). Diferencias a propósito: un llm.toml mal
      escrito da un error SIN el texto del fichero (el de TOML de Julia enseña la línea, que podría ser la de la clave);
      los mensajes de un JSON inválido son los del analizador de cada lenguaje. Siguen llamando a los .py:
      nuevo_libro.py y actualizar_sistema.py (F2). Los comentarios «GENERADO por …py» de los .js, iguales hasta F5.
      Plan original de F1:: configuración (`libro`, `aplicar`, `editar`, `llm`), índice, copias y cursos.
      El panel los llama en su proceso.
- [x] **F2. Libros y publicación** HECHA (25-11-2026): `nuevo_libro/nuevo_libro.jl`, `actualizar_sistema.jl` (con lo
      común en `sistema_libro.jl`; llaman a las herramientas de Julia del OTRO libro con el entorno con el que corren),
      `publicacion/publicar.jl` (zip con el tar de Windows o zip, D3) y `repositorio/repositorio.jl`. Banco:
      `casos_f2.json`, 38 casos, 78 comprobaciones, todas iguales (libros nuevos con y sin git, carpeta existente,
      actualizaciones con conflictos, sin registro, publicaciones con zip —comparado por su contenido— y errores);
      `prueba_repositorio.jl`: el mismo escenario (remoto local y dos clones: secretos, huella, guardar, el otro
      ordenador, traer, subir, historias distintas, sin remoto) con las dos versiones, 18 pasos iguales y el mismo
      remoto. Comun: `copiar_con_fecha` (como shutil.copy2: las reglas del panel miran fechas), `recorrer` (como
      os.walk en Windows) y la raíz sin separador final. El banco: sin «origin» en las copias (nunca puede subir al
      repositorio de verdad), identidad de git de prueba, `limpiar`/`tambien`/`normalizar`. En el panel: página
      «Publicar» (repositorio en su proceso) y tarea «publicar» (julia_sistema). Plan original de F2:: `nuevo_libro`, `actualizar_sistema` (que pasarán a instalar y actualizar el
      sistema en Julia: el libro de lógica se actualiza con la versión nueva), `publicar` (D3), `repositorio`.
- [x] **F3. Registros que se editan desde el panel** HECHA (26-11-2026): imágenes (`inventario.jl`, `editar.jl`,
      `generar_creditos.jl`, `aplicar_cambios.jl`, `fusionar_propuestas.jl`), `mapa/editar_itinerarios.jl`,
      `mapa/conceptos_propuestos.jl`, `asistente/preguntas.jl` y bibliografía (`comun.jl`, `bibtex.jl`, `editar.jl`; este
      sigue llamando a actualizar_bibliografia.py hasta F4). D5 HECHA: `ratio_secuencias` reimplementa difflib (con los
      «populares»): `prueba_bibliografia.jl`, 4420 pares, 359 textos y 8 BibTeX difíciles, todo IGUAL. Banco:
      `casos_f3.json`, 88 casos, 104 comprobaciones iguales (imágenes nuevas y de un vistazo, propuestas de conceptos
      aceptadas, quitadas y deshechas, preguntas editadas, BibTeX…). Se reproduce lo que Python escribía en modo texto
      (CRLF en Windows: el mapa al aceptar conceptos y los ficheros de preguntas; `Comun.FIN_TEXTO_PYTHON`). El panel y la
      bandeja las usan en su proceso (las funciones `python_*` pasan a `estado_conceptos`, `pendientes_preguntas`…);
      autoevaluacion.jl llama a preguntas.jl; tareas de imágenes, julia_sistema. Banco: modo `lineas` (Python retiene
      sus print en un búfer cuando la salida va a una tubería). Plan original de F3:: imágenes (5 ficheros), itinerarios, conceptos propuestos,
      preguntas, bibliografía (`comun`, `bibtex`, `editar`; D5).
- [x] **F4. Generadores grandes y red** HECHA (26-11-2026): `mapa/secciones.jl`, `mapa/actualizar_mapa.jl` (Chrome y Node,
      como antes, con anclas.mjs; get_close_matches con el difflib de Julia), `asistente/indice.jl` (igual byte a byte:
      lo lee la búsqueda del navegador), `bibliografia/actualizar_bibliografia.jl`, `fuentes_mapa.jl`, `verificar.jl` (red con
      Downloads, D4) y `comprobar/revision_texto.jl`. Banco: `casos_f4.json`, 26 casos, 27 comprobaciones iguales (mapas
      con errores, portada desnumerada, citas nuevas y rotas, registros con errores); `verificar` probado aparte CON LA RED
      (cinco referencias, cinco vías: verificacion.json igual salvo la fecha). Plan original de F4:: `secciones`, `actualizar_mapa` (sigue llamando a `anclas.mjs`, D8), el índice
      del asistente (2,9 MB: igual byte a byte, porque lo lee la búsqueda del navegador), `actualizar_bibliografia`,
      `fuentes_mapa`, `verificar` (D4), `revision_texto`.
- [x] **F5. Retirada** HECHA (26-11-2026): el panel ya no tiene el tipo de programa `python` (ni PYTHON); todas las tareas,
      `julia_sistema`; la verificación de referencias y el editor de la bibliografía, en el proceso del panel; usos.jl y
      autoevaluacion.jl llaman a Julia. Los 31 `.py`, a `herramientas/_antiguos/python/` (con `git mv`), y el banco, a
      `herramientas/_antiguos/equivalencia/` (con un LEEME). Los ficheros generados dicen ya «GENERADO por …jl» (59
      ficheros, solo esa línea). Documentación: README, mapa/README, tutorial (Python ya no es requisito), CLAUDE.md,
      comentarios de md/. Probado: el panel con sus tareas, la verificación por red y un libro nuevo (sin un solo .py).
      Plan original de F5: (D9) y propagación final. Actualizar `herramientas/CONVENCIONES.md` («las herramientas del
      sistema, en Julia, en el entorno de `Julia/Servidor`»).

Estimación: unas 4000 líneas de Julia; de tres a cinco sesiones. Se puede hacer en paralelo con la migración del libro
de lógica (aquella sesión no toca el sistema).

## 6. Riesgos

- Formato de los JSON (D1): si no sale idéntico, toda la migración deja ruido en git y en los dos libros.
- Diferencias sutiles de expresiones regulares y de orden (Python ordena cadenas por punto de código, como Julia, pero
  `sorted(key=str.lower)` y similares hay que traducirlos con cuidado).
- Un error en una herramienta que corre DENTRO del panel no debe tumbarlo: cada llamada, con `try` y su error devuelto
  a la página (como hoy con el proceso aparte).
- `repositorio.py` toca git y protege de secretos y ficheros grandes: se migra el último de su fase y con las pruebas
  de los dos clones.
