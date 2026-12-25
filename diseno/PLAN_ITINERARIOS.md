# Itinerarios a partir del mapa de conceptos (planificación)

Documento de trabajo para madurar la **segunda fase del mapa de conceptos** (`Mapa/`): no es un diseño final.
Las decisiones abiertas van como casillas: `[ ]` abierta, `[~]` en estudio, `[x]` decidida (con la decisión
y la fecha). Al cerrar una, anotarla aquí y, si afecta al código, en `CLAUDE.md`.

## 0. Razón de ser: un libro, varios cursos (17-11-2026)

El material es un **libro online compartido** (temas, librerías de Julia, prácticas, ejercicios, proyectos y mapa) sobre el que se fundamentan **cursos como itinerarios**. Un curso concreto (IAIC, SVRAI...) no es una copia del material: es una selección y un orden sobre el libro, más su capa propia (portada, profesores, horarios, calendario, evaluación). Los itinerarios de este documento son, por tanto, el mecanismo central del proyecto, no un añadido: tanto los que fija un profesor para su asignatura como los que elige un alumno.

Consecuencias para el diseño:
- [x] **Separar las dos capas** (hecho el 17-11-2026, ver `Cursos/README.md`): portada del libro + `Cursos/<id>/` por curso, registro `Cursos/cursos.json` y manifiesto `libro.json` (API estática, en git), libro vivo con etiqueta de git por curso académico. Antes: una portada del LIBRO (temario completo, recursos, mapa) y una página por CURSO (su itinerario sobre el mapa, su información práctica). Hoy la portada mezcla ambas, y la barra superior, algunos textos de los temas, el paquete de prácticas y el servidor llevan el nombre de IAIC (lista completa en `PROPUESTA_LIBRO.md`, «Razón de ser»).
- [x] **Un curso = un fichero de datos**: hecho para itinerarios por TEMAS (`Cursos/<id>/curso.json`, que `md/cursos.js` convierte en el itinerario de la página del curso). Falta: itinerarios por CONCEPTOS (objetivos del mapa, qué se resume), que es la fase 2 de este documento.
  (25-12-2026, al repasar) Hecho: un curso va por capítulos, con secciones excluidas (`PLAN.md` §4), y recomienda itinerarios del
  catálogo, por conceptos (`itinerarios` en su `curso.json`).
- [x] El **nombre del libro** no debe ser el de ninguna asignatura (propuesta: *IA sin cajas negras*).
  (14-12-2026, al repasar) El libro es *Inteligencia Artificial en Julia*, que no es el nombre de ninguna asignatura.

## 1. Objetivo

Un alumno o un tutor elige en el mapa unos **conceptos objetivo** (un itinerario). El sistema genera un
**curso completo** para ese itinerario:

- los **contenidos pedidos**, tomados del temario;
- las **zonas intermedias resumidas** que permiten pasar de unos a otros sin estudiar temas enteros;
- **secciones dinámicas** que permiten leer el itinerario como un todo: introducción, hilo conductor, transiciones
  y cierre.

El temario completo es demasiado extenso para un solo cuatrimestre: los itinerarios permiten recorridos parciales
coherentes. A largo plazo, la idea debe servir para **cualquier curso** (computación, matemáticas...), así que el
motor no debe saber nada de IA: todo lo propio del curso va en los datos.

## 2. Idea central: precalcular por concepto, no por itinerario

Los itinerarios posibles son combinaciones de conceptos: prepararlos todos es inviable. Pero casi todo lo que
necesita un itinerario depende de **piezas finitas** que sí se pueden preparar (y revisar) una vez:

| Pieza | Depende de | Cantidad aprox. | Cómo se obtiene |
|---|---|---|---|
| Orden de estudio; qué se estudia y qué se resume | el grafo | — | algoritmo (el mapa ya calcula el cierre de requisitos y el orden) |
| Contenido pedido | cada sección del temario | ~250 secciones | ya existe: se reutiliza tal cual |
| Resumen de un requisito que no se estudia entero | cada concepto | 463 × 2 niveles | LLM fuerte, una vez, **revisado por el profesor** |
| Puente entre dos conceptos consecutivos | cada arista | 890 (solo las que se usen) | LLM, guardado y reutilizado; semilla: el `por_que` del requisito |
| Introducción, hilo conductor y cierre | el itinerario entero | 1 por itinerario | LLM ligero, al vuelo, con caché |

