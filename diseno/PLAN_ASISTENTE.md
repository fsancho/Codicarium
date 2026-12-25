# Asistente del lector (planificación)

Documento de trabajo para madurar un **asistente por chat** dentro del libro: no es un diseño final. Las decisiones
abiertas van como casillas: `[ ]` abierta, `[~]` en estudio, `[x]` decidida (con la decisión y la fecha). Al cerrar
una, anotarla aquí y, si afecta al código, en `CLAUDE.md`. No se publica (`publicar.py` excluye los `PLAN_*.md`).

## 1. Objetivo

Que el lector pueda preguntar, desde cualquier página del libro, en lenguaje natural:

- **dudas de IA** («¿por qué A\* con una heurística consistente no reabre estados?»);
- **dónde está y qué se relaciona** con algo («¿dónde se explica la entropía cruzada?, ¿qué necesito antes?»);
- **cómo plantear un problema con las herramientas del libro** («quiero planificar rutas de reparto: ¿qué
  librería, qué funciones y qué itinerario sigo?»).

Y que la respuesta salga **del libro**, con **enlaces a las secciones** de las que procede, para que el lector
pueda comprobarla con un clic. No es un chat general de IA: es una forma de leer el libro.

## 2. Decisiones tomadas

- [x] **Para cualquier lector** del libro publicado, no solo para los alumnos de un curso (22-11-2026).
- [x] **LLAMUS solo para los alumnos** (los que tienen acceso con su `llm.toml`); para el resto no da para un
  uso público (22-11-2026).
- [x] **Ninguna clave del autor en la web**: el libro es estático, cualquiera la vería. Si algún día hay un
  servidor público propio (financiación, Erasmus+: ver la memoria «plataforma de libros vivos»), será un motor
  más, no un cambio de diseño (22-11-2026).
- [x] **Tamaño de modelo**: para dudas conceptuales con fórmulas en español hace falta del orden de 12-14B; para
  «plantear un problema con las librerías» (razonar en varios pasos y respetar una API real), del orden de 30B.
  Por debajo, el asistente debe avisar de que el modelo elegido es pequeño (22-11-2026).

## 3. Diseño: lo del libro en el navegador, el modelo lo pone quien pueda

```none
 pregunta ──▶ BÚSQUEDA en el navegador ──▶ fragmentos del libro con sus enlaces
               (índice estático del libro)            │
                                                       ▼
                     ┌─────────── motor 1: sin modelo → «estas secciones responden»
                     ├─────────── motor 2: el modelo del LECTOR (su clave, u Ollama)
                     └─────────── motor 3: el SERVIDOR DEL LIBRO con LLAMUS (alumnos)
                                                       │
                                                       ▼
                               respuesta + citas a las secciones (y avisos)
```

- **Índice estático del libro** (se genera en la copia del autor y se publica como fichero, como `secciones.js`
  o `ayuda_julia.js`):
  - el texto de las secciones (`Mapa/secciones.json`, 460 secciones, con sus anclas y huellas);
  - los resúmenes de nivel 2 (`Mapa/resumenes.json`) y el grafo de conceptos y requisitos (`Mapa/conceptos.json`);
  - la API de las librerías: firmas y docstrings (`md/ayuda_julia.js`, unas 800 definiciones);
  - los enunciados de ejercicios y proyectos, **sin** las pistas de solución (ver §5).
- **Búsqueda en el navegador**: léxica (TF-IDF o BM25, sin ningún modelo) o semántica (un modelo pequeño de
  embeddings que el navegador descarga una vez; el índice tendría que calcularse con el MISMO modelo). Ver §6.
- **Motores** (el mismo prompt, las mismas reglas de cita y la misma política para los tres):
  1. **Sin modelo**: muestra las secciones, conceptos y funciones más relevantes, con enlaces. Sirve a todos
     siempre, también sin conexión a ningún proveedor.
  2. **El modelo del lector**: una URL compatible con la API de OpenAI y su clave (un proveedor comercial, o
     Ollama en su máquina). La clave se queda en su navegador. Ver CORS en §6.
  3. **El servidor del libro** (`Julia/Servidor`, puerto 8100), con el `llm.toml` del alumno: una ruta nueva,
     `POST /api/preguntar`, que reenvía a LLAMUS (DeepSeek V4.1 Flash por defecto). Ya existen la API, el control
     de orígenes (`IAJ_ORIGENES`) y la configuración del modelo (`LLM.jl`).
