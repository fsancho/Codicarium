# Un panel para mantener libros vivos (planificación)

Rediseño del panel de mantenimiento (`herramientas/panel/`) para que sirva a OTROS autores que quieran mantener un libro
con la misma metodología, y para explicar en presentaciones y tutoriales cómo funciona por dentro. Prueba de concepto
(24-11-2026). Relacionado: la idea de una plataforma de libros vivos (memoria del proyecto), `PLAN_ITINERARIOS.md` y
`PLAN_ASISTENTE.md`.

## 1. El problema

El panel actual refleja cómo fue CRECIENDO, no cómo se USA: 12 recuadros de estado, 29 tareas en 12 grupos («Páginas»,
«Ayuda de las librerías», «Mapa de conceptos»…) y cuatro páginas de revisión (Imágenes, Itinerarios, Referencias,
Autoevaluación), cada una con su estilo. Sirve a quien ya sabe qué hay que regenerar y cuándo; un autor nuevo no puede
deducirlo, y tampoco se ve en él la lógica del sistema (qué sale de qué, qué revisa una persona, qué se publica).

## 2. La idea: el libro como una cadena de PIEZAS

Todo lo que mantiene el panel es una pieza de una cadena, en cuatro capas:

| Capa | Qué es | Ejemplos | Quién la hace |
|---|---|---|---|
| **Fuente** | lo que escribe el autor | capítulos, librerías, prácticas; registros: conceptos, catálogo, cursos, referencias, imágenes | el autor |
| **Derivada** | se rehace sola con una tarea; NUNCA se edita a mano | resultados de los bloques, ayuda, secciones y anclas, citas, créditos, cursos y manifiesto, índice del asistente, modelos entrenados | una tarea |
| **LLM** | la propone un modelo de lenguaje a partir del propio libro | resúmenes, textos de enlace, preguntas de autoevaluación, usos, respuestas grabadas | un LLM + la revisión del autor |
| **Publicación** | lo que sale | la web estática, el paquete del alumno, el repositorio | una tarea |

Cada pieza declara **de qué depende**; así el panel sabe qué queda desfasado cuando cambia algo (como `make`) y lo
puede enseñar. Un solo vocabulario de **estados** en todo el panel: *fuente*, *al día*, *desfasada* (cambió algo de lo
que depende), *por revisar* (generada por un LLM, o un registro con entradas sin revisar), *error* y *sin comprobar* (el
panel aún no sabe calcularlo).

Dos principios, visibles en la interfaz:
- **El humano en el bucle**: todo lo que genera un LLM lleva su distintivo y no se publica sin la revisión del autor (como
  ya hacen las preguntas, los resúmenes y los textos de enlace).
- **Nada derivado se toca a mano**: cada pieza derivada dice de dónde sale y con qué se rehace.

## 3. Las zonas del panel nuevo

1. **Estado** (la maqueta): el esquema de las cuatro capas, con el estado de cada pieza; su FICHA (qué es, por qué
   existe, dónde está, qué necesita y qué la necesita, cómo se rehace —tarea y comando—, dónde se revisa, si se publica).
   La ficha es también documentación.
2. **Poner al día**: un botón que mira qué está desfasado y lanza en orden lo necesario (orden topológico de las
   piezas). Lo que usa un LLM, con su tiempo estimado y confirmación. Las tareas sueltas siguen en «Herramientas».
3. **Revisar**: UNA bandeja con todo lo pendiente de revisión (preguntas, resúmenes, textos de enlace, referencias,
   imágenes), con la misma interfaz (aceptar, editar, quitar, marcar revisado) y contadores.
4. **Cursos**: la capa de cursos sobre el libro (cada asignatura, su itinerario, sus itinerarios recomendados).
5. **Publicar**: una lista previa (todo al día, nada pendiente que deba salir, git limpio, paquete actualizado) y publicar.

Transversales: **«Cómo funciona»** (recorrido guiado sobre el esquema: la base de presentaciones y tutoriales) y el modo
**«Explicar»** (cada pieza enseña por qué existe; apagado, el panel queda limpio para el uso diario).

## 4. Lo propio de cada libro, en un fichero

Hoy las piezas están implícitas en `panel.jl` (la función `estado()` y la lista `TAREAS`). En el panel nuevo, lo propio
del libro va en datos: `herramientas/panel/piezas.json` (HECHO para la maqueta: 24 piezas, sus capas, dependencias,
ficheros, tarea, comando y página de revisión). Para otro libro se cambia ese fichero, no el panel.

Falta (para pasar de maqueta a panel):
- El ESTADO de cada pieza lo calcula hoy la página (`ESTADO_DE` en `estado.html`, a partir de `/api/estado`). Debe
  pasar al servidor y salir de reglas declaradas en `piezas.json` (p. ej. «más reciente que», «huella distinta»,
  «entradas con revisado = false»), para que otro libro no tenga que programarlas.
- Las TAREAS siguen siendo una lista cerrada (es lo que da la seguridad: el panel no ejecuta órdenes libres); solo
  cambia dónde está escrita: en un fichero de datos validado al arrancar, no en el código.

## 5. La maqueta (24-11-2026)

