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