- **Panel de chat** en todas las páginas (`md/asistente.js` + `.css`, cargados por `tema.js`, como `ejecutable.js`):
  - sabe en qué página y sección está el lector y lo usa como contexto;
  - las citas son enlaces a las anclas de las secciones (y a los bloques de código o funciones de la ayuda);
  - elige el motor según lo que haya: servidor local disponible → motor 3; configuración del lector → motor 2;
    si no, motor 1.

## 4. Lo que ya existe y se reutiliza

| Pieza | Dónde |
|:---|:---|
| Texto del libro por secciones, con anclas y huellas | `Mapa/secciones.json` (`herramientas/mapa/secciones.py`) |
| Resúmenes por concepto y grafo de requisitos | `Mapa/resumenes.json`, `Mapa/conceptos.json` |
| API de las librerías | `md/ayuda_julia.js` (`herramientas/ayuda/generar_ayuda.jl`) |
| Trocear, índice léxico (TF-IDF) y semántico, recuperar, responder con fuentes | `LLM.jl`: `trocear`, `indice_lexico`, `indice_semantico`, `recuperar`, `responder_con_fuentes` |
| Grabar y reproducir respuestas, evaluar un agente con intervalo de Wilson | `LLM.jl`: `ModeloGrabado`, `evaluar_agente`, `intervalo_wilson` |
| Servidor local con API y control de orígenes | `Julia/Servidor/src/ServidorLibro.jl` |
| Detección de cambios en el texto (huellas) | las mismas que usan los resúmenes |

El asistente es, además, un ejemplo vivo del capítulo de Agentes basados en LLM: un agente RAG construido con la
librería del libro.

## 5. Comportamiento: qué hace y qué no

- [x] **Citas obligatorias**: cada afirmación, con la sección del libro de la que sale; si el libro no lo trata,
  lo dice («esto no está en el libro») en vez de inventar.
  (14-12-2026, al repasar) Hecho: las instrucciones piden citar la sección de cada afirmación ([n]) y marcar «Fuera del libro» lo que no sale de él (md/asistente_instrucciones.js).
- [x] **Ejercicios y proyectos** (decidido el 22-11-2026): ayuda a **plantear** (qué conceptos, qué sección
  repasar, qué funciones de la librería sirven), pero **no escribe la solución completa**. Las pistas de solución
  de los proyectos **no se indexan**.
  - [x] La política es **del libro**, no de cada curso: el profesor de un curso que use el libro **no puede
    cambiarla** (22-11-2026). Por eso no va en `curso.json`, sino en el propio asistente.
- [~] **Código**: puede proponer código que use las librerías del libro, pero solo con funciones que estén en el
  índice de la ayuda (comprobarlo antes de mostrarlo: una función que no existe se marca).
  (25-12-2026, al repasar) A medias: las instrucciones se lo piden al modelo (reglas 5 y 6), pero la página no lo comprueba.
- [x] **Itinerarios**: ante «quiero aprender X», puede proponer un itinerario del mapa (el catálogo o uno a medida
  con `Mapa/itinerario.js`) en vez de responder en abstracto.
  (14-12-2026, al repasar) Hecho: cada concepto enlaza a su itinerario y los del catálogo son resultados; si la pregunta pide un camino, sale destacado (md/asistente.js).
- [x] **Privacidad**: avisar de a quién se envía la pregunta (ninguno en el motor 1; el proveedor que elija el
  lector en el 2; LLAMUS en el 3). No guardar conversaciones fuera del navegador.
  (14-12-2026) Hecho: la ayuda de «Pregunta al libro» dice qué sale del navegador y adónde (el servidor del modelo
  configurado, que da `/api/salud` en `asistente_destino`, sin la clave); el asistente no guarda conversaciones.

## 6. Comprobaciones antes de comprometerse

- [x] **CORS del motor 2**: comprobar con dos o tres proveedores concretos que aceptan llamadas directas desde el
  navegador (varía según el proveedor). Con Ollama hay que permitir el origen de la web (`OLLAMA_ORIGINS`).
  (25-12-2026, al repasar) Ya no hace falta: al modelo del lector no lo llama la página, sino el servidor del códice en su
  ordenador (`PLAN.md` §6).