`herramientas/panel/estado.html`, servida en `http://127.0.0.1:8200/estado` (enlace «Estado del libro (maqueta)» en la
cabecera del panel actual), con `herramientas/panel/piezas.json` (`/api/piezas`). Datos REALES (`/api/estado`,
`/api/tareas`). Qué hace:
- Las cuatro capas en columnas, con flechas entre piezas de columnas vecinas (las que se saltan una columna o van hacia
  atrás solo se ven al realzar una cadena: si no, cruzan las tarjetas).
- Al pasar el ratón por una pieza, su cadena: lo que necesita y lo que depende de ella; al pulsarla, su ficha, con
  «▶ Ejecutar ahora» si su tarea no necesita datos (la misma API y la misma consola que el panel actual).
- Modo «Explicar cada pieza» (se recuerda) y recorrido «▶ Cómo funciona» (11 pasos desde la fase 6) (flechas del teclado, Esc), que
  realza cada capa y, en «Cuando cambias un capítulo…», toda la cadena que arrastra.
- Se puede imprimir (sin consola ni botones).

Lo que enseñó el primer vistazo (con el estado real de hoy): 4 desfasadas (secciones y anclas, cursos y manifiesto,
modelos entrenados, repositorio), 9 al día, 6 fuentes y **5 sin comprobar** (citas y fuentes, créditos, índice del
asistente, usos y la web): el panel actual no sabe si están al día. Es el primer hueco que hay que cerrar.

## 6. Fases

1. [x] Diseño (este documento) y maqueta de «Estado» con datos reales (24-11-2026).
2. [x] Cerrar los «sin comprobar»: una regla de estado para cada pieza (fechas o huellas de sus fuentes). HECHO
   (24-11-2026), en `panel.jl` (`estado_derivadas`) y `herramientas/panel/huellas.jl`:
   - las cinco que no se comprobaban: citas y fuentes, créditos, índice del asistente (por las fechas de sus fuentes, que
     son ficheros de datos), usos («quizá» si su documentación es posterior: `usos.jl --desfasados` decide por huellas) y
     la web (`publicar/.publicacion` frente al último commit; preparar no es subir);
   - HUELLA DEL CÓDIGO en vez de fecha: `huella_codigo` lee el código con el analizador de Julia y deja fuera
     comentarios, docstrings, números de línea y cadenas sueltas (comprobado: comentarios, docstrings y líneas en blanco
     no la cambian; un número o el cuerpo de una función, sí); y `huella_en_fecha` saca de GIT el código tal como estaba
     cuando se generó algo. Regla (`situacion_codigo`): al día si es posterior a su código, o si la huella de entonces
     (git) o la registrada (al rehacerlo desde el panel o con «✓ Sigue valiendo», `huellas.json`) es la de hoy;
     «desfasada» si cambió el código; «quizá» solo sin git. Las salidas miran solo las librerías que carga cada página
     (`librerias_de`). Resultado: de 25 páginas «quizá» a 0, y una desfasada DE VERDAD (Sistemas de Agentes LLM:
     `invokelatest` en los mensajes de error); el falso aviso del autómata celular, resuelto.
   - Pendiente: `/api/estado` tarda unos 12 s (las huellas y git): cachear por fecha de los ficheros. Y cambiar las
   reglas por FECHAS por HUELLAS donde den falsos avisos: el 24-11 «Modelos entrenados» seguía desfasada tras reentrenar
   la CNN porque `NCA.jl` era posterior a `nca_corazon.bin`, y solo había cambiado un docstring y un comentario. Regla
   buena: guardar al entrenar la huella del código SIN comentarios ni docstrings y compararla.
3. [x] Estado calculado en el servidor a partir de reglas declaradas en `piezas.json`; tareas en un fichero de datos.
   HECHO (24-11-2026):
   - TAREAS en `herramientas/panel/tareas.json` (las 29), interpretadas por `tareas.jl`: programa (julia_libro,
     julia_sin_inicio, julia, python, git), script y argumentos en orden: fijos, o de un parámetro (posicional, opcion
     con prefijo y lista, bandera, variable de entorno, pagina) con su patrón, obligatorio y si_vacio; y dos dinámicos
     (paginas_desactualizadas, paginas_todas). Se valida al arrancar (scripts que existen, patrones que compilan, ids
     únicos): si algo falla, el panel no arranca. Comprobado contra el código anterior: 54 de 55 casos con la MISMA
     orden; el otro, mejor mensaje («falta la página» en vez de un KeyError). `panel.jl` pierde unas 200 líneas.
   - ESTADO en el servidor: `reglas.jl` + `/api/piezas_estado`. Cada pieza declara su `regla` en `piezas.json`: tipos
     GENÉRICOS (`fuente`, con un recuento opcional; `fechas`: un fichero derivado frente a sus fuentes, con comodines *
     y destinos emparejados por carpeta, un problema por comprobación) y PROPIOS de este libro (salidas, modelos,
     revision, resumenes, pegamento, preguntas, grabaciones, web, paquete, git). La página ya no calcula nada: dibuja.
     Comprobado contra lo que calculaba la página: 23 de 24 piezas iguales (la otra, git, por los ficheros nuevos).
   - Las huellas se CACHEAN (rutas y fechas; las de git, por fecha): el estado, de unos 12 s a 4 s la primera vez y
     0,7 s las siguientes.
