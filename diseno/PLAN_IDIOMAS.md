# El sistema en varios idiomas (planificación)

Documento de trabajo, del 13-12-2026: cuánto costaría tener el SISTEMA en español e inglés (no los códices: su idioma
es cosa de cada autor), para que sirva a más autores y se pueda presentar fuera (p. ej. en JuliaCon). Las decisiones
abiertas van como casillas: `[ ]` abierta, `[~]` en estudio, `[x]` decidida (con la decisión y la fecha); su resumen,
en `PLAN.md` §8.

## 1. La idea en una frase

Lo caro no es traducir: es PREPARAR el sistema para tener dos idiomas. Hoy cada texto visible está escrito en el
código (unas 3.000 cadenas en unos 200 ficheros) y parte de lo que escribe el autor está en español (`!!!teorema`,
`compartir()`, `[codigo] librerias`…). Con eso hecho, traducir es rápido; lo que queda para siempre es el
MANTENIMIENTO: cada texto nuevo, dos veces.

## 2. Lo medido (13-12-2026)

Medido sobre lo que está en git: cadenas con texto en español en el código (las que ve alguien) y palabras del texto
de los documentos.

| Parte | Qué hay | Volumen |
|---|---|---|
| Lo que ve el LECTOR: `md/` (scripts de las páginas), `Julia/Servidor`, motor del mapa | botones, avisos, ejecutores, asistente, mapa, cursos | ~650 cadenas, ~6.000 palabras |
| Las herramientas del AUTOR: panel, Scriptorium, mensajes de `herramientas/` | páginas, tareas y piezas, errores | ~2.300 cadenas, ~25.000 palabras |
| Instrucciones a los modelos de lenguaje (conceptos, resúmenes, pegamento, preguntas, usos, asistente) | | ~2.600 palabras |
| Plantilla de un códice nuevo y paquete de prácticas (LEEME, ejemplo pequeño, `arrancar.bat`) | | ~6.500 palabras |
| Portal (codicarium.eu, cuatro pestañas) | | ~7.500 palabras |
| Documentación (README, CONVENCIONES, README de herramientas) | | ~12.000 palabras |
| El tutorial (15 capítulos, creciendo) | | ~21.000 palabras |
| Comentarios del código | | ~45.000 palabras (no se traducirían) |

## 3. Lo que hay que construir, además de traducir

1. **Un sistema de traducción.** En el navegador, `t("…")` con un catálogo por idioma (`md/`, panel, Scriptorium,
   mapa); en Julia, lo mismo para el servidor y las herramientas. Decidido (13-12-2026):
   - **N idiomas, no dos**: un catálogo por idioma (p. ej. `idiomas/en.json`), el mismo para el navegador y para
     Julia. Cuesta lo mismo que dos, y un tercer idioma (portugués, catalán…) es un fichero, sin tocar el código.
   - **La clave es el texto en español** (como gettext): `t("Ejecutar")`, no `t("bloque.boton.ejecutar")`. El código
     se sigue leyendo igual, sin traducción sale el español y preparar el sistema es casi mecánico (envolver las
     cadenas que ya hay). Si se retoca el texto en español, su traducción queda huérfana: lo avisa la comprobación
     (punto 6).
   - Lo difícil son las cadenas que se componen con datos: plurales («1 fichero / 3 ficheros»), concordancias, HTML
     dentro del texto (con huecos con nombre: `t("{n} ficheros", {n})`).
2. **Dos idiomas independientes.** El del CÓDICE (`[libro] idioma` de `libro.toml`, que ya existe) manda en lo que
   ve el lector: los botones de los bloques, «Figura / Figure», «Definición / Definition», la portada, los cursos, los
   avisos. El del AUTOR (una preferencia del Scriptorium) manda en el panel y las herramientas. Así, un autor
   hispanohablante puede escribir un códice en inglés.
