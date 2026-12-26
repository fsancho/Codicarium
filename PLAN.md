# Plan del repositorio del sistema

Documento de trabajo. Al cerrar un punto, marcarlo (`[x]`) con la fecha y lo que se decidió.

## 1. Separación del libro de IA (28-11-2026)

- [x] Repositorio creado con `nuevo_libro.jl --ejemplo` desde el libro de IA: los 152 ficheros del sistema (idénticos a
      los del libro de Lógica) y el libro de ejemplo del tutorial como banco de pruebas (primer commit, el 29-11-2026: abajo).
- [x] El nombre, solo en `sistema.toml` (`nombre`, provisional); `nombre_sistema()` y el hueco `{{sistema}}` del esqueleto.
- [x] Textos del sistema que daban por hecho que el origen era un libro (`CONVENCIONES.md`, `herramientas/README.md`,
      `actualizar_sistema.jl`, el LEEME del esqueleto, el README de la extensión de VS Code).
- [x] `devolver_al_sistema.jl`: trae a este repositorio los arreglos del sistema hechos en un libro (probado con un libro
      de prueba: trae, conserva las líneas propias del sistema en `md/tema.js`, deja los conflictos como `*.del-libro` y
      apunta lo traído en el registro del libro).
- [x] `actualizar_sistema.jl --registrar`: para un libro sin registro de lo instalado (el de IA, que era el origen).
- [x] Los documentos de diseño del libro de IA (`PLAN_PANEL`, `PLAN_SISTEMA_JULIA`, `PLAN_ITINERARIOS`,
      `PLAN_ASISTENTE`), copiados a `diseno/` (en IA se quedan como historia).
- [x] Primer commit (29-11-2026). [x] Repositorio en GitHub (30-11-2026: `fsancho/Codicarium`, público; §3, fase 3).
- [x] Llevar los cambios de hoy a los dos libros: Lógica (29-11-2026, con su `CLAUDE.md`); IA (29-11-2026, `--registrar
      --aplicar`, y su `CLAUDE.md` dice ya que el sistema viene de aquí). Antes, lo que IA había cambiado del sistema
      después de separarlo (base `21b5c39` → `c90c4e5`: apéndices con letra y franja final en `indice.jl`,
      `actualizar_mapa.jl`, `md/cursos.js`, `md/index.css` y el editor del índice; `editar_itinerarios.jl`; las guías de
      Julia, retiradas, en la bibliografía, la revisión del texto y el servidor; convenciones y README) se trajo aquí, con
      una fusión a tres bandas en los dos ficheros que habían cambiado los dos lados.
- [x] (29-11-2026) Llevar esas novedades de IA (apéndices, franja final…) al libro de Lógica.
- [x] (10-12-2026) Los libros, fuera de Nextcloud (el autor ya trabaja en un solo ordenador): IA en
      `Proyectos\InteligenciaArtificial` y Lógica en `Proyectos\LogicaInformatica`. Copiada cada carpeta entera (con `.git`
      y lo que git no guarda: `llm.toml`, `archivar/`, `JuLIus/`…; mismos ficheros y bytes), comprobada allí (git limpio,
      `fsck`, sistema al día, su panel arranca) y solo entonces retirado el original a `Proyectos\_antiguos\
      *_Nextcloud` (Nextcloud deja su copia en la papelera del servidor). Cambiadas las rutas: registro de «Mis códices»,
      `CLAUDE.md` del sistema, de NetLogo y de Inferencia Causal, y la memoria de Claude Code (copiada a la carpeta de la
      ruta nueva); en cada libro, su `CLAUDE.md` y los ficheros del flujo con Nextcloud (`GIT_LEEME.md`,
      `.sync-exclude.lst`) a `_antiguos/`. El `.code-workspace` de IA usa rutas relativas.

## 2. El sistema

- [x] (09-12-2026; prefijo y carpeta elegidos por el autor) El prefijo `IAJ_` de las variables de entorno, que venía del
      libro de IA, es ahora `CODICE_` en todo el sistema (17 ficheros: código, tareas, piezas y documentación). Las
      antiguas siguen valiendo: el panel, «Mis códices», el servidor (`arrancar.jl`), `Comun` y `LLM.jl` copian al
      arrancar cada `IAJ_*` a su `CODICE_*` si no está (y los procesos hijos las heredan). La carpeta personal del
      `llm.toml` es `~/.codice/` y se sigue leyendo `~/.iajulia/` después. Probado con los nombres antiguos: el
      servidor (sin navegador, `CODICE_LIMITE` visible en un bloque), el panel lanzando el servidor del libro y «Mis
      libros». `herramientas/README.md` lo explica.
      En el libro de IA, su `Julia/IALib/LLM.jl` lleva el mismo cambio desde el 09-12-2026 (ese día dejó de ser el
      original de una copia en el sistema: ahora carga el cliente del sistema y lo amplía; ver abajo).
- [x] (09-12-2026) En el libro de IA, `CODICE_*` también en su capítulo «Sistemas de Agentes LLM» (y sus salidas),
      `SistemasLLM.jl` (filtra `CODICE_LLM` e `IAJ_LLM`), `libro.toml` y su `CLAUDE.md` (commit 67ca9bb del libro).
- [x] (09-12-2026, decidido por el autor) Lógica nombra `IAJ_SIN_ACOMPANANTES` en su `PLAN_MIGRACION.md`: no se cambia,
      porque es el registro de lo que se hizo entonces (y la variable antigua sigue valiendo).
- [x] (29-11-2026) Restos del libro de IA en el sistema, quitados: los valores por defecto (`Julia/IALib` → `Julia/Librerias`
      en `configuracion.jl`, el servidor, `ayuda.js` y `ejecutable.js`; `IAJulia` → `Libro`), la preferencia por `Search.jl`
      y la exclusión de `Julia/Guias` en `empaquetar.jl`, «libro de Inteligencia Artificial» en los prompts de
      `autoevaluacion`, `usos`, `pegamento` y `resumenes` (ahora el título de `libro.toml`, hueco `{libro}`), el autor y la
      licencia escritos a mano en `imagenes/` (ahora de `libro.toml`), las tareas de MNIST del README, la constante `IALIB`
      (→ `CARPETA_LIBRERIAS`), el User-Agent de `verificar.jl`, y los ejemplos de comentarios y documentación (Search.jl,
      NN.jl, IAIC/SVRAI, JuLIus, cs.us.es…). Probado en el libro de ejemplo (ayuda, choques —idénticos en IA—, inventario,
      servidor, panel). Propagado a los dos libros (29-11-2026, Códice 078b819).
- [x] (09-12-2026) Lo que quedaba por decidir de la división (decisiones del autor):
      - `Julia/Servidor/llm/LLM.jl`: el sistema tiene su PROPIO cliente, reducido (configuración, mensajes, `ModeloAPI`,
        `ModeloGuion`, `ModeloGrabado`, herramientas y salida estructurada), con textos neutros y la carpeta de las
        grabaciones desde `[codigo] practicas` de `libro.toml`; `Prob.jl` sale del sistema (`_antiguos/llm/`). El libro
        de IA lo carga desde `Julia/IALib/LLM.jl` y le añade lo didáctico (Markov, ReAct, memoria, RAG, evaluación); su
        tarea y su pieza de la copia, retiradas.
      - `llm.toml.ejemplo` pasa a ser de cada códice: `al_libro` de `sistema.toml` (lo que fue del sistema y ya es del
        códice: `actualizar_sistema.jl` no lo borra, lo deja como esté y lo quita del registro; `devolver_al_sistema.jl`
        no lo trae). Un códice nuevo recibe del esqueleto uno neutro (Ollama local, sin clave; un servidor institucional
        de ejemplo; otro compatible con OpenAI); los que ya hay conservan el suyo (con LLAMUS). La ayuda de
        «Configuración», neutra; si un códice no tiene ejemplo, guardar crea `llm.toml` desde cero.
      - Los ejemplos *few-shot* de los prompts (redes bayesianas, DBSCAN, laberintos, k-medias…) se QUEDAN como están:
        se ajustaron con la evaluación de modelos y sirven para cualquier códice.
- [x] (29-11-2026) La división sistema / libro, escrita en `diseno/DIVISION.md` (capas, puntos de personalización,
      inventario por carpeta, lo que aún está mal trazado). Hechos con ella: la carpeta reservada `md/libro/` (excluida
      en `sistema.toml`), `[web] estilos` (hojas propias, cargadas tras las del sistema y mantenidas las últimas) y
      `[estilo] acento` / `acento_suave` (`var LIBRO` y la línea `<style id="estilo-libro">` de `Mapa/index.html`, nueva
      línea del libro), en la página «Configuración» y en el esqueleto; los CSS de `md/` y `Mapa/` y el grafo de
      `mapa.js`, sin colores fijos del acento (`var(--acento)`, `--color-enlace` nueva); `CONVENCIONES.md` §1. Probado en
      el libro de ejemplo con Chrome (capítulos, portada y mapa con otro acento y con el de siempre; orden de las hojas).
      Propagado a los dos libros con los restos de IA (29-11-2026, Códice 078b819; la línea del mapa la pone
      `aplicar.jl` si falta). Con ello, las notas en línea `^[…]` en varias líneas y con `código` (`markdeep-plus.js`).
- [x] (10-12-2026, hecho en la sesión de ese libro: 34586a5) Lógica: `md/julius/` pasó a `md/libro/julius/` (la carpeta,
      `[web] scripts` de su `libro.toml`, `herramientas/libro/widgets_julius.jl`, `piezas_libro.json` y el comentario de
      `md/libro/julius-libro.js`); ya no queda ninguna referencia a la ruta antigua.