4. [x] «Poner al día» (orden topológico; confirmación y tiempo estimado en lo que usa un LLM). HECHO (24-11-2026):
   - el PLAN lo hace el servidor (`plan_al_dia` en `reglas.jl`, `/api/plan_al_dia`): las piezas en orden de dependencias
     (Kahn sobre `depende_de`) y, de cada problema, la primera acción que es una tarea, sin repetir; las páginas con las
     salidas desfasadas, juntas en un paso. No entran los avisos dudosos, lo que solo puede hacer el autor (revisar; se
     cuenta aparte) ni las tareas con `"poner_al_dia": false` en `tareas.json` (publicar, git, comprobaciones…);
   - en la página, «⟳ Poner al día» abre el plan: lo que usa un LLM (`"llm": true` en `tareas.json`) va DESMARCADO y con
     su duración; «Empezar» ejecuta los marcados uno tras otro y, TRAS CADA PASO, vuelve a pedir el plan (rehacer algo
     puede desfasar lo que depende de ello: aparece como paso nuevo); se para si un paso falla, a petición o a los 20;
   - comprobado: con dos registros «tocados» (créditos y referencias), plan de 2 pasos, ejecutados en orden, «nada que
     rehacer» al final y los ficheros regenerados, idénticos (git no ve cambios).
5. [x] Bandeja única de revisión (unifica las cuatro páginas actuales). HECHO (24-11-2026), `/revisar`
   (`revisar.html` + `bandeja.jl`):
   - UNA cola con todo lo pendiente de revisión: preguntas de autoevaluación (las dudosas y con fallo, primero),
     resúmenes, textos de enlace, referencias e imágenes; contadores y filtro por tipo (`?tipo=…` en la dirección);
   - la MISMA tarjeta para todo (qué es, por qué está pendiente y su contenido para leerlo) y las mismas acciones:
     «✓ Revisado», «Quitar» (las preguntas), «Editar →» (abre su editor de siempre EN ese elemento: las páginas de
     revisión bajan a `#elemento` y lo señalan) y «deshacer» de lo hecho en la sesión; con teclado (A, E, Q, ← →);
   - las cuatro páginas se quedan para lo que solo ellas hacen (verificar referencias, pegar BibTeX, versiones de los
     textos, editar opciones…); la bandeja guarda con LAS MISMAS funciones que ellas, así que los registros no cambian;
   - el estado del libro lleva a ella («Revisar →» de cada problema, filtrado por tipo; «Poner al día» cuenta lo que
     espera al autor y enlaza aquí);
   - comprobado: un elemento de cada tipo desmarcado, recorrido y revisado con el teclado, y los registros, idénticos a
     git después.
   - El recorrido «Cómo funciona» pasa a 10 pasos: cómo sabe que algo está desfasado (huellas y git), Poner al día,
     Revisar y Para otro libro.
6. [x] «Publicar» con lista previa; zona «Cursos». Incluye el REPOSITORIO desde el panel (24-11-2026: hoy la pieza
   «Repositorio» solo se puede consultar, con «Ver el estado de git»; el commit y el push se hacen fuera):
   - tarea «Guardar en el repositorio»: enseña primero qué ficheros entran, pide el mensaje, y hace commit + push; sin
     forzar nunca, y si hay algo por bajar del otro ordenador se para y lo dice;
   - tarea «Traer lo del otro ordenador»: el `git al-dia` de `GIT_LEEME.md` (fetch + reset SIN --hard), para el flujo con
     Nextcloud;
   - avisos ANTES del commit: ficheros que puedan llevar claves (`llm.toml` ya está en `.gitignore`, pero comprobar
     cualquier fichero nuevo con aspecto de secreto) y piezas derivadas desfasadas («vas a guardar con el paquete sin
     regenerar»).
   HECHO (25-11-2026):
   - PÁGINA «PUBLICAR» (`/publicar`, `publicar.html`), en tres pasos: (1) la LISTA PREVIA: piezas del libro al día (con
     las que no lo están y «Poner al día →»), lo que espera revisión (no bloquea: lo no revisado no se publica), la web en
     libro.toml, el paquete (con «Generar el paquete») y el repositorio guardado y subido; (2) GUARDAR EN EL REPOSITORIO;
     (3) PREPARAR LA PUBLICACIÓN (la tarea de siempre, con o sin zip, y «Abrir la carpeta publicar/»). Subir es del autor.
   - REPOSITORIO: `herramientas/repositorio/repositorio.py estado [--red] | guardar | subir | traer`, por `/api/repositorio`.
     Guardar: enseña los ficheros que entran (por carpetas), pide el mensaje (entra a git por la entrada estándar), pregunta
     antes a GitHub y se para si hay commits sin traer, comprueba que la lista es la que se vio (su «huella»), BLOQUEA si
     algún fichero parece llevar un secreto (por el nombre: llm.toml, .env, claves…; por el contenido: claves privadas,
     «sk-…», tokens de GitHub, AWS, Slack, «Bearer …»; sin enseñar el texto) o pasa de 95 MB, y hace add + commit + push,
     NUNCA forzado (si falla la red, reintenta por HTTP/1.1). Avisa (sin bloquear) de ficheros grandes, copias de conflicto
     de Nextcloud y piezas derivadas desfasadas. «Subir» = push de commits ya hechos. «Traer» = el `git al-dia`, solo si
     este ordenador no tiene commits que no estén en GitHub (si no, se para: historias divergentes, a mano). La pieza
     «Repositorio» enlaza a esta página («Guardar →», «Traer →»). Probado en un repositorio de prueba con dos «ordenadores»
     y un GitHub de mentira: secretos, huella cambiada, commit + push, traer tras la sincronización, guardar sin traer
     (se para antes del commit) y historias divergentes (no trae ni sube).
   - ZONA «CURSOS» (`/cursos`, `cursos.html` + `herramientas/cursos/editar_curso.py leer | guardar`): una pestaña por
     curso; sus datos (título, corto, titulación, institución, periodo, estado, profesores, curso anterior, descripción),
     su ITINERARIO (grupos con título y nota; capítulos que se arrastran desde «fuera del itinerario», por partes del
     libro, entre grupos, ↑ ↓ ✕, «Agrupar como las partes del libro») y los itinerarios recomendados del catálogo. Guardar
     valida como actualizar_cursos.py (unidades que existen, sin repetir, itinerarios del catálogo), conserva el orden y
     los campos que no conoce, y lanza «Actualizar los cursos». «＋ Curso nuevo» usa nuevo_curso.py. Probado: guardar sin
     cambios deja los curso.json idénticos; un arrastre, un itinerario desmarcado y un capítulo sacado se guardan tal
     cual; un curso nuevo creado, editado y validado desde el panel.
   - «Cómo funciona», 11 pasos (nuevo: «Publicar»; «Para otro libro» al día con libro.toml, el índice y sistema.toml).
