# Itinerarios que cruzan códices (24-12-2026)

Hechas las fases 1 (la pestaña Itinera de la biblioteca) y 2 (la barra en los códices); lo demás, por decidir tras usarlas. Casillas: `[ ]` por decidir, `[x]` decidido (con la fecha). Los itinerarios
DENTRO de un códice (el mapa, los cursos) están en `PLAN_ITINERARIOS.md` y no cambian.

## 1. La propuesta en breve

Un itinerario entre códices es una **lista corta de paradas escrita por una persona**. Cada parada está en un solo códice
y dice qué se lee allí, para qué, y cómo se pasa a la siguiente. El sistema **comprueba** la lista con el mapa común de
conceptos: qué se usa sin haberlo visto, qué se repite y cuánto se tarda.

Vive en la **biblioteca**, que es quien tiene las relaciones entre los códices. El lector lo recorre **en los propios
códices**: no se copia texto a ninguna parte.

## 2. Por qué escrito y no calculado

En un códice, el mapa calcula el itinerario a partir de los objetivos. Se ha probado lo mismo con el mapa común (1628
conceptos, 100 enlaces entre códices, 43 de ellos «mismo»), y no basta:

| Prueba | Resultado del cálculo |
|---|---|
| «Lógica para la IA», con preferencia por IA | 23 conceptos, todos de IA: no pasa por Lógica |
| La misma, con preferencia por Lógica | 20 conceptos, solo 6 de Lógica |
| «Causalidad», con preferencia por Inferencia Causal | 10 conceptos, todos de Inferencia Causal |
| «Lo que no se puede calcular» (Lógica y Computabilidad) | Dos bloques sin relación: Computabilidad no tiene ningún enlace |

El cálculo busca el camino más corto, y casi siempre cabe en un códice. La razón para cruzar (ver DPLL como lógica y luego
como búsqueda) es una decisión de quien enseña, y no está en el grafo.

| Opción | A favor | En contra |
|---|---|---|
| A. Lista de secciones a mano | Sencilla | Nadie avisa de lo que falta, ni de que una sección ha cambiado |
| B. Calculado | Sin trabajo | Lo de arriba: apenas cruza, y no explica por qué |
| **C. Paradas a mano, comprobadas con el mapa** (recomendada) | Tiene intención, y avisa de los huecos | Hay que escribirlas |

## 3. Un ejemplo con datos reales: «Lógica para la IA»

(El borrador de la propuesta. El publicado parte las paradas largas y añade lo que faltaba: 11 paradas, 3 h 45 min; «Del
dato a la causa», 7 paradas, 46 min.)

Nueve paradas, 28 secciones, unas 27 500 palabras: **unas 3 horas de lectura** (a 150 palabras por minuto, sin contar
ejercicios ni código). Los conceptos y las secciones existen hoy; los títulos y las frases son un borrador.

| | Parada | Códice | Se lee | Min | Por qué aquí |
|---|---|---|---|---|---|
| 1 | Decir las cosas con fórmulas | Lógica | Fórmulas, valoraciones, satisfactibilidad, consecuencia, formalización | 41 | Antes de razonar hay que saber qué se afirma |
| 2 | Que lo decida una máquina | Lógica | Formas normales, forma clausal, DPLL, cláusulas de Horn | 33 | La consecuencia se convierte en un cálculo |
| 3 | DPLL era una búsqueda | IA | CSP, búsqueda con *backtracking* | 30 | El mismo algoritmo, visto como búsqueda |
| 4 | Hablar de objetos y relaciones | Lógica | Lenguaje, fórmulas, interpretación y formalización en primer orden | 22 | Con proposiciones no se puede decir «todos» |
| 5 | Unificar | Lógica | Unificación | 10 | La pieza que falta para deducir con variables |
| 6 | Un programa que deduce | IA | Programación lógica, resolución SLD | 6 | Unificación y Horn, juntas: un pequeño Prolog |
| 7 | Un agente que razona | IA | Agentes lógicos, el mundo de Wumpus | 9 | La lógica decide qué hacer |
| 8 | Ordenar lo que se sabe | IA | Categorías, lógicas descriptivas, *tableaux* | 14 | Un lenguaje más pobre, para poder decidir siempre |
| 9 | Lógica para actuar | IA | STRIPS, planificación simbólica | 20 | Las acciones, como fórmulas que cambian |

