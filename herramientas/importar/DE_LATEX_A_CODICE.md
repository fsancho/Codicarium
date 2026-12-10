# De un libro en LaTeX a un códice

El camino entero, de unas fuentes en LaTeX a un códice publicado. Sale de los dos primeros libros que se migraron así:
*Fractales y Procesos Iterados* (FYPI, cinco temas en `article`, con mucho TikZ, 01/02-12-2026) y *NetLogo. Una
herramienta de modelado* (19 capítulos en `tufte-book`, latin9, 02/03-12-2026).

No es un script único, y no debe serlo. Las herramientas hacen lo mecánico, pero varios pasos piden una decisión del
autor: qué hacer con el código, qué imágenes son suyas, qué conceptos acepta, cuándo publicar. Cada paso se cierra con su
visto bueno antes de pasar al siguiente.

**Desde la web, paso a paso.** Este camino es también un proceso guiado.
1. En el Scriptorium, «＋ Crear un códice nuevo» con «A partir de un libro en LaTeX». Eso hace los pasos 1 y 2: crea el
   códice, copia las fuentes a `LaTeX/` y las guarda en git.
2. En su panel, «Herramientas» → «Migración desde LaTeX». Allí están todos los pasos de esta guía, cada uno con su
   estado y sus botones: probar, importar, regenerar, comprobar las páginas y los enlaces a cada página del panel.

Lo que sigue explica cada paso y da las órdenes, por si se prefiere la terminal.

Todas las órdenes se lanzan desde la raíz del códice, salvo que se diga otra cosa. Las herramientas del sistema van
siempre con `julia --project=Julia/Servidor herramientas/<carpeta>/<x>.jl`. Las órdenes concretas y sus opciones están
en [`herramientas/README.md`](../README.md).

**Hace falta:** Julia, Node 22+ y Chrome (o Edge). Chrome se usa para las anclas del mapa, para comprobar las páginas,
para la portada y para TikZ. TikZ necesita además internet. No hace falta instalar LaTeX.

## 0. Antes de empezar: mirar las fuentes

Antes de convertir nada, conviene saber cómo está escrito el libro:

- **Documento principal y estructura.** Qué `.tex` es el principal, cómo incluye los capítulos (`\include`, `\input`) y
  si divide en `\chapter` o en `\section`. Esto decide la opción `--dividir`.
- **Codificación.** Qué dice `\usepackage[…]{inputenc}`. El importador lee latin1 o latin9 si los ficheros no están en
  UTF-8, pero conviene saberlo.
- **Clase del documento.** Algunas clases cambian cómo se ve el libro: `tufte-book` pone las notas y las figuras al
  margen.
- **Macros propias** (`\newcommand`, `\newenvironment`).
  - Las de recuadro (una actividad, un aviso) se convierten en bloques `!!!` con `--bloque`.
  - Las demás las expande el importador.
- **Recuento.** Cuántas imágenes, notas, `\index`, `\label`/`\ref`, `\cite` y TikZ hay, y si existe un `.bib`.
- **Ficheros que engañan.** Imágenes que no lo son (con NetLogo, un `.png` era una página HTML guardada con ese nombre),
  traducciones o borradores que van en la misma carpeta, nombres con espacios.

Lo que se averigua aquí se apunta en el `CLAUDE.md` del códice, en una sección «El material de partida».

## 1. Ordenar la carpeta

1. Pon el códice fuera de carpetas sincronizadas (Nextcloud, OneDrive): su copia de seguridad será git.
2. `git init`. Haz un primer commit con las fuentes TAL CUAL.
3. Haz otro commit que las mueva a `LaTeX/`. Esa carpeta ya no se toca: es el original al que volver.

## 2. Crear el códice

Desde el repositorio del SISTEMA:

    julia --project=Julia/Servidor herramientas/nuevo_libro/nuevo_libro.jl <carpeta del códice> --carpeta-existente --sin-ejemplos --titulo "…" --subtitulo "…" --autor "…" --afiliacion "…" --anio 2026 --clave …

- `--carpeta-existente` añade el sistema y el esqueleto SIN sobrescribir nada. Si ya había un `CLAUDE.md`, se queda;
  comprueba después que el esqueleto no ha dejado otro al lado.
- `--sin-ejemplos` no crea el capítulo, la librería ni la práctica de ejemplo.

Después:

1. `Pkg.instantiate` en el códice.
2. En `libro.toml`, añade `[web] excluir = ["LaTeX/*"]` para que las fuentes no se publiquen.
3. Arranca el panel: `julia herramientas/panel/panel.jl`.