- [x] Inferencia Causal sin web: `[web] url` y `publicar_en` vacíos en su `libro.toml` (el repositorio del libro,
      `fsancho/IntroInferenciaCausal`), así que ni `empaquetar.jl` ni la publicación pueden seguir (10-12-2026). Lo decide
      el autor (¿web en el propio repositorio o en otro público, como FYPI?); luego, su ficha en el portal.
      HECHO (16-12-2026): como FYPI, fuentes en el repositorio privado y la web en otro público
      (https://fsancho.github.io/Introduccion-a-la-Inferencia-Causal/, `publicar_en`). Comprobado el 17-12-2026: su ficha
      (libro.json) está en portal/libros.toml y codicarium.eu la muestra con su portada, sus materias y sus cifras; «Leer»,
      «Empieza aquí» y el mapa de conceptos responden.
- [x] (10-12-2026) IA: las líneas temporales (`.crono`, con épocas de la IA), que solo usa Historia de la IA, salen de
      `md/newsmag2.css` a `md/libro/crono.css` de ese libro (`[web] estilos`); si otro códice las necesita, se hará un
      componente general (`diseno/DIVISION.md` §4). Comprobado en el navegador (la cronología, igual).
- [x] (30-11-2026) «Empieza aquí» (`Julia/empieza.html`: instalar Julia, el paquete de prácticas, arrancar el servidor,
      ejecutar los capítulos, VS Code, mantener el paquete al día) en TODOS los libros: plantilla del sistema en el esqueleto
      (`herramientas/nuevo_libro/esqueleto/Julia/empieza.html`, con la clave del paquete y las carpetas del código) y
      tarjeta en «Recursos» de la portada; Lógica tiene la suya (con JuLIus) y el libro de ejemplo también. La enlazan
      `Julia/Servidor/index.html` y el aviso de paquete nuevo de `md/ejecutable.js`, que en Lógica llevaban a una
      página que no existía. Es CONTENIDO de cada libro: la plantilla es el punto de partida y cada autor la adapta.
- [x] (29-11-2026, hecho) En el libro de Lógica, `herramientas/migracion/migrar_md2.jl` es propio del libro pero está en una carpeta del
      sistema: pasarlo a `herramientas/libro/` (lo señala `devolver_al_sistema.jl` como «nuevo en el libro»).

## 3. Para autores que no usan VS Code (decidido el 29-11-2026)

Lo más importante es que crear y mantener un libro sea fácil para quien no usa VS Code ni la terminal. Decisión: el
libro se ESCRIBE EN LOCAL (la aplicación del autor es el panel, en el navegador, en su ordenador) y en línea solo se
PUBLICA (cada libro en su web —GitHub Pages o un servidor propio— y un portal común con sus fichas). Así no hay que
ejecutar en un servidor el código de nadie (en línea, las salidas guardadas; quien quiera ejecutarlo se descarga el
paquete), ni guardar borradores, ni un sistema de usuarios con permisos de edición. Cómo entra un libro en el portal
se decidió el 30-11-2026 (fase 4): sin cuentas, una lista de las fichas que ya publica cada libro. La puerta
queda abierta: como la aplicación es una web, se podría alojar una por usuario si algún día hiciera falta.

Estado (30-11-2026): fases 1, 2 y 3 hechas y propagadas a IA y Lógica; de la 4, la ficha de cada libro, el portal como
web estática y la propuesta de conceptos comunes; el portal sin cuentas en GitHub Pages (30-11-2026); falta el mapa de conceptos entre libros.

**Fase 1. La biblioteca: arrancar sin terminal y varios libros**
- [x] (29-11-2026) Un lanzador de doble clic en el repositorio del sistema (que es también la APLICACIÓN que se instala):
      `codicarium.bat` / `codicarium.sh` (antes `biblioteca.*`; comprueban Julia y git) → `biblioteca/biblioteca.jl` (puertos 8090–8099).
- [x] «Mis libros», hoy «Mis códices» (`biblioteca/biblioteca.html`): los libros de este ordenador (registro personal,
      `~/.libros-vivos/biblioteca.json`), abrir el panel de cada uno (sigue siendo el de su libro, en su puerto; antes
      prepara el entorno de Julia del libro, `Pkg.instantiate()`, que antes había que hacer a mano), ver el libro
      (`/ver/<id>/`, sin `llm*` ni `.git`), abrir su carpeta, añadir uno que ya existe, quitarlo de la lista.
- [x] Crear un libro con un formulario (título, subtítulo, autor, carpeta propuesta desde el título, con o sin el libro de
      ejemplo): `nuevo_libro.jl` por dentro, con git (si git no tiene nombre y correo, el commit lleva el autor del libro).
      Su panel se abre con `?primera=1` y «Poner al día» se lanza solo (un paso que falla no para los demás; el paquete
      sin `[web] url` pasa a «No se hace solo», con el enlace a Configuración).
- [x] Ver si el sistema de cada libro está al día y ponerlo al día desde ahí (si tiene trabajo a medias, ofrece guardar
      antes una versión; después guarda «Sistema al día», salvo si hay conflictos).
- [x] Desde el panel de un libro abierto por la biblioteca, «← Mis códices» (`BIBLIOTECA_URL`; `nav.js`).
- Probado de principio a fin con Chrome (formulario → libro → panel → primera puesta al día, ~2 min) con una carpeta
  personal de prueba. Arreglos que salieron: el nombre en clave perdía las letras con tilde («lgebra…»); `anclas.mjs`
  esperaba a Chrome solo 10 s y reutilizaba el perfil (ahora uno por ejecución, 30 s y siempre lo cierra).
- [x] (30-11-2026) Propagado a IA y Lógica (con el propio botón de la biblioteca). Cerrar el panel desde la biblioteca
      (cerrar su pestaña no lo para; `/quien` da su pid). La primera puesta al día de un libro nuevo termina guardando
      su primera versión («Libro nuevo, puesto al día»).

**Fase 2. El editor de capítulos en el panel**
- [x] (30-11-2026) Página «Escribir» (`/escribir`; ✎ en cada capítulo del «Índice»): el texto sin la primera línea
      técnica y la VISTA PREVIA al lado (iframe con el borrador, ruta `/vista/…` del panel; sigue al cursor de sección en
      sección; los bloques ejecutables usan el servidor del libro, al que el panel le añade su origen, `CODICE_ORIGENES`, antes `IAJ_ORIGENES`).
      Un área de texto simple, sin dependencias (coloreada desde el 03-12-2026: abajo); CodeMirror, si hiciera falta,
      se puede poner encima sin cambiar lo demás.
- [x] Botones para insertar: sección, negrita, cursiva, enlace, fórmula, bloques `!!!` (numerados o no), código
      ejecutable, nota al margen, cita (buscando en las referencias), referencia a una etiqueta del capítulo. Tab sangra.
- [x] Avisos al escribir y al guardar (escollos de markdeep, etiquetas y citas desconocidas; clic → la línea);
      guardado seguro (no pisa lo cambiado fuera; `.tmp` + `reemplazar_fichero`; conserva el fin de línea).
      `herramientas/editor/editor.jl`. Probado: en IA, 403 citas y 64 llamadas a etiquetas, sin falsos avisos.
- [x] «Guardar versión» (commit local de todo el libro, con las comprobaciones de secretos; identidad del autor si git
      no la tiene) y el historial del capítulo para ver una versión y recuperarla (`repositorio.jl`).
- [x] (30-11-2026; el autor lo aprueba y se quedan los DOS modos: «Texto y vista», para escribir y crear páginas, y
      «Sobre la página», para retocar detalles) «Editar sobre la página»: solo se ve la página; doble clic en un
      párrafo, título, elemento de lista o bloque `!!!` → su fuente en una caja encima; clic fuera (o Ctrl+Intro) lo
      aplica y redibuja, Esc lo descarta; los botones de insertar actúan en la caja; «↶ Deshacer». Por dentro, la vista
      con `?marcas=1`: cada bloque lleva una marca invisible `<span data-l="N">` con su primera línea
      (`Editor.marcar`), solo donde no cambia nada; lo que no la lleva (código, tablas, HTML…) se edita con el bloque
      anterior. Comprobado: los 49 capítulos de IA y Lógica se ven exactamente igual con las marcas. (10-12-2026) «＋»
      entre bloques: al pasar el ratón por uno, un «＋» en su esquina de abajo a la izquierda abre una caja vacía debajo
      y su texto va tras el bloque que se ve (la lista o el bloque `!!!` enteros; lo que sigue sin marca, como una tabla,
      queda después), con sus líneas en blanco; los botones de insertar actúan en ella y «Deshacer» la quita. Probado
      en el Muestrario tras un párrafo, una lista seguida de una tabla y una definición.
- [x] (11-12-2026) Redibujar tras cada cambio sin parpadeo: medido, un capítulo entero tarda de 1 a 3,5 s (lo marca
      el número de fórmulas: 750–840 en Procesos de Decisión de Markov de IA y Complementos de FYPI), así que NO se
      redibuja solo el trozo (frágil con la numeración, las citas y las notas al margen): DOBLE VISTA, la página nueva
      se dibuja oculta encima de la vieja y la sustituye ya colocada a la misma altura (`recargarVista` de
      `escribir.html`; mientras, la vieja no se edita). Probado en los dos modos con el Muestrario y Complementos.
- [x] (30-11-2026) Imagen: subirla al `img/` del capítulo (nombre seguro, nunca encima de otra, se comprueba que es una
      imagen; SVG sin código), registrarla en los créditos con lo que dice el autor (si es ajena: autor, fuente y
      licencia, obligatorios) e insertarla como figura con su leyenda; o insertar una que el capítulo ya tiene.
      `herramientas/imagenes/subir.jl`.
- [x] (30-11-2026) Capítulos nuevos, renombrados (la carpeta: con plan previo; solo ficheros del contenido; el id del
      mapa se conserva) y retirados (a `_antiguos/`; la unidad del mapa se quita si no tenía conceptos) desde «Índice».
      `herramientas/indice/capitulos.jl`. Probado de principio a fin con un libro nuevo: la validación del mapa y los
      cursos pasan después de cada operación.
- [x] (01-12-2026) Material hecho en LATEX (pedido por el autor para quien ya tiene apuntes en LaTeX):
      `herramientas/importar/latex.jl` convierte lo gordo (secciones, enunciados de `\newtheorem`, demostraciones,
      fórmulas y ecuaciones numeradas, listas, figuras y tablas, notas, citas, referencias cruzadas, macros) y dice lo que
      no; la bibliografía (`.bib` o `thebibliography`) al registro y las imágenes a los créditos, sin revisar; los dibujos
      `tikzpicture`, a SVG con TikZJax en Chrome (`tikz.mjs`). En el panel: «LaTeX…» en «Escribir» (un trozo, al
      cursor) y «＋ Importar de LaTeX…» en «Contenido» (un `.tex` o un `.zip`: capítulos nuevos; los dibujos, en
      segundo plano). Bloques nuevos para ello: `lema`, `proposicion`, `corolario` (con el aspecto de `teorema`).
      Probado con los cinco temas de unos apuntes de Fractales (el material de un códice nuevo): todos se
      convierten (unos 6 s cada uno) y salen 0 errores en las referencias; dibujos: 10 de 10 en el tema 3 y 41 de 43
      en el tema 1 (los dos que fallan tienen 150 y 280 KB de coordenadas).
- [x] (03-12-2026) Colorear la sintaxis en «Texto y vista» (pedido por el autor el 30-11-2026): con las reglas de la
      extensión de VS Code y el botón «Sin colores» para apagarlo (`escribir.html`, commit ff49583).
- [x] (10-12-2026; pedido por el autor el 30-11-2026) Las barras de «Escribir», de iconos en lugar de palabras, como en
      los editores habituales: trazos propios con el estilo de los del panel (`nav.js`; los que ya había, tomados de él),
      el nombre de cada botón en la etiqueta emergente y en `aria-label`, N y C para negrita y cursiva, y los
      conmutadores (colores, vista previa) pulsados cuando están encendidos. «Guardar» conserva la palabra.

**Fase 3. El ciclo completo sin terminal**
- [x] (30-11-2026) Instalar: el lanzador comprueba Julia y git y, si faltan, ofrece instalarlos. Windows
      (`codicarium.bat`): con `winget` (Julia con juliaup, `Julialang.Juliaup`; `Git.Git`), sin winget abre la página
      de descarga; después los busca en sus sitios habituales y pone git en el PATH de la sesión, sin cerrar la
      ventana. Mac/Linux (`codicarium.sh`): Julia con el instalador oficial de juliaup; git, `xcode-select --install` en
      Mac y la orden del gestor de paquetes en Linux. `BIBLIOTECA_SOLO_COMPROBAR=1` para probarlos (probados con el
      PATH normal y sin Julia ni git en el PATH; la instalación de verdad, no: este ordenador ya los tiene).
      `.gitattributes`: los .bat con CRLF y los .sh con LF al clonar.
- [ ] Probar la INSTALACIÓN DE VERDAD en un ordenador sin Julia ni git (Windows con winget y, si se puede, un Mac): del
      zip del portal a «Mis códices» abierta y un códice nuevo con su panel. Lo de arriba se probó solo simulando que
      faltaban (10-12-2026: sigue sin probar).
- [x] (30-11-2026) El repositorio del sistema en GitHub, PÚBLICO: `https://github.com/fsancho/Codicarium` (`origin`; revisado
      antes de subir: sin claves en el historial).
- [x] (10-12-2026) La aplicación sin saber git: basta el ZIP de la rama principal (lo enlaza el portal; sin «Releases»,
      que obligarían a sacar versiones a mano). Ese zip no traía `.git`, y sin él «Mis códices» no podía crear ni poner al
      día códices (`ficheros_sistema` usa `git ls-files`). Ahora, la primera vez, `biblioteca/aplicacion.jl` convierte la
      carpeta en un clon sin tocar sus ficheros: el commit del zip lo escribe GitHub en `biblioteca/version_descargada.txt`
      (`export-subst`), se trae ese commit con profundidad 1 y `git reset` mixto; sin conexión, un commit local. «Mis
      códices» avisa de las versiones nuevas (`git fetch` al abrirse) y las trae con «Poner al día la aplicación»
      (`merge --ff-only`, o `reset --keep` si no hay historia común), solo sin cambios ni commits propios: en el
      repositorio de desarrollo no ofrece nada. `codicarium.sh`, ejecutable en git (el zip conserva el permiso). Probado
      con zips como los de GitHub (`git archive`): de la última versión, de una anterior y sin conexión; «Mis códices»
      arrancada desde el zip (179 ficheros del sistema, como aquí) y el aviso y el botón en el navegador. El portal
      («Codicarium», los pasos) lo explica.
- [x] (30-11-2026) Publicar desde el panel, con destinos en la página «Publicar»: GITHUB PAGES con un botón (tarea
      «github_pages», `herramientas/publicacion/github_pages.jl`: prepara `publicar/` y lo sube a la rama `gh-pages`
      del repositorio del libro con un repositorio temporal, solo lo que cambia; dice cómo activar Pages la primera
      vez y ofrece poner su dirección como web del libro); un SERVIDOR PROPIO (publicar/ y su zip, que se descarga
      desde la página); el PORTAL, desactivado hasta la fase 4 (hoy activo: la solicitud rellena, ver abajo). Probado contra un remoto falso
      (insteadOf): primera publicación, sin cambios y con un cambio; y la página en Chrome.
- [x] (30-11-2026) Conectar el libro con un repositorio de GitHub sin terminal («Publicar» → «Guardar en el
      repositorio», si no tiene `origin`: crear uno vacío en github.com/new, pegar su dirección y «Conectar»:
      `Repositorio.conectar`, `git remote add` + `push -u`; si la subida falla, deshace la conexión).
- [x] (30-11-2026) El tutorial dentro del panel, para el primer día: tarjeta «Primeros pasos» en «Estado» (escribir un
      capítulo propio, añadir una imagen, guardar una versión, conectar con GitHub, publicar), cada paso marcado SOLO
      por lo que ya tiene el libro (`herramientas/tutorial/primeros_pasos.jl`; el capítulo se compara con su plantilla,
      con los huecos `{{…}}` como comodines), con el siguiente explicado y enlazado; se oculta (por libro, en el
      navegador) y vuelve con «Ayuda → Primeros pasos»; desaparece cuando están todos. El tutorial completo
      sigue en `herramientas/tutorial/`.
- [x] (30-11-2026, a propuesta del autor) La barra del panel, reordenada: Estado · Contenido (antes «Índice»; de ahí
      se va a «Escribir», que sale de la barra) · Revisiones · Cursos · Publicar · Configuración · Herramientas ▾
      (Tareas, Itinerarios, Autoevaluación, Referencias, Imágenes) · Ayuda ▾ (Primeros pasos, Presentación, Tutorial,
      Acerca de —página nueva—) · Ver ● (antes «Libro ●»; parado, también «Verlo sin servidor»). Las direcciones
      antiguas siguen valiendo. Mientras el libro no tiene ningún capítulo propio, «Primeros pasos» es una BIENVENIDA
      completa que no se oculta (cada paso explicado, cómo está organizado el panel, enlace al Muestrario). El libro de
      ejemplo (`nuevo_libro.jl --ejemplo` y el de este repositorio) lleva un apéndice, «Muestrario», con un ejemplo de
      cada cosa que puede llevar un capítulo (bloques, citas por etiqueta, tablas, fórmulas, listados, bloques
      ejecutables, figura reproducible, diagrama, pestañas, notas al margen, citas bibliográficas verificadas).
- [x] (30-11-2026) Que nada parezca congelado: al abrir un panel desde «Mis libros» (hoy «Mis códices»), una página de ESPERA
      (`biblioteca/esperando.html`, `/api/panel`) con los pasos reales del arranque (los anuncia `panel.jl`), lo que hace
      Pkg dentro de cada uno (lista de paquetes, descargas, compilación, contados), el tiempo, la última línea de Julia,
      un aviso si lleva rato callado y consejos sobre el sistema; se convierte en el panel cuando responde. En el panel,
      «Trabajando…» (`nav.js`) cuando una petición tarda; y el panel compila su primera respuesta antes de darse por
      listo. Probado con un ordenador «nuevo» (carpeta personal vacía: ~5 min descargando y compilando Plots).
- [x] (30-11-2026) La barra del panel con ICONOS accesibles (SVG propios en `nav.js`): el nombre y qué es cada zona en
      una etiqueta emergente que sale con el ratón y con el teclado, se puede recorrer y se cierra con Esc; el nombre,
      como texto para los lectores de pantalla; el estado del servidor del libro, también en texto (no solo el color de
      la luz). La guía de «Primeros pasos» enseña cada icono con su nombre, y el título de cada página lleva delante
      el suyo. La organización de la barra puede seguir
      cambiando con el uso.

**Fase 4. El portal de libros** (en línea: solo publicar)
- [x] (30-11-2026, decidido por el autor: más fácil de mantener y coherente con el espíritu abierto) «Publicar en el
      portal» SIN cuentas ni subidas. El portal es una LISTA de las direcciones de las fichas (`portal/libros.toml`)
      que se genera leyéndolas; vive en GitHub Pages del repositorio del sistema (`https://codicarium.eu/`: ver los
      DOMINIOS, abajo; dirección y repositorio en `[portal]` de `sistema.toml`) y lo publica la acción `.github/workflows/portal.yml`
      al cambiar la lista y cada día (así cada ficha se pone al día sola cuando su libro se publica). Entrar = una
      solicitud con un formulario (`.github/ISSUE_TEMPLATE/anadir-libro.yml`), que la página «Publicar» del panel de
      cada libro deja rellena (`herramientas/publicacion/portal.jl`: ¿ficha publicada?, ¿ya en el portal? —el portal
      publica `libros.json`—). Aceptarla: añadir el bloque a `portal/libros.toml` (cómo, en su cabecera). El
      repositorio del sistema no publica su libro de ejemplo en GitHub Pages (su web ES el portal). El portal tiene
      tres pestañas (01-12-2026): BIBLIOTHECA (el catálogo: una tarjeta por libro con portada, áreas, accesos a lo que tiene
      —leer, «Empieza aquí», mapa, ejercicios—, sus cursos y palabras clave; filtros por área y buscador), CODICARIUM (para
      autores: pasos, requisitos, el panel, escribir, publicar, por dentro, documentación) y DE CODICIBUS (qué es un códice,
      el porqué del nombre y sus partes para quien lee y para quien escribe, con capturas de IA en `portal/capturas/`). El
      marco es `portal/plantilla.html`; el contenido, `portal/paginas/`; la lista de pestañas, `portal/paginas.toml`: todo
      a mano (el generador solo rellena los huecos).
- [x] (30-11 y 01-12-2026) Los DOMINIOS, comprados por el autor en DonDominio (vencen en 2027) y VERIFICADOS en su
      cuenta de GitHub (Settings → Pages; un TXT `_github-pages-challenge-fsancho` en cada zona: no borrarlos, GitHub
      los vuelve a comprobar):
      · `codicarium.eu`, el PRINCIPAL: dominio propio del GitHub Pages de `fsancho/Codicarium` (el portal), con
        certificado y HTTPS obligatorio. DNS: cuatro A en la raíz (185.199.108.153, .109, .110, .111) y `www` CNAME a
        `fsancho.github.io`; sin aparcamiento ni comodín. `fsancho.github.io/Codicarium/` redirige a él.
      · `codicarium.es`: redirige al `.eu` conservando la ruta, con HTTPS (la redirección de DonDominio solo admitía
        `http://`). Lo sirve un repositorio público aparte, `fsancho/codicarium-es` (GitHub Pages con ese dominio:
        `index.html` y `404.html` que reenvían a `https://codicarium.eu` + la ruta), con los mismos registros DNS que el
        `.eu`. Las direcciones interiores responden 404 con la página de reenvío: el navegador redirige igual.
      · En las dos zonas se conservan los registros de correo de DonDominio (`mail`, `imap`, `pop`, `smtp`, `webmail`,
        `ftp`, `bbdd`, el TXT `spf`), por si algún día hay correo con el dominio.
      · Si se cambia el dominio principal: `[portal] web` de `sistema.toml` (y propagarlo), el «Custom domain» de
        Pages y el reenvío de `codicarium-es`.
- [x] (30-11-2026) Ficha de cada libro: `libro.json` (actualizar_cursos.jl) con idioma, `portal` (área, palabras clave,
      portada: la sección `[portal]` nueva de `libro.toml`, en «Configuración») y `cifras` (capítulos, conceptos,
      bloques ejecutables, prácticas, imágenes); «recursos» solo con lo que el libro tiene.
- [x] (30-11-2026) El portal como web estática (`portal/generar.jl` → `portal/web/`, fuera de git): qué es, el catálogo
      (una ficha por libro, por áreas, con buscador; portada copiada o enlazada; un libro que no se puede leer se salta
      y se dice) y la página para autores (los cuatro pasos, con el instalador). Probado con IA, Lógica, el libro de
      ejemplo y entradas que fallan. La lista real, `portal/libros.toml`, empezó vacía (con el formato explicado; el 10-12-2026, cuatro libros).
- [x] (30-11-2026) Primer paso del mapa entre libros: `portal/conceptos_comunes.jl` PROPONE los conceptos que coinciden
      entre los libros del portal (nombre o alias iguales sin tildes ni signos) → `portal/conceptos_comunes.json`, para
      revisar. Con IA, Lógica y el ejemplo: 58 coincidencias, muchas buenas (DPLL, unificación, consecuencia lógica,
      cláusulas de Horn, coloreado de mapas, despacho múltiple) y algunas por alias demasiado genéricos.
- [x] (10-12-2026) La herramienta para revisarlos: página «Conceptos entre códices» de «Mis códices» (`/conceptos`,
      `biblioteca/conceptos.html`), con `portal/conceptos_comunes.jl` como motor. Añadir un códice (aviso si no tiene web:
      el registro es público), volver a buscar cuando cambia un mapa, proponer con un modelo (el `llm.toml` del códice
      que se elija; a prueba de cortes) y decidir cada pareja (mismo, relacionado, no), con formas GENÉRICAS que el autor
      marca y que proponen «no» solas en adelante. La revisión se conserva al volver a buscar. Con los cinco códices:
      153 parejas, con la propuesta de Claude (42 mismo, 57 relacionado, 54 no); probado el modelo DeepSeek V4.1 Flash
      con las 26 de Inferencia Causal: coincide en 20 (tiende a «relacionado»).
- [x] (10-12-2026) Revisados los conceptos comunes: el autor decidió las 153 parejas (43 mismo, 57 relacionado, 53 no;
      cambió dos propuestas de Claude) y marcó 23 formas genéricas («modelo», «red», «frontera»…; la regla no vale
      cuando la forma es el nombre de los dos conceptos).
- [~] Parecidos de NOMBRE DISTINTO: la búsqueda solo empareja nombres o alias iguales; que un modelo (o incrustaciones)
      proponga también parejas que se llaman distinto («medida invariante» / «distribución estacionaria» sin alias común).
      (25-12-2026) El registro ya las admite: `[[pareja]]` en la lista de `portal/motor/conceptos_comunes.jl` las pone A MANO, y
      se conservan al volver a buscar mientras existan sus dos conceptos. Propuestas por Claude leyendo los mapas y aceptadas por
      el autor: 31 (30 puentes y un «no»), con Teoría de la Computabilidad (que entra en el registro) y Fractales. Con otras 20 por
      nombre, 204 parejas: 46 mismo, 91 relacionado, 67 no. Falta: que las proponga un modelo desde el Scriptorium, y mirar así
      los demás códices entre sí.
- [x] La página «Conceptos comunes» tarda unos 5 s en cargar (lee los mapas de todos los códices). (NetLogo, que el
      10-12 faltaba en «Mis códices» de este ordenador, ya está: comprobado el 11-12-2026.)
      (14-12-2026) Medido: leer los mapas cuesta 0,3 s; la primera llamada tardaba 1,9 s por la compilación. El
      Scriptorium la hace en segundo plano al arrancar: ahora, 0,2 s la primera vez y 0,02 s después.
- [x] (10-12-2026) USAR el mapa común (decidido con el autor: primero 1 y 2):
      1. En cada códice, «En otros códices» en la ficha de cada concepto del mapa (y «También en: …» en la ficha
         flotante): el mismo concepto en otros códices y los relacionados, con enlace a su sección y a buscarlo en el
         portal. Tarea «Traer los enlaces a otros códices» (`herramientas/mapa/otros_codices.jl`): descarga el índice
         del portal y escribe `Mapa/otros_codices.json/.js`; pieza «Enlaces a otros códices» del panel (avisa a las dos
         semanas sin comprobar). Solo enlaza códices publicados: Inferencia Causal, cuando tenga web.
      2. En el portal, la pestaña Index rerum: buscar un concepto en todos los códices (agrupando los que son el mismo,
         con sus relacionados) y la tabla de lo que comparte cada pareja de códices. `portal/generar.jl` escribe el
         índice, `conceptos.json` (los conceptos de los mapas publicados y los enlaces decididos), que usan los dos.
- [x] (10-12-2026) El GRAFO UNIDO de los códices en Index rerum, derivado de los mapas: nodos = conceptos de todos los
      códices (los «mismo», fundidos en uno), aristas = los requisitos de cada mapa y, punteadas, los «relacionado»;
      color por códice (`conceptos.json` lleva los requisitos de cada concepto). Dos vistas:
      1. VECINDARIO desde un concepto («Ver su vecindario»): qué necesita, por niveles, y qué lo necesita, cruzando de
         un códice a otro; doble clic recentra; `?v=` en la dirección para compartirlo.
      2. MAPA DE LOS PUENTES (debajo de la tabla): los 96 conceptos que unen códices (los que explican varios y los
         relacionados entre códices) con los requisitos entre ellos; una casilla de la tabla lo reduce a esa pareja de
         códices; con «sus requisitos y lo que los necesita», 323 nodos (los nombres, al acercarse).
         (25-12-2026, lo pidió el autor) Más compacto y con nombres: los grupos sueltos se encajan en los huecos, los conceptos
         con más enlaces reservan sitio para su nombre (22 de los 26 mayores se leen de entrada) y al acercarse salen los demás,
         siempre del mismo tamaño. La disposición es propia, sin azar: siempre sale igual y tarda menos (con 400 nodos, 2,5 s;
         antes, casi 6). Hoy, 166 conceptos puente.
      Prepara el 3: un itinerario entre libros es el de siempre, calculado sobre el grafo unido.
- [~] Itinerarios que crucen libros (el uso 3 del mapa común): p. ej. «Lógica para la IA», capítulos de Lógica
      Informática y luego de IA; «mismo» deja que un concepto de un libro cumpla el requisito de otro. Decidir con el
      autor el formato de un itinerario entre libros, dónde vive y cómo lo recorre el lector.
      Propuesta y decisiones (24-12-2026): `diseno/PLAN_ITINERARIOS_ENTRE_CODICES.md`. Hechas la fase 1, la pestaña
      Itinera de la biblioteca (`portal/motor/itinerarios.jl`, `portal/itinerarios/*.toml`), con «Lógica para la IA» y «Del
      dato a la causa», y la 2, la barra que acompaña al lector en los códices (`md/itinera.js`). Después, siete itinerarios
      más (nueve), el mapa de cada uno y su sección en los tutoriales. Los escribe quien lleva la biblioteca, y los autores
      pueden proponerlos (decidido el 25-12-2026). Queda usarlos y que el autor revise los porqués de los siete últimos.

**Fase 5. Herramientas globales en «Mis códices»** (decidido el 10-12-2026)

Lo que trabaja sobre UN códice es del sistema (viaja a cada códice: panel, terminal); lo que recorre TODOS los de este
ordenador vive en «Mis códices» (`biblioteca/`, no viaja) y llama, códice a códice, a esas herramientas, enseñando su
salida; como el panel, solo una lista cerrada de acciones.

- [x] (10-12-2026) La pieza de un códice: `herramientas/panel/poner_al_dia.jl [<códice>] [--ver] [--llm]`, «⟳ Poner al
      día» sin abrir el panel (le pide el plan y las tareas al panel del códice, el abierto o uno propio sin navegador).
- [x] (10-12-2026) 1 y 2: página «Todos los códices» de «Mis códices» (`/todos`, `biblioteca/todos.html`).
      1. ESTADO DE TODOS: por códice, sistema al día, git limpio y subido, y, con «Comprobar las piezas», lo desfasado
         según su panel (`poner_al_dia.jl --ver --json`), lo que queda a mano (guardar, publicar) y lo que espera revisión.
      2. PROPAGAR A TODOS: el sistema de todos de una vez (y, si se marca, subir cada uno), saltándose los que tengan
         trabajo a medias; no se deja si el propio sistema tiene cambios sin guardar (llegarían a los códices sin estar
         en ninguna versión).
- [x] (10-12-2026) 3 y 4, en la misma página, con los códices marcados en la tabla: PONER AL DÍA (`poner_al_dia.jl
      --json`; con modelo de lenguaje solo si se marca), GUARDAR Y SUBIR (`herramientas/repositorio/repositorio.jl`, el
      del panel: para si hay algo del otro ordenador sin traer, un secreto o un fichero de más de 95 MB; nunca fuerza) y
      PUBLICAR LA WEB (`github_pages.jl` de cada códice; se salta los que no tienen web o tienen cambios sin guardar).
      Probado poner al día; guardar y publicar, solo sus casos sin nada que hacer, falta probarlos de verdad.
- [x] (10-12-2026) 5. PROBAR EL PAQUETE DE PRÁCTICAS: `herramientas/publicacion/probar_paquete.jl` (tarea del panel y
      acción de «Todos los códices»): el zip publicado (o el de descargas/), arrancado en una carpeta temporal como el
      alumno; servidor con su versión, peticiones desde la web, un bloque ejecutado y los acompañantes. Opciones: otra
      versión de Julia (juliaup) y sin paquetes de Julia instalados. Encontró que los paquetes de los códices sin código
      propio (FYPI, NetLogo) no ejecutaban nada (les falta la carpeta de librerías): el servidor ya usa la raíz en ese
      caso. `arrancar.jl` vuelca cada paso al momento (si su salida va a un fichero, se sabe dónde se para). Lo que no se
      imita aquí (proxy, cortafuegos, puertos reservados de otro ordenador): el paquete de Lógica no arranca en el aula
      (10-12-2026) y aquí pasa la prueba; falta la salida de allí.
- [x] (10-12-2026) 6. DEVOLVER AL SISTEMA, en «Todos los códices»: la columna «Sistema» dice los arreglos que tiene
      cada códice para traer (y los ficheros cambiados en los dos sitios); «Traer los arreglos» (`devolver_al_sistema.jl
      --aplicar`; un conflicto deja la versión del códice como `*.del-libro`) y «Guardar y subir el sistema» (solo los
      ficheros del sistema; no mientras quede un `*.del-libro`). Probados traer y el conflicto; guardar, no.
- [x] (10-12-2026) 7. LO COMÚN, página «Lo común» de «Mis códices» (`biblioteca/comun.html`): el PORTAL (qué códices
      están en él, generarlo aquí y verlo en `/portal/`, lanzar su publicación con `gh workflow run portal.yml`), los
      ENLACES A OTROS CÓDICES en todos (`otros_codices.jl` de cada uno, con su entorno; dice cuáles cambian) y las
      REFERENCIAS COMPARTIDAS (las de varios códices, por DOI, ISBN o título y año; qué dato CHOCA y cuál FALTA en
      alguno). Probados generar y los enlaces; publicar, no. Pendiente: una bibliografía de verdad compartida (verificar
      una vez y copiar a los demás) si llega a hacer falta; hoy son 12 referencias, 2 con choques (el título de Chaff
      en IA, dos ISBN de The Book of Why).
- [x] (10-12-2026) 8. ACCESOS DIRECTOS en cada tarjeta de «Mis códices»: «Su web», «Sus fuentes» (el remoto `origin`,
      sin usuario ni clave) y «Repositorio de la web» (`[web] publicar_en`, si es otro); en «⋯», además de la carpeta,
      «Abrirlo en VS Code» (la orden `code`) y «Leerlo con el código en marcha» (`Julia/Servidor/arrancar.bat` o `.sh`
      en su propia ventana, como un lector). El panel ya estaba. Con esto, la fase 5 está completa.

## 4. Cursos que no usan capítulos enteros (decidido el 07-12-2026)

Un curso (`Cursos/<id>/curso.json`) es una lista de CAPÍTULOS; pero un capítulo puede tener secciones más avanzadas que
no entran en todos los cursos. Decidido con el autor:
- El curso sigue siendo por capítulos, con EXCEPCIONES dentro de cada uno (exclusiones, no inclusiones: si el autor
  escribe una sección nueva, los cursos la incluyen solos; con una lista de incluidas, lo nuevo se quedaría fuera sin
  que nadie lo note). Solo secciones y subsecciones (`##` y `###`, las de `Mapa/secciones.json`); quitar una sección
  quita sus subsecciones; un capítulo entero se quita del itinerario, no con excepciones.
- Lo excluido NO se esconde: el lector que llega desde el curso lo ve marcado («No entra en ASIG 26/27 · puedes leerla
  igualmente»), plegado o atenuado, también en el índice lateral. El códice es un recurso compartido.
- El MAPA DE CONCEPTOS comprueba el curso: si una sección que entra necesita (requisito `necesario`) un concepto que solo
  se explica en una sección quitada, aviso.
- El AUTOR marca el NIVEL de dificultad de las secciones (le gustó la idea): el profesor parte de esa propuesta
  («quitar todo lo avanzado» de un capítulo, o de todos) y decide sección a sección.

**Fase 1. El formato y la validación**
- [x] (07-12-2026; probado con una copia de los cursos de IA: un ancla sin codificar, sus subsecciones, cuatro avisos
      del mapa y los errores de unidad fuera del curso y ancla inexistente) `curso.json`, campo opcional `sin`: `{"<unidad>": ["<ancla>", …]}` (anclas como las de `Mapa/secciones.json`,
      codificadas o no; las de una subsección, `seccion/subseccion`). Campo aparte (no objetos en `unidades`): lo que ya
      lee el itinerario no cambia. `actualizar_cursos.jl` comprueba que la unidad está en el itinerario y que cada ancla
      existe (y no es el capítulo entero), y AVISA de los requisitos `necesario` rotos por lo quitado; el registro de
      cursos cuenta las secciones quitadas. Documentado en `Cursos/README.md`.

**Fase 2. Los niveles y la marca en las páginas**
- [x] (07-12-2026) Un solo nivel, `## Título {avanzado}` (el autor: solo «avanzado»; lo no marcado es lo normal).
      markdeep-plus lo cambia por un `<span class="nivel-avanzado">` vacío y la etiqueta la pone el CSS (`::after`):
      el ancla no cambia (comprobado) ni la etiqueta entra en los índices. `Comun.titulo_sin_nivel` quita la marca en
      las herramientas (`secciones.jl`, `actualizar_mapa.jl`, el índice del asistente) y `secciones.json` lleva
      `"avanzada": true`; la huella de la sección es la de su cuerpo, así que marcarla no deja nada desfasado. En
      «Escribir», el botón «Avanzada» marca o desmarca la sección del cursor. Ejemplo en el Muestrario.
- [x] (07-12-2026) Desde un curso, las secciones quitadas se atenúan en la página (aviso «No entra en …») y en el
      índice lateral (`md/cursos.js`, con el `sin_detalle` que `actualizar_cursos` escribe en `curso.js`); la tarjeta
      de cada capítulo en la página del curso dice «Sin: …». Probado con un curso de prueba sobre el libro de ejemplo.

**Fase 3. El editor en el panel**
- [x] (07-12-2026) Página «Cursos»: cada capítulo del itinerario tiene un botón con sus secciones («▸ 11 secciones», o
      «sin 2 de 11 secciones»), que se despliegan con una casilla cada una (marcada = entra; las subsecciones de una
      sección quitada, quitadas con ella) y la etiqueta de las avanzadas; «Quitar las avanzadas» por capítulo y «Quitar
      lo avanzado de todo el itinerario». Los avisos del mapa, a la vista mientras se edita (`EditarCurso.comprobar`,
      la misma `comprobar_sin` de `actualizar_cursos`, sin guardar). Al guardar se valida `sin` y lo de un capítulo que
      sale del itinerario se descarta. Probado con un curso de prueba sobre el libro de ejemplo (y guardado).
- [x] (07-12-2026) Anclas que cambian: tras escribir `Mapa/secciones.json`, `actualizar_mapa` busca cada ancla de un
      `sin` que ya no existe por su título de ANTES entre las secciones nuevas del mismo nivel (igual o muy parecido):
      si la encuentra, corrige el `curso.json` y avisa; si no, avisa, y la página «Cursos» la muestra con «⚠ … ya no
      existe» y un botón «Olvidar». Probado renombrando una sección quitada (corregida) y cambiándola del todo (aviso).

## 5. Bloques ejecutables en otros lenguajes (propuesta, 09-12-2026; hechos Python y JavaScript)

Que un códice pueda trabajar con librerías y bloques `live` en Python, JavaScript u otros lenguajes, como hoy en Julia.
Estimación: Python y JS completos, unas 6–8 sesiones de trabajo; lo más rentable para empezar, las fases 1 y 2.

**Lo que hoy supone Julia.** El navegador solo habla con una API HTTP (`/api/salud`, `/api/ejecutar` →
{salida, valor, figuras, error}, `/api/reiniciar`, `/api/sesion`, `/api/detener`); lo específico está en el EJECUTOR
(`Julia/Servidor/src/ejecutor.jl`: sesión por página, salida, figuras y valor de la última línea) y, sobre todo, en lo
que el sistema DERIVA del código: huellas del panel (los `include`), ayuda emergente (docstrings), salidas guardadas,
prácticas («Ejecutar todas», choques de nombres), paquete del lector (`empaquetar.jl`) y el asistente (`/api/explicar`).
En las páginas, poco: la valla `~~~~ Julia live`, el rótulo y el `julia>` del modo consola. El panel y las
herramientas del autor pueden seguir en Julia (el taller).

**Decisiones de diseño propuestas.**
- El CONTRATO es la API HTTP, no el servidor: el lector de un códice de Python no debería tener que instalar Julia. Cada
  lenguaje con servidor tiene el suyo, pequeño, en el rango 8100–8119 (`md/servidor.js` ya lo busca y lo reconoce por
  `/api/salud`).
- El lenguaje va en cada BLOQUE (`~~~~ Python live`, `~~~~ JS live`), no en el códice: `libro.toml` dice qué lenguajes
  usa y dónde están sus librerías y prácticas. Así cabe un códice con varios, y las pestañas sincronizadas
  (`:::tab:Python` / `:::tab:Julia`) pueden llevar bloques ejecutables en ambos.
- Cada lenguaje es una pieza con su contrato: ejecutor, lectura de sus `import` (huellas), de sus docstrings (ayuda),
  forma de sus prácticas y de su paquete. Julia es el primer caso de ese contrato, no la excepción.

**Fases.**
- [x] (11-12-2026) 1. El sistema consciente del lenguaje, sin añadir ninguno. Un solo reconocedor de bloques,
      `Julia/Servidor/src/bloques.jl` (`bloques_de_pagina`: código, lenguaje, consola, interactivo; sin los que solo se
      MUESTRAN), que usan `guardar_resultados`, el panel y las cifras del portal (antes, cuatro copias de una expresión
      que solo veía Julia; `guardar_resultados` contaba también los bloques de muestra de las guías). En la página,
      markdeep descarta el lenguaje: `markdeep-plus.js` lo deja en la clase `lenguaje-…` y `ejecutable.js` da a cada
      lenguaje su sesión, su indicador de consola (`julia>`, `>>>`, `>`) y sus rótulos, y a cada uno su EJECUTOR
      (tabla `EJECUTORES`: hoy, Julia en el servidor, que lo dice en `/api/salud` → `lenguajes` y rechaza los demás).
      Un bloque sin ejecutor: su código, su resultado guardado si lo hay y un aviso. `guardar_resultados` apunta esos
      bloques sin resultado (así la página y el panel los emparejan por posición). `libro.toml`: `[codigo]` es el
      principal y `[codigo.<lenguaje>]` los demás (`lenguajes_codigo`; `aplicar.jl` los escribe en `LIBRO.lenguajes`
      si hay más de uno); el botón «Código ejecutable» del editor usa el principal. Comprobado: los 796 bloques de los
      seis repositorios, iguales con el reconocedor nuevo; una página con Julia, Python y JS, con y sin servidor.
- [x] (11-12-2026) 2. JavaScript EN EL NAVEGADOR, sin servidor (`~~~~ JS live`): `md/ejecutor_javascript.js`, que
      `ejecutable.js` carga la primera vez (los ejecutores del navegador, `window.LibroEjecutores[lenguaje]`; el del
      servidor, las mismas cuatro operaciones: sesión, ejecutar, reiniciar, detener). Un WEB WORKER por página: un
      bucle infinito no cuelga la página y «Detener» lo corta. Cada bloque, un script del worker (importScripts): sus
      declaraciones quedan para los siguientes; las `let`/`const`/`class` de primer nivel pasan a `var` para poder
      volver a ejecutarlo. El valor de la última expresión sin analizador (la sentencia final más larga que compila
      como expresión, comprobado con `new Function`), mostrado como en una consola (objetos, Map, Set, clases; las
      promesas, resueltas); `console.*`; errores con la línea del bloque; modo consola (`live repl`), sentencia a
      sentencia; figuras (un `OffscreenCanvas` como valor, o `figura(x)` con un canvas o un SVG); librerías del
      códice con `cargar("x.js")` (`[codigo.javascript] librerias`, o `Javascript/Librerias`). Sin `await` de primer
      nivel. Probado sin servidor y junto a bloques de Julia con él. Pendiente, si un códice lo pide: un servidor Node
      para npm o ficheros.
      (11-12-2026) LIENZO VIVO: `lienzo(ancho, alto)` da al bloque un OffscreenCanvas enlazado (transferControlToOffscreen)
      a un canvas bajo él: animaciones (requestAnimationFrame, setInterval: de la ejecución que las empezó; al volver a
      ejecutar el bloque se paran), WebGL (three.js r170, con `import("…/+esm")`) y los eventos que el bloque escucha
      (ratón, rueda, teclado: el OffscreenCanvas se hace pasar por un elemento; OrbitControls funciona). De paso: el
      `import(…)` dinámico como última expresión (se espera la promesa) y la línea de los errores, siempre la del bloque.
      (11-12-2026) DATOS ENTRE LENGUAJES: `compartir(nombre, valor)` (Julia en el servidor, `Ejecutor.compartir`, que lo
      pasa a datos JSON: matrices como filas, NaN como null, structs por sus campos, máx. 2 millones de números; Python y
      JavaScript en sus workers) y `compartido` en los demás. La página guarda una pizarra (`compartido` de
      `ejecutable.js`), sembrada con lo que comparten los resultados guardados de Julia cuyo código no ha cambiado: sin
      servidor, JavaScript dibuja lo que Julia calculó. Capítulo nuevo del ejemplo, «Julia y JavaScript juntos»
      (Parte II · Cálculo y dibujo; librería `Espacio.jl`: `rk4`, `lorenz`, `malla`): el atractor de Lorenz y una
      superficie con three.js.
      - [x] (11-12-2026) El camino opuesto, JavaScript → Julia: `julia(código, variables)` en un bloque de JavaScript
        (la página hace `/api/ejecutar` con `datos: true` y `variables`: el servidor define las variables en la sesión,
        `de_datos`, y devuelve el valor con `a_datos`; antes, los bloques de Julia anteriores que falten; una llamada
        tras otra) y CONTROLES, `deslizador` y `boton` (los cambios que llegan mientras se atiende uno se juntan).
        En el capítulo del ejemplo: el atractor con deslizadores σ y ρ, y un ajuste por mínimos cuadrados con puntos
        que se añaden con el ratón (`ajustar_polinomio`). Sin servidor, un aviso. Pendiente, si hace falta:
        más controles (casilla, lista); una caché de llamadas.
      - [x] (11-12-2026) `await julia(código, variables)` también desde Python (`md/ejecutor_python.js`: la pide el
        worker a la página por el mismo puente que JavaScript; las variables, un diccionario pasado por `a_datos`, así
        que un array de numpy viaja como sus listas; un error de Julia, `ErrorDeJulia`). Ejemplo «Desde Python» en el
        capítulo «Julia y JavaScript juntos» (la trayectoria de Lorenz, con numpy y matplotlib).
- [x] (11-12-2026) 3. Python EN EL NAVEGADOR con Pyodide, por defecto (`~~~~ Python live`): `md/ejecutor_python.js`,
      con la misma interfaz que el de JavaScript. Pyodide 314.0.8 (Python 3.14) desde su CDN (`VERSION_PYODIDE`), en un
      worker de TIPO MÓDULO (desde la 314 no admite los clásicos). Variables compartidas entre los bloques de la
      página; valor de la última expresión (su repr; un `;` lo calla); `print` y avisos; trazas de error desde el
      bloque (con las líneas de las librerías); modo consola (`>>>`, sentencia a sentencia, con `ast`); figuras de
      matplotlib (las que quedan abiertas, en PNG, como Jupyter); `await` de primer nivel; «Detener» corta el worker.
      Paquetes: los de Pyodide se cargan solos al importarlos; los demás, de PyPI con micropip si son solo Python
      (`NOMBRES_EN_PYPI` cuando el import no se llama como el paquete: `causallearn` → `causal-learn`). Las librerías
      del códice (`[codigo.python] librerias`, o `Python/Librerias`) se importan sin más: un buscador de módulos al
      final de `sys.meta_path` las lee de la web (módulos y paquetes). La primera vez: ~4 s Python, ~13 s con pandas
      y matplotlib, ~18 s causal-learn (después, en la caché del navegador: 2, 5 y 7 s). Probado sin servidor:
      causal-learn (PC) funciona; dowhy 0.14 NO (exige cvxpy y numba, con código nativo sin versión para
      WebAssembly), y tampoco PyTorch, TensorFlow ni JAX.
- [x] (18-12-2026) 3b. Python en el ordenador del lector, para los paquetes que no corren en el navegador (dowhy,
      PyTorch…). Decidido con el autor: NO un servidor aparte, sino un NÚCLEO DE PYTHON que lanza el servidor del códice
      (un proceso hijo sin puerto, con un protocolo de líneas JSON: `Julia/Servidor/src/python.jl` y `nucleo_python.py`),
      con uv (instala Python y los paquetes de `[codigo.python] paquetes` la primera vez, en su caché); y la página manda
      los bloques de Python al servidor si este lo ejecuta (`/api/salud` → `lenguajes`), y si no, a Pyodide.
      `guardar_resultados.jl` guarda también sus salidas (la web publicada las enseña; «Ejecutar» las recalcula con
      Pyodide); el panel avisa de los bloques de Python sin resultado; «Configuración», sección «Código de Python».
      Probado en el códice de ejemplo (numpy y matplotlib; `julia(…)` desde Python; «Detener»; sin servidor). Sin uv,
      todo sigue como antes. Pendiente, si hace falta: llevar uv en el paquete de prácticas (hoy el lector lo instala:
      `winget install astral-sh.uv`), y las librerías de Python del códice en el paquete (hoy va `Julia/`).
- [x] (11-12-2026) Inferencia Causal: `[codigo.python]` declarado y 6 de sus 22 bloques `~~~~ python`, ya `Python live`
      (los que generan las muestras con numpy y pandas en «Modelos causales basados en grafos» y «Variables no
      observadas», y PC y FCI con causal-learn, que ahora escriben el grafo en vez de dibujarlo con Graphviz, que no
      hay en el navegador). Con el ejecutor, `TQDM_DISABLE=1`: sin barras de progreso en la salida.
- [x] (18-12-2026) Inferencia Causal, los otros 16, ya `Python live` (con 3b: los ejecuta el servidor con uv y
      `[codigo.python] paquetes`; en el navegador DoWhy no se instala, depende de numba, y se ven los resultados
      guardados). El apéndice «Inferencia causal en Python» genera sus datos en Python puro con los mismos modelos que
      su pestaña de Julia. Escollos de DoWhy 0.14 con el numpy actual: `datasets.linear_dataset` falla (de ahí el
      generador propio) y `add_unobserved_common_cause` necesita sus fuerzas explícitas. Al guardar sus salidas salían
      las rutas del ordenador en los avisos: el núcleo las quita y no repite avisos.
- [x] (18-12-2026) Python en el navegador: la nota «▶ Ejecutar lo calcula de nuevo en tu navegador» prometía demasiado
      con DoWhy. Ahora `[codigo.python] solo_servidor` (los módulos, como se importan): en una página que importa
      alguno, la nota pide el servidor y «Ejecutar» lo dice al momento, sin cargar Pyodide. Inferencia Causal, con
      `["dowhy"]`.
- [x] 4. Las herramientas derivadas para Python y JS: huellas (`import`/`require`), ayuda emergente (docstrings,
      JSDoc), prácticas (celdas `# %%`), importador de LaTeX (lenguaje de los `lstlisting`).
      (14-12-2026) El importador de LaTeX ya conserva el lenguaje de cada listado.
      (19-12-2026) Hecho, con `ejemplo.py` y `ejemplo.js` en el códice de ejemplo (y `example.py`/`.js` en el inglés),
      sección «Librerías de Python y de JavaScript» de «Librerías y prácticas». Huellas: `configuracion.jl`
      (`carpetas_codigo`, `importados_python` con paquetes e imports relativos, `cargados_javascript`, `cargados`,
      `cierre_cargados`) y `huellas.jl` (sin comentarios ni docstrings de Python y JS). Ayuda: `generar_ayuda.jl` LEE
      los .py y .js (docstrings y JSDoc, sin ejecutarlos) y `md/ayuda.js` filtra por el lenguaje del bloque.
      Prácticas: `ejecutar_practicas.jl` (Python con uv, JS con Node); el paquete las lleva; piezas del panel con
      `{librerias_python}`, `{practicas_javascript}`…. Sin hacer (si un códice lo pide): los métodos de las clases en
      la ayuda (solo el primer nivel), y los `require`/`import` de ES de los bloques de JavaScript (solo `cargar`).
- [ ] 5. Otros lenguajes, solo si un códice real lo pide: Lua, en el navegador (wasmoon o fengari), barato; Rust y
      Haskell, que se compilan, con un adaptador al protocolo de los kernels de Jupyter (evcxr, IHaskell), que sirve
      para cualquier lenguaje con kernel (~2 sesiones, más lo que cueste cada instalación: IHaskell en Windows es
      penoso, y Rust exige su cadena de compilación).

## 6. El modelo de lenguaje del lector (11-12-2026)

- [x] (11-12-2026) Página «Configurar el modelo de lenguaje» del SERVIDOR del códice (`/configurar-modelo`,
      `Julia/Servidor/paginas/modelo.html`; motor, `Julia/Servidor/src/modelo_lector.jl`; va en el paquete de prácticas):
      elegir el servicio (Ollama, el de la institución, OpenAI, Claude, Gemini, Mistral, Groq, OpenRouter u otro
      compatible con OpenAI; sin nombres de modelos en el sistema: «Ver los modelos disponibles» pregunta al servicio),
      probarlo y guardarlo en el `llm.toml` que se use (si no hay, `~/.codice/llm.toml`, para todos los códices; deja
      `llm.toml.anterior`). Seguridad: solo desde las páginas del propio servidor (no desde la web, ni la del códice),
      la clave nunca vuelve al navegador y, si cambia la dirección, la guardada no se reutiliza. El asistente enlaza a
      ella («configura el tuyo» / «cambiarlo»), y la ventana del servidor y el LEEME del paquete la nombran. De paso,
      `/api/salud` solo dice que hay asistente si hay una DIRECCIÓN configurada (antes bastaba con que existiera el
      fichero). Probado contra un servicio falso (clave mala, lista, prueba, guardado, clave no reutilizada con otra
      dirección, orígenes rechazados) y el asistente de punta a punta; con un servicio real, el autor en IA (11-12-2026).
- [x] (11-12-2026) «Explícame esto»: al seleccionar un trozo, junto a «Pregunta sobre esto» (si hay modelo), un botón
      que lo explica (`/api/explicar-seleccion`, `Asistente.explicar_seleccion`). Se le manda al modelo: (1) lo que
      rodea al trozo (el párrafo y el anterior, o el recuadro `!!!` entero si es corto, con su tipo y título; capítulo ›
      sección › subsección); (2) el trozo en su forma original (las fórmulas en LaTeX, sacadas de MathJax; si es
      código, el bloque entero, su salida y la ayuda de las funciones de las librerías que usa, de `ejecutable.js`);
      (4) el orden de lectura (`Temas/indice.json`: capítulos de antes y de después; los fragmentos de capítulos
      posteriores van marcados y no se usan para explicar, solo «lo verás en…»). Puede añadir lo que no está en el
      libro, en un párrafo «Fuera del libro:» que se ve aparte. Después, «Más sencillo», «Con un ejemplo» y «¿Qué
      necesito saber antes?» (este, con los requisitos del mapa). Una duda escrita sobre el trozo también va por aquí.
      Probado con un modelo falso que guarda lo que recibe.
- [x] Siguientes fuentes para «Explícame esto» (propuestas el 11-12-2026): (3) los conceptos de la sección en el
      mapa (no solo los que nombra el trozo), (5) el perfil del lector (`[asistente] lectores` ya va; quizá el curso
      que sigue) y (6) una búsqueda mejor para trozos con poca palabra (una fórmula sola).
      (14-12-2026) Hechas la (3) —con los conceptos que nombra el trozo entran los que DEFINE su sección, hasta
      MAX_ANCLADOS— y la (6) —un trozo de menos de tres palabras se busca también con el texto que lo rodea—. Queda la
      (5): la página no sabe qué curso sigue el lector.
      (18-12-2026) Hecha la (5): sí lo sabe, porque la página de un curso lo apunta en sessionStorage (md/cursos.js; ya lo
      usaban la barra de arriba, el repaso y las anotaciones). Con un curso, el ORDEN DE LECTURA es el de su itinerario
      (curso.js + libro.js), y el modelo recibe el curso (título, titulación, institución), si el capítulo está en él,
      los capítulos que el curso no lleva y, en los fragmentos de esos, «(de un capítulo que no está en su curso)». Las
      instrucciones (es y en, regla 4): no darlos por sabidos, recomendarlos como lectura aparte y explicar al nivel de
      su titulación. Igual en el servidor (Asistente.explicar_seleccion) y en «📋 Copiar para un chat». Probado con el
      modelo falso: un capítulo del curso, uno que no lleva, sin curso (como antes) y la copia para un chat.
- [x] (11-12-2026) «📋 Copiar para un chat», para TODOS los lectores (con modelo, sin él y sin servidor): junto a
      «Redactar una respuesta» / «Explícamelo» (y solo, si no hay modelo), copia la misma petición que el servidor
      manda al modelo —instrucciones, contexto del trozo y fragmentos, cada uno con su enlace a la web del códice— en UN
      texto para pegar en el chat que use el lector (si el navegador no deja copiar, el texto queda a la vista para
      Ctrl+C). «Explícame esto» sale ahora siempre al seleccionar. Las instrucciones del asistente están en UN sitio,
      `md/asistente_instrucciones.js` (JSON tras el «=»), que leen el servidor y las páginas (el paquete de prácticas
      lo lleva); `aplicar.jl` pasa a `window.LIBRO` la web y la presentación del asistente (`[web] url`,
      `[asistente] descripcion` y `lectores`).
- [x] «Llévate el libro a tu chat» (propuesto el 11-12-2026): el capítulo (o el libro) en texto, con sus enlaces, más
      unas instrucciones (citar, marcar lo de fuera, no resolver ejercicios), para subirlo UNA vez a un proyecto de
      ChatGPT o Claude, o a NotebookLM, y conversar con él. Una pieza del panel que se rehace con «Poner al día».
      Hecho el 14-12-2026, SIN pieza: lo arma la página (md/asistente.js) con el texto de Mapa/secciones.js, que ya se
      publica: en «Pregunta al libro» sin pregunta, «📥 Este capítulo» y «📥 El libro entero» descargan un Markdown con el
      enlace de cada sección y las instrucciones «libro» de asistente_instrucciones.js. Funciona sin servidor ni modelo.
- [ ] Un modelo en el propio navegador (propuesto el 11-12-2026): si Chrome ofrece su modelo local (Gemini Nano, API
      de prompts) a las páginas, «Explícame esto» lo usaría sin clave ni servidor. Antes: comprobar su estado para
      páginas web normales y si su calidad en español (fórmulas, código) basta.
      (14-12-2026) Su estado: la Prompt API (`LanguageModel`) está para páginas web en Chrome 148 de escritorio
      (Windows, macOS, Linux), con GPU de más de 4 GB o 16 GB de RAM; el modelo se descarga la primera vez
      (`LanguageModel.availability()`); otros navegadores no la tienen. Falta medir su calidad en español con el banco
      del asistente en un Chrome con el modelo (el de pruebas no lo trae): decide el autor si se prueba.

## 7. El códice de ejemplo es el tutorial (decidido el 11-12-2026)

El códice de ejemplo de este repositorio pasa a ser el TUTORIAL del sistema, «Cómo se hace un códice»: se explica a sí
mismo con sus propias herramientas. Dos partes: PARA EL LECTOR (leer un códice, ejecutar su código) y PARA EL AUTOR
(crear, escribir, el código ejecutable, librerías, mapa, cursos, referencias, modelos de lenguaje, el panel página a
página y el mantenimiento, publicar). Decisiones: `--ejemplo` de `nuevo_libro.jl` sigue dando un ejemplo PEQUEÑO; el
tutorial se publica en codicarium.eu y la página suelta `herramientas/tutorial/index.html` se retira a `_antiguos`
(el enlace «Tutorial» del panel apuntará al publicado; Primeros pasos sigue).

- [x] (11-12-2026) Tanda 1: la estructura (título y subtítulo en `libro.toml`; las partes; los capítulos nuevos como
      ESBOZOS con sus secciones previstas) y el capítulo completo «El código ejecutable» (`Codigo_Ejecutable`, antes
      «Julia y JavaScript juntos»): un bloque y la sesión; los modos; Julia, Python y JavaScript; un ejemplo en tres
      lenguajes con pestañas sincronizadas; los resultados guardados y los criterios; el lienzo vivo (péndulo doble, el
      ratón, three.js); la pizarra (Lorenz, la superficie, Python y JavaScript); `julia()` con deslizadores y el ajuste;
      desde Python; cómo viajan los datos; lo que no cabe. 24 bloques, probados con servidor y sin él. De paso:
      `Capitulos.renombrar` y `retirar` llevan con el capítulo su registro de conceptos propuestos.
- [x] (11-12-2026) Sin actualización en cascada, dicho y avisado: al volver a ejecutar un bloque, la página apaga
      la salida de los siguientes ya ejecutados (los de su lenguaje; todos, si comparte algo) con un aviso y ofrece
      «▶ Ejecutarlos»; al editar un bloque, su salida avisa de que es la del código de antes (`md/ejecutable.js`:
      `marcarSiguientes`, `revisarEdicion`; sin avisos cuando los bloques los ejecuta una llamada a `julia()`). En el
      capítulo, «Sin actualización en cascada» con un ejemplo. Y el bloque del histograma ya no FALLA sin Python (un
      error cortaba los bloques de JavaScript posteriores, que lo ejecutan antes).
- [x] (11-12-2026) Los dibujos se mezclaban (el péndulo, ejecutado antes, seguía dibujando en el lienzo del ajuste):
      los bloques de JavaScript comparten el espacio global y la animación buscaba `g` en cada fotograma, que otro
      bloque había redefinido. Regla nueva (CONVENCIONES §3 y una nota en el capítulo): un bloque con animación o
      eventos va ENTRE LLAVES. Aplicada al péndulo, el ratón, el ajuste y la animación del Muestrario (también el de
      la plantilla).
- [x] (12-12-2026) Tanda A: la Parte I, para el lector, escrita: «Leer un códice» (portada, índice, bloques, notas,
      pestañas, referencias, mapa, itinerarios y cursos, autoevaluación, asistente; con ejemplos vivos de cada cosa)
      y «Ejecutar el código» (botones, sesión y sin cascada, modos, Python y JavaScript sin instalar, el servidor y el
      paquete de prácticas, tu modelo de lenguaje, los errores con un bloque que falla a propósito, las prácticas en
      VS Code). Y una PARTE III, «Para el bibliotecario», con el esbozo «Una biblioteca de códices»: el portal
      (codicarium.eu) se puede replicar para otras bibliotecas de códices.
- [x] (12-12-2026) Tanda B: «Crear un códice» (lo que se necesita; el Scriptorium; un códice nuevo, desde el
      formulario o con nuevo_libro.jl, y qué hay en su carpeta; libro.toml y la página Configuración; aspecto propio;
      sistema y contenido, actualizar_sistema y devolver_al_sistema; servidores acompañantes) y «Escribir un capítulo»
      (la página y dónde escribirla; bloques numerados y citados; notas al margen y pestañas; el código; páginas
      incrustadas; citas; figuras y diagramas; normas del texto; escollos conocidos).
- [x] (12-12-2026) Tanda C: «Librerías y prácticas» (una librería, con la suma; los principios; una función que usa
      otra, con la media y el ejercicio de la mediana; librerías que cargan otras, subcarpetas y copias; docstrings y
      ayuda emergente; prácticas; choques de nombres; huellas) hereda la librería, los tres conceptos (con ids nuevos,
      `librerias_y_practicas.*`), el itinerario y una práctica que junta las dos de antes; «Primer capítulo» y «Medias»,
      retirados con `Capitulos.retirar` (a `_antiguos/`), y la parte «Provisional», quitada. «Mapa de conceptos e
      itinerarios» (conceptos y requisitos, con la media de ejemplo; mantenerlo; proponer y aceptar; itinerarios,
      resúmenes y pegamento; conceptos comunes). El LEEME («Un capítulo nuevo», con «＋ Capítulo nuevo») y el
      Muestrario, sin enlaces a lo retirado. Los conceptos de los capítulos nuevos, propuestos y aceptados (hecho).
- [x] (12-12-2026) Tanda D: «Cursos» (un curso y la página Cursos del panel; lo que ve el alumno; quitar secciones y
      lo avanzado; versiones; los JSON públicos) con un CURSO DE EJEMPLO, `Cursos/taller-autores` («Taller: escribe tu
      primer códice», estado «de ejemplo»), que quita la sección avanzada de ejemplo de «Leer un códice» (subida a
      `###`: `sin` solo quita `##` y `###`). «Referencias e imágenes» (el registro CSL-JSON, la página Referencias,
      verificar, las fuentes en el mapa; el registro de créditos, cómo entra una imagen, los créditos visibles, figuras
      propias).
- [x] (12-12-2026) Tanda E: «Los modelos de lenguaje» (llm.toml y sus perfiles, [modelos] y [asistente]; lo que
      propone y dónde se revisa; las preguntas comprobadas; a prueba de cortes, con huella, sin API con un cuaderno;
      Revisiones; el asistente del lector; ModeloGrabado) y «El panel y el mantenimiento» (Estado: las cuatro columnas
      y los estados; Poner al día y su regla; las páginas del panel; las tareas y las piezas, y las del códice; guardar
      y copias: el repositorio, los secretos, las versiones desde Escribir).
- [x] (12-12-2026) Tanda F: «Publicar» (la lista previa; guardar en el repositorio; la web, en publicar/, con GitHub
      Pages o en otro servidor; el paquete de prácticas, probarlo como un alumno, el códice en un USB; entrar en una
      biblioteca de códices: la ficha, «Ficha en el portal», la portada, la solicitud). Y el apéndice B, «Dónde está
      cada cosa» (lo que escribe el autor, lo que propone un modelo, lo que se deriva solo, el sistema, lo de cada
      persona, los documentos). Con esto, la Parte II está completa.
- [x] (12-12-2026) El tutorial, publicado en codicarium.eu/tutorial/ (`[web] url`): la acción «Portal» prepara su
      web con publicar.jl (con el paquete de prácticas) y la pone en `tutorial/` del portal; se rehace al cambiar el
      códice. `[web] excluir` deja fuera lo que es del repositorio (.github, .claude, portal, biblioteca, pruebas,
      diseño, documentos). La pestaña «Codicarium» del portal lo enlaza. Sin `[portal]`: no está en la Bibliotheca
      (es el tutorial del sistema, no un códice más); si se quiere, se añade su ficha a portal/libros.toml.
- [x] (15-12-2026: hecha, §9) Biblioteca replicable: hoy el portal (`portal/`) es de este repositorio, no del sistema, y lleva lo propio de la
      nuestra (la lista, las páginas en latín, la cabecera). Para que otro monte la suya hace falta separar el motor
      (`generar.jl`, la plantilla, la acción de publicar, los conceptos comunes) de su contenido, como libro/sistema,
      y decidir cómo se reparte (¿una «biblioteca nueva» del Scriptorium?). Antes de escribir el capítulo.
- [x] (12/14-12-2026) Tandas siguientes, hechas (las A–F de arriba). El 14-12-2026, un capítulo más, «Idiomas» (el
      idioma del códice y el del autor, escribir en inglés, los modelos en el idioma del códice, traducir el sistema),
      y la página suelta `herramientas/tutorial/index.html`, retirada a `_antiguos/`: los enlaces «Tutorial» del panel
      llevan al publicado (`/tutorial` del panel redirige a `[portal] tutorial` de sistema.toml; `/tutorial/Temas/…`,
      a un capítulo). El 15-12-2026, «Una biblioteca de códices», escrito (con la biblioteca replicable, §9).
- [x] (12-12-2026) Publicado en codicarium.eu/tutorial/ (ver arriba).
- [x] (12-12-2026) Tanda G: el ejemplo pequeño de `herramientas/nuevo_libro/ejemplo/` revisado. Se queda como está
      («Primer capítulo» del esqueleto, «Medias», «Julia y JavaScript juntos» y el Muestrario), pero: el ajuste con el
      ratón, ENTRE LLAVES (le faltaba el arreglo de los dibujos mezclados); el Muestrario, al día con el del códice de
      ejemplo (páginas incrustadas, pestañas dentro de un bloque, sección avanzada; con su `incrustado/`); y
      nuevo_libro.jl dice lo que trae y que el tutorial completo es el códice de ejemplo del sistema.
- [x] (12-12-2026) Capturas en el tutorial: 14 figuras (la portada y el mapa en «Leer un códice»; el aviso de la
      cascada; las páginas Configuración, Contenido, Escribir, Cursos, Referencias, Imágenes, Estado y Publicar del
      panel; la ayuda emergente; el curso de un itinerario y la página de un curso). Las saca, reproducibles,
      `herramientas/libro/capturas/capturas.jl` (propia de este códice: arranca servidor y panel en el 8117 y el 8217,
      sin modelo de lenguaje, y una acción de JavaScript por captura con pruebas/navegador.mjs, que gana `--alto`).
      En el registro de créditos, como capturas propias. La del Scriptorium, hecha el 13-12-2026 (de uno APARTE,
      con un registro temporal y solo el códice de IA). La del asistente con un modelo, hecha
      el 21-12-2026: «Explícame esto» sobre la definición de la media (en los dos tutoriales), con la respuesta de LLAMUS
      GRABADA (herramientas/libro/capturas/grabadas/) que reproduce el modelo falso de pruebas/ (con un tercer argumento,
      la carpeta de grabadas) en un segundo servidor del códice (8118): sale igual sin modelo. Al sacarla se arreglaron
      tres cosas del asistente del lector en un códice en inglés: las fuentes de una función decían «función» (el
      índice del asistente, herramientas/asistente/indice.jl, y md/ejecutable.js, ahora con t()), la nota de «Explícame
      esto» decía «Fuera del libro» y la cursiva con un asterisco (*así*) no se veía.
- [x] (13-12-2026) El tutorial, más visual y con enlaces: 14 capturas más (el itinerario en el mapa y «Pregunta al
      libro» sin modelo; «Empieza aquí» y un lienzo en 3D; el formulario de un códice nuevo y la pestaña Mantenimiento
      del Scriptorium; el atractor con deslizadores; las páginas Itinerarios, Configuración [modelos], Revisiones,
      Tareas y «Guardar en el repositorio» del panel; el portal y la pestaña «Portal y referencias»), y unos 95 enlaces
      a las herramientas externas que nombra (Julia, VS Code, git, GitHub, markdeep, Pyodide, three.js, los paquetes
      de Python, Crossref…: la primera mención de cada una en cada capítulo). Se descartaron las capturas que repetían
      lo que el capítulo ya muestra en vivo. Arreglos al hacerlo: el asistente tenía escritas a fuego las preguntas
      de ejemplo del códice de IA (md/asistente.js: ahora salen de los conceptos del propio códice); navegador.mjs, si
      el elemento queda fuera de la ventana, se desplaza hasta él en vez de agrandarla (la página se recolocaba y la
      captura salía corrida); capturas.jl, `CAPTURAS_REUSAR=1` para probar acciones con servidor y panel ya en marcha.
- [x] (13-12-2026) Diagramas en el tutorial: diez, de flujos y conexiones (el códice por capas; las formas de
      recorrerlo; dónde se ejecuta cada bloque; los lenguajes juntos; el sistema y los códices; del texto al mapa; el
      ciclo de lo que propone un modelo; lo que se rehace si cambia una librería; del ordenador a la web; cómo se
      conectan los códices de una biblioteca). SVG que genera `herramientas/libro/diagramas/diagramas.jl` (propia de
      este códice; las piezas, en svg.jl), con los colores de las capas de la página Estado; el de las dependencias,
      dibujado con los datos de herramientas/panel/piezas.json. Sirven también para presentar el sistema (JuliaCon).

## 8. El sistema en varios idiomas (propuesta del 13-12-2026; decisiones tomadas el mismo día)

Para más autores y para presentarlo fuera (JuliaCon): el SISTEMA en varios idiomas, empezando por el inglés (el idioma
de cada códice es cosa de su autor). Análisis completo, con lo medido, las fases y el coste: `diseno/PLAN_IDIOMAS.md`.
En resumen: lo caro es preparar el sistema (unas 3.000 cadenas visibles en el código, y lo que escribe el autor en
español), no traducir; ~17–26 sesiones en cuatro fases (1, que un códice en inglés se lea en inglés; 2, que el autor
trabaje en inglés; 3, documentación y tutorial; 4, el portal), ~1–2 semanas de revisión del autor. El enfoque: un
catálogo por idioma (N idiomas, no dos), el texto en español como clave (`t("Ejecutar")`) y las traducciones como una
PIEZA del panel que propone un modelo y se revisa (así el coste continuo baja del 15–25 % de cada cambio).

- [x] (13-12-2026) El nombre en inglés: *codex / codices*; Scriptorium, Bibliotheca e Index rerum se quedan (latín).
- [x] (13-12-2026) Lo que escribe el autor: alias en inglés solo en las páginas y el código (`!!!theorem`,
      `{advanced}`, `share()`, `canvas()`, `slider()`…); `libro.toml` y los JSON siguen en español.
- [x] (13-12-2026) El código fuente, en español, con una guía en inglés para quien contribuya.
- [x] (13-12-2026) El tutorial en inglés: un códice aparte.
- [x] (13-12-2026) Cuándo: la fase 1 cuando se pueda (vale sin charla); la 2, parcial (Scriptorium, Estado, Escribir y
      las tareas que se enseñen), si se presenta en JuliaCon 2027 (Tallinn; convocatoria principal de febrero a
      ~abril de 2027; la propuesta puede ir antes de tener el sistema traducido).
- [x] (13/14-12-2026) Hechas las fases 1 y 2, completas (no la 2 parcial): un códice en inglés se lee en inglés, y el
      autor trabaja en su idioma (preferencia del Scriptorium) con cualquier códice; las traducciones que faltan las
      propone un modelo y se revisan en la bandeja. Siguen la 3 (documentación y tutorial en inglés) y la 4 (portal).
      Detalle, en `diseno/PLAN_IDIOMAS.md` §7 y §8.
- [x] (18-12-2026) La fase 3: el tutorial inglés, un SEXTO códice con su repositorio y su web en codicarium.eu/en/tutorial/;
      README.md en inglés (y README.es.md) y CONVENCIONES.md con su traducción, CONVENTIONS.md. Hechos el README y
      las convenciones; los pasos que quedan, en `diseno/PLAN_IDIOMAS.md` §9.
- [x] (18-12-2026) La fase 4: el portal bilingüe (codicarium.eu en español y codicarium.eu/en/ en inglés), con el
      motor de las bibliotecas en varios idiomas. Detalle, en `diseno/PLAN_IDIOMAS.md` §10.

## 9. Bibliotecas de códices replicables (decidido el 15-12-2026)

Que cualquiera pueda montar su biblioteca de códices como codicarium.eu, y que un códice pueda estar en VARIAS.
Opción elegida, la B: el MOTOR vive en el repositorio del sistema y cada biblioteca es un repositorio con solo su
CONTENIDO; su acción de GitHub se trae el sistema (público) y ejecuta el motor, así que las mejoras del motor le llegan
sin propagar nada.

- **El motor**, `portal/motor/`: `generar.jl` (`generar.jl <carpeta de la biblioteca>`; sin carpeta, `portal/`, la
  nuestra), la plantilla común, las pestañas por defecto (Bibliotheca, Index rerum), el motor de los conceptos
  comunes y el ESQUELETO de una biblioteca nueva (`nueva_biblioteca.jl`).
- **Una biblioteca** = una carpeta (su repositorio): `biblioteca.toml` (título, descripción, web, repositorio,
  cabecera), `libros.toml`, `paginas.toml` y sus páginas propias en `paginas/` (las que no estén se toman del motor),
  `cabecera/`, `conceptos_comunes.json` (los conceptos comunes son de CADA biblioteca), su acción
  (`.github/workflows/biblioteca.yml`) y el formulario para pedir entrar (`.github/ISSUE_TEMPLATE/anadir-libro.yml`).
  La nuestra es `portal/` de este repositorio, con sus páginas en latín.
- **Lo que publica**: además de las páginas, `libros.json` y `biblioteca.json` (título, web, repositorio, dónde se
  pide entrar): el panel de un códice lo lee para saber a qué repositorio mandar la solicitud.
- **Un códice en varias**: `libro.toml`, `[portal] bibliotecas = ["https://…/", …]` (sin ella, la de
  `[portal] web` de sistema.toml; `[]`, ninguna). El panel («Publicar» y «Configuración») dice en cuáles está y
  rellena la solicitud de cada una; `otros_codices.jl` junta los enlaces de todas.
- **El Scriptorium**: «Portal y referencias» enseña cada biblioteca de este ordenador (la nuestra y las registradas en
  `~/.libros-vivos/biblioteca.json`), con «＋ Nueva biblioteca»; «Conceptos comunes» elige la biblioteca.
- [x] (15-12-2026) Hecho: el motor separado (`portal/motor/`; nuestro portal sale igual, salvo una regla de estilo y
      el nuevo `biblioteca.json`), el esqueleto y `nueva_biblioteca.jl`, `[portal] bibliotecas` en libro.toml
      («Configuración»), «Publicar» con una línea por biblioteca, `otros_codices.jl` con los enlaces de todas, el
      Scriptorium (bibliotecas, «＋ Nueva biblioteca», «Añadir una que ya existe», generar, ver y publicar cada una;
      «Conceptos comunes» por biblioteca) y el capítulo «Una biblioteca de códices» del tutorial.
- [ ] Probar una biblioteca de verdad en GitHub (su acción, con el motor traído del repositorio del sistema): solo se
      ha probado en este ordenador.
- [x] (18-12-2026) Las pestañas y textos del motor, en el idioma de la biblioteca, o en varios (`idiomas` de
      `biblioteca.toml`; catálogos en `portal/motor/idiomas/`). Fase 4 de los idiomas (§8; `diseno/PLAN_IDIOMAS.md` §10).
- [x] (24-12-2026, lo pidió el autor) La PORTADA nueva, para quien llega sin conocer los códices, en tres capas: «¿Qué
      quieres entender?» (un buscador sobre el campo de todos los conceptos), «Pruébalo» y el estante de los códices, por
      preguntas. En el motor (`portada.jl`, `recursos/`), así que vale para cualquier biblioteca; lo propio, en `portada.toml`.
      «Pruébalo» es una COLECCIÓN (`pruebalo.toml`, `pruebalo.jl`): cada visita saca unas piezas al azar de las activas (nueve:
      cuatro figuras, cuatro códigos y el camino, que saca una idea de una lista de doce) y se cambia en el Scriptorium, «Portal y referencias». La
      cabecera, más baja y entera; las demás pestañas, con el mismo estilo; y la de autores pasa a llamarse SCRIPTORIUM (el
      sistema es el conjunto; `codicarium.html` lleva a ella).
- [x] (15-12-2026) Rehecha la captura `scriptorium_portal` del capítulo, con las bibliotecas.

## 10. Herramientas nuevas para lectores y profesores (propuesta del 15-12-2026; le gustan al autor; empezadas el 15-12-2026)

Ideas para ir preparando. El criterio común: que encajen con lo que es un códice (una web estática, sin cuentas; lo del
lector, en su navegador) y que aprovechen lo que el códice ya tiene (mapa de conceptos, preguntas revisadas, bloques
ejecutables, asistente). Orden propuesto: antes de nada, la base que guarda lo del lector (10.0); después, las baratas que sirven en todas las páginas (10.1–10.4), después las
que aprovechan lo que hay (10.5–10.7) y, como proyecto grande, las presentaciones (10.8).

- [x] 10.0 **Lo del lector, a salvo** (la BASE de todas las de abajo; la primera que se hace): que borrar los datos del
      navegador no le haga perder sus notas, subrayados, avance, repaso ni lo que ha escrito en los bloques. Todo lo
      del lector pasa por un ALMACÉN común (un script de md/, por códice y con versión de formato), que:
        · pide al navegador que no lo borre solo (`navigator.storage.persist()`);
        · lo guarda en un fichero, «Mi cuaderno» (un JSON con todos los códices): en Chrome y Edge, el lector elige
          una vez dónde (File System Access API) y se guarda solo al cambiar algo (si lo pone en su carpeta de
          Nextcloud, Dropbox u OneDrive, lo tiene también en sus otros ordenadores); en Firefox y Safari, exportar e
          importar, con un recordatorio discreto de la última copia;
        · si la página arranca vacía y el lector ya tenía algo, ofrece abrir su cuaderno y sigue donde estaba;
        · con el servidor del códice en marcha (el paquete de prácticas), lo guarda solo en una carpeta del lector.
      También resuelve que los códices de una misma cuenta comparten dirección (fsancho.github.io) y que, si un códice
      cambia de dominio, el navegador no ve lo de antes. La sincronización con cuentas en la nube (Google Drive,
      GitHub, WebDAV), no: el fichero en una carpeta sincronizada da lo mismo sin cuentas.
      HECHO (15-12-2026): `md/almacen.js` (window.libroAlmacen: leer, guardar, fusion, describir, alCambiar, listo,
      exportar, importar; una entrada por códice en localStorage, 'codice:<clave>', con la fecha de cada módulo) y
      «📓 Mi cuaderno» (botón en la barra de arriba, con un punto naranja si no hay copia reciente; `md/cuaderno.css`).
      La copia del servidor: `/api/cuaderno` (Julia/Servidor/src/cuaderno.jl, ~/.codice/cuaderno/<clave>.json, con la
      anterior al lado; CODICE_CUADERNO cambia la carpeta); desde la web publicada solo si ya se ha hablado con el
      servidor en la sesión (no se buscan puertos del lector sin motivo). La autoevaluación ya guarda en el almacén
      (migra las claves antiguas 'autoevaluacion:<carpeta>'; al juntar copias, lo acertado en cualquiera gana).
      Probado en Chrome sin ventana: copia y recuperación del servidor, migración, exportar e importar con fusión, sin
      servidor. SIN PROBAR: el fichero de Chrome con su selector y el permiso al volver otro día (necesita una persona
      delante), y Firefox y Safari. Sección «Mi cuaderno» en el tutorial (Leer un códice). Los módulos siguientes (10.1
      notas, 10.2 subrayados, 10.5 repaso, 10.6 progreso) guardan con libroAlmacen y se describen en el cuaderno.
- [x] 10.1 **Bloc de notas del lector**: «📝 A mis notas» al seleccionar un trozo (se guarda con el enlace a su
      sección y las fórmulas en TeX, como al copiar: `md/copiar_formulas.js`), con un comentario propio; una página
      «Mis notas» por capítulo y del códice entero; exportar a Markdown e importar (para llevarlas a otro ordenador).
      En el almacén del lector (10.0: libroAlmacen, módulo 'notas'), sin servidor ni cuentas. Con el asistente: «pregúntame sobre mis
      notas», «¿qué me falta para entender esto?».
      HECHO (15-12-2026): `md/notas.js` y `md/notas.css`. «📝 A mis notas» va en el globo de la selección del
      asistente (que ahora acepta botones de otros scripts: `window.libroAccionesSeleccion`); la cita, con las fórmulas
      en TeX (`window.libroTextoConFormulas` de `md/copiar_formulas.js`), su capítulo, sección y ancla, el texto de
      alrededor (para 10.2) y un comentario. «📝 Mis notas» en la barra (solo si hay alguna), con «Este capítulo» y
      «Todo el códice» (en el orden del manifiesto, libro.js), editar, borrar (queda la marca: no revive al juntar
      copias), descargar y copiar en Markdown (con enlaces a la web del códice). En el almacén (módulo 'notas'), así
      que viajan con el cuaderno: la importación es la del cuaderno, no un Markdown. Sección «Mis notas» en el
      tutorial. HECHO (24-12-2026) el asistente con las notas: en «Mis notas», «Pregunta sobre estas notas», «¿Qué me falta para
      entenderlas?» (requisitos del mapa) y «Ponme a prueba», con el modelo del lector (`/api/notas`, instrucciones
      «notas») o copiando la petición para un chat (`prepararNotas` y `preguntarNotas` de `md/asistente.js`).
- [x] 10.2 **Subrayados privados** sobre el texto, con las notas de 10.1. Lo delicado: que sigan en su sitio cuando el
      autor cambie el texto (anclar por la cita y su contexto, como el estándar Web Annotation del W3C, no por la
      posición); el subrayado que ya no se encuentra queda en «Mis notas» como huérfano, sin perderse.
      HECHO (15-12-2026): `md/subrayados.js`. Cada nota subraya su trozo; «🖍 Subrayar» en el globo (una nota sin
      comentario); al pulsar un subrayado, su comentario, cambiarlo o quitarlo; «Ver los subrayados en el texto» en
      «Mis notas»; `#nota-<id>` lleva hasta uno. Anclaje: `exacto`, `prefijo`, `sufijo` (32 caracteres) y `posPlano`
      en el TEXTO PLANO de la página (#article, espacios normalizados, fórmulas en TeX, sin la barra, la navegación,
      la autoevaluación ni las salidas de los bloques); si el trozo no aparece tal cual, por su principio y su final
      (24 caracteres). Las notas de 10.1 sin `exacto` se buscan por su cita. Probado: con fórmulas, a mitad de
      párrafo, con texto añadido antes, retocado por dentro, borrado (huérfana) y al volver a abrir la página.
- [x] 10.3 **Anotaciones públicas y de grupo con Hypothesis** (https://web.hypothes.is/, abierto, gratuito, estándar
      del W3C): no las hacemos nosotros (necesitarían cuentas, servidor y moderación). Se activa con un script: una
      opción en libro.toml (y por curso, con su GRUPO: las anotaciones de una asignatura). Coste: casi nada. Mirar
      que conviva con el asistente y las notas al margen.
      HECHO (15-12-2026): `md/anotaciones.js`. El códice las ofrece con `[anotaciones] hypothesis = "sí"` (página
      «Configuración»; → LIBRO.hypothesis); el botón «💬 Anotaciones» explica qué es y NO carga nada de fuera hasta que
      el lector acepta (lo recuerda el almacén, módulo 'hypothesis'; «Desactivarlas» recarga la página, porque
      Hypothesis no se descarga). Grupo por curso: `hypothesis_grupo` en curso.json (el panel acepta el enlace de
      invitación y saca el identificador); md/cursos.js lo pasa en sessionStorage y se abre con la dirección
      `#annotations:group:<id>` (no documentada, pero es la de sus enlaces: probado que Hypothesis la lee; falta
      probarlo con un grupo REAL). Convivencia: con Hypothesis, el globo del asistente va ENCIMA de la selección (el
      suyo sale debajo: `window.libroGloboArriba`); su panel estrecha la página y tapa la barra de arriba: los
      botones del lector se apartan (evento `hypothesis:layoutchange`) y el título les deja sitio. Activadas en el
      códice de ejemplo. Tutorial: «Anotaciones con otros lectores» (Leer un códice) y una línea en Cursos.
- [x] 10.4 **Glosario emergente**: al pasar por un término del mapa de conceptos (su nombre o un alias), su definición
      y su enlace en un globo; la primera aparición de cada sección, no todas. Sale de Mapa/conceptos.json.
      HECHO (15-12-2026): `md/glosario.js` (+ `glosario.css`). `actualizar_mapa.jl` escribe `Mapa/glosario_terminos.js`
      (términos y dónde se define cada concepto: se carga en cada página; 145 KB en IA, sin comprimir) y
      `Mapa/glosario.js` (definiciones: solo al abrir el primer globo). Términos: nombre y alias, sin paréntesis final
      ni símbolos delante; fuera los que tienen fórmulas o comillas, los de menos de 3 letras o más de 6 palabras, los
      alias de una sola palabra con contenido que no son siglas («parte», «al día») y los de dos conceptos. Un
      término de UNA palabra («estado», «estructura») solo se marca en los capítulos que el mapa relaciona con su
      concepto (el suyo, sus apariciones, los de los conceptos que lo piden). Búsqueda palabra a palabra (plural
      -s/-es), la primera vez en cada sección y nunca en la que lo explica; fuera de código, fórmulas, títulos,
      enlaces y la lista de referencias. Globo al pasar (300 ms), al tocar o con Tab: definición (con fórmulas),
      «Dónde se explica», «En el mapa» y «Ocultar el glosario» (el almacén, módulo 'glosario'; se recupera en «Mis
      notas»). El códice lo quita con `[web] glosario = "no"`. Probado en los capítulos más largos de IA (870
      conceptos): 14–44 ms. Tutorial: «El glosario emergente» (Leer un códice).
- [x] 10.5 **Repaso espaciado**: tarjetas con los conceptos (y sus requisitos) y las preguntas de autoevaluación ya
      revisadas; el navegador recuerda qué toca repasar cada día. Con un curso, solo lo suyo.
      HECHO (15-12-2026): `md/repaso.js` (+ `repaso.css`; el diálogo usa también `notas.css`). Botón «🔁 Repaso» en
      la barra, con las que tocan hoy. El lector elige los capítulos que ha leído; sus conceptos (de Mapa/conceptos.js,
      que solo se carga al abrir el repaso) y sus preguntas publicadas entran intercalados, 10 nuevas al día como
      mucho; las que contesta en «¿Lo has entendido?» entran solas (`libroRepaso.respondida`, desde
      autoevaluacion.js, que expone `LibroAutoevaluacion.preguntas/pregunta/formulas`). Cajas de Leitner: 1, 2, 4… 128
      días; «No lo recordaba» (o fallar) → al día siguiente y otra vez al final de la sesión; teclas Espacio y 1-2-3.
      Con un curso (sessionStorage), solo sus capítulos, sin sus secciones quitadas. Almacén, módulo 'repaso'
      (`{capitulos, tarjetas}`; al juntar copias, lo más reciente de cada una); las tarjetas cuyo concepto o pregunta
      ya no existen se borran cuando tocan. Probado en IA (36 capítulos, preguntas con fórmulas y numéricas, curso
      IAIC) y en el de ejemplo (curso «Taller»). Tutorial: «El repaso» (Leer un códice). Pendiente quizá: «＋ Al
      repaso» en el globo del glosario y en el mapa.
- [x] 10.6 **Tu avance en el mapa**: secciones leídas y preguntas acertadas, y el mapa de conceptos coloreado con lo
      que ya se domina (y lo que falta para un concepto). En el navegador; exportable, como las notas.
      HECHO (16-12-2026): `md/avance.js` (+ `avance.css`). Una sección cuenta como LEÍDA al llegar a su final tras
      tenerla en pantalla una cuarta parte de su tiempo de lectura (250 palabras/min, entre 4 y 90 s; la intro del
      capítulo, ancla ''): ✓ en el índice de la página, pie del capítulo («Has leído N de M», «Marcar todo como
      leído», «Desmarcar») y barrita en las tarjetas de la portada. Almacén, módulo 'avance'; en «Mi cuaderno», el
      resumen y «⬇ Mi avance (Markdown)». En el MAPA (que ahora carga md/almacen.js con la clave del códice: línea
      `<script id="libro-datos">` de Mapa/index.html, que escribe aplicar.jl y es línea del libro en sistema.toml; así
      sus «¿Lo entiendes?» también guardan en el cuaderno, antes iban aparte en localStorage), «Mi avance» colorea con
      un contorno: dominado (una pregunta suya acertada, en el texto o en el repaso, o su tarjeta del repaso con caja
      ≥ 2), leído (la sección que lo define) o sin leer; se activa solo si hay algo leído. La ficha: «Tu avance» y «Te
      falta» (requisitos necesarios, directos e indirectos, no dominados, en el orden del libro). De paso, los enlaces
      «En el mapa» del glosario y del repaso pasan de `#x=` (explorar, sin ficha) a `#c=` (el concepto con su ficha).
      Tutorial: «Tu avance» (Leer un códice) y una línea en el mapa.
- [x] 10.7 **Ejercicios que se corrigen solos**: un ejercicio de código con sus pruebas (en Julia, en el servidor; en
      JavaScript y Python, en el navegador) que dice si está bien y, con el asistente, por qué no. Para los cursos.
      HECHO (16-12-2026): `~~~~ Julia live ejercicio` + `~~~~ Julia pruebas` (+ `~~~~ Julia solucion`), justo detrás
      (exercise, tests, solution); markdeep-plus.js marca los dos últimos (`ejercicio-pruebas`, `ejercicio-solucion`) y
      newsmag2.css los oculta; `Bloques.bloques_de_pagina` los ve con su ejercicio. Una prueba por línea (las que
      empiezan con espacios, `end`, `)`, `]` o `}` siguen la anterior; el comentario del final, su nombre; vale
      `@test`/`assert`); cada una se evalúa por separado (un error de sintaxis solo tumba la suya) y una comparación
      (`==`, `===`, `≈`) dice qué dio y qué se esperaba (en JS, listas y objetos por su contenido). Julia:
      `Julia/Servidor/src/ejercicios.jl` y `/api/pruebas`; JS y Python: `md/ejercicios.js` (las mismas reglas y marcas,
      U+2063). En la página: el ejercicio se abre editable, «✓ Comprobar» (Alt+Enter), la lista de pruebas, «🛟 ¿Por qué
      no pasa?» (`/api/pista`, instrucciones «ejercicio»: una pista sin la solución) y «📋 Copiar para un chat»
      (`LibroAsistente.botonCopiarParaChat`), «💡 Ver una solución» tras el primer intento, «✓ Resuelto» en el título.
      Almacén, módulo 'ejercicios' (la versión del lector, resuelto, intentos); en «Mi cuaderno», «⬇ Mis ejercicios
      (Markdown)» (para entregarlos) y en «Mi avance», los resueltos. Del autor: `guardar_resultados.jl` comprueba que la
      solución de un ejercicio de Julia pasa sus pruebas (avisa si no) y guarda pruebas y solución con el bloque, así
      el panel lo da por desfasado si cambian. Tutorial: «Los ejercicios que se corrigen solos» (Ejecutar el código,
      con uno de JS que se resuelve allí) y «Ejercicios que se corrigen solos» (El código ejecutable). Un ejercicio resuelto
      cuenta en el avance y en el mapa: domina los conceptos de su sección (`md/avance.js`, 16-12-2026). La pista («🛟 ¿Por qué no pasa?»),
      PROBADA CON LLAMUS (20-12-2026, DeepSeek 1214: 11 s; dice qué hace mal el código y por dónde ir, sin la solución).
      HECHO (24-12-2026) el recuento por curso para el profesor: «Ejercicios del curso», en la página «Cursos» del panel
      (`ejercicios_por_unidad` de `editar_curso.jl`). (19-12-2026) Hecho: las soluciones de Python (con su núcleo, si hay uv) y de JavaScript
      (con Node, `Julia/Servidor/src/ejercicios_javascript.js`) las comprueba `guardar_resultados.jl`, como las de
      Julia (`ejercicios.jl` traduce sus pruebas como `md/ejercicios.js`).
- [x] 10.8 **Presentaciones** sacadas del códice (no un PowerPoint aparte): una por capítulo o por sección, con sus
      bloques `!!!`, figuras y fórmulas (reveal.js o similar), y BLOQUES EJECUTABLES en las diapositivas (Julia en
      clase). Un modelo propone las diapositivas de una sección y se revisan en la bandeja, como todo lo que propone
      un modelo. El proyecto más grande de la lista: varias sesiones.
      HECHO (16-12-2026), el FORMATO Y EL VISOR, sin reveal.js (la idea de markdeep-slides, sobre markdeep 2): una
      presentación es una página del códice escrita como un capítulo (`presentacion = true` en la primera línea;
      `Temas/<Capítulo>/presentacion.html`); `md/presentacion.js` la parte en diapositivas (portada = `#`; una por
      `##`; `---`, otra sin título; `!!!notas`, del ponente) en un lienzo de 800 × 450 escalado a la ventana (el estilo
      del códice, en proporción), encoge lo que no cabe, y tiene teclado, vista general, vista del ponente (otra
      ventana, sincronizada con BroadcastChannel, con notas y reloj), la diapositiva en la dirección (#/3) y la
      impresión a PDF (una por hoja). `tema.js` no carga en ella las herramientas del lector. Tutorial: «Presentaciones»
      (Escribir un capítulo) y su presentación. De paso, markdeep-plus añade una línea en blanco al final de cada
      página (markdeep hacía flotar la imagen que acaba una página). HECHO también (16-12-2026): el capítulo enlaza
      sus presentaciones bajo su título (`presentacion.html` o `presentacion-<algo>.html` en su carpeta, con
      `presentacion =` en la primera línea: actualizar_cursos.jl las apunta en libro.json con su título; el panel lo
      rehace cuando cambian) y la presentación vuelve a él (↩). Y en la portada y en la página de un curso, la
      tarjeta del capítulo lleva «▶ Presentación» (md/cursos.js, con el mismo manifiesto). Y TRAER trozos del libro sin copiarlos (16-12-2026):
      `[[> #etiqueta]]` o `[[> Otro_Capitulo#etiqueta]]`, una línea sola, pone el bloque `!!!`, la figura, la tabla o el
      listado con esa etiqueta, con su número del capítulo; markdeep-plus lee el fuente del capítulo al abrir la página
      (petición síncrona, antes de que markdeep la lea) y cuenta sus etiquetas como la pasada 1; las citas de lo traído
      (y las de la página a etiquetas del capítulo) enlazan a él; lo ejecutable llega sin `live`. Y la librería de PIEZAS
      INTERACTIVAS (10.9, 16-12-2026: primeras piezas), igual en un capítulo que en una diapositiva. Y las APARICIONES PASO A PASO
      (16-12-2026): `. . .` en una línea sola, una pausa (como en pandoc), y `## Título {pasos}`, cada punto y cada
      bloque de uno en uno; → y ← recorren los pasos antes de cambiar de diapositiva (la dirección los guarda, #/3/2,
      y la vista del ponente los sigue); lo que falta ocupa ya su sitio, tenue para el ponente, entero en la vista
      general y en el PDF. Y un MODELO PROPONE LAS DIAPOSITIVAS (16-12-2026):
      `herramientas/presentaciones/proponer_diapositivas.jl` (tarea «Proponer las diapositivas de un capítulo», o un
      cuaderno sin API), por cada `##` con sus subsecciones y la introducción, en el formato de una presentación (con
      `[[> #etiqueta]]`, `{pasos}` y `!!!notas`); se comprueban (etiquetas que existen; imágenes, citas y código de la
      sección) con un reintento; registro sin publicar `herramientas/presentaciones/propuestas/<carpeta>.json`; en la
      bandeja se retocan, se aceptan (a `presentacion.html`, que se crea si falta, en el orden de las secciones, tras
      una marca `<!-- diapositivas: ancla -->`) o se quitan, y «deshacer» las saca. CON ESTO, 10.8 HECHO. PROBADO CON
      LLAMUS por la API (20-12-2026, DeepSeek 1214: 3 secciones del código ejecutable, 10 diapositivas en 2 min, sin avisos;
      bien en el visor, con la figura traída del capítulo).
- [x] 10.9 **Piezas interactivas para autores que no programan**: un catálogo de widgets de JavaScript (una función con
      deslizadores, un editor de grafos, un animador de algoritmos paso a paso, geometría, tablas que se ordenan)
      sobre lo que ya hay (bloques de JS, `lienzo`, `deslizador`, `julia()`), que se pongan desde el texto sin escribir
      código (p. ej. `:::widget funcion f="sin(a*x)" a=1..5`). Puede crecer pieza a pieza.
      HECHO (16-12-2026), la LIBRERÍA y sus dos primeras piezas: una línea sola, `:::pieza nombre k=v …` (en inglés,
      `:::widget`), que markdeep-plus cambia por un `<div class="pieza">` con los datos en base64 (markdeep no toca sus
      fórmulas) y `md/piezas.js` monta tras dibujar: lee los datos (fórmulas entre comillas; rangos `mín..máx[@inicio]`,
      deslizadores; números, constantes), traduce las fórmulas con un lector propio (solo números, variables y una lista
      de funciones: nada de texto libre evaluado; `2x`, `x^2`, `pi`), y da a cada pieza unos ejes con su lienzo (la
      lectura bajo el ratón, también escalado en una diapositiva), los deslizadores y una leyenda. Cada pieza se descarga
      solo si la página la usa (`md/piezas/<nombre>.js`); un códice registra las suyas (`libroPiezas.registrar`). Las
      dos primeras: `funcion` (una o varias funciones de x; cortes en las asíntotas; el alto, solo o fijo) y `sucesion`
      (sus términos y la recta del límite). Tutorial: «Piezas interactivas» (Escribir un capítulo) y una diapositiva.
      Y `tangente` (16-12-2026): una función y su recta tangente en `a` (deslizador o arrastrando el punto sobre la
      gráfica), con la pendiente en la leyenda (la derivada con números; donde los dos lados no coinciden, «no es
      derivable»), y con `h`, la secante por a y a + h. Y `parametrica` (16-12-2026; también `:::pieza polar`): una
      curva (x(t), y(t)) o r(t), con los ejes a la misma escala, que se recorre con el deslizador de t o «▶ Recorrer».
      Y `pendientes` (16-12-2026): el campo de pendientes de y′ = f(x, y), la solución (Runge-Kutta 4, a los dos lados)
      por un punto que se pulsa o se arrastra, y con `h`, Euler con ese paso. Y `geometria` (17-12-2026): puntos libres
      que se arrastran (`A=(0,0)`, con `paso` a una rejilla), puntos construidos (medio, baricentro, circuncentro,
      incentro, ortocentro, proyeccion, corte, simetrico), polígonos, segmentos, rectas y circunferencias, y medidas
      (longitudes, ángulos con su arco, áreas, perímetros) que siguen al arrastrar; ejes a la misma escala. Y `tabla`
      (17-12-2026): sobre la tabla de markdeep que la sigue (así se imprime igual) o con `datos="x.csv"`: se ordena por
      cada columna (números como números, con coma o punto, unidades detrás; texto con el orden del idioma) y, si es
      larga, se busca en ella (sin tildes), con la cuenta de filas. Y `grafo` (17-12-2026): un editor de grafos (A-B,
      A>B, A-B:peso; nodos en círculo o con @x,y): arrastrar nodos, doble clic para uno nuevo, pulsar dos nodos para
      unirlos o separarlos, Supr para borrar, doble clic en una arista para su peso; dice al momento nodos, aristas,
      componentes, ciclos (dirigidos, si lo es) y si es un árbol, y el grado y los vecinos del nodo marcado; «Copiar la
      línea» da la pieza con el grafo de ahora (para que el autor dibuje el suyo); editable=no, solo se arrastra.
      Y el ANIMADOR DE ALGORITMOS (17-12-2026): un reproductor común de pasos (L.pasos: ⏮ ◀ ▶ «▶ Animar», «Paso k de
      n», flechas), y con él `grafo … algoritmo=anchura|profundidad|dijkstra|prim|kruskal desde=S hasta=T` (cada paso,
      una frase, su estructura —cola, pila, pendientes, candidatas— y los colores del estado; el orden de visita o la
      distancia junto a cada nodo; al llegar a T, el camino; si el lector cambia el grafo, vuelve a empezar) y la pieza
      `ordenar` (`datos="…"` o `n=12` con «🔀 Otros datos»; burbuja, inserción, selección, mezcla y rápida, con barras,
      lo que se compara y se mueve, lo que ya está en su sitio y la cuenta de comparaciones e intercambios).
      HECHAS las piezas que pedía el 10.9. Quedan como ideas: A* (con una heurística por nodo), el orden topológico,
      otras piezas de un códice concreto (las suyas, con libroPiezas.registrar).
- [x] 10.10 **Citar el códice**: `CITATION.cff` generado desde libro.toml y un DOI de Zenodo por versión publicada.
      HECHO (16-12-2026): `CITATION.cff` (formato 1.2.0, con la cita preferida como libro) lo escribe aplicar.jl
      desde libro.toml (`[cita]` apellidos, orcid y doi —sección nueva, en la página «Configuración»—; las palabras
      clave, las de `[portal]`), así que el panel lo vigila con la pieza «Configuración»; «❝ Cómo citar» al pie de
      las páginas (`md/citar.js`): la cita del códice y, en un capítulo, la del capítulo, en texto y en BibTeX. El DOI
      lo da Zenodo (su integración con GitHub archiva cada versión, *release*, del repositorio público): los pasos,
      en el tutorial («Publicar» → «Citar el códice»); se hacen a mano (una cuenta en Zenodo). HECHO
      (24-12-2026): en «Publicar» del panel, «Una versión para citar» abre en GitHub la versión ya rellena
      (`PaginasGitHub.version`); el último clic es del autor, porque un DOI no se puede borrar. PENDIENTE: probar el
      ciclo con Zenodo de verdad (con la cuenta del autor).
- [x] 10.11 **PDF o EPUB** de un capítulo o del códice entero (imprimir, lector de libros electrónicos).
      HECHO (16-12-2026): herramientas/edicion/edicion.jl (tarea «Preparar el PDF y el EPUB del códice»): Chrome sin
      ventana (edicion/navegador.mjs) abre cada capítulo del índice y se queda con lo que IMPRIMIRÍA (su estilo de
      impresión), con las fórmulas en SVG (MathJax), los lienzos como imágenes, los créditos al pie de cada imagen y los
      enlaces entre capítulos como internos; con eso, un PDF A4 (portada, contenido, cada capítulo en su página, número
      de página y marcadores) y un EPUB 3 (un XHTML por capítulo, imágenes dentro, índice de partes, capítulos y
      secciones; zip escrito en Julia, sin paquetes), en descargas/. Se piden con [web] edicion de libro.toml; la portada
      los ofrece en «Recursos» (md/descargas.js), la pieza «PDF y EPUB» avisa si están desfasados y publicar.jl los
      rehace. Un capítulo suelto: «🖨 Imprimir», al pie. ALIGERADOS (16-12-2026; los de IA pesaban 56 y 59 MB): las imágenes de
      más de 1400 px de ancho, a ese ancho, y las que pesan, recomprimidas en el propio Chrome (JPEG las fotos, PNG lo
      demás; solo si ganan); las figuras de plotly, a PNG (Plotly.toImage); los GIF, su primer fotograma; y el EPUB, con
      sus ficheros comprimidos (deflate con la zlib de Julia, Zlib_jll). Y el PDF SIN ETIQUETAR (la estructura etiquetada
      de Chrome eran 115 000 objetos sin comprimir, un tercio del de IA): los marcadores, que Chrome solo saca de ella, los
      escribe edicion.jl (poner_marcadores!, una actualización incremental del PDF con los destinos que Chrome ya pone a
      los enlaces); por eso el contenido impreso lleva también las secciones. Perdida: la accesibilidad del PDF
      etiquetado (para eso, el EPUB). PENDIENTE: pasar el EPUB por epubcheck (aquí no hay Java) y
      probarlo en lectores de verdad (Apple Books, Kobo, Thorium; en los que no admitan SVG dentro del texto, las fórmulas no se verían).
- [x] 10.12 **Piezas propias de un códice, propuestas por un modelo pequeño** (a, b, c, d y e hechos) (decidido el 17-12-2026): que el autor
      diga qué quiere mostrar y a partir de qué (una fórmula, unos datos, un algoritmo del texto; y dónde: capítulo y
      sección) y un modelo de lenguaje modesto (el de su llm.toml) le proponga la pieza, comprobada sola y revisada en la
      bandeja. La clave es que el modelo escriba lo MENOS posible, en tres escalones: (1) configurar una pieza que ya
      existe (una línea `:::pieza …`, validada con el lector de fórmulas de piezas.js); (2) si ninguna sirve, rellenar el
      hueco de una PLANTILLA (solo `dibujar` y la lista de sus parámetros, con la API L: deslizadores, ejes, leyenda,
      pasos); (3) más adelante, una pieza `escena` declarativa (puntos, curvas, segmentos, textos cuyas coordenadas son
      fórmulas de los deslizadores), sin JavaScript que revisar. Pasos:
      a) LA GUÍA Y LA PLANTILLA: `md/piezas/GUIA.md` (compacta, para un modelo con poco contexto: el catálogo con un
         ejemplo de cada pieza, la API L, la plantilla y dos piezas cortas comentadas) y `md/piezas/plantilla.js`; la
         misma guía la usa la skill codice-figuras-y-piezas («crear una pieza propia»).
         HECHO (17-12-2026): `libroPiezas.crear(nombre, {parametros, formulas, igualEscala, alto, dibujar, leyenda})`
         en md/piezas.js: los parámetros por omisión, con la sintaxis de la línea (manda la línea); la librería pone
         ejes, deslizadores, alto (el y=, o el de las fórmulas de x, que solo crece) y leyenda (que se rehace), y la
         pieza dibuja con LÁPICES en coordenadas de la gráfica (d.curva, d.segmento, d.flecha, d.punto, d.poligono,
         d.texto; d.v, d.f.f(x), d.formula.f, d.formato, d.bonita). La plantilla: la regla del trapecio; la guía, con
         ella y la suma de vectores (ejes a la misma escala), las reglas y los errores frecuentes.
      b) LA COMPROBACIÓN: estática (fórmulas; el código, solo la API: nada de fetch, eval, localStorage ni el DOM fuera
         de su div) y en Chrome sin ventana (sin errores, lienzo no vacío, cada deslizador en sus extremos, captura);
         los errores vuelven al modelo (uno o dos reintentos).
         HECHO (17-12-2026): herramientas/piezas/comprobar_piezas.jl (+ comprobar.mjs; tarea «Comprobar las piezas
         interactivas»). Sin opciones, cada :::pieza de los capítulos y las presentaciones (fuera de las vallas; la de
         una tabla, con su tabla); con --linea y --codigo, una propuesta. El código, antes, sin navegador
         (revisar_codigo: una sola llamada a libroPiezas.crear/registrar, nombre libre y en minúsculas, nada de la lista
         prohibida, sin contar los comentarios); en Chrome, cada pieza sola en una página de prueba con todo lo del
         códice (tema.js, sus scripts; <base> en la carpeta del capítulo, para sus datos): montada, aviso rojo, errores
         de JavaScript (excepciones, console.error, ficheros del códice que no se leen) con la FASE en que salen
         («a = máx»), píxeles de color además de los ejes, la huella del dibujo con cada deslizador en sus extremos
         (en el mínimo, en el máximo y de vuelta, tras redibujar hasta que el dibujo está quieto: lo que llega a la
         página después de montarse —letras, estilos— cambiaba el siguiente dibujo y hacía creer que el deslizador
         cambiaba algo) y su tiempo, los pasos hasta el final, captura. ERRORES (código 1) y
         AVISOS (deslizador que no cambia nada o tarda más de 100 ms, nada de color); --json para proponer_pieza.jl.
         tabla.js lee sus datos desde document.baseURI (en un capítulo, lo mismo que antes).
      c) LA HERRAMIENTA `proponer_pieza.jl` (tarea y formulario «Proponer una pieza» en el panel; escalones 1 y 2), su
         sitio en la bandeja con la pieza viva y la captura; al aceptar, la línea para la sección o el fichero en
         md/libro/piezas/ registrado en [web] scripts. Probarla con LLAMUS (un autor con un modelo modesto).
         HECHO (17-12-2026), salvo la prueba con LLAMUS: herramientas/piezas/proponer_pieza.jl (--capitulo, --seccion,
         --que, --a_partir; tarea «Proponer una pieza interactiva (LLM)»; cuaderno --pedir/--respuestas). El modelo
         recibe la guía (sin §6 y §8) y el texto de la sección (Mapa/secciones.json) y responde con la línea y, si es
         propia, el código en un bloque ```javascript. Se comprueba con comprobar_piezas.jl y lo que falle (errores y
         avisos, en el idioma del CÓDICE) vuelve al modelo hasta dos veces; sin línea, no se guarda nada. Espera en
         herramientas/piezas/propuestas/<id>.json (+ .js y .png; excluido de sistema.toml). En la bandeja, tipo «pieza»:
         la pieza viva en un iframe AISLADO (sandbox sin allow-same-origin, con un localStorage en memoria; sus errores
         de JavaScript, debajo), la línea y el código editables y «⟳ Probar con los cambios». Al aceptar: la línea al
         final de su sección y, si es propia, md/libro/piezas/<nombre>.js y [web] scripts (EditarConfiguracion.guardar,
         que aplica la configuración); deshacer lo quita todo (también scripts = [] si no estaba). Probado con el cuaderno
         (una propia y una del sistema), el modelo falso de pruebas/ y un modelo simulado que se corrige (código con
         fetch; un deslizador que no hace nada), y aceptar/deshacer desde la página. Y con LLAMUS (DeepSeek V4.1 Flash
         1214, 17-12-2026), en el Muestrario: «S(n)/n² tiende a 1/2» → `sucesion` con `limite=1/2` a la primera (16 s); «la
         suma de Riemann por la izquierda de x² en [0, 2]» → una pieza propia, `riemann`, correcta a la primera (75 s:
         solo los lápices de la guía; la integral, con Simpson). Falta probarlo con un modelo más pequeño.
      d) La pieza `escena`, si lo que piden los autores es sobre todo «un dibujo que se mueve».
         HECHO (17-12-2026): md/piezas/escena.js (en inglés, scene). Cada objeto, un parámetro con su construcción entre
         comillas, dibujados en el orden de la línea: punto(x, y) (sus coordenadas, P.x y P.y, valen en las fórmulas que
         siguen), segmento, flecha, recta, circulo(C, r), poligono, grafica(fórmula de x), curva(fx, fy, s, desde, hasta)
         y texto(A, '… {fórmula} …'); un punto, por su nombre o un par (P.x, 0); opciones color, ancho, discontinua,
         relleno, radio, nombre y rastro (el camino del punto al moverse). Los errores, en su sitio y con qué falta. En
         cualquier pieza de crear (y en la escena): animar=t (▶/⏸ junto al deslizador, duracion=5, bucle=no; se para al
         tocar el deslizador o al salir de la vista; empieza parada: lo impreso es el valor inicial), ejes=no y
         escala=igual|libre (la escala igual, ahora exacta: con la proporción del área de dibujo, no la del lienzo). Al
         animar, la leyenda cambia en cada fotograma: `escribir` cambia solo el texto de alrededor de las fórmulas, que
         quedan dibujadas. comprobar.mjs pulsa ▶ y avisa si el dibujo no cambia. La guía (catálogo y un párrafo, la escena
         antes que una pieza propia), las instrucciones de proponer_pieza.jl, CONVENCIONES y la skill.
         Probada con LLAMUS (17-12-2026), sin nombrarle la escena: «un punto que gira y su proyección dibuja el seno» →
         una escena animada, con un punto con rastro que dibuja la onda al lado, a la primera (4 min); «la proyección de
         v sobre u» → una escena con flechas, perpendicular, textos y el producto escalar, a la primera (2 min). De ahí:
         las letras griegas escritas con su nombre (theta, omega0) se ven como letras (θ, ω₀) en los deslizadores y en
         bonita(), que pone también los subíndices; el subíndice, con cifras de las de siempre (el 0 parecía una o).
      e) (pedido por el autor el 17-12-2026) MÁS QUE UNA GRÁFICA, sin que el modelo programe más: en `crear`, una TABLA
         opcional al lado de la gráfica (`tabla(d)` devuelve {columnas, filas, marcada}; al lado en pantalla ancha, debajo
         en el móvil y al imprimir; se rehace al mover un deslizador) y FÓRMULAS TeX (`$…$`) en la leyenda y en la tabla,
         que MathJax dibuja solo cuando cambian (al arrastrar, al soltar). La guía, con un ejemplo; la comprobación en
         Chrome mira también la tabla y las fórmulas (TeX con errores, sin dibujar).
         HECHO (17-12-2026): en md/piezas.js, `tabla(d)` (tablaDatos: la tabla se rehace celda a celda, con la fila
         marcada a la vista dentro de su caja, que mide lo que la gráfica cuando están lado a lado: flex, la tabla con su
         ancho natural) y `escribir` (cada texto de la leyenda y de la tabla se reescribe solo si cambia; `$…$` → \(…\) y
         MathJax, con libroDibujarFormulas, 250 ms después del último cambio y una sola vez por elemento). También las
         leyendas de las piezas del sistema admiten fórmulas. La guía, con un tercer ejemplo (Riemann con tabla) y sus
         errores frecuentes; comprobar.mjs, el número de filas, las fórmulas con error o sin dibujar y la tabla en la huella
         de cada deslizador. Probado en pantalla ancha, en el móvil, arrastrando deprisa y con LLAMUS: «la suma de los n
         primeros impares es n²» → una pieza propia con el cuadrado en capas, la tabla y la fórmula, a la primera.
- [x] 10.13 **El asistente del AUTOR** (propuesta del 19-12-2026, a raíz de «ayudas con el asistente al autor de códices»;
      el autor eligió las dos primeras de cinco ideas): que un modelo ayude a escribir, sin publicar nada sin revisar.
      a) EJERCICIOS PROPUESTOS que se comprueban solos. HECHO (19-12-2026): herramientas/ejercicios/proponer_ejercicios.jl
         (tarea «Proponer ejercicios que se corrigen solos (LLM)»; cuaderno --pedir/--respuestas). Por sección, 1 o 2
         ejercicios (o NINGUNO) en el lenguaje pedido, con el código de los bloques anteriores del capítulo. La prueba de
         verdad: una página provisional (el capítulo hasta el final de la sección y el ejercicio) por guardar_resultados.jl
         --ejercicios=f.json (modo nuevo: solo los ejercicios, con su estado pasa/falla/sin_comprobar en JSON), todas en un
         proceso; lo que no pasa vuelve una vez al modelo. En la bandeja, «Ejercicios propuestos», retocables; al aceptarlos,
         al final de su sección (deshacer los saca, byte a byte). Probado con Julia (pasa; una prueba mal escrita, cazada) y
         JavaScript (cazó una solución que volvía a cargar una librería ya cargada: `cargar` dos veces da error si la
         librería tiene `const` de primer nivel, también en el navegador; las instrucciones lo dicen).
      b) REVISIÓN CRÍTICA de un capítulo. HECHO (19-12-2026): herramientas/revision/revision_critica.jl (tarea «Revisión
         crítica de un capítulo (LLM)»). Por sección, un JSON de observaciones con su lente (lector, adelante, error,
         coherencia, resultados, cita), el trozo LITERAL y una sugerencia; recibe los conceptos del mapa de antes y de
         después y los resultados guardados de sus bloques. La que cita algo que no está en la sección se descarta. En la
         bandeja, «Revisión crítica»: «✓ Atendida», «Quitar» y «Arreglarlo en «Escribir» →»; se marca la que ya no tiene su
         cita en el texto. Lo común a las dos: herramientas/comun/secciones_capitulo.jl (las unidades de un capítulo, sus
         líneas en el fuente, el cuaderno y el registro). PROBADAS CON LLAMUS (20-12-2026, DeepSeek 1214): ejercicios de
         Julia buenos y que pasan sus pruebas (1,5 min por sección; «ninguno» donde no hay qué practicar) y observaciones
         razonables (2-3 min por sección; alguna sugerencia inventa detalles de la interfaz: se revisan, no se aplican).
      d.1) DOCSTRINGS PROPUESTOS. HECHO (20-12-2026): herramientas/ayuda/proponer_docstrings.jl (tarea «Proponer los
         docstrings que faltan (LLM)»; cuaderno --pedir/--respuestas). Lo que falta, del índice de la ayuda (que se rehace
         antes si está desfasado): lo que no tiene docstring en Julia, Python y JavaScript y, en Julia, el docstring de una
         función que no empieza por su firma («Listar lo que no tiene docstring» también los lista). El modelo recibe la
         definición, la cabecera de la librería, dos docstrings suyos como muestra y dónde la usa el códice. Se comprueban
         solos: la firma de Julia (sangrada, con los argumentos de la definición), los @param de JavaScript y que el fichero
         con él siga siendo código válido (Meta.parseall, node --check, ast.parse). En la bandeja, «Docstrings propuestos»,
         retocables; al aceptarlos van a su sitio en el fichero (deshacer lo deja como estaba).
      Y, visto al probar a): `cargar("x.js")` ya no vuelve a cargar una librería ya cargada en la sesión (como un
      `import` de Python; «Reiniciar» la recarga). HECHO (20-12-2026), en el navegador y en src/ejercicios_javascript.js.
      c) EL ASISTENTE EN «ESCRIBIR». HECHO (20-12-2026): herramientas/editor/asistente_escribir.jl, botón «Asistente» de
         la barra de insertar. Sobre lo seleccionado (o el párrafo del cursor; también en el trozo abierto «Sobre la
         página»): «Aclarar», «Un ejemplo», «Revisar la redacción», «Comprobar la notación» (solo observaciones) y «Otra
         petición…». El modelo ([modelos] generar o el del llm.toml) recibe el trozo con su sección (el capítulo, para
         la notación) y los conceptos de MÁS ADELANTE (conceptos_alrededor, que pasó de la revisión crítica a
         secciones_capitulo.jl). La petición va en segundo plano en el proceso del panel (/api/asistente: pedir, y la
         página pregunta cómo va; «Seguir escribiendo» cierra el diálogo y se avisa al acabar). La respuesta es una
         SUGERENCIA retocable, comprobada sin modelo (los avisos NUEVOS de Editor.comprobar, lo que se pierde del trozo
         —citas, referencias, etiquetas; en la redacción, las fórmulas—, un $ sin pareja, < o > pegados, un bloque !!!
         sin sangrar, el código con codigo_valido, que ahora da el error de Julia legible), que se vuelve a comprobar al
         retocarla; se pone en lugar del trozo o tras su bloque, con Ctrl+Z para quitarla, y no se guarda sola. Sin
         modelo por la API, «Copiar la petición» para cualquier chat y su respuesta pegada se comprueba igual. Probado
         en el navegador con el modelo falso (los dos modos de edición, los cinco caminos y las comprobaciones) y con
         LLAMUS (DeepSeek, 20-12-2026: de 76 a 158 s por petición, sin avisos y atinadas). Para la notación, mandar el
         capítulo entero (33 000 caracteres) se pasaba de los 5 minutos: ahora va la sección del trozo y, del resto,
         solo los títulos y los párrafos con fórmulas o bloques (como mucho 12 000 caracteres); y el asistente espera
         al menos 15 minutos (va en segundo plano), con un aviso que dice qué hacer si aun así se pasa.
      d.2) LA PRÁCTICA DE UN CAPÍTULO, a partir de sus bloques. HECHO (20-12-2026): herramientas/practicas/
         proponer_practica.jl (tarea «Proponer la práctica de un capítulo (LLM)»; cuaderno --pedir/--respuestas;
         --sin-modelo). Casi mecánica: una celda por bloque de Julia, de Python o de JavaScript (un script de Node), en su orden, con los include de las
         librerías reescritos relativos a <practicas>/<carpeta>/ (en Python, sys.path), la cabecera «CÓMO USARLO EN VS
         CODE», un `compartir` que no hace nada si hace falta y, en un `try`, lo que falla a propósito (su resultado
         guardado en index.salidas.js es un error). Se quedan en el capítulo (y la cabecera lo dice) los ejercicios y lo
         que usa datos de otro lenguaje o llama a `julia(…)`. El modelo SOLO redacta la cabecera y el título y la
         explicación de cada celda (de 12 en 12; sin modelo, el título de su sección), y se comprueba su forma (ni `=#`
         ni líneas `##` que partirían la celda). La prueba de verdad: ejecutarla con ejecutar_practicas.jl desde su
         carpeta. En la bandeja, «Prácticas propuestas», retocables; al aceptarla va a practica.jl (o practica_2.jl…, si
         ya hay una), y deshacer la borra si nadie la ha tocado. Probado: el capítulo del código ejecutable en Julia (11
         celdas) y en Python (3), sin modelo y con LLAMUS (DeepSeek, 41 s, sin avisos; alguna explicación hablaba de los
         botones de la página: las instrucciones ahora dicen que se ejecuta en VS Code), las dos se ejecutan enteras; y en
         el navegador, aceptar una retocada y deshacerla. JAVASCRIPT, el mismo día: un script de Node (como las prácticas
         escritas a mano), sin los bloques que usan lo que solo hay en la página (el lienzo, figura, los controles, el
         documento, import(…), await); con un `cargar` que ejecuta cada librería una vez en el ámbito global (vm, con la
         ruta relativa), el valor de la última línea en un console.log si es una expresión completa, y los `const`/`let`
         que otro bloque vuelve a declarar, en `let` y asignaciones. Probado en los tres capítulos del ejemplo con
         JavaScript (se ejecutan enteras) y con LLAMUS (21 s, sin avisos). Y los nombres del código que pone la
         herramienta (los argumentos del `compartir` que no hace nada, el error del `try`, y en JavaScript el conjunto de
         las librerías cargadas y la ruta), en el idioma del códice con t(): en inglés, name, value, block_error,
         loaded y path. HECHO (20-12-2026), probado en los dos tutoriales con los tres lenguajes.
      e) BUSCAR EN EL CÓDICE. HECHO (20-12-2026): herramientas/buscar/buscar.jl y la página «Buscar» del panel (la lupa
         de la barra). Sin modelo: los conceptos del mapa por nombre, alias o descripción (dónde se explican, qué
         necesitan, quién los pide, dónde aparecen); las funciones y tipos del índice de la ayuda (firma, docstring y
         quién los usa: secciones, prácticas y otras librerías); y las secciones con todas las palabras (sin mayúsculas
         ni acentos; «entre comillas», una frase), con un fragmento y los enlaces a la sección y a «Escribir». La
         PREGUNTA LIBRE va al modelo del autor con las 10 secciones que más tienen que ver (por sus palabras, pesadas
         por lo raras que son), numeradas y con su capítulo, y unos conceptos; responde citando [n], que la página
         enlaza, y se avisa de las citas que no están entre las fuentes o de que no cite ninguna. En segundo plano
         (/api/buscar); sin modelo por la API, la petición se copia para un chat. Probado en el navegador con el modelo
         falso (la primera búsqueda, unos 7 s mientras compila; las demás, menos de 1 s).
      Las pruebas de las funciones de una librería, descartadas mientras las librerías no tengan dónde ponerlas.

