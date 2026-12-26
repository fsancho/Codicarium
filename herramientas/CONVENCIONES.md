# Convenciones de un códice hecho con este sistema

Este documento es del SISTEMA (viaja con `sistema.toml`: `nuevo_libro.jl` lo copia a cada códice nuevo y
`actualizar_sistema.jl` lo pone al día). Recoge las NORMAS y los ESCOLLOS de un códice: lo aprendido al hacer los
primeros. Cómo funciona cada cosa, con ejemplos, lo cuenta el TUTORIAL del sistema (`[portal] tutorial` de
`sistema.toml`; en el panel, «Ayuda» → Tutorial); las órdenes de cada herramienta, `herramientas/README.md`; y los
detalles de cada pieza, la cabecera del fichero que aquí se cita. Lo propio de cada códice (su tema, sus capítulos, sus
decisiones) va en el `CLAUDE.md` del códice, que importa este fichero (el de un códice en inglés importa su
traducción, `CONVENTIONS.md`). Si una convención cambia, se cambia AQUÍ, en el REPOSITORIO DEL SISTEMA (y en
`CONVENTIONS.md`, en el mismo cambio), y se propaga a los códices.

## 1. Sistema y contenido

- **Contenido** (de cada códice): `libro.toml` (título, autor, web, carpetas del código, modelos de lenguaje),
  `Temas/<Capítulo>/index.html` (+ su `img/`), `Temas/indice.json`, el código en `Julia/` (en las carpetas que diga
  `libro.toml`), `Mapa/*.json`, `Cursos/`, `Bibliografia/referencias.json`, `img/creditos.json` y lo que el códice
  añade al panel (`herramientas/panel/piezas_libro.json`, `tareas_libro.json`).
- **Sistema** (lo que lista `sistema.toml`): `md/`, `Julia/Servidor/`, el motor de `Mapa/`, el panel y `herramientas/`.
  Vive en su PROPIO REPOSITORIO y se propaga a cada códice con
  `julia --project=Julia/Servidor herramientas/nuevo_libro/actualizar_sistema.jl <libro> [--aplicar]` (si ambos
  cambiaron un fichero, deja la versión nueva al lado, `*.sistema-nuevo`). Un arreglo del sistema hecho en un códice se
  lleva al sistema con `devolver_al_sistema.jl <libro> [--aplicar]`, desde allí, y se propaga a los demás.
- **Nunca** se escribe en un fichero del sistema algo propio de un códice (rutas como `Julia/IALib`, el título, el
  autor…): se lee de `libro.toml` (`carpeta_codigo`, `dato`; en el navegador, `window.LIBRO` de `md/tema.js`, que
  escribe `herramientas/configuracion/aplicar.jl`; en `piezas.json`, `{librerias}`, `{practicas}`, `{proyectos}`).
- Un fichero es del sistema o del códice, nunca de los dos. Si un códice necesita editar un fichero del sistema para ser
  distinto, falta un punto de personalización: se añade al sistema. Los que hay:
  - lo propio de sus páginas (estilos, scripts, widgets de otro proyecto), en `md/libro/` (el sistema no lo toca;
    nunca sueltos en `md/`); `[web] scripts = ["md/libro/x.js"]` los carga en todas las páginas tras los del sistema, y
    `[web] estilos = ["md/libro/estilo.css"]` va DESPUÉS de las hojas del sistema (puede redefinir las variables de
    `:root` de `md/newsmag2.css`); el acento, en `[estilo] acento` y `acento_suave`. Por eso los CSS del sistema no
    llevan colores fijos: `var(--acento)`, `var(--color-enlace)`. Lo que se cambie en `libro.toml` no llega a las
    páginas hasta «Aplicar la configuración del códice» (es quien escribe `window.LIBRO`);
  - un SERVIDOR ACOMPAÑANTE (otro programa que calcula para sus páginas), en `[[servidores]]`: lo arranca y lo para el
    servidor del códice, sin esperarlo nunca (`Julia/Servidor/src/acompanantes.jl`). Nunca un puerto fijo: un rango,
    `puertos = [primero, último]`, con `{puerto}` y `reconocer`, y sus páginas lo buscan en ese rango.