3. **Lo que escribe el autor está en español**: los tipos de `!!!` y `{avanzado}`; la API de los bloques
   (`compartir`, `compartido`, `lienzo`, `deslizador`, `boton`, `cargar`, `figura`; `ModeloGrabado` en Julia); las
   claves de `libro.toml` y de los registros JSON. Decisión 8.2 de PLAN.md.
4. **Las instrucciones a los modelos**, una versión por idioma, y la respuesta en el idioma del códice.
5. **Lo que se genera**: la portada («Contenido», «Recursos», «Cursos que usan este libro»), «Capítulo N · Parte I»,
   las páginas de curso, el LEEME y el paquete de prácticas.
6. **Las comprobaciones y las traducciones, en el panel**: un códice de ejemplo en inglés como banco de pruebas, y
   una PIEZA «Traducciones» (decidido, 13-12-2026): busca los `t("…")` del sistema y, si hay textos sin traducir o
   traducciones huérfanas, queda desfasada; un modelo propone las que faltan y se aceptan en «Revisiones», como los
   conceptos o los resúmenes. Así nadie tiene que acordarse de traducir: lo dice el panel.

## 4. El esfuerzo, por fases

En SESIONES de trabajo como las de diciembre de 2026 (unas horas de Claude cada una, con la revisión del autor). Son
órdenes de magnitud, no compromisos.

| Fase | Contenido | Sesiones | Tiempo del autor |
|---|---|---|---|
| **1. Un códice en inglés se lee en inglés** | sistema de traducción en el navegador; lo que ve el lector; markdeep y markdeep-plus en inglés; alias en inglés de lo que escribe el autor; portada y cursos | 4–6 | revisar la terminología (½ día) |
| **2. El autor trabaja en inglés** | panel, Scriptorium, mensajes de las herramientas, tareas y piezas, instrucciones a los modelos, plantilla y paquete | 8–12 | probar el panel en inglés (1–2 días) |
| **3. Documentación y tutorial en inglés** | README, CONVENCIONES y un tutorial inglés como códice aparte (*How a codex is made*) | 4–6 | revisar ~35.000 palabras (varios días) |
| **4. Portal bilingüe** | las pestañas en los dos idiomas; la Bibliotheca, con fichas de ambos | 1–2 | poco |
| **Total** | | **~17–26** | **~1–2 semanas repartidas** |

**Coste continuo**: sin más, cada cambio con textos visibles costaría un 15–25 % más (dos idiomas, el catálogo,
probar los dos). Con la pieza «Traducciones» (§3, punto 6), mucho menos: traducir pasa a ser revisar lo que propone
el modelo. Una regla en CONVENCIONES («todo texto visible, con `t`»).

**El orden**: la fase 1 primero, haya charla o no (es la de más valor por su coste). La 2, la más cara, puede hacerse
por partes: para una demostración bastan el Scriptorium, las páginas Estado y Escribir y las tareas que se enseñen
(~4–6 sesiones en vez de 8–12).

Cada fase deja algo útil aunque no lleguen las siguientes: con la 1, alguien ya puede publicar un códice en inglés
aunque el panel siga en español.

## 5. Para JuliaCon

Bastarían la fase 1, la 2 en parte (la de la demostración) y la parte del tutorial que se enseñe (la Parte I y «El
código ejecutable», ~6.000 palabras), más el README en inglés: unas 9–11 sesiones, y la demostración funciona entera
en inglés.

Las fechas (miradas el 13-12-2026, sujetas a cambios): JuliaCon Global 2027 será en Tallinn (Estonia); la convocatoria
principal abre a principios de febrero de 2027 y dura dos meses (hasta ~abril); la de minisimposios cierra el
15-01-2027 y después abre la de talleres. Las fechas del congreso aún no están publicadas (otros años, en verano). La
propuesta puede enviarse antes de tener el sistema traducido: lo traducido tiene que estar para el congreso.

## 6. Decisiones (resumen en PLAN.md §8)

- [x] (13-12-2026) El nombre en inglés: *codex / codices*. Scriptorium, Bibliotheca e Index rerum, en latín, sirven en
      los dos idiomas.