**Lo que da la comprobación:**

- Encontró un hueco en el primer borrador: la parada 6 usaba las cláusulas de Horn sin haberlas visto. Lógica las explica,
  y se añadieron a la parada 2.
- Descartó una décima parada, «Aprender y razonar a la vez» (IA neurosimbólica): pedía 12 conceptos no vistos, casi todos
  de aprendizaje automático. Es otro itinerario.
- Quedan 12 conceptos que se usan sin haberse leído. Cinco están en la parada 4 (término, estructura, variables libres…).
  Para cada uno se decide: añadir su sección, o dejarlo como recordatorio con su enlace.

Un segundo candidato, **«Del dato a la causa»** (IA → Inferencia Causal), sale más corto: 4 paradas, 10 secciones, unos 35
minutos y 4 recordatorios.

## 4. Cómo se escribe

Un fichero por itinerario en la biblioteca, `portal/itinerarios/<id>.toml`:

```toml
titulo = "Lógica para la IA"
para   = "Quien va a estudiar IA y quiere saber de dónde sale su lógica"
trae   = "Nada: se empieza desde cero"

[[parada]]
codice    = "Lógica Informática"
titulo    = "Que lo decida una máquina"
porque    = "La consecuencia lógica se convierte en un cálculo."
conceptos = ["lp.clausula", "lp.fnc_fnd", "lp.forma_clausal", "lp.dpll", "lp.clausulas_horn"]

[[parada]]
codice    = "Inteligencia Artificial en Julia"
titulo    = "DPLL era una búsqueda"
porque    = "El mismo algoritmo, visto como una búsqueda con vuelta atrás."
conceptos = ["csp.csp", "csp.dpll_como_backtracking"]
```

- Se escriben **conceptos**, no direcciones: si una sección cambia de sitio, el enlace se rehace al generar la web. También
  se podrá poner una sección o un capítulo entero cuando no haya concepto.
- Al generar la web se comprueba cada itinerario. Un concepto que ya no existe se quita y se avisa: la web se rehace sola
  cada día, y un cambio en un códice no debe dejarla sin publicar. Lo que falta por ver, se explica más tarde o se repite es
  un aviso, y la persona que lo escribe decide: añadir la sección, o darlo por bueno con `recordar` u `otra_vez`.
- Todos los datos, en la cabecera de `portal/motor/itinerarios.jl`. Para escribirlos, sin hacer la web:
  `julia --project=Julia/Servidor portal/motor/generar.jl --itinerarios` (avisos, paradas, secciones y tiempos).
- Cuando dos códices explican lo mismo, cuenta como visto con leerlo en uno. Los «relacionado» no cuentan.

## 5. Cómo lo recorre el lector

**En la biblioteca**, una página por itinerario: para quién es, qué hay que traer sabido, el tiempo y las paradas en orden
con su porqué. Cada una, con los enlaces a sus secciones y los recordatorios. Se marcan las paradas hechas, y se guarda en
el navegador del lector.

**En el códice**, una barra fija al pie (`md/itinera.js`, del sistema):

    Codicarium | ↩ Lógica para la IA      Parada 4 de 11 · DPLL era una búsqueda ⌄      ← [Búsquedas con Backtracking →] ×

- En el menú de la parada, todas las demás, para saltar a cualquiera. Sigue ahí mientras el lector pasee por el códice.
- El enlace lleva solo el nombre del itinerario (`?ruta=logica-para-la-ia&parada=3&de=codicarium.eu`); el códice pide los
  datos a la biblioteca (`itinera-<id>.json`), y solo a una de las suyas (`[portal] bibliotecas`).
- Las paradas hechas viajan en los enlaces, porque la biblioteca y los códices no comparten lo que guarda el navegador.

**Descartado: la biblioteca como marco, con el códice en un iframe** (idea del autor, 24-12-2026). No tocaría los códices,
pero los navegadores separan lo que guarda una web dentro de otra: las notas, los subrayados y el avance del lector no
serían los mismos que al abrir el códice directamente. Además, la dirección no diría en qué sección se está. La barra se
dibuja fuera del cuerpo de la página y desde el primer instante, y a la vista hace de marco.