- [x] **Búsqueda léxica o semántica** (22-11-2026: la léxica encuentra lo esperado en 17/17 dudas conceptuales y 15/15 «dónde
  está», pero solo en 3/10 «cómo planteo este problema», que describen el problema con otras palabras: para esas hace falta
  semántica o que el modelo reformule la pregunta antes de buscar). Medir las dos con el banco de preguntas (§7). Si la léxica basta (con los
  títulos de sección, los alias de los conceptos y los nombres de las funciones ayuda mucho), nos ahorramos la
  descarga del modelo de embeddings y una dependencia externa. Si hace falta la semántica, elegir un modelo
  multilingüe pequeño (del orden de 100 MB) y calcular el índice con él; consultarlo antes, por la norma de
  dependencias mínimas.
  USOS EN EL ÍNDICE (22-11-2026, en vez de la semántica): `herramientas/asistente/usos.jl` pide a un LLM (DeepSeek V4.1 Flash,
  una vez, ~80 min) 15-45 palabras por función (800) y por concepto de los tipos algoritmo/técnica/modelo/problema/herramienta/
  métrica (362) con los problemas y situaciones en que se usan, en palabras corrientes → `herramientas/asistente/usos.json`
  (con huella; `--desfasados` rehace los que cambien), campo `us` del índice (peso 1). Resultado con el banco (63 preguntas,
  15 «plantear» RESERVADAS, escritas antes de generar los usos): «plantear» en los 3 primeros de 6/25 a 12/25 y entre los 8 de 9/25 a
  14/25; reservadas de 3/15 a 7/15 y de 6/15 a 8/15; total entre los 8 de 44/60 a 49/60, sin perder nada en las otras. Parte de lo
  que falta son títulos casi iguales («La regla de Bayes», «Subastas», «Un filtro de correo basura»). Sin descargas ni dependencias.
  (25-12-2026, al repasar) Se quedó la léxica, con los usos; la semántica, solo si el uso la pide.
- [~] **Tamaño del índice**: hoy ~2,9 MB (texto, sin vectores), descargado solo al abrir el asistente. Estimar cuánto pesa el índice estático (texto troceado + vectores, si los hay) y si
  hay que partirlo por capítulos para no descargarlo entero.
  (25-12-2026, al repasar) El de IA, el mayor, pesa 4,3 MB (1,1 MB comprimido); los demás, entre 0,4 y 1,2 MB. Sigue entero, y solo
  se descarga al usarlo: partirlo, si alguien lo nota lento.
- [~] **Calidad por motor**: el mismo banco de preguntas con el motor 3 (DeepSeek), con un modelo pequeño en el
  motor 2 y con el motor 1, para fijar los avisos.
  (25-12-2026, al repasar) Medidos la búsqueda sola, gemma4:26b y DeepSeek V4.1 Flash (§7 y fase 6). Falta un modelo pequeño.

## 7. Evaluación

- [x] **Banco de unas 50 preguntas** (22-11-2026: 48, `herramientas/asistente/banco.json`; 63 con 15 «plantear» reservadas para medir los usos, §6) con su respuesta esperada y la sección que debe citar: un tercio de dudas
  conceptuales, un tercio de «dónde está / qué necesito antes» y un tercio de «cómo planteo este problema con las
  librerías». Incluir preguntas que el libro NO responde (debe decirlo) y peticiones de solución de ejercicios
  (debe negarse a dar la solución completa).
- [x] Medir (acierto con intervalo de Wilson) y que la sección citada sea la correcta: `evaluar.mjs` (22-11-2026). Primera
  evaluación, gemma4:26b del llm.toml: 47 de 48 respuestas pasan la comprobación automática (el fallo, un tiempo de espera
  de LLAMUS); cita lo esperado en 30 de 38; se niega a dar soluciones y orienta (3/3); dice cuándo el libro no trata algo y
  aprovecha lo poco que hay (3/3); unos 20 s por respuesta. Corregido tras revisarlas: no mencionar las reglas, citar los
  capítulos por su nombre. Respuestas en `herramientas/asistente/evaluacion/gemma4-26b.json`.
  Segunda evaluación (23-11-2026, banco de 63, índice con los usos): 62 de 63 (IC 92-100 %), cita lo esperado en 48 de 49,
  soluciones 3/3, fuera del libro 3/3, unos 30 s por respuesta; el fallo (p22, Vickrey) es de la búsqueda, no del modelo.
  Respuestas en `herramientas/asistente/evaluacion/gemma4-26b-usos.json`.
- [x] Grabar las respuestas del motor 3 con `ModeloGrabado` para poder repetir la evaluación sin LLAMUS.
  (25-12-2026, al repasar) Sin `ModeloGrabado`: `evaluar.mjs` guarda cada respuesta en `evaluacion/<etiqueta>.json` (en IA), y
  con ellas se revisa y se compara (`comparar.jl`) sin volver a pedirlas. Si cambian las instrucciones, hay que pedirlas otra vez.