- [x] (13-12-2026) Lo que escribe el autor: ALIAS en inglés solo para lo que se escribe en las páginas y el código
      (`!!!theorem`, `{advanced}`, `share()`, `canvas()`, `slider()`…); `libro.toml` y los JSON siguen en español,
      detrás de la página Configuración.
- [x] (13-12-2026) El código fuente: identificadores y comentarios en español; para quien contribuya, una guía en
      inglés.
- [x] (13-12-2026) El tutorial en inglés: un códice aparte (p. ej. codicarium.eu/en/…), no un «códice multilingüe».
- [x] (13-12-2026) El enfoque: N idiomas, el texto en español como clave y la pieza «Traducciones» (§3).
- [x] (13-12-2026) Cuándo: la fase 1 cuando se pueda; la 2, parcial, si se presenta en JuliaCon 2027 (§5).

## 7. La fase 1, paso a paso (empezada el 13-12-2026)

Que un códice con `idioma = "en"` en `libro.toml` se lea entero en inglés. El idioma del CÓDICE manda en lo que ve el
lector; el español es el idioma de origen (sin catálogo: es la clave de cada texto).

- [x] **1.1 La base** (13-12-2026): `md/idioma.js` (`t("texto", {datos})`, `tn(n, "uno", "varios")`, el idioma del códice), los
      catálogos `md/idiomas/<código>.js` (JSON dentro de una línea de JavaScript: los lee también Julia), el idioma en
      `window.LIBRO` (aplicar.jl) y una página de prueba en inglés (`pruebas/idioma/`).
- [x] **1.2 Lo que escribe el autor** (13-12-2026; la extensión de VS Code y la comprobación del editor no
      distinguen tipos, así que no cambian): alias en inglés de los tipos de `!!!` y de `{advanced}`, con UNA tabla en Julia
      (`Comun.jl`) y su copia en `markdeep-plus.js` (que los traduce al tipo de siempre antes de dibujar); el editor
      (colores y comprobación), la extensión de VS Code, el mapa y el asistente.
- [x] **1.3 markdeep-plus** (13-12-2026; los textos de las hojas de estilo, «avanzado» y «salida», con variables
      CSS `--t-…` que pone idioma.js): los nombres de los bloques numerados, las leyendas nativas de markdeep en inglés (Figure,
      Table, Listing) y sus avisos.
- [x] **1.4 Los scripts del lector** (13-12-2026: 259 textos en 13 scripts; los workers de JavaScript y Python
      reciben la tabla de sus textos ya traducida; probado con los bloques ejecutados, y en español la página sale
      idéntica a la de antes. Para previsualizar: `?idioma=en` en la dirección) (`md/`): bloques ejecutables y sus ejecutores, asistente, autoevaluación, cursos,
      referencias, créditos, incrustados, índice móvil, plegables, ayuda emergente, servidor.
- [x] **1.5 La API de los bloques** (13-12-2026; también `JuliaError` en Python y las opciones `value` y `step` del
      deslizador. Sin alias, por ahora, la librería de modelos de lenguaje de Julia: `ModeloGrabado`, `responder`…), con alias: `share`/`shared`, `canvas`, `slider`, `button`, `load`, `figure` (JS
      y Python), `share` en Julia.
- [x] **1.6 El servidor** (13-12-2026: `Julia/Servidor/src/idioma.jl`, el t() de Julia con los mismos catálogos y
      sin dependencias —lo usan el servidor, su proceso de trabajo y guardar_resultados.jl—; los errores de los bloques,
      la consola al arrancar, la página «Configurar el modelo de lenguaje» —con `data-t`, que md/idioma.js traduce en
      las páginas HTML fijas— y la de error 404; el paquete de prácticas lleva los catálogos; `CODICE_IDIOMA=en` fuerza
      el idioma del servidor para probarlo. Sin traducir aún: `Julia/Servidor/index.html`, la ayuda del servidor, que
      es documentación —fase 3—; el aviso de puertos ocupados de puertos.jl, hecho el 14-12-2026, y, en inglés, «codex
      server» en todos los mensajes del servidor): los mensajes que llegan al lector (errores, tiempo agotado, sin servidor).