**Descartado por ahora**: montar una sola página con textos de varios códices, como hace un curso a medida. Se mezclarían
numeraciones, notaciones, macros y licencias, y se perdería el contexto de cada códice.

## 6. Fases

1. (Hecha el 24-12-2026) **Itinerarios en la biblioteca**: el formato, la comprobación, la página de cada uno, su lista y los dos primeros. Solo
   cambia `portal/`; no hay que propagar nada.
2. (Hecha el 24-12-2026) **La barra en los códices**: cambio del sistema, propagado a los siete y con sus webs publicadas.
3. **Escribirlos desde el Scriptorium**: una página para elegir conceptos y ver los avisos al momento, con un modelo que
   proponga paradas (la persona acepta o no). Solo si con dos o tres itinerarios se ve que el fichero a mano no basta.
4. **«Cómo llegar hasta aquí»**, calculado, desde un concepto de Index rerum. Solo si el uso lo pide.

Ahora toca usarlas, y decidir entonces las demás. El itinerario de Computabilidad necesita algo antes: revisar sus
conceptos comunes en el Scriptorium, donde aún no ha entrado.

## 7. Riesgos

- **Cada códice tiene su notación.** El porqué de la parada puede avisarlo («aquí las cláusulas se escriben como
  conjuntos»). El sistema no lo detecta.
- **Las paradas son desiguales** (de 6 a 41 minutos). Conviene mostrar el tiempo de cada una y partir las largas.
- **Faltan enlaces «mismo»**, y entonces la comprobación avisa de más. Es también una forma de encontrarlos. (25-12-2026) Con
  los de Teoría de la Computabilidad y más de Fractales, 46 «mismo» y 91 «relacionado». Al revés también pasa: un «mismo» nuevo puede
  avisar de una repetición que es a propósito; se dice en la parada con `otra_vez`.
- **Un códice ajeno puede cambiar o desaparecer.** Se ve al regenerar la web, no antes.

## 8. Decisiones

- [x] (24-12-2026) **Formato**: paradas a mano, comprobadas con el mapa (opción C).
- [x] (24-12-2026) **Dónde se ven**: en una pestaña propia, **Itinera** («caminos entre códices»); «Sigue un camino», en la portada, enlaza a ella.
- [x] (24-12-2026) **Los primeros**: «Lógica para la IA» y «Del dato a la causa».
- [x] (24-12-2026) **Siete más**, para que haya dónde elegir: «Muchos haciendo poco», «El azar que dibuja», «Lo que ningún programa
  puede hacer», «Sudokus y reinas», «Cooperar o traicionar», «El mundo es un pañuelo» y «Reglas diminutas, mundos enormes». Entre todos
  pasan por los seis códices. Al escribirlos se vio que recordar la cadena entera de requisitos daba listas de decenas: ahora se dicen
  solo los directos.
- [x] (25-12-2026) **Cinco que pasan por «Probabilidad con simulación»**: «Olvidar de dónde se viene», «Qué dice una pista», «¿Es mejor, o
  ha tenido suerte?», «Desaparecer o quedarse con todo» y «Contestar tirando dados». Al verlos se arregló el orden: dentro de una parada,
  las lecturas de un mismo capítulo salen en el orden del capítulo (antes, las secciones sueltas iban detrás de los conceptos).
- [x] (25-12-2026) **Cuatro que pasan por «Algoritmos y complejidad»**: «Fácil de comprobar, difícil de encontrar», «De una ciudad a
  otra, y a todas», «Un dado para ir más deprisa» y «El mismo número en dos sitios».
- [x] (24-12-2026) **La barra en los códices**: sí, y siempre a la vista.
- [x] (25-12-2026) **Quién los escribe**: quien lleva la biblioteca; los autores pueden proponerlos, con un formulario en el
  repositorio de la biblioteca (`proponer-itinerario.yml`) que se enlaza al pie de Itinera.
- [x] (24-12-2026) **El mapa de cada itinerario** (`portal/motor/mapa_ruta.jl`), en la lista y arriba a la derecha de su página: los códices, regiones
  de su color; las paradas, pueblos numerados (llenos, los hechos); el camino, una carretera que se dibuja al verla. Sale solo de las paradas.
- [~] **Idiomas**: la lectura, en el idioma de sus códices; los textos del itinerario, también en inglés (hechos los dieciocho).