Consecuencia: el **contenido técnico** (resúmenes y puentes) está acotado, se puede precalcular y revisar; al LLM
ligero solo le queda el *pegamento* de cada itinerario, textos cortos y de bajo riesgo apoyados en piezas validadas.

Niveles de resumen de un concepto (propuesta):
1. **Una frase**: qué es (ya existe: `descripcion` en `conceptos.json`).
2. **Lo mínimo para usarlo**: un párrafo o dos, con la definición, la notación que se usará después y, si hace
   falta, un ejemplo; con enlace a la sección completa.
3. **Completo**: la sección original.

## 3. Arquitectura en tres capas

1. **Determinista (el grafo)**: objetivos → cierre de requisitos → orden topológico (con las unidades como
   desempate) → clasificación de cada concepto en *se estudia completo* / *se resume* (la "frontera") / *no entra*.
   El criterio de la frontera es una decisión abierta (ver §6).
2. **Precalculado y revisado**: resúmenes por concepto (nivel 2) y puentes por arista. Se guardan junto al mapa
   (p. ej. `Mapa/resumenes.json`, `Mapa/puentes.json`) y se regeneran solo si cambia la sección de origen.
3. **Generado y en caché**: introducción, hilo conductor, transiciones entre bloques y cierre. El LLM recibe datos
   **estructurados** y devuelve secciones con un **esquema fijo**. Regla dura: no afirmar nada técnico que no esté
   en la entrada.

El resultado: una **página markdeep montada** con las piezas, con el mismo aspecto que el resto del curso
(y, si se puede, con sus bloques ejecutables).

## 4. Problemas conocidos

- [x] **Bloques `live` encadenados.** Los bloques de una página comparten sesión: el código de una sección suelta
  puede usar variables definidas en bloques anteriores. Opciones: registrar qué bloques necesita cada bloque
  (análisis de símbolos definidos/usados), o que cada sección extraída arrastre un *bloque de preparación*.
  (14-12-2026, al repasar) Decidido: en el curso de un itinerario los bloques ejecutables salen como código para leer, sin sesión (Mapa/curso.js); para ejecutarlos, el enlace a su capítulo.
- [x] **Referencias internas rotas.** `[[#etiq]]`, notas numeradas, "como vimos en la sección anterior",
  "en el bloque anterior"... fuera de su página. Hay que resolverlas al montar (enlace a la página original) o
  reescribirlas.
  (14-12-2026, al repasar) Hecho: curso.js marca `[[#etiq]]` y `\eqref` y los resuelve al final, con enlace a la página original si el bloque no viene.
- [x] **Granularidad.** El mapa es de conceptos; el texto, de secciones (una sección explica varios conceptos).
  ¿Se incluye la sección entera (entra algo de más) o se recorta?
  (14-12-2026, al repasar) Decidido: la sección entera (con sus subsecciones); los conceptos que solo hacen falta de paso, «en resumen».
- [x] **Calidad del LLM ligero.** Fiable para conectar y resumir lo que se le da; poco fiable si tiene que explicar
  desde cero. Por eso la capa 2 se hace con un modelo fuerte y se revisa.
  (14-12-2026, al repasar) Decidido: resúmenes y pegamento, con un modelo fuerte (en los libros del autor, Claude) y revisados en la bandeja.
- [x] **Dependencias hacia delante** (secciones `!!!avanzado`): en un itinerario el orden puede invertirse; el
  montaje debe usar el orden del itinerario, no el del temario.
  (14-12-2026, al repasar) Hecho: el curso usa el orden de estudio del itinerario, no el del temario.
- [x] **Mantenimiento.** Si cambia una sección, sus resúmenes y puentes quedan desfasados: guardar con cada pieza
  una huella (hash) del texto de origen y avisar en `actualizar_mapa.py`.
  (14-12-2026, al repasar) Hecho: cada resumen, pegamento y propuesta guarda la huella del texto de origen y el panel avisa si cambia.

## 5. Datos que faltan en el mapa (fase 0)

- [x] Texto fuente de cada sección (extraído del markdeep por anclas), para dar contexto al LLM y montar la página.
  (14-12-2026, al repasar) Hecho: Mapa/secciones.json (el texto de cada sección, con su huella).
- [x] Dependencias entre bloques de código (ver §4).
  (14-12-2026, al repasar) Ya no hace falta: en el curso, los bloques no se ejecutan (ver §4).