- [x] **1.7 Lo que se genera** (13-12-2026): el motor del mapa (`Mapa/mapa.js` y `curso.js` con t(); `Mapa/index.html`
      con `data-t`, que `mapa.js` traduce antes de conectar sus controles —`traducirPagina` quita la marca, así que
      traducir dos veces no rehace nada—; el `lang` del mapa y de `Mapa/curso.html` lo pone `aplicar.jl` desde
      libro.toml; «texto generado», variable CSS); «Capítulo N · Part I» (`cursos.js` reconoce la palabra «Parte» en el
      idioma del códice); las páginas nuevas con el `lang` y los textos de muestra en el idioma del códice (`t()` de
      Julia en las herramientas: `Comun` incluye `Julia/Servidor/src/idioma.jl`; un capítulo, `capitulos.jl`; un curso,
      `nuevo_curso.jl`); un códice nuevo con `nuevo_libro.jl --idioma en` (el esqueleto marca sus textos con
      `{{t:…}}`: portada —Contents, Resources, Courses that use this codex—, índice y primer capítulo; `{{idioma}}` en
      libro.toml y en el lang de sus páginas); `indice.jl` y `actualizar_mapa.jl` reconocen «## Contents». Con
      `?idioma=en` en la dirección, también los textos de markdeep («Contents», «Figure») salen en ese idioma.
      `traducciones.jl` lee también el mapa, esas herramientas y los `{{t:…}}` del esqueleto: 616 textos, todos en
      inglés. Sin traducir aún: `Julia/empieza.html` del esqueleto (la guía de instalación, documentación —fase 3—),
      el `CLAUDE.md` y el `LEEME.md` del esqueleto, el códice de ejemplo de `--ejemplo` y la entrada estructurada que
      se manda al modelo para los textos de enlace de un curso (`plan_curso.js`, con el paso 1.9). El Scriptorium
      acepta `idioma` al crear un códice, pero su formulario aún no lo pregunta (fase 2).
- [x] **1.9 El asistente en otro idioma** (14-12-2026): la búsqueda, por idioma (`IDIOMAS_BUSQUEDA` de
      `md/asistente.js`: palabras vacías, raíces —en inglés, plurales, -ing y -ed— y las expresiones de intención,
      «what do I need…», «quiz me…»; un idioma sin tabla busca palabra a palabra); en español, los mismos resultados
      que antes (comprobado con los índices del códice de ejemplo, IA y Lógica). Las instrucciones a los modelos, una
      versión por idioma: `md/idiomas/asistente_<código>.js` (las mismas claves que `md/asistente_instrucciones.js`;
      sin ella, las españolas), que usan el servidor y «📋 Copiar para un chat»; la pieza «Traducciones» avisa si
      faltan o no tienen las mismas partes. Lo que el servidor y la página escriben en el mensaje al modelo (etiquetas,
      el fragmento «Mapa de conceptos», la presentación), con t(); la marca «Fuera del libro» se reconoce también en
      el idioma del códice («Outside the book»). Probado con un modelo falso que guarda lo que recibe: pregunta, «¿Por
      qué falla?» y «Explícame esto», en inglés y en español. Queda para la fase 2 lo que proponen los modelos al AUTOR
      (conceptos, resúmenes, preguntas, usos…), con sus instrucciones.
- [x] **Detalles que quedan** (vistos en el paso 1.4; hechos el 14-12-2026): la autoevaluación lee los números con el
      separador del idioma (en inglés, «1,000» es mil y «12,345.6», con comas de miles; una coma suelta, «3,14», sigue
      valiendo como decimal; en español, como siempre); «En la expresión: …», que se manda al modelo al explicar un
      error, con t().
