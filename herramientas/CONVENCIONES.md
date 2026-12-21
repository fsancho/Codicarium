# Convenciones de un códice hecho con este sistema

Este documento es del SISTEMA (viaja con `sistema.toml`: `nuevo_libro.jl` lo copia a cada códice nuevo y
`actualizar_sistema.jl` lo pone al día). Recoge cómo se escribe y se mantiene un códice con él: lo aprendido al hacer los
primeros. Lo propio de cada códice (su tema, sus capítulos, sus decisiones) va en el `CLAUDE.md` del códice, que importa
este fichero (el de un códice en inglés importa su traducción, `CONVENTIONS.md`). Si una convención cambia, se cambia
AQUÍ, en el REPOSITORIO DEL SISTEMA (y en `CONVENTIONS.md`, en el mismo cambio), y se propaga a los códices.

## 1. Sistema y contenido

- **Contenido** (de cada códice): `libro.toml` (título, autor, web, carpetas del código, modelos de lenguaje),
  `Temas/<Capítulo>/index.html` (+ su `img/`), `Temas/indice.json` (partes y capítulos, en orden), el código en
  `Julia/` (librerías, prácticas y proyectos, en las carpetas que diga `libro.toml`), `Mapa/*.json`, `Cursos/`,
  `Bibliografia/referencias.json`, `img/creditos.json`, y lo que el códice añade al panel
  (`herramientas/panel/piezas_libro.json`, `tareas_libro.json`).
- **Sistema** (lo que lista `sistema.toml`): `md/` (estilo y scripts de las páginas), `Julia/Servidor/` (el servidor
  que ejecuta los bloques), el motor de `Mapa/`, el panel y `herramientas/`. Vive en su PROPIO REPOSITORIO (que lleva
  un códice de ejemplo para probarlo) y se propaga a cada códice desde allí con
  `julia --project=Julia/Servidor herramientas/nuevo_libro/actualizar_sistema.jl <libro> [--aplicar]` (respeta lo que
  el códice haya cambiado; si ambos cambiaron un fichero, deja la versión nueva al lado, `*.sistema-nuevo`). Si un
  arreglo del sistema se hace trabajando en un códice, se lleva al repositorio del sistema con
  `devolver_al_sistema.jl <libro> [--aplicar]`, desde allí, y se propaga a los demás libros.
- **Nunca** se escribe en un fichero del sistema algo propio de un códice (rutas como `Julia/IALib`, el título, el
  autor…): se lee de `libro.toml` (`carpeta_codigo`, `dato`; en el navegador, `window.LIBRO` de `md/tema.js`, que
  escribe `herramientas/configuracion/aplicar.jl`). En `piezas.json`, `{librerias}`, `{practicas}`, `{proyectos}`.
- Un códice PERSONALIZA el sistema sin tocar sus ficheros: un fichero es del sistema o del códice, nunca de los dos (qué
  va en cada sitio: `diseno/DIVISION.md`, en el repositorio del sistema). Si un códice necesita editar un fichero del
  sistema para ser distinto, falta un punto de personalización: se añade al sistema.
- Los ficheros PROPIOS de las páginas de un códice (sus estilos, sus scripts, los widgets de otro proyecto con sus letras)
  van en `md/libro/`, que el sistema no toca (`excluir` de `sistema.toml`), nunca sueltos en `md/`.
- **Scripts propios**: `libro.toml`, `[web] scripts = ["md/libro/x.js"]` (rutas desde la raíz; página «Configuración»
  del panel); tras «Aplicar la configuración del códice», `tema.js` los carga en todas las páginas, después de los del
  sistema y antes de markdeep.
- **Aspecto propio**: el color de acento, en `[estilo] acento` (y `acento_suave`); lo demás, con hojas de estilo propias,
  `[web] estilos = ["md/libro/estilo.css"]`, que `tema.js` carga en todas las páginas DESPUÉS de las del sistema (y
  mantiene las últimas aunque un componente cargue la suya más tarde). Pueden redefinir las variables de `:root` de
  `md/newsmag2.css` (`--acento`, `--color-enlace`, los colores de cada tipo de bloque `!!!`, los anchos) o cualquier
  regla. Por eso los CSS del sistema no llevan colores fijos del acento: `var(--acento)`, `var(--color-enlace)`.
- Si las páginas usan OTRO SERVIDOR (p. ej. la aplicación de otro proyecto que calcula sus widgets), el lector no tiene
  que arrancar dos cosas: el códice lo declara en `libro.toml` como SERVIDOR ACOMPAÑANTE (`[[servidores]]`: nombre,
  carpeta, orden, entorno, dirección de salud y qué lleva el paquete; explicación en `Julia/Servidor/src/acompanantes.jl`;
  se ve en la página «Configuración»). `arrancar.jl` (también desde el panel) lo lanza en segundo plano y lo cierra al
  parar, sin esperarlo nunca: si falla, el códice sigue sin él. `empaquetar.jl` lo mete en el paquete
  (`paquete = {orden = […]}` si el otro proyecto sabe preparar su versión para alumnos, o `{copiar = […]}`).
  `CODICE_SIN_ACOMPANANTES=1` arranca el códice sin ellos. PUERTOS: nunca uno fijo si se puede evitar (en algunos
  ordenadores está ocupado, o Windows lo reserva): `puertos = [primero, último]` lo lanza en el primero libre, que
  recibe con `{puerto}` (en `orden`, `entorno` y `salud`), con `reconocer` (un texto de su respuesta de salud) para
  no confundirlo con otro programa; sus páginas tienen que buscarlo en ese rango, como `md/servidor.js` busca el
  servidor del códice entre el 8100 y el 8119.
- **Citar el códice**: `CITATION.cff` (para GitHub y Zenodo) lo escribe «Aplicar la configuración del códice» desde
  `libro.toml` (`[cita]`: apellidos, ORCID y el DOI de Zenodo que vale para todas las versiones; las palabras clave, las
  de `[portal]`); no se edita a mano. Las páginas lo ofrecen al lector con «❝ Cómo citar», al pie (`md/citar.js`).