- `CITATION.cff` lo escribe «Aplicar la configuración del códice» desde `[cita]` de `libro.toml` (el DOI, el de Zenodo
  que vale para todas las versiones): no se edita a mano.
- El PDF y el EPUB (`[web] edicion`, en `descargas/`, fuera de git) salen de los capítulos con su estilo de IMPRESIÓN:
  lo que una página no quiera en papel, lo esconde con `@media print`. Por defecto no se hacen ni se ofrecen
  (`edicion = []`): pierden lo que hace códice a un códice. No se proponen; solo si su autor los pide.
- `llm.toml` (servidor y CLAVE del modelo de lenguaje) es de cada persona: nunca a git, nunca se muestra ni se copia.

## 2. Las páginas: markdeep 2 + markdeep-plus

- Un capítulo = una carpeta de `Temas/` con su `index.html`. Primera línea (con la carpeta `[codigo] librerias` de
  `libro.toml`, donde se buscan los `include` de sus bloques):

      <meta charset="utf-8" lang="es"><script>libroLive = {folder: 'Julia/Libreria'};</script><script src="../../md/tema.js" markdeep="2"></script><plaintext>

  Después, `# Título` y las secciones desde `##`. Opciones propias de una página, antes de `tema.js`
  (`(window.markdeepOptions ||=[]).push({…})` o `markdeepPlusOptions`).
- **Bloques `!!!`**: `def`, `teorema` (y `lema`, `proposicion`, `corolario`, `principio`), `observacion`, `alg`,
  `ejemplo`, `ejercicio`, `demo`, `note`, `warn`, `att`, `code`, `avanzado`, `side` (nota al margen). Con `#` se
  NUMERAN solos, cada tipo con su contador (`!!!def:# Título`, `!!!ejercicio:#etiqueta Título`, `!!!code:# Julia`,
  «Código N»); sin `#`, no se numeran. NUNCA números a
  mano: se cita por etiqueta, `[[#etiqueta]]` («Definición 4») o `[[##etiqueta]]` («4»); también las leyendas nativas
  (`[Listado [x]: …]`, `Figura`, `Tabla`).
- **Otro idioma** (`[libro] idioma`, y el `lang` de la primera línea): lo que pone el sistema sale en ese idioma, y en
  inglés valen los nombres ingleses (`definition`, `theorem`, `lemma`, `proposition`, `corollary`, `principle`,
  `remark`, `algorithm`, `example`, `exercise`, `proof`, `advanced`; `Figure`, `Table`, `Listing`; `{advanced}`,
  `:::tabs synced`, `~~~~ Julia live interactive`).
- **Notas al margen**: `texto ^[la nota, con $fórmulas$ y [enlaces](url)]`, también en el título de un bloque o de una
  sección; o `!!!side:#` con su llamada `$^#$` (o `!!!side:#etiq` + `$^{#etiq}$`).
- **Pestañas**: `:::tabs` y `:::tab:Título`, con el contenido sangrado (valen dentro de un bloque `!!!`, con su
  sangría, y con bloques ejecutables). `:::tabs sincronizadas`: elegir una pestaña elige la del mismo título en las
  demás (y en otras páginas): solo con títulos con sentido (`Python`, `Julia`), no genéricos.
- **Presentaciones**: `Temas/<Capítulo>/presentacion.html` (o `presentacion-<algo>.html`), escrita como el capítulo,
  con `presentacion = true` en la primera línea. La portada es el `#`; cada `##`, una diapositiva; `---` (con una
  línea en blanco antes), otra sin título; `!!!notas`, para el ponente; `. . .` sola, una pausa; `## Título {pasos}`,
  cada punto y cada bloque de uno en uno. Lo que no cabe se encoge solo: no se mide nada; si ni así cabe, se parte.
  Skill `codice-presentaciones`.
- **Traer, no copiar**: una línea sola `[[> #etiqueta]]` (o `[[> Otro_Capitulo#etiqueta]]`) pone el bloque, figura,
  tabla o listado con esa etiqueta, con su número de allí (llega sin `live`).