- [x] **1.8 Comprobarlo** (14-12-2026): la pieza «Traducciones» del panel (capa «lo que se deriva solo»; regla
      `traducciones` de `reglas.jl`, con `Traducciones.estado`): desfasada si un catálogo de `md/idiomas/` tiene textos
      sin traducir o traducciones huérfanas, error si el idioma del códice no tiene catálogo; su tarea, «Comprobar las
      traducciones…», da la lista (no entra en «Poner al día»: traducir lo hace una persona, o, más adelante, un modelo
      que proponga las que faltan para revisarlas en «Revisar» —la segunda parte de la pieza, §3, punto 6—).
      `traducciones.jl --estricto` sale con 1 si falta algo. Y un códice de prueba en inglés (`nuevo_libro.jl --idioma
      en`, temporal): portada, capítulo con su bloque ejecutado desde la página (botones, «Output»), mapa, curso nuevo,
      un capítulo nuevo y la consola del servidor, todo en inglés; el panel, con la pieza al día y desfasada al quitar
      una traducción, añadir una huérfana o poner `idioma = "fr"`.

## 8. La fase 2, paso a paso (empezada el 14-12-2026)

Que el AUTOR trabaje en su idioma (el panel, el Scriptorium, los mensajes de las herramientas), independiente del idioma
del códice; y que lo que los modelos proponen para el códice se pida en el idioma del códice.

- [x] **2.1 El idioma del autor** (14-12-2026): una preferencia personal, `~/.libros-vivos/preferencias.toml`
      (`idioma = "en"`), que se elige en el Scriptorium (selector 🌐 de su barra) y siguen los paneles abiertos, sin
      reiniciarlos; `CODICE_IDIOMA_AUTOR` la impone. En Julia, `ta`/`tna` (y `ta_dato`, `ta_luego`) de
      `Julia/Servidor/src/idioma.jl`, con su propio catálogo; el panel y el Scriptorium ponen al principio de cada
      página `md/idioma.js` en el idioma del autor, con sus catálogos (`window.codiceCatalogos`). Tres CONJUNTOS de
      textos, cada uno con su catálogo, para que las páginas del lector no carguen los del autor: lector
      (`md/idiomas/`), panel y herramientas (`herramientas/idiomas/`), Scriptorium (`biblioteca/idiomas/`, que no viaja).
- [x] **2.2 El Scriptorium** (14-12-2026): sus páginas y su servidor, 417 textos; en el formulario de un códice
      nuevo, su idioma (por omisión, el del autor).
- [x] **2.3 Las páginas del panel** (14-12-2026): las quince, con su barra (nav.js) y la guía.
- [x] **2.4 Tareas, piezas y reglas** (14-12-2026): los textos de `tareas.json` y `piezas.json` se traducen al
      mandarlos a la página (`Traducciones.traducir_definiciones`; la comprobación los lee de esos ficheros); los
      estados y problemas de las piezas (`reglas.jl`), los mensajes del panel (`panel.jl`, la bandeja, las tareas) y
      el esquema de «Configuración». En total, 1.560 textos del panel, todos en inglés.
- [x] **2.5 Los mensajes de las herramientas** (14-12-2026): lo que imprimen en la consola de las tareas y lo que
      devuelven al panel las que carga en su proceso (configuración, índice, cursos, imágenes, referencias, mapa,
      publicación, sistema, asistente, editor, comprobaciones), con `ta`/`tna`; las que corren en el entorno del
      códice (resúmenes, pegamento, conceptos, autoevaluación, usos, ayuda, prácticas, choques) cargan solo
      `Julia/Servidor/src/idioma.jl`. En total, 2.072 textos del autor, todos en inglés; en español, la salida es
      idéntica a la de antes (comparada con la versión anterior sobre una copia de los datos). Quedan en español, a
      propósito:
      - lo que se ESCRIBE en ficheros del códice (cabecera de `img/creditos.js`, créditos de `LICENCIA.md`, estados de
        `verificacion.json`, géneros de BibTeX, la nota de `Mapa/otros_codices.json` —que el panel traduce al
        mostrarla—, los comentarios de los `.js` generados): son del códice, deberían ir en SU idioma (pendiente);
      - lo que reconoce otro programa: los pasos del arranque del panel (`biblioteca/esperando.html`), «Hecho: … conflictos»
        de `actualizar_sistema.jl` (`propagar.sh`), «CAMBIADO FUERA» del editor, los estados que compara la lógica
        («al día», «quizá: …», «bien»), «contactar con el servidor» de `LLM.jl` (lo busca `pegamento.jl`);
      - los mensajes de validación que se devuelven AL MODELO en los reintentos (conceptos, autoevaluación): deberían
        ir en el idioma del códice, con `instrucciones_modelo` (pendiente); al autor se le traduce el envoltorio;
      - las ayudas «uso: …» de la línea de órdenes y `asistente/comparar.jl` (para quien desarrolla el sistema).