## 11. Etapa de pruebas de uso (decidido el 21-12-2026)

Se ha construido mucho: ahora toca USARLO (escribir y mantener los códices de verdad, darlos en clase) y que de ahí
salgan los detalles que mejorar y las utilidades pequeñas que falten. Nada nuevo de las listas de arriba sin que el uso
lo pida; lo que salga, apuntado aquí, con la fecha y el códice donde se vio.

- [x] (21-12-2026) El paquete de prácticas de Lógica que no arrancaba en el PC del aula (10-12-2026): los alumnos de
      Lógica se han descargado el servidor y lo han instalado en sus ordenadores sin problema. Primeros casos de uso
      reales del lado del lector, satisfactorios; lo del PC del aula no se volvió a ver.
- [x] (21-12-2026, lo pidió el autor al usarlo) Una PÁGINA DE ARRANQUE del Scriptorium, como la que se ve mientras
      arranca un panel: scriptorium.bat dejaba una ventana negra y nada en el navegador hasta que estaba listo (unos
      segundos; la primera vez, minutos). Ahora `biblioteca/arranque.jl`, lo primero que carga biblioteca.jl (solo con
      Sockets y el módulo de idiomas), sirve `arrancando.html` en el puerto del Scriptorium desde el primer segundo, con
      sus fases (preparar los paquetes —y la salida de Pkg en los detalles—, cargarlos, las herramientas, abrir) y lo que
      tarda cada una; al acabar, deja el puerto al servidor de verdad y la página se convierte en el Scriptorium. Si ya
      estaba abierto, la página se va a él; si algo falla, lo dice en ella. Mientras Julia carga y compila no puede
      contestar (un hilo aparte tampoco lo evita: se probó), y la página lo dice con el reloj en marcha.