- [x] Resúmenes de nivel 2 por concepto.
  (14-12-2026, al repasar) Hecho: Mapa/resumenes.json (herramientas/mapa/resumenes.jl).
- [ ] Ejercicios (`Compl/Ejercicios`, 187) y proyectos (`Julia/Proyectos`, 32) etiquetados con conceptos: el curso
  generado podría incluir sus ejercicios, y el mapa mostrarlos en el panel de cada concepto.
  (25-12-2026, al repasar) Sin hacer. Lo más cercano: las preguntas de autoevaluación, que sí llevan sus conceptos y salen en el mapa
  y en el curso generado, y el itinerario de los proyectos integradores (§12).
- [ ] Opcional: tiempo de estudio estimado por concepto o sección (para itinerarios con límite de horas).
  (25-12-2026, al repasar) Solo en los itinerarios entre códices: minutos por parada, según las palabras de sus secciones. Los de dentro de
  un códice no lo dicen.

## 6. Decisiones abiertas

- [x] **Quién genera y cuándo** (19-11-2026): (a), el profesor, sin conexión, con `herramientas/mapa/pegamento.jl`
  (LLM.jl + llm.toml); se guarda en `Mapa/pegamentos.json/.js` y el curso lo usa si existe. Opciones que había:
  (a) el tutor, sin conexión, para unos pocos itinerarios "oficiales";
  (b) el alumno, al vuelo (coste, claves de API, privacidad);
  (c) bajo demanda con caché: cada itinerario se genera la primera vez y se guarda.
- [x] **Qué modelo** (19-11-2026): **gemma4:31b** de LLAMUS, por defecto en `pegamento.jl` (`--modelo=` para otro).
  Tres rondas de evaluación frente a una referencia de Claude (`herramientas/mapa/evaluacion_pegamento/EVALUACION.md`):
  gemma4:26b inventaba relaciones (r1), se volvió fiable con los tramos en la entrada (r2) pero quedó burocrático;
  gemma4:31b con las instrucciones de la r3 (ejemplo de estilo) es fiable y con buen estilo. DeepSeek-V4.1-Flash, no
  disponible en LLAMUS al probarlo. Lo generado se revisa antes de publicarlo. Pequeño por API (barato, sigue bien el formato) frente a local tipo Ollama
  (gratis y privado, peor en español técnico). Depende de la evaluación (§7).
- [x] **Criterio de la frontera** (19-11-2026): COMPLETOS los objetivos y sus requisitos `necesario` directos; el resto
  de la cadena, en RESUMEN. El usuario lo cambia concepto a concepto en el panel de itinerario del mapa (marca
  «completo / resumen»). Está en `Mapa/itinerario.js` (lo usan el mapa y el curso).
- [x] **Qué incluye el "curso completo"**: solo teoría, o también ejercicios, proyectos y bloques ejecutables.
  (25-12-2026, al repasar) Así ha quedado: la teoría y las preguntas de autoevaluación; los bloques de código se ven, pero no se
  ejecutan (§4). Ejercicios y proyectos, si se etiquetan (§5).
- [x] **Formato del resultado** (19-11-2026): página markdeep montada EN EL NAVEGADOR con el estilo del libro
  (`Mapa/curso.html#o=…`): se puede compartir con el enlace e imprimir como PDF.
- [x] **Dónde vive** (19-11-2026): dentro de `Mapa/`: botón «📖 Ver como curso» del panel de itinerario. Una herramienta
  para fijar itinerarios «oficiales» como páginas estáticas, si hace falta, más adelante.

## 7. Evaluación antes de decidir

1. Elegir 4-5 itinerarios de prueba muy distintos, por ejemplo "solo redes neuronales", "de la lógica a la
   planificación", "de la búsqueda al aprendizaje por refuerzo", "lo mínimo para entender t-SNE".
2. Generar el pegamento con un modelo fuerte y con uno ligero, con el **mismo prompt** y los mismos datos.
3. Valorar con una rúbrica corta:
   - **fidelidad**: no inventa nada técnico;
   - **continuidad**: el itinerario se lee como un todo;
   - **longitud** adecuada;
   - **estilo** del curso.
4. Con eso, decidir qué piezas puede hacer el modelo ligero y cuáles no.

## 8. Diseño de los prompts (borrador)

Entrada estructurada (JSON), nunca texto libre:

- **Itinerario**: los objetivos y la lista ordenada de conceptos, cada uno con su nombre, su descripción, su
  clasificación (completo / resumen) y su unidad.