- **Figuras con las que se juega** (piezas `:::pieza`, lienzos de JavaScript, figuras de Julia, páginas incrustadas):
  skill `codice-figuras-y-piezas`, `md/piezas/GUIA.md` y `md/incrustados.js`. Una pieza, una línea sola; una página
  incrustada, un `<div class="incrustado" …>` en UNA línea. Tras poner o cambiar piezas, tarea «Comprobar las piezas
  interactivas». Una pieza PROPIA de un códice, en `md/libro/piezas/` (con `libroPiezas.crear`), declarada en
  `[web] scripts`: se descarga solo en las páginas que la usan (el resto de `[web] scripts`, en todas).
- **Citas**: `[@id]` → «(Autor, año)»; `[@id, cap. 7]`; `[@a; @b]`; `{@id}` → «Autor (año)». Al final del capítulo,
  `## Referencias` y `<div class="referencias" data-lecturas="id1,id2"></div>` (lecturas no citadas).
- **Escollos de markdeep 2.01**:
  - una valla `~~~~Julia ` con un espacio al final NO se reconoce;
  - un bloque sin lenguaje que parezca un dibujo se vuelve diagrama (usa ` ```none `); diagramas, solo en
    ` ```diagram `;
  - nada de `<h1>`–`<h6>` dentro de HTML propio (los toma como secciones y rompe la maqueta);
  - las anclas de una subsección son `#seccion_padre/subseccion` (minúsculas, `_` por espacios, acentos codificados,
    `%C3%B3`; en inglés, sin el artículo del principio: `## A function…` da `#function…`): compruébalas en el
    navegador;
  - procesa las vallas `~~~~` incluso dentro de una cita: para MOSTRAR un bloque ejecutable, valla exterior
    `~~~~none` e interior con comillas;
  - QUITA el número escrito a mano al principio de un título (`#### 2. Identificar…`): para conservarlo, U+2060 (word
    joiner) entre el punto y el espacio;
  - dentro de una fórmula, `<` y `>` SIEMPRE con un espacio a cada lado (`$0 < r < 1$`): pegados, rompen la fórmula
    y a veces el párrafo;
  - una cita (`> texto`) SANGRADA, dentro de un bloque `!!!` o de una lista, no la reconoce (sin sangría sí, también de
    una sola línea: markdeep-plus);
  - (los párrafos que parecen un calendario —un año y luego «: »— ya los evita markdeep-plus).
- markdeep 2 solo llama a UN `postRenderCallback`: los scripts de `md/` comparten `window.libroTrasDibujar`; nunca
  registres otro.
- Los scripts de las páginas los carga `md/tema.js` SIN PARAR LA PÁGINA (el que no llega a tiempo se queda atrás): nada de
  `document.write` en ellos, ni suponer que el documento se está leyendo aún; lo suyo, en `libroTrasDibujar`, que también
  vale si llegan tarde. Uno nuevo del sistema, en `SCRIPTS_SISTEMA` o `SCRIPTS_LECTOR` de `tema.js`; al publicar, cada
  lista se junta en un fichero (`publicar.jl`).
- Lo que una página GUARDA DEL LECTOR va en `window.libroAlmacen` (`md/almacen.js`), nunca directamente en
  `localStorage`. Un botón más en el globo de la selección, con `window.libroAccionesSeleccion` (`md/asistente.js`),
  nunca otro globo; el texto seleccionado con sus fórmulas, con `window.libroTextoConFormulas(rango)`.

## 3. Bloques ejecutables

- `~~~~ Julia live` (o con comillas); `~~~~ Julia live repl` (como la consola); `~~~~ Julia live interactivo`
  (plotly: solo para 3D o figuras densas, que pesan). El lenguaje es la primera palabra: `Julia`, `Python`, `JS`.
  Cada lenguaje tiene su sesión por página, en orden y SIN ACTUALIZACIÓN EN CASCADA (como Jupyter).
- **Quién los ejecuta**: Julia, el servidor del códice (`julia Julia/Servidor/arrancar.jl`, primer puerto libre entre
  el 8100 y el 8119; las páginas lo buscan con `md/servidor.js`: nunca un puerto fijo). JavaScript, el navegador
  (`md/ejecutor_javascript.js`). Python, el navegador con Pyodide (`md/ejecutor_python.js`), o el núcleo del servidor
  si hay uv (`Julia/Servidor/src/python.jl`, con los `[codigo.python] paquetes`). Pyodide NO admite paquetes con
  código nativo sin versión para WebAssembly (PyTorch, TensorFlow, numba, cvxpy…): esos módulos, en
  `[codigo.python] solo_servidor`, con el nombre con que se IMPORTAN. Un códice con más de un lenguaje lo declara en
  `libro.toml` (`[codigo.python]`, `[codigo.javascript]`; sin declarar, `Python/Librerias`, `Javascript/Practicas`…). Uno cuyo código es SOLO
  JavaScript (`[codigo] lenguaje = "javascript"`, sin otros) no tiene paquete de prácticas: ni se hace ni se publica.
- Sin servidor se ve el resultado guardado en `index.salidas.js`
  (`julia --project=. Julia/Servidor/guardar_resultados.jl Temas/<Capítulo>/index.html`; el panel avisa cuando está
  desfasado).
- Criterios: bloques de menos de ~15 s (límite 60 s), con SEMILLA si hay azar, sin rutas absolutas (el servidor
  ejecuta en una carpeta temporal: los datos, con `joinpath(@__DIR__, …)`). Los ejemplos de USO con su salida escrita a
  mano pasan a ser bloques ejecutables (sin la salida a mano); los listados del código interno de las librerías, no.
- **JavaScript**: sus librerías, con `cargar("x.js")` (una vez por sesión); un bloque con animación o eventos va ENTRE
  LLAVES, `{ … }` (los bloques comparten el espacio global: si otro redefine `g`, la animación dibujaría en su lienzo).
- **Entre lenguajes**: un bloque deja un dato con `compartir(nombre, valor)` (en JavaScript, `compartir("nombre",
  valor)`), y los de otro lenguaje lo leen en `compartido.nombre` (JavaScript) o `compartido["nombre"]` (Python).
  Viaja como datos: una matriz, como lista de FILAS; los `NaN`, como `null`; un `struct`, sus campos; hasta 2 millones
  de números. Lo compartido por Julia se guarda con su resultado: sin servidor, JavaScript dibuja con ello. Un bloque
  que dependa de otro lenguaje no debe FALLAR si falta lo compartido (cortaría los siguientes de su lenguaje): que lo
  diga.
- **Al revés**, `julia(código, variables)` desde JavaScript (una promesa; con `deslizador` y `boton` sobre el lienzo)
  o `await julia(código, variables)` desde Python (las variables, un diccionario; un error, `ErrorDeJulia`). ESTO
  NECESITA EL SERVIDOR: el bloque tiene que verse bien sin él. En inglés, `share`, `shared`, `canvas`, `slider`,
  `button`, `load`, `figure`, `JuliaError`.
- Los bloques de una página los reconoce SIEMPRE `bloques_de_pagina` (`Julia/Servidor/src/bloques.jl`) y, en la
  página, `md/markdeep-plus.js`: nunca otra expresión regular propia.
- **Ejercicios que se corrigen solos**: `~~~~ Julia live ejercicio` y, JUSTO DETRÁS, `~~~~ Julia pruebas` (y si se
  quiere, `~~~~ Julia solucion`; en inglés, `exercise`, `tests`, `solution`; igual en Python y JavaScript); las pruebas
  y la solución no se ven en la página. Cada línea de las pruebas tiene que dar `true` (las que empiezan con espacios,
  `end`, `)`, `]` o `}` siguen la anterior; el comentario final es su nombre); mejor COMPARACIONES (`f(3) == 14`, `≈`).
  Las de Julia necesitan el servidor; las de Python y JavaScript, no. Están en el fuente: no sirven para un examen.
  `guardar_resultados.jl` comprueba que cada solución pasa sus pruebas (las de JavaScript, con Node: sin lienzo ni
  `julia(…)`). Detalles: `Julia/Servidor/src/ejercicios.jl`.
- Los bloques con un modelo de lenguaje usan `ModeloGrabado("<nombre>")`: cambiar el texto de un prompt obliga a
  regrabar (`CODICE_LLM_GRABAR=1`).

## 4. El código: librerías, prácticas y proyectos

- **Librería + prácticas**: las librerías en `[codigo] librerias` (se cargan entre sí sin ruta: `include("Otra.jl")`);
  las prácticas en `<practicas>/<carpeta del capítulo>/` (MISMO nombre que en `Temas/`), con ruta relativa
  (`include("../../Libreria/Busqueda.jl")`).
- **Librerías en subcarpetas** (p. ej. un paquete de otro proyecto): arriba, un fichero de ENTRADA
  (`Libreria/Paquete.jl` con `include(joinpath(@__DIR__, "Paquete", "src", "Paquete.jl"))` y `using .Paquete`). Las
  herramientas siguen solo `include("x.jl")` e `include(joinpath(@__DIR__, …))`: otras formas no se ven. Si es COPIA de
  otro proyecto, una pieza `copias` en `piezas_libro.json` y una tarea con `herramientas/comprobar/copiar.jl`.
- **Principios** (los del autor del sistema; el `CLAUDE.md` de un códice puede cambiarlos): Julia lo más puro posible,
  mínimas dependencias (se consulta antes de añadir un paquete); la comprensión antes que la eficiencia: nombres
  expresivos en el idioma del códice, pasos explícitos que reflejen el pseudocódigo del texto, comentarios didácticos
  que conecten con la teoría; FUNCIONES COMO ARGUMENTO (vecinos, heurística, energía…); compatible con Julia 1.10.
- **Docstrings**: la primera línea sangrada es la FIRMA (`    f(x, y; k) -> Tipo`); de ellos sale la ayuda emergente.
  En Python, el docstring de cada función y clase del PRIMER NIVEL (con la firma, si se quiere, en su primera línea:
  `media(xs) -> float`); en JavaScript, JSDoc (`@param`, `@returns`) justo antes de cada `function`, `class` o
  `const f = (…) =>`. Lo que empieza por `_` no sale.
- Una librería no supone que se carga en `Main` (usa `@__MODULE__`).
- **Choques de nombres** (las librerías se cargan juntas): sin módulo salvo que la librería sea grande o tenga un TIPO
  que chocaría y no se pueda renombrar con naturalidad. Chocan tipos con el mismo nombre (o tipo y función) y métodos
  con la MISMA firma, también los internos con `_`; ante un choque, primero RENOMBRAR. Al crear o ampliar una
  librería, tarea «Buscar choques de nombres».
- **Prácticas de Julia**: scripts de VS Code con celdas `##`, explicaciones en `#= … =#` y la cabecera «CÓMO USARLO EN
  VS CODE». Escollos: una línea que empieza por `##` es una celda nueva (ojo con tableros escritos como texto); una
  cadena sola justo antes de otra línea es un DOCSTRING; `@which` y compañía necesitan `using InteractiveUtils`. Las de
  Python, con celdas `# %%` y las librerías en `sys.path` (relativo); las de JavaScript, scripts de Node (la librería
  termina con `if (typeof module !== "undefined") module.exports = {…}`).
- Al tocar una librería: sus prácticas («Ejecutar todas las prácticas») y los bloques que la usan (el panel los marca
  por la huella del código sin comentarios).

## 5. Normas del texto

- **Capítulos por su nombre**, con enlace, nunca por número (cambian al reordenar).
- **Dependencias hacia delante**: un capítulo no da por visto lo de uno posterior; un anticipo va en futuro («lo veremos
  en…»). Si una sección NECESITA un capítulo posterior: al principio, `!!!avanzado: ⏭ Requiere el capítulo de
  <Nombre>`, y en el posterior, `!!!note: ⏮ Ahora puedes volver a…` con el enlace.
- **Secciones avanzadas** (prescindibles en una primera lectura): `{avanzado}` al final del título (`## Título
  {avanzado}`); no cambia el ancla, llega a `Mapa/secciones.json` (`"avanzada": true`) y los cursos pueden quitarlas
  (`sin` de `curso.json`). No confundir con el bloque `!!!avanzado`.
- **Referencias**: ninguna de memoria sin verificar (tarea «Verificar todas las referencias»); mejor DOI/ISBN y acceso
  abierto; no se atribuye a una fuente lo que no sale de ella.
- **Imágenes**: cada una en `img/creditos.json` (origen, autor, licencia); mejor figuras propias y REPRODUCIBLES (un
  `img/figuras.jl` por capítulo); las ajenas, de licencia comprobada.

## 6. El índice, el mapa de conceptos y los cursos

- **Índice**: `Temas/indice.json`; el «Contenido» de la portada se genera de él (no se edita a mano). Un capítulo
  nuevo, en la página «Contenido» del panel (o, si se crea la carpeta a mano, aparece allí «fuera del índice»);
  renombrar su carpeta o retirarlo, también allí, NUNCA a mano (así se cambian sus rutas en todo el códice).
  `"numerado": false`, sin número; `"letra": "A"`, un apéndice. Las OTRAS páginas del códice (la portada, las de
  «Recursos», las de los cursos: las de markdeep fuera de `Temas/`) se escriben igual, desde «Otras páginas» de esa
  misma página del panel.
- **Mapa de conceptos** (`Mapa/conceptos.json`): un concepto es una idea con nombre que el códice EXPLICA, en UNA
  sección; si otra la usa, es una APARICIÓN. Requisitos solo DIRECTOS, con su fuerza (`necesario` o `recomendable`) y
  su porqué; al revisar, mirar sobre todo los requisitos. Criterios: `herramientas/mapa/README.md`. El nombre y los
  alias son los términos del GLOSARIO emergente: mejor alias concretos (uno genérico se marcaría donde no toca;
  `[web] glosario = "no"` lo quita). Donde un término NO tiene el sentido del concepto,
  `<span class="sin-glosario">…</span>` (en «Escribir», botón derecho → «No es del glosario»): no se marca ahí ni
  después en esa sección.
- **Cursos**: un itinerario sobre el códice por asignatura (`Cursos/<id>/curso.json`), en la página «Cursos» del panel.
- **Itinerarios entre códices**: no son del códice, sino de una biblioteca (su pestaña Itinera). A quien llega desde uno,
  `md/itinera.js` le pone una barra al pie, solo si la biblioteca es de las del códice (`[portal] bibliotecas`; sin ella,
  la del sistema). Enlazan los conceptos del mapa: si se retira uno, la biblioteca lo avisa.

## 7. El panel y el mantenimiento

- `julia herramientas/panel/panel.jl` (o `panel.bat`): `http://127.0.0.1:8200`. «Estado» y «⟳ Poner al día» rehacen
  lo desfasado en orden (sin panel, `herramientas/panel/poner_al_dia.jl [--ver] [--llm]`); «Revisar» junta lo que
  espera al autor; «Publicar», el commit, el push y la web.
- Qué rehacer tras cada cambio (el panel lo dice; esto es la regla): texto de un capítulo → secciones y anclas (tarea
  «Actualizar el mapa») y lo que depende de ellas; bloques ejecutables o librerías → sus salidas; librerías → la ayuda
  y las prácticas; registros (referencias, créditos, cursos, índice) → su tarea de actualizar.
- **Lo que propone un modelo de lenguaje** (resúmenes, conceptos, preguntas, ejercicios, diapositivas, piezas,
  prácticas, docstrings, traducciones, la revisión crítica, el asistente de «Escribir»…) se comprueba solo y ESPERA AL
  AUTOR: nada entra en el códice sin aceptarlo. Sin modelo por la API, la petición se copia para cualquier chat y la
  respuesta pegada se comprueba igual.
- **Tareas**: una herramienta nueva se declara en `herramientas/panel/tareas.json` (o `tareas_libro.json`) y, si
  genera algo, su pieza en `piezas.json` (o `piezas_libro.json`): el panel no ejecuta órdenes libres. Una herramienta
  PROPIA de un códice va en `herramientas/libro/` (no se propaga).
- **Las herramientas del sistema, en JULIA**: un `.jl` por herramienta en `herramientas/<carpeta>/`, un MÓDULO sobre
  `herramientas/comun/Comun.jl`, ejecutado en el entorno del SISTEMA (`julia --project=Julia/Servidor …`; en el panel,
  tareas `julia_sistema`). Solo quedan fuera unos scripts de Node, opcionales.
- **Guardar un registro**: en `x.tmp` y luego `reemplazar_fichero(tmp, x)` (`herramientas/comun/reemplazar.jl`).
  Exportado por `Comun`, y solo usa Base: lo pueden incluir también los scripts que no cargan `Comun`. NUNCA
  `mv(tmp, x; force = true)`: en Windows, si otro programa lo tiene abierto, `mv` BORRA el registro.
- **El aspecto de lo que ve el LECTOR** (botones, ventanas, globos): sobrio, como el texto. Los iconos, de línea, con
  `libroIcono('cuaderno')` (`md/iconos.js`: si falta uno, se dibuja allí), nunca emojis; los colores, las esquinas y la
  letra, con las variables `--lector-…` de `md/newsmag2.css`, nunca fijos. Un códice las puede redefinir en su hoja.
- **Textos para el LECTOR** (lo que el sistema pone en las páginas): cada texto visible con `t("…")` (o
  `tn(n, "uno", "varios")`) de `md/idioma.js`, la clave en español y siempre LITERAL (unos datos guardados en
  español, con un mapa de literales, nunca `t(variable)`); su traducción, en `md/idiomas/<código>.js`. En el servidor,
  `t("…"; hueco = valor)` de `Julia/Servidor/src/idioma.jl`; en HTML fijo, `data-t` (y `data-t-title`…). Una
  herramienta que ESCRIBE en el códice (un capítulo nuevo, con el `lang` del códice; créditos, citas, notas), con
  `using Main.Comun.Idioma: t` e `Idioma.cargar!(raiz)`; en el esqueleto de un códice nuevo, `{{t:texto}}`. Las
  instrucciones del asistente del lector a su modelo, en `md/idiomas/asistente_<código>.js` (traducción de
  `md/asistente_instrucciones.js`, con las mismas claves).
- **Textos para el AUTOR** (panel, herramientas, Scriptorium), en el IDIOMA DEL AUTOR, que es suyo y no del códice
  (`CODICE_IDIOMA_AUTOR=en` lo impone para probar): en las páginas del panel, `t()` con el catálogo
  `herramientas/idiomas/<código>.js`; en Julia, `ta("…")` y `tna(…)` de `Comun`, nunca `t`. Los textos de unos datos
  (`tareas.json`, `piezas.json`, el esquema de «Configuración») se traducen al mandarlos a la página con `ta_dato`; en
  una tabla de Julia, se marcan con `ta_luego("…")` para que la comprobación los encuentre. El Scriptorium, con su
  catálogo, `biblioteca/idiomas/`.
- **Instrucciones a un modelo** que propone algo PARA EL CÓDICE, en el idioma del códice:
  `instrucciones_modelo("nombre", raw"""…""")` (las traducciones, en `herramientas/idiomas/modelos_<código>.toml`);
  también los avisos que se le devuelven en los reintentos (`LLM.pedir_json`, entradas `llm.…`).
- Qué falta traducir: `julia --project=Julia/Servidor herramientas/idiomas/traducciones.jl` (pieza «Traducciones» del
  panel); las traducciones las puede proponer un modelo.

## 8. Al trabajar con Claude Code en un códice

- **Skills del sistema** (`.claude/skills/codice-*`, que viajan con él): `codice-presentaciones` y
  `codice-figuras-y-piezas`; se usan solas cuando la tarea es de lo suyo, y en un códice en inglés, su `SKILL.en.md`.
  Una skill PROPIA de un códice, con un nombre sin `codice-`.
- Commit y push solo cuando el autor lo pida.
- Antes de borrar o sobrescribir algo, mirarlo; lo retirado va a `_antiguos/`.
- Los procesos largos contra un modelo son a prueba de cortes: si se cortan, se relanzan y siguen.
- Al acabar un cambio: comprobarlo (la página en el navegador, la práctica ejecutándola, el estado del panel) antes de
  darlo por hecho.