7. [x] El panel nuevo pasa a ser la portada (el actual queda como «Herramientas»). HECHO (25-11-2026):
   - `/` abre «Estado» (`/estado` sigue valiendo); el panel de antes es «Herramientas» (`/herramientas`,
     `herramientas.html`, antes `index.html`): las tareas una a una con sus datos, las páginas con bloques ejecutables y
     la documentación, SIN el resumen de estado (está, mejor, en «Estado»); la etiqueta «maqueta», fuera.
   - UNA barra de navegación para todas las páginas (`nav.js`, servida en `/nav.js`): Estado · Revisar · Publicar ·
     Cursos · Índice · Configuración y un menú «Herramientas ▾» (todas las tareas, itinerarios, autoevaluación,
     referencias, imágenes), con la página actual marcada; sustituye a las listas de enlaces de cada cabecera. Las
     rutas de las páginas, en una tabla (`PAGINAS_PANEL` en `panel.jl`).
   - De paso: el panel contaba como páginas del libro las copias de `publicar/` (50 en vez de 25, desde que se preparó
     la publicación): `publicar` en `EXCLUIR`.
8. [x] Material para presentar: el recorrido guiado como diapositivas (o un Artifact de presentación) y un tutorial
   «mantener un libro con este sistema», con un libro de ejemplo mínimo (dos capítulos, una librería) para probarlo.
   HECHO (25-11-2026), con dos decisiones del autor (diapositivas en el propio panel; tutorial para OTROS AUTORES):
   - Los pasos de «Cómo funciona», en `herramientas/panel/guia.js` (`/guia.js`), compartidos por la portada y la
     presentación (antes, dentro de estado.html).
   - PRESENTACIÓN: `/presentacion` (`presentacion.html`; en «Herramientas ▾»), 15 diapositivas montadas con los datos
     REALES del libro: portada (título, subtítulo, autor de libro.toml), el libro en cifras (partes y capítulos del
     índice, páginas con código, cursos, referencias, preguntas, resúmenes, itinerarios), un paso de «Cómo funciona» por
     diapositiva con el esquema de las cuatro capas y su estado, realzando la capa o la cadena de la que habla, «Ahora
     mismo» (cuántas al día, el plan de «Poner al día», lo que espera revisión) y «Pruébalo». Flechas, Inicio/Fin, F
     (pantalla completa), `#n` en la dirección; se imprime una diapositiva por hoja (PDF de 15 páginas comprobado).
     Sirve para cualquier libro del sistema.
   - LIBRO DE EJEMPLO: `nuevo_libro.py … --ejemplo` pone encima del esqueleto `herramientas/nuevo_libro/ejemplo/`: un
     segundo capítulo («Medias», con una definición, un bloque ejecutable y un ejercicio), `media` en la librería, su
     práctica, el índice con los dos capítulos (y la portada escrita con indice.py), tres conceptos (la media necesita la
     suma; la mediana recomienda la media) y un itinerario. Probado: mapa con Chrome (anclas correctas), cursos, ayuda,
     salidas de los dos capítulos, prácticas y el curso del itinerario (monta la sección de la suma antes de la media).
   - TUTORIAL para otros autores: `herramientas/tutorial/index.html` (markdeep; en el panel, «Herramientas ▾ →
     Tutorial», servido en `/libro/herramientas/tutorial/`; va con el sistema a cada libro nuevo, no se publica): qué
     se necesita, crear el libro de ejemplo, el panel, escribir un capítulo (y añadirlo con «Índice»), librerías y
     prácticas, mapa e itinerarios, cursos, referencias e imágenes, el modelo de lenguaje (opcional), publicar y dónde
     está cada cosa.
   - De paso: el panel contaba como página del libro el capítulo del ejemplo; `EXCLUIR` deja fuera toda la carpeta
     `nuevo_libro` (esqueleto y ejemplo).
   - «Poner al día» dice también lo desfasado que NO hace solo (guardar en el repositorio, publicar: `a_mano` en
     `plan_al_dia`), con su enlace; antes decía «nada que rehacer» mientras «Repositorio» seguía desfasada.