- [x] (21-12-2026, a continuación) La misma página para los otros dos arranques con ventana negra: el SERVIDOR DEL
      LECTOR (`arrancar.bat`/`.sh`, también el del paquete de prácticas de los alumnos; al acabar, la página se va a la
      portada o, en el paquete, a la web del códice) y el PANEL abierto directamente (`panel.bat`; el que abre el
      Scriptorium ya tenía la suya, `esperando.html`). Ahora es del sistema: `Julia/Servidor/src/arranque.jl` (con un
      perfil por programa: sus fases, sus consejos y su título; en el idioma del autor o, el servidor, en el del códice)
      y `Julia/Servidor/paginas/arrancando.html`; cada programa responde `/arranque` (`listo`) cuando ya es él. Sin
      navegador (`CODICE_NO_NAVEGADOR`: el panel desde el Scriptorium, «Ver ●»), nada cambia. La página espera las
      respuestas sin cortarlas: cortadas mientras Julia compilaba, dejaban un error de HTTP con su traza en la ventana.
      Al probarlo salieron dos cosas más: el Scriptorium daba por cerrado uno abierto si tardaba más de 2 s en contestar
      (con la máquina ocupada) y abría otro; y el paquete de prácticas del tutorial no dejaba ejecutar desde su web
      (`origenes = []` tras pasar a codicarium.eu): el servidor admite ya siempre el origen de `[web] url`.