- [x] **2.6 Las instrucciones a los modelos que proponen para el códice** (14-12-2026): resúmenes, pegamento,
      conceptos, autoevaluación y usos, con `instrucciones_modelo` (`herramientas/comun/instrucciones_modelo.jl`) y
      su versión inglesa en `herramientas/idiomas/modelos_en.toml` (40 partes); en español, el mensaje al modelo es
      idéntico. Los marcadores y valores que se analizan en la respuesta no cambian. Queda en español
      `LLM.pedir_json` (`Julia/Servidor/llm/LLM.jl`) y los datos de `plan_curso.js` que recibe el pegamento.
- [x] **2.7 La plantilla y el paquete** (14-12-2026): VARIANTES DE IDIOMA por fichero en el esqueleto y en el
      ejemplo (`X.<código>.ext`, el código antes de la última extensión: `LEEME.en.md`, `index.en.html`,
      `llm.toml.en.ejemplo`): `nuevo_libro.jl` (`poner`) copia la del idioma del códice con el nombre del original y
      no copia las demás. En inglés: LEEME, CLAUDE.md, LICENCIA, `llm.toml.ejemplo`, `Julia/empieza.html`, la
      librería y la práctica del esqueleto, y todo el ejemplo de `--ejemplo` (sus tres capítulos, librerías, práctica,
      mapa, itinerario, créditos y referencias; los bloques corren). La guía del servidor, `Julia/Servidor/index.html`,
      tiene su `index.en.html`, que enlaza `md/ejecutable.js` según el idioma del códice. Y dos palabras de las
      páginas que no tenían versión inglesa: `:::tabs synced` y `~~~~ Julia live interactive`. Pendiente:
      - las CARPETAS siguen en español (`Primer_Capitulo`, `Muestrario`…: las variantes son por fichero), y
        `suma_hasta` también en la librería inglesa (la usa el `Primer_Capitulo` del esqueleto, que no tiene variante:
        usa `{{t:…}}`);
      - las descripciones de los JSON del esqueleto (índice, mapa, referencias) y lo que escriben las herramientas en
        los ficheros del códice (2.5) siguen en español;
      - `arrancar.bat` (dos comentarios y el título de su ventana, sin acentos) sigue en español;
      - en la guía española, «el capítulo "El código ejecutable" del códice de ejemplo» nombra un capítulo de UN
        códice desde una página del sistema (ya estaba así).
- [x] **2.8 Las traducciones que propone un modelo** (14-12-2026): `herramientas/idiomas/proponer_traducciones.jl`
      (tarea «Proponer traducciones», por conjunto e idioma, en tandas de 30, a prueba de cortes) pide al modelo lo que
      falta, con un glosario de lo ya traducido; valida los huecos `{x}` y los plurales, y deja las propuestas en
      `herramientas/idiomas/propuestas.json` (no viaja). Se revisan en la bandeja (tipo «Traducciones propuestas»:
      se retocan y «✓ Aceptar» las fusiona en el catálogo; deshacer las quita). La pieza «Traducciones» ofrece
      «Proponerlas (LLM)» y avisa de las que esperan revisión.