## 6 bis. Configurar un libro nuevo (propuesto el 24-11-2026)

Para que otro autor instale el sistema en una carpeta y empiece su libro, lo propio de cada libro tiene que estar en un
sitio y poder crearse sin tocar código. Hoy está repartido:

| Qué | Dónde está hoy |
|---|---|
| Título | `md/tema.js`, `index.html`, `Julia/Servidor/src/asistente.jl` (instrucciones), `ServidorLibro.jl`, `empaquetar.jl` |
| Autor | la portada (`index.html`, `.portada-autor`) |
| Dirección de la web | `Julia/Servidor/arrancar.jl` (`WEB_CURSO`), `publicar.py` |
| Orígenes que acepta el servidor | `ServidorLibro.jl` (`https://www.cs.us.es`) + `IAJ_ORIGENES` |
| Servidor y clave del LLM | `llm.toml` (por persona, fuera de git: bien) |
| Modelo de cada herramienta | en cada script (DeepSeek: resúmenes, usos, autoevaluación; gemma: juez, pegamento) |
| Piezas y tareas | `piezas.json`, `tareas.json` (bien, desde las fases 1-3) |
| Nombre del paquete | `empaquetar.jl` (`IAJulia`) |

Propuesta:
1. [x] **`libro.toml`** en la raíz (en git, SIN claves): `[libro]` título, subtítulo, autor (y su enlace), idioma,
   licencias, nombre en clave (el del paquete); `[web]` dirección de publicación y orígenes permitidos; `[codigo]`
   lenguaje y carpetas de librerías y prácticas; `[modelos]` el de cada herramienta (generar, juez, pegamento, asistente);
   `[asistente]` una frase que describe el libro (para las instrucciones del asistente). Todas las herramientas lo leen;
   lo que hoy está escrito a mano en cada sitio pasa a salir de aquí (lo que es HTML estático, como el título de la
   portada, lo genera una tarea, o el panel avisa si no coincide).
   HECHO (25-11-2026), con los datos del libro actual: `libro.toml` ([libro], [web], [codigo], [modelos], [asistente]);
   lectores `Julia/Servidor/src/configuracion.jl` y `herramientas/configuracion/libro.py` (mismos valores por defecto:
   un libro sin libro.toml funciona); lo leen `arrancar.jl` (la web), `ServidorLibro.jl` (orígenes, título de las
   páginas de error), `asistente.jl` (presentación del libro y modelo), `empaquetar.jl` (web, título, nombre del
   paquete; y lo mete en el paquete), `publicar.py` y las herramientas de Julia (modelo por defecto de cada una).
   `herramientas/configuracion/aplicar.py [--comprobar]` escribe lo estático; en el panel, la pieza «Configuración del
   libro» (regla `configuracion`: avisa si lo estático no coincide) y la tarea «Aplicar la configuración del libro».
   Comprobado: con otro título en libro.toml, la pieza se desfasa y «Poner al día» propone aplicarlo; el servidor carga
   web, orígenes y presentación; el paquete se genera igual y lleva libro.toml.
2. [x] **Página «Configuración» del panel**: editar `libro.toml` (validado) y crear, cambiar y PROBAR el `llm.toml`
   (servidor, modelo, clave), sin mostrar nunca la clave.
   HECHO (25-11-2026): `/configuracion` (`herramientas/panel/configuracion.html`; enlazada desde las cabeceras).
   `herramientas/configuracion/editar.py leer | guardar` edita libro.toml con un ESQUEMA (el formulario sale de él;
   validado por campo) cambiando solo la línea de cada dato (los comentarios se conservan; guardar sin cambios deja el
   fichero idéntico) y aplica después lo estático (`aplicar.py`). `herramientas/configuracion/llm.py estado | guardar`
   busca llm.toml en el MISMO orden que LLM.jl, muestra los perfiles con la clave solo como «definida (n caracteres)»,
   cambia o crea un perfil y el perfil en uso, y si no hay ninguno crea el de la raíz desde `llm.toml.ejemplo` (git lo
   ignora). La clave NUNCA llega a la página: el campo es de solo escritura (vacío = no se cambia). «Probar la conexión»
   lanza la tarea `llm_probar` (configuración + una pregunta) y muestra su salida, que tampoco la lleva. API:
   `GET/POST /api/configuracion` (`{objeto: "libro" | "llm", cambios}`). Probado con un llm.toml temporal
   (`IAJ_LLM_CONFIG`): perfiles, clave nueva, perfil nuevo, URL no válida rechazada y prueba de conexión (401 con la
   clave falsa, sin que la clave salga en ninguna parte).