- **El códice en PDF y EPUB**: `[web] edicion = ["pdf", "epub"]` en `libro.toml` (o uno, o ninguno) y la tarea
  «Preparar el PDF y el EPUB del códice» (`herramientas/edicion/edicion.jl`, con Node y Chrome) los deja en `descargas/`
  (fuera de git), sacados de los capítulos tal como los dibuja el navegador con su estilo de IMPRESIÓN: lo que una página
  no quiera en papel, que lo esconda con `@media print`. La portada los ofrece en «Recursos» (`md/descargas.js`) y
  publicar los rehace si están desfasados. Un capítulo suelto, con «🖨 Imprimir», al pie.
- `llm.toml` (servidor y CLAVE del modelo de lenguaje) es de cada persona: nunca a git, nunca se muestra ni se copia.

## 2. Las páginas: markdeep 2 + markdeep-plus

- Un capítulo = una carpeta de `Temas/` con su `index.html`. Primera línea (con la carpeta de las librerías del
  códice, la de `[codigo] librerias` en `libro.toml`, donde se buscan los `include` de sus bloques ejecutables):

      <meta charset="utf-8" lang="es"><script>libroLive = {folder: 'Julia/Libreria'};</script><script src="../../md/tema.js" markdeep="2"></script><plaintext>

  Después, `# Título` y las secciones desde `##`. Opciones propias de una página, antes de `tema.js`
  (p. ej. `(window.markdeepOptions ||=[]).push({main_nav: {align: 'none'}})` o `markdeepPlusOptions`).
- **Bloques `!!!`** (cada tipo con su color): `def`, `teorema` (y, con su aspecto, `lema`, `proposicion`,
  `corolario` y `principio`), `observacion` (enunciado formal, sin cursiva), `alg`, `ejemplo`, `ejercicio`, `demo`, `note`, `warn`, `att`, `code`, `avanzado`, `side` (nota al margen). Con `#` se NUMERAN solos, cada tipo con su contador:
  `!!!def:# Título`, `!!!ejercicio:#etiqueta Título`, `!!!code:# Julia` («Código N»). Sin `#`, no se numeran.
  NUNCA se escriben números a mano: se cita por etiqueta, `[[#etiqueta]]` («Definición 4») o `[[##etiqueta]]` («4»).
  Las leyendas nativas de markdeep (`[Listado [x]: …]`, `Figura`, `Tabla`, en español) también se citan así.
- **Un códice en otro idioma** (`[libro] idioma` de `libro.toml`, p. ej. `"en"`; y `lang="en"` en la primera línea de
  sus páginas): lo que el sistema pone en ellas sale en ese idioma (los nombres de los bloques, «Figure»…; catálogos en
  `md/idiomas/`, sin terminar: `diseno/PLAN_IDIOMAS.md`, en el repositorio del sistema). En inglés, los tipos de bloque
  también con su nombre en inglés (`definition`, `theorem`, `lemma`, `proposition`, `corollary`, `principle`,
  `remark`, `algorithm`, `example`, `exercise`, `proof`, `advanced`), las leyendas nativas en inglés (`Figure`,
  `Table`, `Listing`), `{advanced}` por `{avanzado}`, `:::tabs synced` por `:::tabs sincronizadas` y
  `~~~~ Julia live interactive` por `~~~~ Julia live interactivo`.
- **Notas al margen**: en línea, `texto ^[la nota, con $fórmulas$ y [enlaces](url)]`; o `!!!side:#` (y la llamada
  `$^#$`, o `!!!side:#etiq` + `$^{#etiq}$`). Se colocan solas a la altura de su llamada. La nota en línea puede
  ocupar varias líneas del párrafo y llevar `código` (sus corchetes no cuentan). Ambas valen también en el título de un
  bloque: `!!!ejercicio:# Logaritmos ^[la nota]`. La nota en línea, también en el título de una sección
  (`## Título ^[la nota]`): ni su ancla ni los índices llevan el número de la llamada.
- **Pestañas**: `:::tabs` y `:::tab:Título`, con el contenido sangrado. Pueden ir dentro de un bloque `!!!` (con su
  sangría) y llevar bloques ejecutables. Cada bloque es independiente, salvo los `:::tabs sincronizadas`: en ellos,
  elegir una pestaña elige la del mismo título en los demás bloques sincronizados de la página, y el navegador lo
  recuerda en las demás páginas (p. ej. `:::tab:Python` y `:::tab:Julia` para mostrar un mismo fragmento en dos
  lenguajes: el lector elige el suyo una vez). No se sincronizan pestañas de títulos genéricos («Ejemplo 1»…).
- **Presentaciones**: una página más, junto a su capítulo (`Temas/<Capítulo>/presentacion.html`, o
  `presentacion-<algo>.html` si tiene varias: con ese nombre, el manifiesto la apunta y la enlazan el capítulo y su
  tarjeta en la portada y en los cursos), escrita como él,
  con `presentacion = true` en la primera línea (antes de `tema.js`). La portada es el `#` y lo que le sigue; cada `##`,
  una diapositiva; `---` (con una línea en blanco antes), otra sin título; `!!!notas`, para la vista del ponente. Valen
  los bloques, las citas, las fórmulas y los bloques ejecutables (sus salidas se guardan como las de un capítulo).
  PASO A PASO: una línea sola `. . .` es una pausa (lo que sigue aparece al avanzar); `## Título {pasos}`, cada
  punto de sus listas y cada bloque, de uno en uno. Un BORRADOR lo propone un modelo, sección a sección (tarea
  «Proponer las diapositivas de un capítulo», `presentaciones/proponer_diapositivas.jl`): se revisa en la bandeja y, al
  aceptarlo, va a la presentación del capítulo. Lo
  que no cabe se encoge solo: no se mide nada; si ya no cabe ni así, se parte con una raya. El visor: `md/presentacion.js`.