Deja `[web] url` y `publicar_en` vacíos hasta el paso 9.

## 3. Probar el importador, sin tocar nada

    julia --project=Julia/Servidor herramientas/importar/latex.jl LaTeX/Libro.tex [--dividir capitulos|secciones|no] [--bloque act=actividad] > salida.md

Escribe la conversión en la pantalla y, al final, un INFORME con lo que no ha sabido convertir. Lee los dos. Esta es la
fase de mejorar el importador, y conviene apurarla: mientras nadie edite a mano los capítulos, regenerarlos es gratis.

- **Lo que falla porque es GENERAL** se arregla EN EL IMPORTADOR, en el repositorio del sistema, y se propaga. Ejemplos:
  una forma de LaTeX que otros libros también usarán, o un escollo de markdeep. Con NetLogo, así salieron latin9, las
  notas y figuras de tufte, las imágenes sueltas sin extensión, los `\chapter*` y las actividades dentro de una lista.
  Después de cada arreglo, prueba también un libro ya importado (FYPI) para comprobar que no se ha roto nada.
- **Lo que es propio de ESTE libro** se resuelve con opciones y con ficheros propios del códice:
  - una macro de recuadro: `--bloque act=actividad`, o `[importar] bloques = { act = "actividad" }` en `libro.toml`, y
    el estilo del bloque en `md/libro/libro.css`, cargado con `[web] estilos`;
  - el resaltado de un lenguaje que no sea Julia: un `md/libro/<lenguaje>.js` cargado con `[web] scripts`.
- **Las erratas del original** se apuntan y se corrigen después, ya en el códice (paso 5). Ejemplo: un `\ref` a una
  etiqueta que no existe.

## 4. Importar

    julia --project=Julia/Servidor herramientas/importar/latex.jl LaTeX/Libro.tex [--dividir …] [--prefijo T1_] [--bloque …] --importar .

(También desde el panel: «Contenido → ＋ Importar de LaTeX…», con el `.tex` o un `.zip`.)

Qué hace:

- crea un capítulo por cada `\chapter` (o por cada `\section`) y lo añade a `Temas/indice.json`; lo de antes del primer
  capítulo y los `\chapter*` quedan sin número;
- copia a cada capítulo sus imágenes y las apunta en `img/creditos.json`, sin revisar;
- pasa la bibliografía al registro de referencias;
- pasa los términos de `\index` a `Mapa/terminos_importados.json`, que es la semilla del mapa y no se publica;
- convierte los dibujos TikZ en SVG, en segundo plano. Los que no salen se reintentan con `latex.jl --tikz . <capítulo>`;
  si aun así fallan, se rehacen como figuras de Julia.

Luego, en la página «Contenido» del panel:

- **Carpetas.** Dales nombres cortos con «⋯ → Renombrar la carpeta»; nunca a mano, porque así cambian también sus rutas.
- **Partes.** Reparte los capítulos en partes, de acuerdo con el autor.

## 5. Comprobar las páginas

    julia --project=Julia/Servidor herramientas/comprobar/paginas.jl            (en el panel: «Comprobar las páginas en el navegador»)

Abre cada página en Chrome sin ventana, ya dibujada, y avisa de:

- imágenes que no cargan;
- referencias y citas sin resolver;
- enlaces rotos;
- fórmulas que MathJax no entiende;
- marcado sin convertir;
- errores de JavaScript.

Con cada aviso, la pregunta es la del paso 3. Si es un fallo del IMPORTADOR, se arregla en el sistema y se REGENERAN los
textos con el importador corregido. Para eso se retiran antes los capítulos importados (a `_antiguos/`) y se vuelve a
importar. Si es del libro, se corrige en el capítulo.

**El primer arreglo a mano cierra la regeneración.** Desde ese momento los textos ya no se regeneran con el importador,
porque se perdería lo editado. Apúntalo en el `CLAUDE.md` del códice. Con NetLogo, ese primer arreglo fue la errata de
`fig:poligono`.

Después de la comprobación automática viene el REPASO A OJO del autor, capítulo a capítulo, en el navegador. Mira lo que
ninguna herramienta ve: tablas mal partidas, figuras que estaban en fila y han quedado apiladas, notas que han perdido su
sitio.

**Escollos que ya salieron** (están resueltos en el importador o en markdeep-plus; si vuelven, se arreglan allí, no a mano):