3. [x] **«Nuevo libro»**: `julia nuevo_libro.jl <carpeta>` (o desde el panel de un libro existente) copia el SISTEMA
   (panel, `md/`, servidor del libro, herramientas, `piezas.json` y `tareas.json` de partida) a una carpeta vacía,
   pregunta lo básico (título, autor, web, servidor LLM) y crea un ESQUELETO mínimo: portada, un capítulo de ejemplo con
   un bloque ejecutable, una librería de ejemplo, el mapa vacío, el registro de referencias vacío y un curso. Desde ahí
   el panel ya funciona; el recorrido «Cómo funciona» sirve de primera guía.
   HECHO (25-11-2026): `python herramientas/nuevo_libro/nuevo_libro.py <carpeta> --titulo … --autor … [--web, --clave,
   --subtitulo, --autor-url, --afiliacion, --anio, --librerias/--practicas/--proyectos (dentro de Julia/), --git]`.
   Copia el sistema (punto 4; solo lo que git ve: nunca llm.toml), pone el esqueleto de
   `herramientas/nuevo_libro/esqueleto/` («{{dato}}» → su valor; `__librerias__` y `__practicas__` → las carpetas
   elegidas) y aplica la configuración. Esqueleto: libro.toml, portada, «Primer capítulo» con una definición, una nota
   y un bloque ejecutable, `Ejemplo.jl` con su docstring, una práctica con celdas, registros vacíos (mapa, itinerarios,
   pegamentos, resúmenes, cursos, referencias, créditos), Project.toml mínimo (JSON, Plots y stdlibs), .gitignore,
   LICENSE, LICENCIA.md y un LEEME.md con los primeros pasos. Sin curso de partida: se crea con la tarea «Crear un
   curso nuevo». Desde el panel, no (escribe fuera del libro): es una orden de consola.
   PROBADO con un libro «Grafos y Redes en Julia» (librerías en `Julia/Librerias`): entorno (1 min 47 s), mapa (con y
   sin Chrome), cursos, bibliografía, créditos, ayuda, salidas del capítulo, prácticas, choques, índice del asistente,
   paquete (`GrafosYRedes-practicas.zip`) y publicación; su panel arranca, ninguna regla falla y «⟳ Poner al día» lo
   deja al día (solo quedan git y la web). Lo que salió en la prueba, corregido: secciones.py sin anclas.json (un
   libro nuevo) y actualizar_mapa.py que no avisaba si fallaba; el índice del asistente sin ayuda_julia.js; git sin
   rama remota (antes, «error»: era `origin/main` escrito a mano); el capítulo del esqueleto contado como página del
   libro (`EXCLUIR` del panel); el nombre del paquete escrito a mano en publicar.py.