- **Relaciones**: para cada par consecutivo, el `por_que` de los requisitos que los unen.
- **Resúmenes** de los conceptos de la frontera (nivel 2, ya revisados).
- **Guía de estilo** del curso: español, registro, longitud máxima, notación (preactivación `z`, "satisfactible"...).

Salida con esquema fijo por tipo de sección: `introduccion`, `transicion(i → i+1)`, `recapitulacion(bloque)`,
`cierre`, cada una con un límite de palabras y la lista de conceptos que menciona (para poder validar que no se sale
de la entrada).

Prohibido: introducir conceptos que no estén en la entrada, dar definiciones nuevas, cambiar la notación.

## 9. Fases

- [x] **F0. Enriquecer los datos** (§5). HECHO (19-11-2026): el texto de cada sección, `Mapa/secciones.json/.js`
  (`herramientas/mapa/secciones.py`, lo llama `actualizar_mapa.py`; 435 secciones, «cuerpo» propio de cada una +
  huella). FALTA: resúmenes de nivel 2 (decidido: más adelante; mientras, la descripción de una frase), ejercicios y
  proyectos etiquetados, dependencias entre bloques de código.
  (25-12-2026, al repasar) Hechos los resúmenes y descartadas las dependencias (§5); los ejercicios etiquetados, como casilla en §5.
- [x] **F1. Ensamblador sin LLM** (19-11-2026, `Mapa/curso.html` + `curso.js` + `itinerario.js`; ver §11): itinerario → página con las secciones originales, los resúmenes precalculados y
  enlaces a las páginas originales. Ya es un curso usable, y sirve para ver los problemas de montaje (§4) sin
  depender de ningún modelo.
- [x] **F2. Pegamento generado** (capa 3) y evaluación de modelos (§7). EN CURSO (19-11-2026): `Mapa/plan_curso.js`
  (plan del curso, compartido por la página y Node), `herramientas/mapa/plan_curso.mjs` (entrada del LLM),
  `herramientas/mapa/pegamento.jl` (genera y guarda, una versión por modelo) y `curso.js` lo intercala marcado como
  «texto generado» (`&m=modelo` elige versión). Evaluación en tres rondas cerrada: modelo gemma4:31b (ver «Qué modelo»).
  Siguiente: generar el pegamento de los itinerarios «oficiales» que se quieran publicar y revisarlo.
  (25-12-2026, al repasar) Generado: en IA lo tienen los 41 itinerarios de su catálogo.
- [x] **F3. Generalización** a otros cursos: ampliar el esquema del JSON del mapa (resúmenes, puentes, ejercicios)
  y documentar cómo se construye el mapa de un curso nuevo (el proceso usado aquí está en
  `herramientas/mapa/README.md`).
  (14-12-2026, al repasar) Hecho: el motor del mapa es del sistema y vale para cualquier códice; el proceso, en herramientas/mapa/README.md.

## 10. Notas y referencias

- El mapa actual: `Mapa/` (motor genérico, `conceptos.json`), mantenimiento en `herramientas/mapa/`.
- El itinerario actual del mapa ya calcula objetivos → requisitos en orden (con o sin recomendables): es la capa 1.
- Tamaño de partida: 463 conceptos, 890 requisitos, 18 unidades.

## 11. F1 hecha: cómo se monta el curso (19-11-2026)

- **Entrada**: el enlace `Mapa/curso.html#o=objetivos[&r=1][&c=completos][&s=resumidos]` (lo da «📖 Ver como curso»).
- **Cálculo** (`Mapa/itinerario.js`, compartido con el mapa): cierre de requisitos, orden de estudio (Kahn con el
  orden del libro como desempate) y frontera.
- **Montaje** (`Mapa/curso.js`, escribe el markdeep antes de que lo dibuje markdeep con `md/tema.js`): introducción
  fija (cuántos conceptos y capítulos), «Cómo leer este curso», y en orden de estudio: los RESUMIDOS se acumulan en un
  recuadro «Antes de seguir» (descripción de una frase + enlace) que sale antes de la siguiente sección; cada concepto
  COMPLETO aporta su sección (una vez, aunque se expliquen varios en ella), con una línea de origen («Capítulo N · ver
  en el capítulo · aquí: conceptos»). Al final, «Capítulos de origen» y «Referencias» (21-11-2026: lo citado y las lecturas de los capítulos estudiados).