- [x] (21-12-2026, lo encontró el autor editando un capítulo) En «Escribir»: el BOTÓN DERECHO sobre el texto (o el trozo
      abierto en la página) da las acciones del asistente y «No es del glosario» (con Mayús, el menú del navegador); en
      «Otra petición», la petición del autor a la vista mientras piensa y con la sugerencia; tras «Seguir escribiendo»,
      «Asistente: pensando… N s» en la barra (pulsándolo, se vuelve a la consulta); el menú «Cita» enseña TODAS las
      referencias (cortaba en 60) y añade una nueva desde su BibTeX y la cita. El GLOSARIO: `<span
      class="sin-glosario">…</span>` donde un término no tiene el sentido del concepto (no se marca ahí ni después en
      esa sección). El ✓ de una sección en el índice del capítulo, solo con todas sus subsecciones leídas (se marcaba al
      leer la entradilla). Y en IA, 129 preguntas de autoevaluación escritas el 28 y el 29-11-2026 sin barajar (la
      correcta, en la A; con ids a mano que compartían el principio): barajadas con una semilla del id entero.
- [x] (21-12-2026, Teoría de la Computabilidad) Una cita de UNA sola línea (`> texto`) no la reconoce markdeep 2.01:
      sale el `>` tal cual; con dos líneas o más, sí. Escollo para CONVENCIONES §2 (y CONVENTIONS) o, mejor, que
      markdeep-plus la reconozca.
      HECHO (23-12-2026): markdeep-plus le añade una línea `>` vacía y sale como cita. Lo que markdeep
      no reconoce es una cita SANGRADA (dentro de un `!!!` o de una lista), tenga las líneas que tenga: escollo en
      CONVENCIONES §2.