- **Traer, no copiar**: una línea sola `[[> #etiqueta]]` (o `[[> Otro_Capitulo#etiqueta]]`) pone el bloque `!!!`, la
  figura, la tabla o el listado con esa etiqueta del capítulo de la página (o de otro), con su número de allí; se lee
  al abrir la página (markdeep-plus, pasada T), así que sigue al capítulo. Sobre todo en las presentaciones, pero vale
  en cualquier página. Lo traído llega sin `live` (sus resultados guardados irían descolocados).
- **Páginas incrustadas** (un simulador, una aplicación que el lector usa sin salir del capítulo):
  `<div class="incrustado" data-src="ruta.html" data-boton="…" data-sobre-imagen></div>`, en UNA línea. No se cargan
  hasta que se pulsa el botón; con `data-sobre-imagen` ocupan el sitio de la imagen que las sigue, que hace de cartel
  (y queda sin JavaScript o al imprimir). Si la página avisa de su alto (`parent.postMessage({alto: px}, '*')`), el
  iframe se ajusta a él. Opciones y detalles: `md/incrustados.js`.
- **Piezas interactivas** (una figura con deslizadores, sin programar): una línea sola,
  `:::pieza funcion f="a*sin(b*x)" a=0..2 x=-2pi..2pi` (en inglés, `:::widget`). Cada fórmula, entre comillas y como
  en matemáticas (`2x`, `x^2`, `pi`, `sin`…); cada rango `mín..máx` (o `mín..máx@inicio`), un deslizador, salvo el de
  la variable de la pieza (el tramo) y el de `y` (el alto); un número, una constante. Hoy, `funcion`, `sucesion`
  (`a="(1 + 1/n)^n" n=1..40 limite=e`) `tangente` (`f="x^3 - 3x" a=-2..2 h=0.01..2`: la tangente en `a` y la secante) `parametrica`
  (`x="cos(3t)" y="sin(2t)" t=0..2pi`, o `:::pieza polar r="1 + cos(t)"`) `pendientes` (`f="x - y" h=0.1..1`: el campo de
  pendientes de y′ = f(x, y), la solución por un punto y Euler) y `geometria` (`A=(0,0) B=(4,0) C=(1,3)
  O="circuncentro(A,B,C)" poligonos="ABC" medidas="angulo(ABC)"`: puntos que se arrastran) `tabla` (`:::pieza tabla`, en la
  línea de antes de una tabla: se ordena y se busca en ella; o `datos="x.csv"`) `grafo` (`nodos="A B C"
  aristas="A-B B>C:3"`: un editor de grafos; «Copiar la línea» da la pieza del grafo dibujado con el ratón; con
  `algoritmo=anchura|profundidad|dijkstra|prim|kruskal desde=S [hasta=T]`, el algoritmo PASO A PASO) `ordenar`
  (`datos="5 2 8 1" algoritmo=burbuja|insercion|seleccion|mezcla|rapida`, paso a paso) y `escena`
  (`t=0..2pi animar=t O="punto(0, 0)" P="punto(cos(t), sin(t), rastro)" r="segmento(O, P)"`: puntos, segmentos,
  circunferencias, curvas y textos cuyas coordenadas son fórmulas; con `animar=t`, ▶ mueve `t` solo, en cualquier pieza). Valen en un capítulo, dentro de un bloque o una pestaña, y en una
  diapositiva, sin servidor. Una pieza PROPIA de un códice: `libroPiezas.crear(nombre, {parametros, formulas,
  dibujar, leyenda, tabla})` (la tabla, opcional, al lado de la gráfica; en la leyenda y la tabla, fórmulas TeX entre
  `$…$`; o, con la API completa, `libroPiezas.registrar`) en un script suyo (`md/libro/piezas/`, en
  `[web] scripts`); cómo, en `md/piezas/GUIA.md` (en inglés, `GUIA.en.md`; y `md/piezas/plantilla.js`, para copiarla). La librería: `md/piezas.js`.
  Una pieza la puede PROPONER un modelo (tarea «Proponer una pieza interactiva», `piezas/proponer_pieza.jl`: se dice qué
  tiene que ver el lector y a partir de qué); se comprueba sola en Chrome y se revisa, viva, en la bandeja. Tras poner o
  cambiar piezas, tarea «Comprobar las piezas interactivas».
- **Citas**: `[@id]` → «(Autor, año)»; `[@id, cap. 7]`; `[@a; @b]`; `{@id}` → «Autor (año)». Al final del capítulo,
  `## Referencias` y `<div class="referencias" data-lecturas="id1,id2"></div>` (lecturas recomendadas no citadas).