- **Granularidad** (§4, resuelto así): de una sección entran su texto propio y las subsecciones que no explican
  ningún concepto (ejemplos, código) o que explican alguno COMPLETO; las demás se nombran al final («En el capítulo,
  esta sección sigue con…»). Una subsección ya puesta antes se sustituye por un aviso.
- **Adaptación del texto** (§4): rutas de imágenes y enlaces rebasadas a `../Temas/<capítulo>/`; los bloques `live`
  pasan a ser solo de lectura (sin sesión; el aviso remite al capítulo); `[[#etiq]]` y `$\eqref{…}$` se mantienen si
  el bloque o la ecuación vienen en el curso y, si no, enlazan a su capítulo. Las notas al margen y la numeración de
  definiciones, figuras y códigos se rehacen solas (markdeep-plus) en la página del curso.
- **Pendiente para F2**: el pegamento con LLM (introducción, transiciones, cierre), los resúmenes de nivel 2 y, quizá,
  plegar el recuadro «Antes de seguir» cuando es muy largo (en itinerarios profundos reúne muchos conceptos básicos).

## 12. Catálogo de itinerarios propuestos (19-11-2026)

`Mapa/itinerarios.json`: los itinerarios preparados para ofrecerlos, con `id`, `titulo`, `descripcion`, `enlace` (lo que va
tras `curso.html#`) y, opcionalmente, `curso`. Se edita a mano: en MODO AUTOR (abrir el mapa con `?autor`; se recuerda en el
navegador), el botón «＋ Añadir al catálogo» de la pestaña Itinerario da la entrada lista para pegar. Los lectores no lo ven:
usan el catálogo, construyen su itinerario y lo comparten con su enlace (`Mapa/index.html#it=…`, «🔗 Copiar enlace»). `actualizar_mapa.py` lo valida (los conceptos existen, ids únicos) y escribe
`itinerarios.js`; el mapa lo muestra en la pestaña «Catálogo» (pulsar = cargarlo como itinerario actual; «📖 curso»);
`pegamento.jl --catalogo` genera el pegamento de los que aún no lo tienen. Empieza con los 5 itinerarios de prueba.
HECHO (21-11-2026): la página de un curso (`Cursos/<id>/`) recomienda itinerarios del catálogo con una lista `itinerarios` en su `curso.json` (no un campo `curso` en el catálogo: así un itinerario sirve a varios cursos).

PROYECTOS (21-11-2026): los 20 proyectos INTEGRADORES de `Julia/Proyectos` tienen su itinerario en el catálogo
(`"grupo": "proyectos"`; el proyecto lo enlaza en «*Antes de empezar:*» → `Mapa/curso.html#o=…`; el mapa los lista aparte,
«Para los proyectos»; el curso se titula «Para el proyecto «…»»; textos de enlace generados el 23-11, sin revisar).
- [ ] **¿Itinerario también para los proyectos NO integradores?** (38 de los 58; apuntado el 24-11-2026, para decidir más
  adelante). A favor: el mismo «Antes de empezar» en todos. En contra: muchos son de un solo capítulo, y su itinerario sería
  casi el capítulo entero; quizá solo para los que cruzan dos o más capítulos.
  (25-12-2026, al repasar) Sigue por decidir; es del códice de IA, no del sistema. Hoy su catálogo tiene 41 itinerarios, 30 de ellos
  para proyectos.

## 13. Resúmenes de nivel 2 (20-11-2026)

Decidido: los redacta **gemma4:31b** (21-11-2026: por defecto, **DeepSeek V4.1 Flash**, tras comparar 5 modelos en `herramientas/mapa/evaluacion_resumenes/EVALUACION.md`; gemma4:31b, de respaldo) (`herramientas/mapa/resumenes.jl`) a partir del TEXTO de la sección de cada concepto (una
petición por sección; 50-150 palabras; solo lo que dice el texto, con su notación) y los revisa el profesor en la página
Itinerarios del panel; **primero los que necesita el catálogo** (178 conceptos en 101 secciones); en el curso, un **«más»
desplegable** por concepto en «Antes de seguir» (si no hay resumen, solo la descripción de una frase). Se guardan en
`Mapa/resumenes.json` con la huella de la sección (desfasado si cambia). La herramienta es a prueba de cortes de LLAMUS: guarda
cada sección al terminarla, al relanzarla sigue donde lo dejó, reintenta con esperas y se para si fallan 4 secciones seguidas.

