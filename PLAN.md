# Plan del repositorio del sistema

Documento de trabajo. Al cerrar un punto, marcarlo (`[x]`) con la fecha y lo que se decidió.

## 1. Separación del libro de IA (28-11-2026)

- [x] Repositorio creado con `nuevo_libro.jl --ejemplo` desde el libro de IA: los 152 ficheros del sistema (idénticos a
      los del libro de Lógica) y el libro de ejemplo del tutorial como banco de pruebas. Sin commit todavía.
- [x] El nombre, solo en `sistema.toml` (`nombre`, provisional); `nombre_sistema()` y el hueco `{{sistema}}` del esqueleto.
- [x] Textos del sistema que daban por hecho que el origen era un libro (`CONVENCIONES.md`, `herramientas/README.md`,
      `actualizar_sistema.jl`, el LEEME del esqueleto, el README de la extensión de VS Code).
- [x] `devolver_al_sistema.jl`: trae a este repositorio los arreglos del sistema hechos en un libro (probado con un libro
      de prueba: trae, conserva las líneas propias del sistema en `md/tema.js`, deja los conflictos como `*.del-libro` y
      apunta lo traído en el registro del libro).
- [x] `actualizar_sistema.jl --registrar`: para un libro sin registro de lo instalado (el de IA, que era el origen).
- [x] Los documentos de diseño del libro de IA (`PLAN_PANEL`, `PLAN_SISTEMA_JULIA`, `PLAN_ITINERARIOS`,
      `PLAN_ASISTENTE`), copiados a `diseno/` (en IA se quedan como historia).
- [x] Primer commit (29-11-2026). [ ] Repositorio en GitHub (cuando lo diga el autor; ¿cuenta y visibilidad?).
- [x] Llevar los cambios de hoy a los dos libros: Lógica (29-11-2026, con su `CLAUDE.md`); IA (29-11-2026, `--registrar
      --aplicar`, y su `CLAUDE.md` dice ya que el sistema viene de aquí). Antes, lo que IA había cambiado del sistema
      después de separarlo (base `21b5c39` → `c90c4e5`: apéndices con letra y franja final en `indice.jl`,
      `actualizar_mapa.jl`, `md/cursos.js`, `md/index.css` y el editor del índice; `editar_itinerarios.jl`; las guías de
      Julia, retiradas, en la bibliografía, la revisión del texto y el servidor; convenciones y README) se trajo aquí, con
      una fusión a tres bandas en los dos ficheros que habían cambiado los dos lados.
- [x] (29-11-2026) Llevar esas novedades de IA (apéndices, franja final…) al libro de Lógica.
- [ ] Sacar los libros de Nextcloud, de uno en uno y moviendo la carpeta entera (no clonando: `llm.toml`, `JuLIus/`,
      `publicar/` y lo que no esté en git van con ella); revisar las rutas de los `CLAUDE.md`, el `.code-workspace` y la
      memoria de Claude Code (va por carpeta).

## 2. El sistema

- [ ] El prefijo `IAJ_` de las variables de entorno (`IAJ_LLM_CONFIG`, `IAJ_PUERTO_LIBRO`, `IAJ_SIN_ACOMPANANTES`…, unos
      30 ficheros) viene del libro de IA: cambiarlo por uno neutro (sin el nombre provisional), aceptando el antiguo
      durante un tiempo. Con él, la carpeta personal `~/.iajulia/llm.toml` (`asistente.jl`, `configuracion/llm.jl`,
      `panel.jl`, `llm/LLM.jl`).
- [x] (29-11-2026) Restos del libro de IA en el sistema, quitados: los valores por defecto (`Julia/IALib` → `Julia/Librerias`
      en `configuracion.jl`, el servidor, `ayuda.js` y `ejecutable.js`; `IAJulia` → `Libro`), la preferencia por `Search.jl`
      y la exclusión de `Julia/Guias` en `empaquetar.jl`, «libro de Inteligencia Artificial» en los prompts de
      `autoevaluacion`, `usos`, `pegamento` y `resumenes` (ahora el título de `libro.toml`, hueco `{libro}`), el autor y la
      licencia escritos a mano en `imagenes/` (ahora de `libro.toml`), las tareas de MNIST del README, la constante `IALIB`
      (→ `CARPETA_LIBRERIAS`), el User-Agent de `verificar.jl`, y los ejemplos de comentarios y documentación (Search.jl,
      NN.jl, IAIC/SVRAI, JuLIus, cs.us.es…). Probado en el libro de ejemplo (ayuda, choques —idénticos en IA—, inventario,
      servidor, panel). Propagado a los dos libros (29-11-2026, Códice 078b819).