- [x] (21-12-2026, Teoría de la Computabilidad) El índice del asistente (`md/asistente_indice.js`) deja un «]» suelto
      de cada nota al margen `^[…]`: «…Teoría de la Recursión ... veremos por qué a lo largo de este libro.] es una…»
      (quita el `^[` pero no su cierre).
      HECHO (23-12-2026): `abrir_notas` (`herramientas/asistente/indice.jl`) quita también el cierre.
- [x] (21-12-2026, Teoría de la Computabilidad) Los bloques de JavaScript no se ejecutan igual en el navegador y en el
      comprobador de Node (`Julia/Servidor/src/ejercicios_javascript.js`): el navegador convierte los `let`/`const`/`class`
      de primer nivel en `var` (quedan en `globalThis` y se pueden redefinir), y Node no (un `const` no está en `globalThis`
      y redefinirlo en otro bloque da error). Goto.js lo esquiva buscando el nombre con una evaluación indirecta; lo suyo
      sería que el comprobador hiciera la misma conversión.
      HECHO (23-12-2026): el comprobador de Node hace la misma conversión que la página, con el mismo
      código (el trozo marcado `<redefinible>` de `md/ejecutor_javascript.js`).
- [x] (21-12-2026, Teoría de la Computabilidad) La ayuda emergente (`herramientas/ayuda/generar_ayuda.jl`) no recoge las
      funciones de JavaScript con nombre griego (`function Π(i, n)`, `function μ(f)` de `Recursivas.js`: salen `Pi` y
      `mu`, sus alias) ni las constantes con JSDoc (`/** … @type {Function} */ var S = …`). Su expresión regular solo
      admite identificadores ASCII.
      HECHO (23-12-2026): nombres con cualquier letra, y las constantes cuyo JSDoc tenga `@type
      {Function}` o `@param`.