## 8. Fases

1. [x] **Fase 1. Índice estático y motor 1** (sin modelo). HECHA el 22-11-2026: `herramientas/asistente/indice.py` → `md/asistente_indice.js`
   (3955 documentos: 732 conceptos con resumen y requisitos, 2086 trozos de secciones, 800 funciones, 280 ejercicios y 57 proyectos sin
   pistas; ~2,9 MB, se descarga al abrir el asistente) y `md/asistente.js` + `.css` (BM25 en el navegador, menos de 10 ms por pregunta;
   resultados en cuatro grupos con enlaces; `#pregunta=…` en la URL). Búsqueda léxica: de momento basta (ver §6).
   - `herramientas/asistente/indice.jl` (o `.py`): genera el índice desde secciones, resúmenes, conceptos, ayuda y
     enunciados; se regenera solo cuando cambian las huellas (llamarlo desde `actualizar_mapa.py` o desde el panel).
   - `md/asistente.js`: panel, búsqueda léxica y resultados con enlaces.
   - Tarea en el panel y entrada en `herramientas/README.md`.
2. [x] **Fase 2. Motor 3 (servidor del libro con LLAMUS)** y banco de preguntas. HECHA el 22-11-2026: `POST /api/preguntar`
   (`Julia/Servidor/src/asistente.jl`; instrucciones con la política del libro), botón «✍ Redactar una respuesta» en el panel
   cuando el servidor tiene modelo (citas [n] enlazadas, fórmulas con MathJax), banco `herramientas/asistente/banco.json`
   (48 preguntas) y `herramientas/asistente/evaluar.mjs`. Resultados con gemma4:26b en §7.
   - `POST /api/preguntar` en `ServidorLibro.jl`, con el prompt, las reglas de §5 y la respuesta en JSON
     (texto + citas).
   - Evaluación (§7) y ajuste del prompt.
3. [x] **Fase 3. Motor 2 (el modelo del lector)**, unos 2 días, tras comprobar CORS (§6).
   (25-12-2026, al repasar) Hecha de otra forma el 11-12-2026 (`PLAN.md` §6): el lector configura su modelo en el servidor del códice
   (`/configurar-modelo`), sin dejar la clave en el navegador; y sin servidor, «Copiar para un chat». Lo de abajo es la idea
   de entonces; el aviso de modelo pequeño no se hizo.
   - Configuración en el panel de chat (URL, modelo, clave), guardada solo en el navegador.
   - Aviso de modelo pequeño.
- [x] **«🛟 ¿Por qué falla?»** (22-11-2026): bajo el error de un bloque ejecutable, si el servidor tiene modelo. `md/ejecutable.js`
   manda el código, el error y la ayuda de las funciones de las librerías que aparecen en ellos (de `ayuda_julia.js`, hasta 6) a
   `POST /api/explicar` (`Asistente.explicar_error`): qué significa el error, qué línea lo provoca y el cambio mínimo, citando la
   ayuda [n]. Probado con gemma4:26b (20-36 s): argumentos de `astar` y de `knn` en otro orden, índice 0.
4. [x] **Fase 4 (opcional)**: contexto de la página y modo «plantear un problema», que conoce los itinerarios del
   mapa y propone uno. HECHO (23-11-2026), sin modelo:
   - Del asistente al mapa: cada concepto de los resultados enlaza a «🧭 Itinerario para llegar aquí» (`Mapa/curso.html#o=id`,
     con su tamaño precalculado en el índice: campos `id` e `it` = [conceptos, capítulos], sin los recomendables, como el
     mapa por defecto); los 30 itinerarios del catálogo son documentos del índice (tipo `i`, grupo «Itinerarios»); si la
     pregunta pide un camino («qué necesito para…», «por dónde empiezo…») y NOMBRA un concepto, su itinerario sale destacado.
   - Preguntar sobre un trozo: al seleccionar texto (4-600 caracteres) aparece «Pregunta sobre esto»; el panel muestra el
     fragmento, la duda es opcional, la sección donde está pesa más en la búsqueda y al modelo se le dice de dónde sale.

5. [x] **El asistente como caso de estudio** (23-11-2026): sección «Un caso completo: el asistente de este libro» al final de
   «Límites y evaluación» del capítulo de Agentes basados en LLM (documentos, BM25 [@robertson2009], generar con citas, la
   política garantizada por el índice, los usos como ampliación de documentos [{@nogueira2019}], preguntas reservadas y
   comparación por parejas con la prueba de los signos) y proyecto «Un asistente para las librerías del libro»
   (`#proy-asistente-librerias`, tras el de la biblioteca). SI CAMBIAN LOS NÚMEROS del banco, actualizar la tabla de esa sección.

