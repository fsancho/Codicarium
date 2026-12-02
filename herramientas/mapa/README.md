# Mantenimiento del mapa de conceptos

El mapa (`Mapa/index.html`) es una página estática: no necesita el servidor del libro. Lo de esta carpeta es solo
para el autor, para ponerlo al día, con Julia (el entorno del sistema). Para leer las anclas de las secciones hacen
falta además Node 18+ y Chrome (o Edge; otra ruta, en la variable `CHROME`); sin ellos, `--sin-anclas`.

```
julia --project=Julia/Servidor herramientas/mapa/actualizar_mapa.jl              # unos 20 s
julia --project=Julia/Servidor herramientas/mapa/actualizar_mapa.jl --sin-anclas # sin abrir Chrome (usa anclas.json)
```

- **Fuente de verdad:** `Mapa/conceptos.json`. `Mapa/conceptos.js` es una copia que genera el script; no se edita.
- **Unidades:** se toman de las tarjetas del Temario de la portada (`index.html`): número, orden y bloque. Una
  unidad se identifica por su página, así que renumerar o reordenar temas en la portada basta. Los ids de los
  conceptos (`mdp.q_learning`) no llevan números y no cambian.
- **Anclas:** se leen de las páginas ya dibujadas por markdeep (`anclas.mjs`), y se guardan en `anclas.json`. Si un
  encabezado se renombra, el script lo detecta cuando el nombre se parece (y lo corrige); si no, avisa.
- **Validación:** requisitos inexistentes o repetidos, ciclos, y dependencias hacia delante fuera de una sección
  con `!!!avanzado`. Sale con código 1 si hay errores.

## Qué hacer en cada caso

| Cambio | Qué hacer |
|---|---|
| Retocar el texto de un tema | Nada |
| Renombrar o mover secciones | Ejecutar el script |
| Sección nueva con conceptos nuevos | Tarea «Proponer los conceptos de un capítulo» (o a mano en el JSON); aceptarlos en la bandeja; validar el mapa |
| Tema nuevo | Ponerlo en el índice (página «Contenido» del panel), proponer sus conceptos, aceptarlos en la bandeja y validar el mapa |
| Reordenar o renumerar temas | Cambiar la portada y ejecutar el script; revisar los avisos de dependencias hacia delante |

## Criterios para conceptos y relaciones

- Un **concepto** es una idea con nombre que el curso explica (definición, algoritmo, teorema, modelo, técnica,
  problema o ejemplo clásico, herramienta). Se define en UNA unidad: la sección donde se explica (`definido_en`).
  Si otro tema lo vuelve a presentar, es una **aparición** (`aparece_en`, con `rol`: usa, ejemplo, práctica, amplía,
  también se presenta aquí, se anticipa...), no un concepto nuevo. Si lo amplía de verdad (p. ej. resolución
  proposicional → resolución de primer orden), son dos conceptos unidos por un requisito.
- **Requisitos:** solo los DIRECTOS (si A necesita B y B necesita C, A no lista C), cada uno con su `por_que` y su
  `fuerza`: `necesario` (sin él no se entiende) o `recomendable` (ayuda, o lo complementa).
- **Hacia delante:** un requisito de una unidad posterior solo se admite si el tema lo marca con `!!!avanzado`
  (norma de CLAUDE.md). Un anticipo ("como veremos en...") no es un requisito: es una aparición con rol "se anticipa".
- `tipo`: definición, algoritmo, teorema, modelo, técnica, problema, herramienta... (la leyenda del mapa sale de
  los tipos que haya). Para un códice de matemáticas, además, `proposicion`, `lema`, `corolario` y `ejemplo` (los
  tipos de bloque de las páginas), cada uno con su forma. En un mapa de matemáticas, los requisitos de un resultado
  son sobre todo lo que USA SU DEMOSTRACIÓN (con el `por_que` diciendo para qué).

## Conceptos propuestos por un modelo de lenguaje (25-11-2026)

El mapa de este libro se construyó a mano con ayuda de Claude (en conversación). Para un libro nuevo, o un capítulo
nuevo, lo propone un modelo de lenguaje y lo ACEPTA el autor, como las preguntas de autoevaluación:

    julia --project=. herramientas/mapa/proponer_conceptos.jl --capitulo=<unidad o carpeta> [--seccion=…] [--desfasados]

Sección a sección, el modelo recibe el texto, los conceptos que ya existen (de este capítulo y los anteriores) y estos
criterios, y propone los conceptos NUEVOS que la sección define (con tipo, descripción, alias, funciones y requisitos
directos con su fuerza y su porqué), las APARICIONES de conceptos existentes y los que el mapa dice definidos ahí y ya no
ve. Se validan solos (ids nuevos, requisitos que existen y no son de capítulos posteriores, sin ciclos) y se guardan en
`herramientas/mapa/propuestas/<carpeta>.json`, SIN PUBLICAR. Se revisan en la bandeja del panel («Conceptos
propuestos»): «Aceptar» los pasa a `Mapa/conceptos.json` (`conceptos_propuestos.jl`), y después se valida el mapa.
El registro guarda la huella del texto de cada sección: si se reescribe, el panel avisa («Volver a proponer»).
Un mapa hecho SIN las propuestas (a mano, o traído de otro sitio) no tiene registro, y todas sus secciones saldrían «sin
conceptos propuestos ni aceptados»: la tarea «Importar el registro de conceptos de un mapa ya hecho»
(`conceptos_propuestos.jl importar`; el panel la ofrece en la ficha) las marca como aceptadas con la huella de su texto
actual, sin llamar a ningún modelo ni cambiar el mapa.
Para EVALUAR la herramienta en un libro con mapa: `--como-nuevo` (el capítulo como si sus conceptos no estuvieran;
las propuestas, en `propuestas/_evaluacion/`). Lo que el modelo no hace (aún): los conceptos de capítulos POSTERIORES
que pasan a depender de los nuevos; eso, al revisar.

## Formato (motor genérico)

`mapa.js` no sabe nada de IA: con otro JSON (`Mapa/index.html?datos=otro.json`, servido por HTTP) sirve para
cualquier curso.

```
curso:     {titulo, descripcion, base}           base = carpeta de las páginas, relativa a Mapa/
bloques:   [{id, titulo}]
unidades:  [{id, titulo, bloque, numero, orden, pagina}]
conceptos: [{id, nombre, tipo, unidad, descripcion, alias: [], codigo: [],
             definido_en: {unidad, seccion, ancla},
             aparece_en: [{unidad, seccion, ancla, rol}],
             requisitos: [{id, fuerza, por_que}]}]
```