- [x] (21-12-2026, Teoría de la Computabilidad) Un `~~~~ JS live ejercicio` se ejecuta también como bloque anterior
      cuando el lector ejecuta uno de después: si el esqueleto da un error (p. ej. está vacío y la librería lo rechaza),
      corta los siguientes. Escollo para CONVENCIONES §3: el esqueleto de un ejercicio ha de ejecutarse sin error
      (o que la página no cuente los ejercicios entre los anteriores que corta).
      HECHO (23-12-2026): un ejercicio que falla ya no corta los bloques de detrás (en ningún
      lenguaje); un bloque normal que falla, sí, como antes.
- [x] (21-12-2026, Teoría de la Computabilidad) `herramientas/mapa/resumenes.jl --respuestas=…` solo acepta las
      respuestas escritas DENTRO del cuaderno de `--pedir`: en un fichero aparte con las mismas marcas `##### SECCIÓN`
      falta la línea `HUELLA:` de cada sección y rechaza todas con «su texto ha cambiado desde que se pidió (pídela de
      nuevo)», que confunde (el texto no ha cambiado). `proponer_conceptos.jl` sí acepta un fichero aparte. O que lea
      la huella del cuaderno de la petición, o que el aviso diga «falta la huella de la sección».
      HECHO (23-12-2026): el aviso dice que falta la línea HUELLA y de dónde copiarla.