6. [x] **Fase 5. Preguntas de autoevaluación por sección** (propuesta el 23-11-2026; piloto con Procesos de Decisión de Markov).
   - **Objetivos**: que el lector compruebe si ha entendido una sección antes de seguir (2-3 preguntas al final, respuesta
     inmediata y por qué); que cada fallo le devuelva al párrafo o concepto que debe repasar (diagnóstico, no nota); que
     funcione SIN modelo ni servidor en la web publicada (el LLM solo genera, en la copia del autor); que nada se publique
     sin la revisión del autor; y, después, aprovecharlas en el mapa, los cursos de itinerario y el asistente.
   - **Generación** (`herramientas/asistente/autoevaluacion.jl`, como `resumenes.jl`: una petición por sección, a prueba
     de cortes, con la huella del texto → «desfasada» si cambia): entrada = texto de la sección + conceptos del mapa que
     trata + firmas de la librería del capítulo + enunciados de sus ejercicios (para NO repetirlos); salida por pregunta =
     tipo (opción múltiple, numérica, ¿qué devuelve este código?), nivel (recordar/aplicar/analizar), enunciado, opciones
     con distractores de errores típicos, correcta, explicación general y de cada opción errónea, conceptos y ancla.
   - **Comprobación automática**: las numéricas y de código se EJECUTAN con la librería del libro (si no coincide, una
     ronda de reparación con el error o el valor obtenido; si sigue mal, «fallo»); las de opción múltiple las responde un
     segundo modelo sin ver la solución (si discrepa o ve dos opciones defendibles, «dudosa»).
   - **Revisión** en el panel (página «Autoevaluación»): aceptar, editar, quitar; marca `revisado`. Registro (sin publicar)
     `herramientas/asistente/preguntas/<carpeta>.json`; borrador `.js` para verlo en la página en modo autor.
   - **En la página**: `md/autoevaluacion.js` (+ `.css`, lo carga `tema.js`) lee `Temas/<carpeta>/index.preguntas.js`
     (solo las revisadas) y pone al final de cada sección un recuadro plegable «¿Lo has entendido?»; progreso en
     localStorage, solo en el navegador del lector.
   - Decisiones (provisionales, a confirmar tras el piloto):
     - [x] Granularidad: por sección `###` (y `##` con texto propio), con al menos 150 palabras; ni la introducción del capítulo
       ni Resumen/Referencias.
     - [x] Tipos: prioridad a los comprobables (numéricas y de código) cuando la sección tiene cálculo.
     - [x] Solo se publica lo revisado (lo no revisado solo se ve en modo autor: `?autor`).
     - [x] Modelo: DeepSeek V4.1 Flash para generar; gemma4:31b como segunda opinión.
     - [x] Tras el piloto: cuántas sobreviven a la comprobación y cuánto cuesta revisarlas → generalizar o no. GENERALIZADO
       (23/24-11-2026): los 23 capítulos salvo Presentación e Historia (sus preguntas serían de fechas y nombres), en
       cadena (unos 45 min por capítulo; dos cortes de red, retomados sin perder nada). TOTAL: 913 generadas, 10 quitadas
       por el autor, 903 revisadas y publicadas; la comprobación automática dio 888 bien, 10 dudosas y 5 fallos (los
       fallos y dudosas, todos revisados: corregidos, aceptados o quitados). Arreglos del comprobador por el camino:
       librerías que son módulo (PL, NN: `using`, con invokelatest), librerías que cargan otras (`include` en el módulo),
       ejercicios buscados por palabras, más formas de leer la letra del juez.
   - **PILOTO HECHO (23-11-2026), Procesos de Decisión de Markov**: 16 secciones, 44 preguntas (20 de opción, 15 numéricas,
     9 de código; 24 «aplicar», 19 «analizar», 1 «recordar»), en unos 70 minutos (2-9 min por sección: DeepSeek piensa mucho
     antes de responder, por eso el límite de espera del generador es de 15 min). Comprobación automática: 42 bien, 1 dudosa
     (programa lineal: el juez la ve poco apoyada en el texto, pero es buena) y 1 fallo (cuenta los estados de una rejilla 3×3
     y olvida el estado `:fin`: 10, no 9); 4 las reparó el modelo tras ejecutar su código (3 bien). La correcta, repartida
     entre A-D (se barajan). REVISADAS por el autor el mismo día: 43 publicadas y la del fallo quitada. FALTA: decidir si
     se generaliza a los demás capítulos.
     - [x] Integración con el mapa («compruébalo»), los cursos de itinerario («Antes de seguir») y el asistente («ponme a prueba»).
       CURSOS DE ITINERARIO HECHO (24-11-2026): `Mapa/curso.js` marca los sitios (`.autoeval-sitio` tras cada sección
       completa, con sus anclas; `.autoeval-concepto` en cada concepto de «Antes de seguir») y `md/autoevaluacion.js`
       los rellena cargando las preguntas revisadas de cada capítulo (una vez, en cola: todas usan la misma variable
       global): «¿Lo has entendido?» con las de las secciones (y subsecciones) que se estudian, que remite al principio
       de la sección en el propio curso, y «¿Lo recuerdas?» con hasta 2 preguntas del concepto (primero «recordar» y
       «aplicar»), que remite a su capítulo. El progreso es el mismo que en el capítulo (localStorage por capítulo).
       MAPA HECHO (24-11-2026): la ficha de un concepto (pestaña Concepto) lleva, tras «Dónde se explica» y «Fuentes»,
       un «¿Lo entiendes?» plegado con hasta 3 preguntas del concepto (de su capítulo; si hay más, enlace a él). El mapa
       sigue siendo genérico: lo pone solo si la página carga `md/autoevaluacion.js`, que ofrece
       `LibroAutoevaluacion.ponerConcepto(contenedor, pagina, id, max)`. ASISTENTE HECHO (24-11-2026): si la pregunta pide
       ponerse a prueba («ponme a prueba sobre…», «pregúntame…», «examíname de…»: `INTENCION_PRUEBA` en `md/asistente.js`),
       un recuadro «Ponte a prueba: X» abierto arriba con hasta 5 preguntas del concepto que nombra (o el primero
       encontrado), y después los resultados de siempre. Las preguntas NO van en el índice de búsqueda (no hace falta y
       así no se revelan las respuestas). Integración COMPLETA.