4. [x] Separar SISTEMA y CONTENIDO en el repositorio (qué se copia a un libro nuevo y qué es de este): una lista en
   `libro.toml` o una carpeta `sistema/`; es lo que permitirá actualizar el sistema de un libro sin tocar su contenido.
   HECHO (25-11-2026), con un MANIFIESTO (decisión del autor; nada se mueve de sitio): `sistema.toml` (raíz) =
   `incluir`/`excluir` con comodines. Para que el sistema no lleve nada de este libro:
   - CARPETAS DEL CÓDIGO desde libro.toml (`carpeta_codigo` en `configuracion.jl` y `libro.py`) en vez de `Julia/IALib`
     escrito a mano: ayuda, choques, prácticas, salidas, autoevaluación, huellas y panel, servidor, índice del asistente,
     cursos, bibliografía, publicar. En el navegador, desde `md/tema.js`: `var LIBRO = {titulo, librerias, clave, autor,
     anio, licencias…}`, que escribe aplicar.py (ayuda.js, ejecutable.js —también el nombre del paquete en el aviso de
     paquete nuevo— y el pie de licencia de cursos.js; el pie del mapa, que no carga tema.js, lo escribe aplicar.py).
     En piezas.json, `{librerias}`, `{practicas}` y `{proyectos}`. El código de un libro vive en `Julia/` (lo copia el
     paquete), con las tres carpetas configurables dentro.
   - LLM.jl DEL SISTEMA (decisión del autor): copia en `Julia/Servidor/llm/` (LLM.jl + Prob.jl), que usan el asistente
     del servidor y las herramientas (resúmenes, pegamento, usos, autoevaluación, «Probar la conexión»); va en el paquete.
     LLM.jl busca ahora la raíz del libro subiendo hasta `libro.toml` (`_raiz_libro_llm`), así sirve en los dos sitios.
     En este libro, la pieza «Copia de LLM.jl del sistema» (regla genérica `copias`) avisa si difiere de la de
     `Julia/IALib` y la tarea «Copiar LLM.jl…» (`herramientas/comprobar/copiar.py`) la iguala.
   - LO PROPIO DE ESTE LIBRO EN EL PANEL, aparte: `herramientas/panel/piezas_libro.json` (cambia campos de una pieza del
     sistema o añade piezas, con `despues_de`) y `tareas_libro.json` (se añaden). Aquí: la lista de modelos entrenados
     (CNN, NCA: antes en huellas.jl), sus tareas de entrenar y la copia de LLM.jl. Al arrancar se valida que cada
     tarea citada exista.
   - libro.toml gana `anio`, `edicion` y `[web] excluir` (lo propio de este libro que no se publica: archivar,
     examenes, los CSV de MNIST); libro.json toma de libro.toml título, autor, descripción, licencias y edición (antes,
     escritos a mano o leídos de arrancar.jl con una expresión regular que ya no funcionaba).
   - De paso, en generar_ayuda.jl: una función documentada en dos librerías (`responder`, en LLM.jl y SistemasLLM.jl)
     tiene una entrada por librería con SUS docstrings (antes dependía del orden de un Dict).
   Pendiente: textos del sistema que aún nombran este libro (la guía del servidor, `Julia/Servidor/index.html`, y el
   LEEME del paquete en empaquetar.jl citan IAJulia o Search.jl).
   ACTUALIZAR EL SISTEMA de un libro existente, HECHO (25-11-2026): `python herramientas/nuevo_libro/actualizar_sistema.py
   <otro libro> [--aplicar]`, desde el libro con el sistema nuevo. Sin `--aplicar`, solo la LISTA. Cada libro guarda la
   huella de cada fichero del sistema tal como lo recibió (`herramientas/sistema_instalado.json`, que escriben
   nuevo_libro.py y este script; fuera del sistema en sistema.toml), y con ella decide fichero a fichero: nuevo → se
   añade; cambiado en el sistema y no en el libro → se actualiza; cambiado en el libro y no en el sistema → se queda;
   en los dos (o sin registro) → CONFLICTO: no se sobrescribe, la versión nueva queda al lado como `*.sistema-nuevo`
   (y la próxima vez cuenta como cambio del libro); ya no es del sistema → se borra si no se tocó. Las líneas que
   escribe la configuración de cada libro (`[sistema.lineas_del_libro]` en sistema.toml: la línea LIBRO de md/tema.js,
   el pie de licencia del mapa) no cuentan, y al terminar se reescriben con aplicar.py del libro (y su portada con
   indice.py). Con `--aplicar` exige git y ningún cambio sin guardar en el otro libro: todo se puede deshacer.
   Probado con un libro de prueba y los seis casos simulados (más un cambio de título): lista, ALTO sin commit,
   aplicar y segunda pasada.
5. [x] **El índice del libro como dato** (propuesto y hecho el 25-11-2026): el orden de partes y capítulos estaba escrito a
   mano en las tarjetas de la portada, y una carpeta de `Temas/` sin tarjeta pasaba desapercibida. Ahora:
   `Temas/indice.json` (partes en orden, cada una con sus capítulos: carpeta, título y descripción de la tarjeta,
   `numerado`; `banda` = la primera parte como franja a todo el ancho) → `herramientas/indice/indice.py` escribe la
   sección «Contenido» de la portada entre `<!-- indice:inicio -->` y `<!-- indice:fin -->`, con los números ya puestos
   (el resto de la portada sigue siendo del autor; markdeep quita los comentarios: la página se dibuja igual). Página
   «Índice» del panel (`/indice`): partes como cajas, capítulos que se arrastran (o ↑ ↓, que en el borde pasan a la
   parte de al lado), partes nuevas, títulos y descripciones, «número», y abajo las carpetas de `Temas/` fuera del
   índice; al guardar, `indice.json` + portada y después «Validar el mapa» y «Actualizar los cursos» (los números de
   los capítulos, el mapa, libro.json y el rótulo «Capítulo N · Parte X» se ponen al día). Pieza «Índice del libro»
   (`indice_libro`, regla `indice`): portada distinta del índice (tarea «Escribir el índice en la portada»),
   carpetas fuera del índice («revisar», enlace a la página) o entradas sin carpeta. `indice.json` de este libro,
   sacado de su portada (`indice.py --desde-portada`); los tres enlaces que acababan en `index.html` pasan a la carpeta,
   como los demás. En el esqueleto de un libro nuevo, su `Temas/indice.json`. Probado: en un libro de prueba, una
   carpeta nueva aparece fuera del índice, se guarda una introducción en franja sin número + una parte con el nuevo
   (portada, mapa y libro.json correctos), la portada tocada a mano se detecta y «Poner al día» la reescribe primero;
   el arrastre, simulado en Chrome (a otra parte, dentro de la misma, fuera del índice y de vuelta, ↑ de parte).
   De paso: el panel no arranca si hay ids de pieza repetidos (la pieza nueva se llamaba «indice», como la del índice
   del asistente).