- [x] **2.10 Lo pendiente de 2.5 y 2.7** (14-12-2026):
      - NOMBRES de la plantilla por idioma: `herramientas/nuevo_libro/nombres.toml` (carpetas de los capítulos,
        librerías, funciones: `Primer_Capitulo` → `First_Chapter`, `suma_hasta` → `sum_up_to`…), que aplica
        `plantilla.jl` (palabras completas, en rutas y contenidos) en `nuevo_libro.jl` y `primeros_pasos.jl`;
      - las descripciones de los JSON del esqueleto, con `{{t:…}}`;
      - lo que las herramientas ESCRIBEN en el códice, en su idioma: créditos de `LICENCIA.md` (y los enlaces
        `deed.<código>` de las licencias), «Autor y Autor» y «s. f.» de las citas (`Mapa/fuentes.js`), los géneros de
        BibTeX; en español, idéntico a antes;
      - los avisos de los reintentos al modelo (conceptos, autoevaluación —y las notas del juez— y `LLM.pedir_json`),
        con `instrucciones_modelo` (entradas `proponer_conceptos.…`, `autoevaluacion.…`, `llm.…`);
      - el estado de las salidas y de los modelos entrenados en el panel, traducido para el autor;
      - `arrancar.bat`, con un título neutro; la errata «Un códice es un códice» del Scriptorium.
      Y después (14-12-2026): el PAQUETE del alumno lleva `herramientas/idiomas/modelos_<código>.toml` (`empaquetar.jl`),
      para que `pedir_json` avise al modelo en el idioma del códice también allí; la guía del servidor ya no nombra un
      capítulo del códice de ejemplo, sino del tutorial. Decidido: los comentarios de cabecera de los `.js` generados
      («Generado por…: no editar a mano») siguen en español, como los comentarios del código (§6); los estados de
      `verificacion.json` son identificadores, que la página traduce. Con esto, la fase 2 queda cerrada.
- [x] **2.9 Prueba de conjunto** (14-12-2026): un códice en inglés con `--ejemplo` (lo mismo que hace «Crear» del
      Scriptorium, sin apuntarlo en el registro personal), con su panel y el autor en inglés: el estado, «Tools», la
      guía del servidor y las páginas del lector, en inglés (salvo el contenido del códice que no viene de una
      variante). Quedaba en español el estado de las salidas («sin salidas»…) y de los modelos entrenados: ahora
      `situacion_salidas` y `situacion_modelo` (panel.jl) dan el estado en español, que compara la lógica, y un
      texto traducido para el autor.


## 9. La fase 3, paso a paso (empezada el 18-12-2026)

Decidido con el autor (18-12-2026): el tutorial inglés es un SEXTO CÓDICE, con su carpeta y su repositorio (como los
otros cinco: recibe el sistema al propagar), y su web va a codicarium.eu/en/tutorial/ (la acción del portal la trae, como
hoy la del tutorial español). La documentación, en los dos idiomas: `README.md` en inglés y `README.es.md`;
`herramientas/CONVENCIONES.md` y su traducción, `herramientas/CONVENTIONS.md`.

- [x] **3.1 README** (18-12-2026): `README.md` en inglés (lo primero que ve quien abre el repositorio) y el español, en
      `README.es.md`, cada uno con un enlace al otro (`libro.toml` excluye los dos de la web del tutorial). De paso, la
      errata «Un códice es un códice» del README español.
- [x] **3.2 Las convenciones** (18-12-2026): `herramientas/CONVENTIONS.md`, la traducción entera (la española manda si
      no coinciden), con los nombres en inglés que da el panel (comprobados en sus catálogos) y los alias en inglés de lo
      que escribe el autor. Viaja con el sistema (`herramientas/*`); el `CLAUDE.md` del esqueleto inglés la importa, y el
      LEEME inglés la nombra. La regla de cambiar las dos a la vez, en CONVENCIONES y en el CLAUDE.md del repositorio.