- [x] (21-12-2026, Teoría de la Computabilidad) Un códice cuyo código es SOLO JavaScript (bloques `~~~~ JS live`,
      librerías en `Javascript/Librerias/`) recibe del esqueleto lo de un códice de Julia: `Julia/empieza.html`
      («instala Julia y el paquete de prácticas»), la tarjeta «Empieza aquí» de la portada con ese texto, el enlace
      «▶ Empieza aquí» de la ficha del portal (`actualizar_cursos.jl` lo pone si el fichero existe) y un paquete de
      prácticas con el servidor de Julia. Se vio al publicar: en el portal, «Empieza aquí» mandaba al lector a instalar
      Julia. Arreglado a mano en el códice (página y tarjeta reescritas: todo se ejecuta en el navegador; las librerías
      también en Node). Para el sistema: que `nuevo_libro.jl` (o «Aplicar la configuración») sepa de un códice sin
      Julia (`[codigo] lenguaje = "javascript"`, que hoy no parece usarse) y le dé otro «Empieza aquí» y otro paquete,
      o ninguno.
      HECHO (23-12-2026): `nuevo_libro.jl --lenguaje javascript` (y «Código» en el formulario del
      Scriptorium) da otro «Empieza aquí», otro capítulo, librería y práctica de muestra (`esqueleto_javascript/`) y
      carpetas `Javascript/…`; `solo_navegador` (`configuracion.jl`) dice qué códices no necesitan paquete, y ni se
      hace ni se publica. Teoría de la Computabilidad se declara así desde el 23-12-2026.
- [x] (23-12-2026, Teoría de la Computabilidad; lo pidió el autor) Recorrer PASO A PASO una computación con un
      deslizador obligaba a arrastrarlo un solo paso. `deslizador(nombre, {…, botones: true}, alCambiar)` (en inglés,
      `buttons: true`) pone ◀ y ▶ a sus lados, que lo mueven un paso (y el deslizador los sigue: un bloque no puede
      mover su deslizador, así que los botones tenían que ser de la página). En `md/ejecutor_javascript.js` (con
      botones, la caja del control es un `<span>`: en una `<label>`, un clic en el nombre pulsaba ◀), su estilo en
      `md/ejecutable.css` y sus textos en `md/idiomas/en.js`; contado en la skill de figuras (los dos idiomas), en el
      tutorial y en el esqueleto. La frase del tutorial inglés (`HowACodexIsMade`, «Runnable Code», con
      `buttons: true`), añadida el 23-12-2026.
- [x] (23-12-2026, Teoría de la Computabilidad) En un bloque de JavaScript, una declaración `function` FINAL precedida
      de un comentario no queda definida para los bloques siguientes. `partir()` de `md/ejecutor_javascript.js` busca
      la última expresión probando trozos desde cada corte; el trozo «// comentario\nfunction f(…) {…}» empieza por
      `//`, así que la expresión regular que descarta `function`, `const`… no lo ve, y como función con nombre ES una
      expresión: se muestra como valor (`[Function: f]`) y no se declara. Se vio en la página de Ejercicios
      Propuestos (un bloque `cargar(…)` + comentario + `function noPara`: «noPara is not defined» en las pruebas);
      arreglado en el códice cambiando el orden del bloque. ARREGLADO el 23-12-2026 (lo pidió el autor): `partir()`
      mira la palabra con que empieza el trozo sin los comentarios de delante (`//…` y `/* … */`); probado en el
      Muestrario (`function` y `class` tras un comentario quedan declaradas; una expresión tras un comentario sigue
      dando su valor) y propagado.
- [x] (23-12-2026, lo encontró el autor) Las páginas que no son capítulos (las de «Recursos» de la portada: los
      ejercicios propuestos, «Empieza aquí», los proyectos…; la portada; las de los cursos) no se podían abrir en
      «Escribir»: todo el editor suponía `Temas/<carpeta>/index.html`. Ahora `herramientas/comun/paginas.jl` (en Comun)
      encuentra las OTRAS páginas de markdeep del códice (fuera de `Temas/` y de las carpetas del sistema; las de
      «Recursos», marcadas y en su orden) y traduce lo que el editor llama «carpeta» a la ruta de la página (un nombre,
      un capítulo; una ruta, otra página, que se comprueba: nada fuera del códice ni del sistema). «Contenido» las
      lista en «Otras páginas del códice» con su ✎; «Escribir» las tiene en su selector, con su vista previa, su
      historial, sus imágenes (en el `img/` junto a la página, con sus créditos) y el LaTeX. Al probarlo salió un
      escollo: `eachline(fichero)` deja el fichero ABIERTO si se sale del bucle antes del final, y en Windows no se
      puede reemplazar al guardar (se lee con `open(…) do`). Probado en el códice de ejemplo (portada, «Empieza
      aquí», el curso, un capítulo, una imagen) y la lista en IA y Lógica.
- [x] (23-12-2026, Teoría de la Computabilidad; lo encontró el autor) En «Contenido», la casilla «franja a todo el
      ancho» de la última parte no hacía nada si la primera también era franja y no había más partes: se guardaba en
      `indice.json`, pero `html_contenido` (`herramientas/indice/indice.jl`) exigía que quedara más de una parte.
      Ahora vale siempre, y si todas son franjas no se escriben las columnas. Probado con las cuatro combinaciones en
      una copia de ese códice; la portada de los demás no cambia.
      Y, sin marcar nada (lo pidió el autor), la rejilla de las partes se ajusta a cuántas hay (`md/index.css`): una
      sola, a todo el ancho con sus tarjetas en filas; dos, dos columnas; cuatro, dos y dos; las demás, de tres en tres.
- [x] (23-12-2026) «Actualizar el mapa» en dos códices a la vez: el segundo hablaba con el Chrome del primero
      (`anclas.mjs` usaba siempre el puerto 9371) y un mapa perdía las anclas de capítulos enteros, sin error. Ahora
      `anclas.mjs`, `paginas.mjs`, `tikz.mjs` y `pintar.mjs` piden un puerto libre, como ya hacían `edicion/navegador.mjs`
      y `piezas/comprobar.mjs`. Probado con tres mapas, dos revisiones de páginas y una portada a la vez, y dos TikZ.
- [x] (23-12-2026, lo pidió el autor) Las herramientas del lector rompían con el estilo sobrio de los códices (emojis de
      colores, píldoras, fondos crema, letra de sistema). Ahora: iconos de línea propios (`md/iconos.js`), papel blanco
      con un filete del acento, la letra del texto y un solo juego de colores (`--lector-…`, en `md/newsmag2.css`), en la
      barra (con el punto de «copia pendiente» en ocre apagado), sus ventanas, el glosario, los subrayados, el asistente,
      «Índice», los botones del código, los ejercicios, la autoevaluación, las piezas, la ayuda, la cita, las
      presentaciones y el mapa. Sin tocar: los signos ▶ ✎ ↺ que los TEXTOS de los códices usan al hablar de los botones
      (se entienden igual) y los ⏭ ⏮ de los avisos de capítulos. De paso: el bloque ejecutable de un ejercicio ya no
      dibuja otro recuadro dentro del suyo. Norma en CONVENCIONES §7.
- [x] (23-12-2026) La cita del asistente («Sobre: …») enseñaba el código de las fórmulas (`$\bar{x} = …$`). Ahora las
      dibuja, sin partir ninguna al recortar el trozo; en un bloque de código, `$x` se queda como está. Al modelo y a
      «Copiar para un chat» les sigue llegando el TeX original.
- [x] (23-12-2026) Al seleccionar SOLO una fórmula no salía el globo de la selección (el navegador da un texto vacío:
      MathJax la dibuja con la hoja de estilo). Ahora salen sus cuatro botones (preguntar, explicar, nota y subrayar) y
      se busca, además, con el texto que la rodea. Probado arrastrando con el ratón, en línea y centradas.
- [x] (23-12-2026, lo pidió el autor: que el Scriptorium parezca un programa más, sin Electron) En WINDOWS, un ICONO
      (botón «Crear el icono» de la portada: escritorio y menú de inicio) que lo abre en su VENTANA (Chrome, Edge o Brave en
      modo aplicación) y sin ventana negra: `biblioteca/ventana.jl`, `scriptorium.bat ventana`, `biblioteca/icono.svg` e
      `icono.ico`. Se cierra con «Cerrar» o al cerrar su ventana (a los 20 s), salvo que haya un panel abierto desde él o un
      trabajo en marcha: sigue, y el icono vuelve a abrir su ventana. `scriptorium.bat` a secas, como siempre. Probado con
      un perfil y una carpeta personal aparte. El autor lo ha usado y va bien. HECHO (24-12-2026) en
      LINUX (`.desktop` en el menú y en el escritorio; probado en Ubuntu, con un Chrome fingido) y en MAC (`Scriptorium.app` en
      ~/Applications, con un enlace en el escritorio; generado y revisado, SIN PROBAR en un Mac de verdad). Falta: un instalador, solo si otros autores se atascan (se habló de Inno Setup).
- [x] (23-12-2026, lo pidió el autor: al abrir un panel se saltaba al navegador) La ventana del Scriptorium, con PESTAÑAS:
      la suya, fija, y una por cada panel abierto (`biblioteca/ventana.html`; lo del panel, en `herramientas/panel/nav.js`).
      Cambiar de una a otra no recarga; al cerrar una se elige si también el panel, y avisa si hay cambios sin guardar.
      «Ver el códice» y las webs siguen en el navegador; con `scriptorium.bat` a secas, todo como antes. De paso: dos
      paneles abiertos a la vez ya no eligen el mismo puerto (se lo da el Scriptorium), y uno ocupado más de 2 s ya no
      sale como «arrancando». Probado en Chrome sin ventana. El autor lo ha usado y va bien;
      contado en los tutoriales y los README.
- [x] (23-12-2026, lo vio el autor) Abrir un panel tardaba lo mismo cada vez (37 s, y más de 115 s con el icono) y la
      espera decía «es normal la primera vez». Dos causas: (1) el panel es un guion y Julia volvía a compilar en cada
      arranque todo lo que atiende (25 s): ahora lo interpreta (`@compiler_options compile=min`, en `panel.jl`; sus
      páginas responden igual de rápido); (2) Windows frena a ratos los procesos sin ventana (tres veces más lentos): el
      Scriptorium, el panel, el servidor, su trabajador y las tareas piden velocidad normal
      (`Julia/Servidor/src/velocidad.jl`). Los mensajes ya no prometen que la segunda vez será mucho más rápida. Repaso
      después: lo mismo en el Scriptorium (de 15 a 7 s en abrirse), el panel con `-O1` (11 s; las tareas no lo heredan) y
      la primera revisión del estado, de 15 a 8 s (`JSON.parse` de un `SubString`, 3,6 s de compilar; los huecos de los
      textos, `Idioma._rellenar`; `Comun.json_llano`). Descartado: `--compile=min` en todo el proceso (el estado tarda
      minutos). Lo que queda es compilar cientos de cosas pequeñas: solo lo quitaría un paquete precompilado por códice.
- [x] (23-12-2026, lo pidió el autor) La consola del panel, PLEGADA de entrada (es técnica y quitaba sitio): solo una línea
      con la tarea y cómo va, y «Ver la salida». Se recuerda si se deja abierta (una cookie: vale para todos los paneles)
      y se abre sola si una tarea falla. En un solo sitio para las nueve páginas: `ponerConsola`, en `panel/nav.js`.
- [x] (23-12-2026) La pieza «Traducciones» daba en Lógica 229 textos sin traducir que no lo eran: miraba también lo
      propio del códice (`md/libro/`, donde los widgets de JuLIus tienen su catálogo). `traducciones.jl` ya no lo mira.
- [x] (23-12-2026, lo decidió el autor) El PDF y el EPUB del códice entero (§10.11), APARCADOS: un códice es más que un libro, y
      en ellos se pierde lo que lo distingue (ejecutar, jugar con las piezas, preguntar, el mapa, los cursos). Las funciones
      siguen (`[web] edicion`, la tarea y su pieza), pero ningún códice los pide (`edicion = []`: ni se hacen, ni se publican,
      ni salen en la portada) y los tutoriales ya no los cuentan (la sección, en `_antiguos/Temas/`). «Imprimir», al pie de
      cada capítulo, sigue.
- [x] (23-12-2026) Repaso de los conceptos «quizá» de los ocho códices (175 secciones cuyo texto había cambiado): 13 fichas de
      los tutoriales, el argumento diagonal de Computabilidad y un alias de IA corregidos; el resto seguía valiendo. Y la
      frase de «Los resultados guardados»: Python también guarda su resultado.
- [x] (24-12-2026, lo encontró el autor) Una página podía quedarse con las fórmulas en TeX: MathJax son seis ficheros y bastaba
      que fallara la descarga de uno. Ahora se vuelve a pedir, de otro servidor. Y (lo pidió el autor: se veía recolocarse) la
      página no se enseña hasta que las fórmulas están dibujadas: una rueda y un fundido (`md/tema.js`).
- [x] (24-12-2026) Un enlace a una sección cae en su título: la página vuelve a él mientras crece (fórmulas, imágenes), hasta
      que el lector toca algo, y la cabecera ya no lo tapa.
- [x] (25-12-2026, lo vio el autor) El portal enseñaba el LaTeX de los conceptos: ahora dibuja las fórmulas en la portada y en
      Index rerum (`portal/motor/recursos/formulas.js`, que pide MathJax solo si hay alguna; sin él, en texto corriente). La ficha de
      una idea, en la portada, lleva a su vecindario. Queda: los códices que no escriben sus conceptos en LaTeX enseñan los
      índices como en el teclado (`A^n`, `χ_A`).
- [ ] Sin probar en aparatos de verdad lo de estos días (la espera de las fórmulas, el portal, el mapa de los puentes): un
      teléfono, Firefox y un Mac.
- [x] (25-12-2026) *Probabilidad con simulación*, publicado y en la biblioteca (octavo códice de la lista), y sus conceptos comunes
      con los demás: 61 parejas (13 mismo, 45 relacionado, 3 no), 27 de ellas de nombre distinto, propuestas por Claude y
      aceptadas por el autor. Con ellas, 265: 59 mismo, 136 relacionado, 70 no.
- [x] (25-12-2026) Cinco itinerarios que pasan por Probabilidad (son ya catorce), en español y en inglés, y las lecturas de cada parada
  en el orden de su capítulo (`diseno/PLAN_ITINERARIOS_ENTRE_CODICES.md`).
- [x] (25-12-2026) Probabilidad, en «Pruébalo» de la portada: una figura (`positivo`: mil personas y una prueba médica) y un código (`casino`:
  de euro en euro o de golpe), y un ejemplo del buscador. Son ya once piezas, y todos los códices de contenido tienen alguna.
- [x] (25-12-2026) *Algoritmos y complejidad*, hecho entero y publicado (noveno códice de la lista), con lo mismo que el anterior: 67
      enlaces con los demás códices (17 mismo, 50 relacionado; con ellos, 333 parejas: 76, 186 y 71 no), cuatro itinerarios (son ya
      dieciocho), una figura (`viajante`) y un código (`testigos`) en «Pruébalo», y un ejemplo del buscador. Revisado y aceptado por
      Claude, por encargo del autor: falta su lectura.
- [x] (26-12-2026) *Sistemas dinámicos y caos*, hecho entero y publicado (décimo códice de la lista): 88 conceptos, 61 enlaces con los
  demás, cuatro itinerarios («Azar sin dados», «De golpe», «Hasta que se queda quieto», «El dibujo que hay en el caos»), dos
  piezas en «Pruébalo» y un color más en la paleta. Falta la lectura del autor.
- [x] (26-12-2026) *Información y criptografía*, hecho entero y publicado (undécimo códice de la lista): 98 conceptos, 51 enlaces con
  los demás (5 mismo, 46 relacionado), cuatro itinerarios («Cuánto cuesta adivinar», «Un secreto delante de todos», «Leer lo que no
  es para ti», «Convencer sin enseñar»: son ya veintiséis), una figura (`hojas`) y un código (`registro`) en «Pruébalo», un ejemplo
  del buscador y un color más en la paleta. Falta la lectura del autor. Los candidatos que quedan, en el punto siguiente.
- [ ] (26-12-2026) **Los códices que vendrían después** (ideas de Claude, sin decidir por el autor). ANTES de empezar otro: lo que salga
  de la lectura del autor, que está con *Probabilidad con simulación* y *Sistemas dinámicos y caos* para coordinar su visión con lo
  escrito (la ruta fija, el tono, el nivel, la selección, los ejemplos); lo general, a la skill `crear-un-codice` y a los demás.
  Orden propuesto:
  1. *Decidir entre muchos*: sacar una decisión justa de lo que quiere cada uno (votaciones, Arrow, reparto justo, escaños, juegos
     evolutivos). Nash, subastas, mecanismos y Shapley ya están en IA: se enlazan.
  2. *Aprender de los datos* (estadística): qué se puede concluir de una muestra; los contrastes de hipótesis no los explica nadie.
  3. *Álgebra lineal que se ve*: girar, estirar, proyectar; autovalores, SVD y componentes principales, desde el principio.
  4. *Ondas y señales*: Fourier, sonido, imágenes y filtros; no hay nada en ningún mapa.
  5. *Grafos y redes*: Euler, árboles recubridores, flujos, emparejamientos. El que más repetiría (IA, NetLogo, Probabilidad).
  Más atrás: lenguajes y compiladores; optimización; computación cuántica (después de Álgebra lineal).
  Además de códices: una puerta de entrada para quien no programa ni recuerda las matemáticas (un códice corto o un itinerario), y
  traducir uno corto al inglés para ver si merece la pena.
- [x] (25-12-2026) El plan de trabajo para hacer un códice entero, con sus guiones: la skill `crear-un-codice` (`.claude/skills/`).