6. [x] **El mapa de conceptos, propuesto por un LLM y aceptado por el autor** (propuesto por el autor el 25-11-2026: el
   panel lo trataba como «lo que escribe el autor», pero el de este libro se construyó con Claude en conversación, y un
   autor nuevo no tenía con qué hacerlo; además, nada avisaba si una sección se reescribía). HECHO (25-11-2026):
   - `herramientas/mapa/proponer_conceptos.jl --capitulo=<id> [--seccion] [--desfasados] [--forzar]` (modelo «generar» de
     libro.toml): sección a sección (las de secciones.json con ancla y ≥ 25 palabras PROPIAS; las subsecciones, aparte),
     el modelo recibe el texto propio de la sección, los títulos de sus subsecciones, los conceptos existentes del
     capítulo y los anteriores (id, nombre, alias) y los criterios de `herramientas/mapa/README.md`, y propone los
     conceptos NUEVOS (tipo, descripción, alias, funciones, requisitos directos con fuerza y porqué), las APARICIONES de
     conceptos existentes y los que el mapa dice definidos ahí y ya no ve. Validación automática: ids nuevos (con el
     capítulo delante), requisitos que existen y no son de capítulos posteriores (los ids escritos algo distinto, como
     `factor_de_descuento`/`factor_descuento`, se reconocen), sin ciclos, «ejemplo» → «problema»; una ronda de
     corrección si hay problemas. A prueba de cortes, como autoevaluacion.jl. `--como-nuevo`: para EVALUARLO en un libro
     con mapa (el capítulo como si sus conceptos no estuvieran; propuestas aparte, en `propuestas/_evaluacion/`).
   - Registro SIN PUBLICAR `herramientas/mapa/propuestas/<carpeta>.json` (fuera del sistema en sistema.toml), con la
     huella del texto de cada sección; `herramientas/mapa/conceptos_propuestos.py estado | pendientes | registro | editar
     | importar`: «aceptar» pasa el concepto a `Mapa/conceptos.json` (tras los de su capítulo; solo los requisitos que
     existen) o la aparición a su `aparece_en`; «quitar»; «deshacer» (saca del mapa lo aceptado, si nadie depende de
     ello); «siguen» (una sección reescrita cuyos conceptos siguen valiendo).
   - En el panel: pieza «Conceptos propuestos» (capa LLM; regla `conceptos`): secciones sin propuesta (un capítulo
     nuevo: «Proponerlos»), secciones reescritas desde que se aceptaron sus conceptos (aviso dudoso, con «Volver a
     proponer» o «✓ Siguen valiendo») y propuestas sin revisar (bandeja). Tarea «Proponer los conceptos de un capítulo
     (LLM)». En la BANDEJA, tipo «Conceptos propuestos» (primero los conceptos, después las apariciones): «✓ Aceptar
     (al mapa)», «Ver en el capítulo →», «Quitar» y deshacer. El «Mapa de conceptos» sigue siendo fuente (lo que se
     publica es lo aceptado).
   - La INTRODUCCIÓN de cada capítulo (el texto antes de la primera sección, sin ancla) cuenta como una sección más
     (clave `_introduccion` en el registro; el concepto aceptado queda sin ancla, como en el mapa): ahí se definen muchos
     conceptos centrales (en este libro, 23; p. ej. «Proceso de decisión de Markov»). Mínimo de texto propio: 25 palabras.
   - Este libro: sus 414 secciones (21 introducciones), IMPORTADAS como aceptadas: los 732 conceptos, cada uno en la
     suya. El panel solo avisará de lo que se reescriba o se añada.
   - Probado: aceptar/quitar/deshacer/siguen en un libro de ejemplo (y desde la bandeja del panel), validación con
     respuestas inventadas, y evaluación con el modelo en Procesos de Decisión de Markov (`--como-nuevo`, dos rondas:
     `herramientas/mapa/evaluacion_conceptos/EVALUACION.md`): encuentra 30 de los 33 conceptos del mapa curado, unos 25 en
     la misma sección, con unos 9 de más (casi todos defendibles); los requisitos coinciden menos (26 de 57): es lo que
     más hay que mirar al revisar. Unos 40 minutos por capítulo.

## 7. Decisiones abiertas

- [x] **El esquema: columnas fijas o grafo interactivo.** Columnas fijas (maqueta): se lee de izquierda a derecha como
  la propia cadena, cabe en una diapositiva y se imprime; el grafo (Cytoscape, como el mapa) se reserva para si crecen
  mucho las piezas. Revisable.
- [x] **«Poner al día»**: lanza lo derivado; lo que usa un LLM, solo si se marca (va desmarcado y con su duración).
  Publicar y git, nunca (24-11-2026).
- [x] **Granularidad de las piezas**: hoy «Capítulos» es una pieza; ¿conviene ver el estado por capítulo (25 filas) o
  solo el agregado con el detalle en la ficha? Propuesta: agregado en el esquema, desglose en la ficha.
  (14-12-2026, al repasar) Hecho así: «Capítulos» es una pieza en el esquema y la ficha da el detalle capítulo a capítulo (reglas.jl, un problema por capítulo).
- [x] **Nombre** del sistema para presentarlo fuera (hoy «IAJulia» es el libro, no la herramienta).
  (14-12-2026, al repasar) Decidido el 30-11-2026: Codicarium (sus libros, «códices»); solo en `nombre` de sistema.toml.