- [x] **3.3 El códice del tutorial inglés** (18-12-2026): crearlo (`nuevo_libro.jl --idioma en`), con el mismo índice, el mismo
      código y los mismos cursos que el español; los capítulos, traducidos (primero los de la demostración de JuliaCon:
      la Parte I y «El código ejecutable», §5); las capturas del panel y del Scriptorium, rehechas con el autor en inglés
      (`capturas.jl` con `CODICE_IDIOMA_AUTOR=en`); su mapa de conceptos y sus resúmenes, propuestos en inglés.
      Hecho: `HowACodexIsMade`, con los 16 capítulos, sus capturas (`herramientas/libro/capturas/` del códice) y el mapa
      TRADUCIDO del español (sus 214 conceptos y 343 requisitos, en las secciones inglesas emparejadas por orden; el
      registro de propuestas, importado; el pegamento del itinerario, traducido). Resúmenes no hay en ninguno de los dos.
      Desde el 18-12-2026 está en la lista de códices a los que se propaga el sistema.
- [x] **3.4 Publicarlo** (18-12-2026): su repositorio en GitHub, su web en codicarium.eu/en/tutorial/ (la acción del portal) y su
      ficha en el portal. Hecho: `https://github.com/fsancho/HowACodexIsMade` (público); la acción «Portal» lo clona y
      prepara su web con su `publicar.jl` (cada día, o a mano: un push en él no la lanza; `propagar.sh publicar` la
      lanza). En el portal, como el español, no tiene ficha en la Bibliotheca: lo enlaza la pestaña «Codicarium», junto
      con las convenciones y las herramientas en inglés.
- [x] **3.5 Lo demás que lee un autor** (18-12-2026): `herramientas/README.md` (las órdenes de cada herramienta, ~7.300 palabras),
      la guía de las piezas (`md/piezas/GUIA.md`, que también lee un modelo: en un códice inglés, la inglesa) y las
      skills `codice-*`. Hecho, como VERSIONES INGLESAS al lado de las españolas (la española manda): `herramientas/README.en.md`;
      `md/piezas/GUIA.en.md`, con la sintaxis inglesa que admite `md/piezas.js` (`:::widget function`…), que
      `proponer_pieza.jl` le da al modelo en un códice inglés (`GUIA.<idioma>.md` si existe); y `SKILL.en.md` en la
      carpeta de cada skill `codice-*`, cuyo `SKILL.md` lleva la descripción en los dos idiomas y remite a ella en un códice
      inglés. Las convenciones (las dos) lo dicen. Al cambiar una, la otra en el mismo cambio.

## 10. La fase 4, paso a paso (hecha el 18-12-2026)

- [x] **El motor de las bibliotecas, en varios idiomas**: `idiomas = ["es", "en"]` en `biblioteca.toml` (el primero en la
      raíz, codicarium.eu/; los demás en su carpeta, codicarium.eu/en/), cada página con un enlace a su versión en los
      otros. Los textos del motor, marcados en sus páginas (`{{t:…}}`, y `{{tjs:…}}` dentro de JavaScript) y en
      `generar.jl` (`T("…")`), con su catálogo `portal/motor/idiomas/en.toml` (al generar, dice qué falta). Lo propio
      de una biblioteca: `[biblioteca.en]` (descripción, texto de la cabecera), `en = {pestana, titulo}` en
      `paginas.toml` y sus páginas en `paginas/<nombre>.en.html`. Vale para cualquier biblioteca (el esqueleto lo explica).
- [x] **El portal de este repositorio, bilingüe**: las cuatro pestañas en inglés (`codicarium.en.html` y
      `de-codicibus.en.html`, traducidas; las capturas de De codicibus siguen siendo las españolas). El tutorial inglés,
      en codicarium.eu/en/tutorial/, lo enlaza la pestaña Codicarium inglesa.
- [x] **La Bibliotheca, con fichas de los dos idiomas**: cada tarjeta lleva su idioma y, si hay códices en más de uno,
      un filtro por idioma (probado con una biblioteca de prueba que lleva también el tutorial inglés). Hoy todos los
      códices de la lista son españoles; los dos tutoriales siguen sin ficha (los enlaza la pestaña Codicarium).