- `<` y `>` pegados dentro de una fórmula;
- fórmulas en línea partidas en dos líneas;
- un listado pegado al texto después de `\newpage`;
- bloques `!!!` dentro de una lista;
- notas en línea que partían el párrafo;
- `\textbf{R}ed`;
- enlaces a etiquetas con guion;
- `\vspace` dentro de una fórmula.

Un bloque de código sin lenguaje que parece un dibujo se convierte en diagrama: hay que darle un lenguaje (` ```none `).

## 6. Los registros

- **Imágenes** (página «Imágenes» del panel): pasa `julia --project=Julia/Servidor herramientas/imagenes/inventario.jl`
  y clasifica cada imagen.
  - Las propias de los autores se marcan como propias.
  - Las capturas de programas o modelos ajenos llevan su autor y su licencia, COMPROBADA en la fuente.
  - Las dudosas (fotos, logotipos, dibujos que parecen de otro libro) van a la bandeja con una nota para el autor.
  - Lo que hay que rehacer se hace mejor como figura propia y reproducible (`Temas/<cap>/img/figuras.jl`) o se busca en
    Commons, con su licencia. Lo retirado va a `_antiguos/`.
- **Referencias:** tarea «Verificar todas las referencias». Ninguna se publica sin revisar.
- **Descripción de cada capítulo** (página «Contenido»): una línea por capítulo, para la portada y el índice.

## 7. Lo que el códice añade

- **Mapa de conceptos.** Se propone capítulo a capítulo con
  `julia --project=. herramientas/mapa/proponer_conceptos.jl --capitulo=<carpeta>`. Si no hay modelo por API, usa
  `--pedir` y `--respuestas`: un cuaderno que responde una persona o un modelo en conversación.
  - La semilla son los términos de `Mapa/terminos_importados.json`.
  - Lo propuesto se acepta en la bandeja. Lo que más hay que revisar son los REQUISITOS: que sean directos y que no
    vayan hacia delante.
  - Las erratas de contenido que aparezcan en este repaso se le pasan al autor; no se corrigen sin preguntar.
- **El código del libro.** Es una decisión del autor:
  - bloques EJECUTABLES de Julia, como en FYPI;
  - bloques solo para leer, con color, y los modelos para descargar, como en NetLogo (otro lenguaje);
  - páginas INCRUSTADAS (`md/incrustados.js`): un simulador que el lector usa sin salir del capítulo.

  Si hace falta algo más, se diseña en el sistema y de forma genérica.
- **Cursos:** se añaden más adelante, desde la página «Cursos», cuando una asignatura use el códice.

## 8. Portada

    node herramientas/imagenes/portada/pintar.mjs herramientas/imagenes/portada/portada.html img/portada.jpg "siglas=…&l1=…&l2=…&l3=…&autor=…&anio=Anno%20MMXXVI" 300

- Para partir el autor en dos líneas, usa `%0A`.
- Guarda también el original, sin el ancho: un PNG de 900×1200 en `img/portada_original.png`, excluido de la web.
- Apunta las dos imágenes en `img/creditos.json` como propias, con los parámetros en su nota.
- En `libro.toml`, rellena `[portal] portada`, `area` y `palabras`.

## 9. Publicar

1. **Fuentes.** Crea un repositorio PRIVADO en GitHub (`origin`) y sube con Publicar → «Guardar en el repositorio».
2. **Web.** Crea un repositorio PÚBLICO aparte, solo para la web, y apúntalo en «Configuración»: `[web] publicar_en` y
   `[web] url`. Después, Publicar → «Publicar en GitHub Pages», o
   `julia --project=Julia/Servidor herramientas/publicacion/github_pages.jl`. La primera vez, en GitHub: Settings →
   Pages → «Deploy from a branch», `gh-pages`, `/ (root)`.
3. **Portal.** Añade la ficha (`[[libro]] ficha = "https://…/libro.json"`) a `portal/libros.toml` del sistema, o manda
   la solicitud desde Publicar.

## 10. Cerrar

- El panel queda sin nada desfasado, la bandeja vacía y git limpio.
- El `CLAUDE.md` del códice se recorta: de guía de la migración pasa a ser el del códice. Se queda lo propio (sus
  decisiones, sus capítulos, lo pendiente) y se quita el plan ya cumplido. Mira de modelo el de FYPI o el de NetLogo.
- Todo lo que se mejoró en el sistema durante la migración se propaga a los demás códices con `actualizar_sistema.jl`.