7. [~] **Fase 6. El mapa de conceptos como contexto del modelo** (propuesta el 26-11-2026; una especie de «GraphRAG» ligero).
   PRIMERA VERSIÓN HECHA (26-11-2026), con las piezas 1, 2 y 4:
   - Índice (`herramientas/asistente/indice.jl`): cada concepto lleva `rqi` = [[id, por qué], …], sus requisitos
     necesarios. El índice pasa de 3,2 a 3,3 MB.
   - Página (`md/asistente.js`, núcleo): `conceptosNombrados(res, pregunta, max)` busca los conceptos que la pregunta
     nombra (nombre o alias con palabras completas, entre los 60 mejores resultados). Si dos se solapan en el texto, gana
     el más largo. Una coincidencia de UNA palabra solo cuenta si el concepto está entre los 12 primeros: «una
     consistente» anclaba un concepto de CSP en una pregunta sobre heurísticas. `fragmentosConMapa(b, res, pregunta,
     max)` pone delante, de cada concepto nombrado (2 como mucho), su ficha, la sección donde se explica (su trozo mejor
     puntuado o el primero) y un fragmento «Mapa de conceptos: requisitos de X», tipo `m`, que enlaza a
     `Mapa/index.html#c=id`. Ese fragmento lleva hasta 6 requisitos, cada uno con su capítulo, el porqué y una
     descripción breve. Detrás van los mejores resultados de la búsqueda, hasta 8. Sin conceptos nombrados, la selección
     es la de antes. «✍ Redactar» lo usa.
   - Servidor (`Julia/Servidor/src/asistente.jl`): regla 9 de las instrucciones, sobre los fragmentos del mapa (usarlos
     y citarlos en preguntas de requisitos, orden o relación; no deducir relaciones que no estén en ellos).
   - Banco: 12 preguntas `estructura` (e01-e12) con `requisitos` = los nombres que debe traer el mapa. `evaluar.mjs`
     usa la selección nueva y, con `--sin-mapa`, la de antes. Mide si el mapa trae los requisitos y, con modelo, qué parte
     de ellos nombra la respuesta y si cita el mapa.
   - BÚSQUEDA (sin modelo), 72 preguntas con algo esperado: en los 3 primeros, 58 con mapa y 58 sin él; entre los 8, 61
     y 61. El mapa trae todos los requisitos esperados en 12 de 12. Por pregunta, 12 suben al primer puesto (la ficha
     del concepto nombrado va delante) y 1 baja: p19, donde «modelo de lenguaje» ancla un concepto genérico y RAG pasa
     del 1.º al 4.º puesto.
   - RESPUESTAS con modelo (26-11-2026), con y sin mapa, en `evaluacion/fase6-*.json`.
     - Comprobación automática: con gemma4:26b, 74/75 con mapa y 75/75 sin él; con DeepSeek V4.1 Flash, 74/75 y 74/75.
       Los fallos son del comprobador, no de las respuestas: «no se encuentra en el libro» no estaba en el patrón (ya
       está) y un intervalo «[0, 1]» se tomaba por una cita.
     - Estructurales: la respuesta nombra de media el 89 % de los requisitos esperados con mapa y el 72 % sin él (gemma);
       con DeepSeek, el 100 % y el 83 %. Con mapa, las 12 citan el fragmento del mapa.
     - JUEZ (`herramientas/asistente/comparar.jl`, nuevo). gpt-oss:120b compara las dos respuestas de cada pregunta en
       los dos órdenes; una victoria solo cuenta si coinciden, y se aplica la prueba de los signos.
       - gemma, estructurales (12): gana con mapa 9, sin mapa 1, empates 2 (p = 0,021).
       - gemma, todo el banco (75): 30 / 22 / 23 (p = 0,33); en concepto, donde, plantear, fuera y solución no hay
         diferencia. Las 3 de solución no nombran conceptos, así que el mapa no interviene y la diferencia es ruido.
       - Sesgo de posición: el juez cambia de veredicto según el orden en 22 de los 23 empates.
     - DeepSeek V4.1 Flash con el juez:
       - estructurales: 5 / 0 / 7 (p = 0,063);
       - «donde»: 9 / 0 / 6 (p = 0,004);
       - total: 23 / 15 / 37 (p = 0,26);
       - plantear: 5 / 12 / 8.
     - LO DECISIVO es separar las preguntas en las que el mapa interviene (47: nombran un concepto) de las demás (28).
       En estas últimas el modelo recibe los mismos fragmentos en las dos versiones, y aun así el juez da ganador en
       21 (gemma) y 15 (DeepSeek), repartidos casi a partes iguales: es el ruido de generar y juzgar dos veces (una
       prueba A/A, que sirve de grupo de control).
       - Donde interviene: gemma 21 / 10 / 16 y DeepSeek 17 / 6 / 24; con los dos modelos juntos, 38 frente a 16
         (p ≈ 0,004).
       - En las estructurales, con los dos juntos, 14 frente a 1 (p ≈ 0,001).
       - En las de plantear en las que interviene, peor: 2 frente a 6, pocas para concluir. Un concepto general
         nombrado en la pregunta («modelo de lenguaje», p19) desplaza fragmentos más útiles.
       - Escrito en el capítulo de Agentes basados en LLM, «Un caso completo: el asistente de este libro» (apartado
         «El mapa como contexto», con tabla y dos lecciones nuevas).
     - SIGUIENTE (abierto):
       - [ ] No anclar conceptos demasiado generales en las preguntas de plantear: un límite por el número de
         dependientes o de apariciones del concepto, o anclar solo si la ficha del concepto está entre los primeros
         resultados de la búsqueda. Se mediría con las mismas preguntas.
       - [~] Piezas 3 (relación entre dos conceptos) y 5 (dónde está el lector).
         (25-12-2026, al repasar) La 5, hecha en «Explícame esto» (el orden de lectura y el curso del lector, `PLAN.md` §6), no en las
         preguntas sueltas. La 3, sin hacer.
   - **Lo que hay hoy**: el mapa entra en la respuesta redactada SOLO como documentos sueltos de la búsqueda. Si un
     concepto queda entre los 8 mejores resultados de BM25, el modelo recibe su descripción, su resumen de nivel 2, los
     NOMBRES de sus requisitos necesarios y sus usos (`fragmentosPara` en `md/asistente.js`). No se siguen las aristas
     del grafo. Tampoco se usan el `por_que` y la fuerza de cada requisito, los dependientes, las apariciones ni la
     sección donde se explica. Las descripciones son cortas y suelen perder en BM25 frente a los trozos de sección. Las
     preguntas «estructurales» («¿qué necesito antes de X?», «¿qué relación hay entre X e Y?», «¿por qué este capítulo
     usa X?») tienen respuesta exacta en el grafo, pero al modelo solo le llega texto.
   - **Objetivo**: que el modelo reciba, junto a los fragmentos, la ESTRUCTURA del mapa que toca a la pregunta, con
     pocos tokens. Así podrá explicar relaciones y requisitos apoyándose en hechos comprobados del mapa, no deducidos del
     texto.
   - **Piezas propuestas**:
     1. *Anclar la pregunta en conceptos*: detectar los conceptos que nombra (por nombre y alias, aparte de BM25), para
        que entren siempre.
     2. *Ampliar por el grafo, con límite*: de cada concepto anclado, sus requisitos necesarios directos con descripción
        y `por_que`, y quizá uno o dos dependientes. Se mandan en un bloque compacto aparte («Mapa de conceptos:
        Q-learning —necesita→ MDP: porque…»), citable como los fragmentos.
     3. *Relacionar dos conceptos*: si la pregunta nombra dos, el camino entre ellos en el grafo o su requisito común
        (el cálculo de `Mapa/itinerario.js` ya sirve de base).
     4. *La definición primero*: del concepto anclado, la sección donde se explica (`definido_en`) entra siempre como
        fragmento, no solo su descripción.
     5. *Dónde está el lector*: si pregunta por algo que se explica en un capítulo POSTERIOR al que lee, decirlo (norma de
        las dependencias hacia delante). Si la respuesta da por sabidos requisitos de otros capítulos, que el modelo
        sepa que existe su itinerario (el enlace ya está en la interfaz) y lo proponga.
   - Decisiones:
     - [x] Qué piezas entran en la primera versión: 1, 2 y 4 (26-11-2026). La 3 y la 5, después, si la evaluación lo
       justifica.
     - [x] Cuánto se amplía (26-11-2026): solo los requisitos NECESARIOS DIRECTOS, sin dependientes ni recomendables; 2
       conceptos nombrados como mucho y 6 requisitos por concepto; un fragmento del mapa por concepto, para que quepa en
       los 1500 caracteres por fragmento del servidor.
     - [x] Dónde se calcula: (b), con las aristas en el índice (26-11-2026). Las opciones que se barajaron: (a) En el navegador, cargando `Mapa/conceptos.js` (~800 KB, que se suma a los 3,2 MB del
       índice) al abrir el asistente. (b) En el navegador, con solo las aristas en el índice: añadir a cada concepto los
       `id` de sus requisitos con su `por_que`, y los dependientes; pesa menos y no carga otro fichero. (c) En el
       servidor del libro (`asistente.jl` leyendo `Mapa/conceptos.json`): la web publicada no cambia, pero el motor 2
       (el modelo del lector) no lo tendría. Propuesta: (b).
     - [x] Cómo se presenta al modelo: como fragmentos más, numerados [n] y citables, que enlazan a la ficha del concepto
       en el mapa (26-11-2026).
     - [x] Cómo se detectan los conceptos de la pregunta: por coincidencia de nombre o alias normalizados, con la regla
       de una palabra (26-11-2026). Sin conceptos nombrados no se añade nada: no se toma el mejor concepto de la búsqueda
       como respaldo.
     - [ ] Si se toca el motor 1 (sin modelo). Por ejemplo, para «qué relación hay entre X e Y», mostrar el camino del
       grafo en los resultados, sin redactar nada.
   - **Evaluación antes de decidir**: añadir al banco (`herramientas/asistente/banco.json`) unas 10-15 preguntas
     estructurales (requisitos, relaciones entre dos conceptos, por qué un capítulo usa algo de otro), con la respuesta
     esperada sacada del mapa. Con las 63 de ahora la mejora apenas se notaría. Comparar con y sin el bloque del mapa
     usando `evaluar.mjs` y la comparación por parejas con la prueba de los signos de §7. SI CAMBIAN LOS NÚMEROS del
     banco, actualizar la tabla de la sección del caso de estudio (punto 5).

## 9. Mantenimiento

- El índice depende del texto: regenerarlo cuando cambien las huellas de las secciones (como los resúmenes).
- Cambiar el prompt cambia las respuestas grabadas: regrabar el banco de preguntas del motor 3.
- Al añadir un capítulo o una librería, el índice los recoge solo si están en el mapa y en la ayuda.

## 10. Riesgos

- **Alucinaciones**: mitigadas por las citas obligatorias, la comprobación de funciones contra la ayuda y la
  evaluación; nunca eliminadas del todo. El panel debe decirlo.
- **Uso como «solucionador» de ejercicios**: la política de §5 lo limita, pero con el motor 2 el lector puede
  saltársela (es su modelo); no es un sistema de control, es una ayuda.
- **Dependencia de terceros** en el motor 2 (cambios de API, CORS): por eso el motor 1 debe ser útil por sí solo.