- **Escollos conocidos de markdeep 2.01**: una valla `~~~~Julia ` con un espacio al final NO se reconoce; un bloque
  sin lenguaje que parezca un dibujo se vuelve diagrama (usa ` ```none `); diagramas solo en ` ```diagram `; no uses
  `<h1>`–`<h6>` dentro de HTML propio (los toma como secciones y rompe la maqueta); las anclas de una subsección son
  `#seccion_padre/subseccion` (minúsculas, `_` por espacios y los acentos codificados, `%C3%B3`; en inglés, sin el artículo
  del principio: `## A function…` da `#function…`; compruébalas en el navegador); markdeep procesa las vallas `~~~~` incluso dentro de un bloque de comillas, así que para MOSTRAR un
  bloque ejecutable de ejemplo usa valla exterior `~~~~none` e interior con comillas. Markdeep convierte en un
  CALENDARIO (schedule) dos o más párrafos seguidos cuya primera línea lleva un año y, más adelante, «: » («…en 2020 …
  [@x]: un único modelo…»); markdeep-plus lo evita cambiando ese espacio por `&nbsp;` (opción `calendarios: true`
  para usarlos a propósito), así que no hace falta reescribir el texto. Markdeep QUITA el número escrito a mano al principio de un título
  (`#### 2. Identificar…` sale «Identificar…»: pone los suyos); para conservarlo, un carácter invisible (U+2060, «word
  joiner») entre el punto y el espacio. Dentro de una fórmula (`$…$`, `$$…$$`), `<` y
  `>` van SIEMPRE con un espacio a cada lado (`$0 < r < 1$`, no `$0<r<1$`): pegados a una letra, markdeep y el
  navegador los toman por una etiqueta HTML y rompen la fórmula, y a veces el párrafo (el importador de LaTeX ya los
  escribe así).
- markdeep 2 solo llama a UN `postRenderCallback`: los scripts de `md/` comparten el despachador
  `window.libroTrasDibujar`; nunca registres otro directamente.
- Lo que una página GUARDA DEL LECTOR (lo acertado, sus notas, su avance) va en el almacén común,
  `window.libroAlmacen` de `md/almacen.js` (`leer(modulo, defecto)`, `guardar(modulo, valor)`, y `fusion` y
  `describir` para juntar copias y contarlo en «📓 Mi cuaderno»), nunca directamente en `localStorage`: así va
  aparte para cada códice (los de una misma web comparten el navegador) y tiene sus copias (un fichero del lector,
  el servidor del códice) para no perderlo al limpiar el navegador.
  Un botón más en el globo que aparece al seleccionar texto (el de «Pregunta sobre esto» y «📝 A mis notas»), con
  `window.libroAccionesSeleccion` (`md/asistente.js`), nunca otro globo; el texto seleccionado con sus fórmulas en TeX,
  con `window.libroTextoConFormulas(rango)` (`md/copiar_formulas.js`).

## 3. Bloques ejecutables

- `~~~~ Julia live` (o con comillas): botones Ejecutar, Editar y Reiniciar; los bloques de una página comparten
  sesión, en orden, SIN ACTUALIZACIÓN EN CASCADA (como Jupyter, no como Pluto): al volver a ejecutar un bloque, los
  siguientes ya ejecutados conservan su salida; la página la apaga con un aviso y ofrece «▶ Ejecutarlos» (los de su
  lenguaje, y todos si el bloque comparte algo). Un bloque que dependa de otro lenguaje no debe FALLAR si falta lo
  compartido (cortaría los bloques posteriores de su lenguaje, que lo ejecutan antes): que lo diga. `~~~~ Julia live repl`: como la consola (expresión a expresión). `~~~~ Julia live interactivo`:
  figuras de Plots con plotly (girar, acercar); solo para 3D o figuras densas: pesan en el fichero de salidas.
- **El lenguaje** es la primera palabra de la valla: `~~~~ Julia live`, `~~~~ Python live`, `~~~~ JS live`. Cada
  lenguaje tiene su sesión (los bloques de uno no ven lo de otro) y su ejecutor: Julia, el servidor del códice;
  JavaScript, el propio navegador (`md/ejecutor_javascript.js`: funciona también sin servidor y en la web publicada;
  sus librerías se cargan con `cargar("x.js")` (una vez por sesión, como un `import`) y los módulos ES con `import("url").then(…)`; sus figuras son un
  `OffscreenCanvas` o `figura(svg)`, o un LIENZO VIVO, `lienzo(ancho, alto)`, que se ve al momento bajo el bloque
  (animaciones, WebGL con three.js, eventos del ratón y el teclado; un bloque con animación o eventos va ENTRE
  LLAVES, `{ … }`, para que sus nombres sean solo suyos: los bloques comparten el espacio global, y si otro
  redefine `g`, la animación dibujaría en su lienzo); y las
  declaraciones `let`/`const`/`class` de primer nivel se pueden redefinir, como en la consola del navegador); Python,
  también el navegador, con Pyodide (`md/ejecutor_python.js`: como un cuaderno de Jupyter; los paquetes se cargan
  solos al importarlos, los de Pyodide —numpy, pandas, scipy, scikit-learn, statsmodels, networkx, matplotlib…— y
  los de PyPI escritos solo en Python; las librerías del códice, con `import x`; necesita conexión la primera vez y
  NO admite paquetes con código nativo sin versión para WebAssembly: PyTorch, TensorFlow, numba, cvxpy…), salvo que
  el servidor del códice ejecute Python: si el ordenador tiene uv (https://docs.astral.sh/uv/), el servidor lanza un
  NÚCLEO DE PYTHON (`Julia/Servidor/src/python.jl`) con el Python de verdad y los paquetes que el códice declara en
  `[codigo.python] paquetes` (los instala uv la primera vez), y entonces los bloques de Python van a él y valen TODOS
  los paquetes (dowhy, PyTorch…). `guardar_resultados.jl` guarda también sus salidas, así que la web publicada las
  enseña (y en ella, «Ejecutar» los recalcula con Pyodide, si sus paquetes funcionan allí; los módulos que no, en
  `[codigo.python] solo_servidor`, con el nombre con que se importan: en una página que importa alguno, «Ejecutar»
  pide el servidor en vez de intentarlo). Un bloque
  de un lenguaje sin ejecutor se ve con su código, su resultado guardado si lo hay y un aviso. Un códice
  con más de un lenguaje lo declara en `libro.toml` (`[codigo]` es el principal; `[codigo.python]`, con sus carpetas,
  sus `paquetes` y su versión, `python`: página «Configuración»).
  Los bloques de una página los reconoce SIEMPRE `Julia/Servidor/src/bloques.jl` (`bloques_de_pagina`), y en la
  página, `md/markdeep-plus.js` (clase `lenguaje-…`): nunca otra expresión regular propia.
- **Datos entre lenguajes**: un bloque deja un dato para los de otro lenguaje con `compartir(nombre, valor)` (Julia y
  Python; en JavaScript, `compartir("nombre", valor)`), y los demás lo leen en `compartido.nombre` (JavaScript) o
  `compartido["nombre"]` (Python). Viaja como datos (números, cadenas, listas, diccionarios; una matriz, como lista
  de FILAS; los `NaN`, como `null`; un `struct`, sus campos; hasta 2 millones de números). Lo que comparte un bloque
  de Julia se GUARDA con su resultado en `index.salidas.js`: sin servidor (la web publicada), los bloques de
  JavaScript dibujan con los datos guardados. Así, Julia calcula y JavaScript dibuja (el capítulo «Julia y
  JavaScript juntos» del códice de ejemplo, con three.js). Y AL REVÉS: un bloque de JavaScript llama a la sesión de
  Julia de la página con `julia(código, variables)` (una promesa con el valor como datos; las variables llegan con
  su tipo: una lista de filas iguales de números, una matriz), y pone CONTROLES sobre su lienzo,
  `deslizador(nombre, {min, max, valor, paso}, alCambiar)` y `boton(nombre, alPulsar)`: pequeñas aplicaciones en
  las que JavaScript atiende al lector y Julia calcula. Desde Python, `await julia(código, variables)` (las variables,
  un diccionario; un error de Julia, `ErrorDeJulia`). Antes, la página ejecuta los bloques de Julia anteriores que
  falten. NECESITA EL SERVIDOR: en la web publicada, la promesa se rechaza con un aviso (el bloque debe verse bien
  sin él: lo inicial, con lo compartido y guardado).
- **La API de los bloques en inglés** (para un códice en inglés; valen también en cualquier otro): `share` por
  `compartir` (en Julia, `share(name, value; digits = 6)`), `shared` por `compartido`, y en JavaScript `canvas`,
  `slider(name, {min, max, value, step}, onChange)`, `button`, `load` y `figure` por `lienzo`, `deslizador`,
  `boton`, `cargar` y `figura`; en Python, `JuliaError` por `ErrorDeJulia`. `julia(…)` se llama igual.
- Los ejecuta el **servidor del códice** que arranca el lector (`julia Julia/Servidor/arrancar.jl`, en el primer puerto
  libre entre el 8100 y el 8119, que las páginas encuentran solas con `md/servidor.js`; nunca un puerto fijo). Sin
  servidor, cada bloque muestra el resultado guardado en `index.salidas.js`, que genera
  `julia --project=. Julia/Servidor/guardar_resultados.jl Temas/<Capítulo>/index.html` (el panel avisa cuando cambian
  los bloques o el código de las librerías que usan, y lo rehace con «Poner al día»).
- Criterios: bloques de menos de ~15 s (límite 60 s), con SEMILLA si hay azar, sin rutas absolutas (el servidor
  ejecuta en una carpeta temporal: los ficheros de datos, con `joinpath(@__DIR__, …)`). Los ejemplos de USO con su
  salida escrita a mano pasan a ser bloques ejecutables (sin la salida a mano); los listados del código interno de las
  librerías, no.
- **Ejercicios que se corrigen solos**: `~~~~ Julia live ejercicio` (el código de partida) y, JUSTO DETRÁS, sus pruebas,
  `~~~~ Julia pruebas`, y si se quiere una solución, `~~~~ Julia solucion` (en inglés, `exercise`, `tests`,
  `solution`; igual en Python y JavaScript). No se ven en la página. Cada línea de las pruebas es una prueba que tiene
  que dar `true` (las que empiezan con espacios, `end`, `)`, `]` o `}` siguen la anterior; el comentario del final es
  su nombre); mejor COMPARACIONES (`f(3) == 14`, `≈` para decimales), que al fallar dicen qué dio y qué se esperaba.
  Las de Julia necesitan el servidor; las de Python y JavaScript, no. `guardar_resultados.jl` comprueba que la solución
  de cada ejercicio pasa sus pruebas (y avisa si no): las de Julia, con el servidor; las de Python, con su núcleo (si
  hay uv); las de JavaScript, con Node (sin lo que solo hay en el navegador: el lienzo, `julia(…)`…). Las pruebas y la
  solución están en el fuente de la página: no sirven para un examen. Detalles: `Julia/Servidor/src/ejercicios.jl` y
  `md/ejercicios.js`. Los ejercicios de una sección los puede PROPONER un modelo (tarea «Proponer ejercicios que se
  corrigen solos», `ejercicios/proponer_ejercicios.jl`): se comprueban solos ejecutándolos igual (la solución tiene
  que pasar sus pruebas, tras los bloques anteriores del capítulo) y se revisan en la bandeja; al aceptarlos, van al
  final de su sección.
- Los bloques con un modelo de lenguaje usan `ModeloGrabado("<nombre>")` (graba y reproduce; cualquier cambio en el
  texto de un prompt obliga a regrabar con `CODICE_LLM_GRABAR=1`).

## 4. El código: librerías, prácticas y proyectos

- **Patrón librería + prácticas**: las librerías en la carpeta `[codigo] librerias` de `libro.toml` (se cargan entre sí
  sin ruta: `include("Otra.jl")`); las prácticas en `<practicas>/<carpeta del capítulo>/` (MISMO nombre que en
  `Temas/`), y las cargan con ruta relativa (`include("../../Libreria/Busqueda.jl")`, según la carpeta).
- **Librerías en subcarpetas** (p. ej. un paquete traído de otro proyecto, `Libreria/Paquete/src/…`): arriba, un
  fichero de ENTRADA (`Libreria/Paquete.jl`, con `include(joinpath(@__DIR__, "Paquete", "src", "Paquete.jl"))` y
  `using .Paquete`) que es lo que cargan páginas y prácticas. La ayuda emergente, las huellas del panel y la búsqueda
  de choques siguen los `include` por toda la cadena (`include("x.jl")` relativo al fichero que lo hace e
  `include(joinpath(@__DIR__, …))`; función `incluidos` de `Julia/Servidor/src/configuracion.jl`): otras formas de
  `include` no se ven. Si la librería es COPIA de otro proyecto, una pieza `copias` con pares de carpetas en
  `piezas_libro.json` y una tarea que la sincroniza (`herramientas/comprobar/copiar.jl original copia`, tipo de tarea `julia_sistema`).
- **Principios** (los del autor del sistema; el `CLAUDE.md` de un códice puede cambiarlos): Julia lo más puro
  posible, mínimas dependencias (se consulta antes de añadir un paquete); la comprensión antes que la eficiencia:
  código legible, nombres expresivos en el idioma del códice, pasos explícitos que reflejen el pseudocódigo del texto;
  comentarios didácticos que conecten cada bloque con la teoría; interfaz con FUNCIONES COMO ARGUMENTO (vecinos,
  heurística, energía…); compatibilidad con Julia 1.10.
- **Docstrings**: la primera línea sangrada es la FIRMA (`    f(x, y; k) -> Tipo`). De ellos sale la ayuda emergente
  de las páginas (`md/ayuda_julia.js`, tarea «Regenerar el índice de la ayuda emergente»). Los que faltan (y la firma
  de los de Julia que no empiezan por ella) los puede PROPONER un modelo (tarea «Proponer los docstrings que faltan»,
  `ayuda/proponer_docstrings.jl`), con el estilo de los que ya hay: se comprueban solos (la firma, con los argumentos
  de la definición; el fichero, válido con ellos) y se revisan en la bandeja; al aceptarlos, van a su sitio en el fichero.
- Una librería no supone que se carga en `Main` (usa `@__MODULE__`).
- **Choques de nombres** entre librerías (se cargan juntas en la misma sesión): sin módulo salvo que la librería sea
  grande o tenga un TIPO que chocaría con otro y no se pueda renombrar con naturalidad. Solo chocan tipos con el mismo
  nombre (o tipo y función) y métodos con la MISMA firma; ante un choque, primero RENOMBRAR. Ojo con los nombres
  internos con `_`, que también chocan. Al crear o ampliar una librería: tarea «Buscar choques de nombres».
- **Prácticas**: scripts de VS Code con celdas `##` y explicaciones en `#= … =#`, con una cabecera «CÓMO USARLO EN
  VS CODE». Ojo: una línea que empieza por `##` es una celda nueva (cuidado con tableros o laberintos escritos como
  texto); en un fichero, una cadena sola justo antes de otra línea es un DOCSTRING de lo que sigue; `@which` y
  compañía necesitan `using InteractiveUtils` fuera de la consola. Tarea «Ejecutar todas las prácticas» tras tocar
  una librería. La práctica de un capítulo se puede MONTAR con sus bloques (tarea «Proponer la práctica de un
  capítulo», `practicas/proponer_practica.jl`, de Julia, de Python o de JavaScript, que es un script de Node): una
  celda por bloque, con las rutas de las librerías relativas a su carpeta; los ejercicios, lo que usa datos de otro
  lenguaje y, en JavaScript, lo que solo hay en la página (el lienzo, las figuras, los controles) se quedan en el
  capítulo, y lo que falla a propósito va en un `try`. Un modelo solo redacta la cabecera y la explicación de cada celda (o nadie: el
  título de su sección); se comprueba ejecutándola y se revisa en la bandeja.
- Al tocar una librería: comprobar sus prácticas y los bloques del capítulo (el panel marca qué páginas dependen de
  su código, por la HUELLA del código sin comentarios: cambiar un comentario no obliga a rehacer nada).
- **Librerías y prácticas de Python y JavaScript** (las carpetas de `[codigo.python]` y `[codigo.javascript]`; sin
  declarar, `Python/Librerias`, `Javascript/Practicas`…): valen las mismas herramientas. Los bloques las cargan con
  `import ejemplo` (también paquetes, con sus `import` relativos) y `cargar("ejemplo.js")`, y el panel los sigue para
  sus huellas (sin comentarios ni docstrings). La ayuda emergente las LEE sin ejecutarlas: en Python, el docstring de
  cada función y clase del primer nivel (si su primera línea es la firma, `media(xs) -> float`, se muestra como tal;
  si no, la de su `def`); en JavaScript, el comentario JSDoc (`/** … */`, con `@param` y `@returns`) justo antes de
  cada `function`, `class` o `const f = (…) =>`. Lo que empieza por `_` no sale. Las prácticas de Python, con celdas
  `# %%` y la carpeta de las librerías en `sys.path` (relativa: VS Code las ejecuta desde su carpeta); las de
  JavaScript, scripts de Node (una librería que quiera servirles termina con
  `if (typeof module !== "undefined") module.exports = {…}`). «Ejecutar todas las prácticas» las ejecuta (Python con
  uv y los paquetes de `[codigo.python]`; JavaScript con Node) y el paquete de prácticas las lleva.

## 5. Normas del texto

- **Capítulos por su nombre**, con enlace, nunca por número (los números los pone el índice y cambian al reordenar).
- **Dependencias hacia delante**: en una lectura lineal, un capítulo no da por visto lo de uno posterior. Un anticipo
  va en futuro («lo veremos en…»), nunca «como ya vimos» de algo posterior. Si una sección o un bloque NECESITA un
  capítulo posterior: al principio, `!!!avanzado: ⏭ Requiere el capítulo de <Nombre>` (se puede saltar y volver), y
  en el capítulo posterior, `!!!note: ⏮ Ahora puedes volver a…` con el enlace a esa sección.
- **Secciones avanzadas**: `{avanzado}` al final del título de una sección o subsección (`## Título {avanzado}`; en
  el panel, «Escribir», botón «Avanzada», que la marca o la desmarca) la señala como prescindible en una primera
  lectura. No sale en el texto ni cambia el ancla: se ve como una etiqueta junto al título (y en el índice) y llega a
  `Mapa/secciones.json` (`"avanzada": true`), donde la ven los cursos que quieran quitarla (`sin` de `curso.json`).
  No confundirla con el bloque `!!!avanzado`, que avisa de una dependencia hacia delante.
- **Referencias**: ninguna escrita de memoria sin verificar (tarea «Verificar todas las referencias»: Crossref, arXiv,
  OpenLibrary); preferir DOI/ISBN y versiones de acceso abierto; un ejemplo o un dato que no procede de una fuente no
  se le atribuye.
- **Imágenes**: cada una en el registro `img/creditos.json` (origen, autor, licencia); mejor figuras propias y
  REPRODUCIBLES (un `img/figuras.jl` por capítulo) que imágenes ajenas; las ajenas, de licencia comprobada.

## 6. El índice, el mapa de conceptos y los cursos

- **Índice**: `Temas/indice.json`; la sección «Contenido» de la portada se genera de él (no se editan esas tarjetas
  a mano). Un capítulo nuevo se crea en la página «Contenido» del panel («＋ Capítulo nuevo»; o, si se crea la carpeta a mano,
aparece allí como «fuera del índice»); renombrar su carpeta o retirarlo, también ahí (menú «⋯»), nunca a mano: así se
cambian sus rutas en todo el códice. La primera parte
  puede ser una franja a todo el ancho encima de las demás (una introducción) y la última, una franja debajo (un epílogo y
  los apéndices). Un capítulo con `"numerado": false` no lleva número; uno con `"letra": "A"` es un APÉNDICE: lleva la
  letra, no cuenta en la numeración y su página dice «Apéndice A» encima del título.
- **Mapa de conceptos** (`Mapa/conceptos.json`): un concepto es una idea con nombre que el códice EXPLICA, definida en
  UNA sección; si otra la usa, es una APARICIÓN. Requisitos solo DIRECTOS, con su fuerza (`necesario` o `recomendable`)
  y su porqué. Criterios completos en `herramientas/mapa/README.md`. Los propone un modelo sección a sección (tarea
  «Proponer los conceptos de un capítulo») y se ACEPTAN en la bandeja; al revisar, mirar sobre todo los requisitos.
  El nombre y los alias de cada concepto son también los términos del GLOSARIO EMERGENTE de las páginas (subrayados
  con su definición en un globo: `md/glosario.js`): un alias demasiado genérico se marcaría donde no toca, así que
  mejor alias concretos. `[web] glosario = "no"` en `libro.toml` lo quita.
- **Cursos**: cada asignatura que usa el códice es un curso = un itinerario sobre él (`Cursos/<id>/curso.json`), en la
  página «Cursos» del panel.

## 7. El panel y el mantenimiento

- `julia herramientas/panel/panel.jl` (o `panel.bat`): `http://127.0.0.1:8200`. **Estado**: el códice como una cadena de
  piezas (lo que escribe el autor, lo que se deriva solo, lo que propone un modelo de lenguaje, lo que se publica), con
  el estado de cada una y «⟳ Poner al día» (rehace lo desfasado en orden; lo que usa un modelo, solo si se marca; sin abrir el panel, lo mismo con
  `julia --project=Julia/Servidor herramientas/panel/poner_al_dia.jl [--ver] [--llm]`).
  **Revisar**: todo lo que espera al autor (nada de lo que propone un modelo se publica sin revisar; también las
  observaciones de la REVISIÓN CRÍTICA de un capítulo, tarea «Revisión crítica de un capítulo»,
  `revision/revision_critica.jl`: un modelo señala, sección a sección y con el trozo literal del texto, lo que no
  entendería un lector que empieza, las dependencias hacia delante, errores, notación incoherente, lo que no casa con
  los resultados guardados y lo que pide una fuente; no cambia nada: se arregla en el texto). **Publicar**:
  lista previa, guardar en el repositorio (commit + push, con aviso de secretos) y preparar `publicar/`.
- **El asistente de «Escribir»** (botón «Asistente»): sobre el trozo seleccionado (o el párrafo del cursor), el modelo
  del autor lo aclara, propone un ejemplo, revisa la redacción o la notación, o hace lo que se le pida
  (`editor/asistente_escribir.jl`, en el proceso del panel y en segundo plano). Es una SUGERENCIA: retocable,
  comprobada sin modelo (los avisos nuevos del editor; las citas, referencias y etiquetas del trozo que se perderían;
  los escollos de markdeep; que su código sea válido) y solo entra en el texto cuando el autor la pone. Sin modelo por
  la API, la petición se copia para cualquier chat y la respuesta que se pega se comprueba igual.
- **Buscar en el códice** (la página «Buscar» del panel, `buscar/buscar.jl`): sin modelo, los conceptos del mapa (dónde
  se explican, qué necesitan, quién los pide), las funciones de las librerías (y quién las usa) y las secciones con
  todas las palabras («entre comillas», una frase). Una PREGUNTA LIBRE va al modelo del autor con los fragmentos que da
  esa búsqueda, numerados: responde citándolos con [n], que llevan a su sección (sin modelo, para cualquier chat).
- Qué rehacer tras cada cambio (el panel lo dice; esto es la regla): texto de un capítulo → secciones y anclas
  (tarea «Actualizar el mapa»), y lo que depende de ellas; bloques ejecutables o librerías → sus salidas; librerías →
  la ayuda y las prácticas; registros (referencias, créditos, cursos, índice) → su tarea de actualizar.
- Una herramienta nueva de mantenimiento se declara en `herramientas/panel/tareas.json` (o `tareas_libro.json`, si
  es propia del códice) y, si genera algo, su pieza en `piezas.json` (o `piezas_libro.json`). Las tareas son una lista
  cerrada de datos validados: el panel no ejecuta órdenes libres. Una herramienta PROPIA de un códice (que solo tiene
  sentido para él) va en `herramientas/libro/`, que `sistema.toml` excluye: no se propaga a otros códices.
- Las órdenes de cada herramienta: `herramientas/README.md` (en inglés, `herramientas/README.en.md`).
- **Las herramientas del sistema están escritas en JULIA** (no hace falta Python): cada una es un `.jl` en
  `herramientas/<carpeta>/`, un MÓDULO que usa la base común `herramientas/comun/Comun.jl` (configuración del códice,
  JSON con orden, texto con su fin de línea, comodines…), y se ejecuta en el entorno del SISTEMA, no en el del códice:
  `julia --project=Julia/Servidor herramientas/<carpeta>/<herramienta>.jl`; en el panel, tareas de tipo
  `julia_sistema`, o el panel la carga y la llama en su proceso (las páginas que editan registros). Una herramienta
  nueva, igual. Solo quedan fuera de Julia unos scripts de Node, opcionales (las anclas del mapa con Chrome, dos
  pruebas del navegador y la portada de códice, `imagenes/portada/`).
- **Guardar un registro** (JSON, `.js`…): se escribe en `x.tmp` y se pone en su sitio con `reemplazar_fichero(tmp, x)`
  (`herramientas/comun/reemplazar.jl`, exportado por `Comun`; solo Base, así que lo pueden incluir también los scripts
  que no cargan `Comun`). NUNCA `mv(tmp, x; force = true)`: en Windows, si otro programa tiene el fichero abierto
  (Nextcloud mientras lo sube, un editor), `mv` lo BORRA para reintentar y el registro desaparece (pasó al revisar
  imágenes, 26-11-2026). `reemplazar_fichero` reintenta sin borrar y, si no puede, avisa con el original intacto.

- **Los textos que el sistema pone en las páginas** (al tocar `md/`): cada texto visible pasa por `t("…")` (o
  `tn(n, "uno", "varios")`) de `md/idioma.js`, con el texto en español como clave y siempre LITERAL; su traducción, en
  los catálogos `md/idiomas/<código>.js`. En el servidor del códice, igual con el `t("…"; hueco = valor)` de
  `Julia/Servidor/src/idioma.jl`; en una página HTML de texto fijo, el atributo `data-t` (y `data-t-title`…).
  Una herramienta que ESCRIBE una página del códice (un capítulo, un curso nuevos) pone sus textos de muestra con el
  mismo `t()` (`using Main.Comun.Idioma: t` e `Idioma.cargar!(raiz)`) y el `lang` del códice; en el esqueleto de un
  códice nuevo, `{{t:texto}}`. Las instrucciones del asistente del lector a su modelo, por idioma:
  `md/idiomas/asistente_<código>.js` (traducción de `md/asistente_instrucciones.js`, con las mismas claves).
  `julia --project=Julia/Servidor herramientas/idiomas/traducciones.jl` (y, en el panel, la pieza «Traducciones») dice qué falta traducir.
- **Los textos para el AUTOR** (el panel, las herramientas, el Scriptorium) salen en el IDIOMA DEL AUTOR, que es una
  preferencia personal (el selector 🌐 del Scriptorium, `~/.libros-vivos/preferencias.toml`; `CODICE_IDIOMA_AUTOR=en`
  lo impone para probar), independiente del idioma del códice. En las páginas del panel, el mismo `t()` de
  `md/idioma.js` (el panel lo pone en el idioma del autor, con su catálogo `herramientas/idiomas/<código>.js`); en
  Julia, `ta("…"; hueco = valor)` y `tna(n, "uno", "varios")` (exportados por `Comun`), nunca `t`, que es el del
  códice. Un texto de unos DATOS (los nombres y descripciones de `tareas.json` y `piezas.json`, el esquema de
  «Configuración») se traduce al mandarlo a la página con `ta_dato`; en una tabla de Julia se marca con
  `ta_luego("…")` para que la comprobación lo encuentre. El Scriptorium, con su catálogo `biblioteca/idiomas/`.
  Las instrucciones a los modelos que proponen algo PARA EL CÓDICE (resúmenes, conceptos, pegamento, preguntas, usos),
  en el idioma del códice: `instrucciones_modelo("nombre", raw"""…""")` (la versión española en el código; las
  demás, en `herramientas/idiomas/modelos_<código>.toml`); también los avisos que se le devuelven al modelo en los
  reintentos (los de `LLM.pedir_json`, entradas `llm.…`) y las notas que una herramienta escribe en un fichero del códice.
  Un texto que una herramienta ESCRIBE en el códice (créditos, citas, descripciones), con `t()` e `Idioma.cargar!(raiz)`.
  Las traducciones que faltan las puede proponer un modelo (tarea «Proponer las traducciones que faltan», `idiomas/proponer_traducciones.jl`):
  esperan en la bandeja y solo entran en el catálogo al aceptarlas. La comprobación mira los tres conjuntos (lector, autor,
  Scriptorium), cada uno con su catálogo; `--fusionar [autor|scriptorium] en [--sin-huerfanas] f.json` añade
  traducciones.

## 8. Al trabajar con Claude Code en un códice

- **Skills del sistema** (en `.claude/skills/codice-*`, que viajan con el sistema y se ponen al día con él):
  `codice-presentaciones` (preparar o revisar la presentación de un capítulo) y `codice-figuras-y-piezas` (elegir y
  escribir una pieza interactiva, un lienzo de JavaScript, una figura de Julia o una página incrustada). Se usan solas
  cuando la tarea es de lo suyo; en un códice en inglés se sigue su versión inglesa, el `SKILL.en.md` de su carpeta (lo
  dice su `SKILL.md`). Una skill PROPIA de un códice, con otro nombre (sin `codice-`).
- Commit y push solo cuando el autor lo pida.
- Antes de borrar o sobrescribir algo, mirarlo; lo retirado va a una carpeta `_antiguos/`.
- Los procesos largos contra un modelo de lenguaje (resúmenes, preguntas, conceptos…) son a prueba de cortes: si se
  cortan, se relanzan y siguen.
- Al acabar un cambio en el texto o el código: comprobarlo (la página en el navegador, la práctica ejecutándola, el
  estado del panel) antes de darlo por hecho.