- [ ] Quedan, a propósito o por decidir:
      - `Julia/Servidor/llm/LLM.jl` y `Prob.jl` son COPIA de las librerías del libro de IA (`Julia/IALib`; la tarea «Copiar
        LLM.jl…» de ese libro): sus comentarios hablan de IALib, SVRAI y LLAMUS. ¿Pasan a ser del sistema (y el libro de
        IA las copia de aquí) o siguen siendo de ese libro?
      - LLAMUS (`llamus.cs.us.es`) como servidor por defecto en `llm.toml.ejemplo` y en la ayuda de la página
        «Configuración»: es de la Universidad de Sevilla, no de un libro; para otros autores, ¿un ejemplo neutro?
      - Los ejemplos *few-shot* de los prompts (redes bayesianas y DBSCAN en `pegamento.jl`, laberintos y k-medias en
        `usos.jl`…) son de IA: se ajustaron con la evaluación de modelos; ¿ejemplos del propio libro, desde `libro.toml`?
- [x] (29-11-2026) La división sistema / libro, escrita en `diseno/DIVISION.md` (capas, puntos de personalización,
      inventario por carpeta, lo que aún está mal trazado). Hechos con ella: la carpeta reservada `md/libro/` (excluida
      en `sistema.toml`), `[web] estilos` (hojas propias, cargadas tras las del sistema y mantenidas las últimas) y
      `[estilo] acento` / `acento_suave` (`var LIBRO` y la línea `<style id="estilo-libro">` de `Mapa/index.html`, nueva
      línea del libro), en la página «Configuración» y en el esqueleto; los CSS de `md/` y `Mapa/` y el grafo de
      `mapa.js`, sin colores fijos del acento (`var(--acento)`, `--color-enlace` nueva); `CONVENCIONES.md` §1. Probado en
      el libro de ejemplo con Chrome (capítulos, portada y mapa con otro acento y con el de siempre; orden de las hojas).
      Propagado a los dos libros con los restos de IA (29-11-2026, Códice 078b819; la línea del mapa la pone
      `aplicar.jl` si falta). Con ello, las notas en línea `^[…]` en varias líneas y con `código` (`markdeep-plus.js`).
- [ ] Lógica: pasar `md/julius/` a `md/libro/julius/` (lo señala `devolver_al_sistema.jl` como «nuevo en el libro»):
      la carpeta, `[web] scripts` de su `libro.toml`, `herramientas/libro/widgets_julius.jl` (`--copiar` y la comprobación),
      `herramientas/panel/piezas_libro.json` (la pieza y sus destinos) y el comentario de `md/libro/julius-libro.js`.
      `julius-embed.js` carga lo suyo relativo a su propia ruta, así que basta con moverlo. En la sesión de ese libro.
- [ ] IA: la sección 14 de `md/newsmag2.css` (líneas temporales, `.crono`, con épocas de la IA) solo la usa Historia de
      la IA: ¿a `md/libro/` de ese libro (con `[web] estilos`) o componente general? (`diseno/DIVISION.md` §4).
- [ ] `Julia/Servidor/index.html` enlaza `../empieza.html`, que solo tiene el libro de IA (`diseno/DIVISION.md` §4).
- [x] (29-11-2026, hecho) En el libro de Lógica, `herramientas/migracion/migrar_md2.jl` es propio del libro pero está en una carpeta del
      sistema: pasarlo a `herramientas/libro/` (lo señala `devolver_al_sistema.jl` como «nuevo en el libro»).

## 3. El portal de libros

- [ ] Ficha de cada libro: el `libro.json` que ya generan los libros (título, autor, licencia, edición, web, bloques…),
      con lo que falte para el portal (portada, área, idioma, nº de conceptos y de bloques ejecutables, prácticas).
- [ ] El portal (`portal/`, la web de este proyecto): qué es el sistema, la lista de libros (leyendo sus fichas desde
      sus webs) y una página para autores (cómo empezar un libro).
- [ ] Mapa de conceptos entre libros: unir los conceptos que coinciden (resolución, búsqueda, unificación…) e itinerarios
      que crucen libros.
