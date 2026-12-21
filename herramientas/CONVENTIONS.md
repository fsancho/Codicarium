# Conventions of a codex made with this system

*English translation of [`CONVENCIONES.md`](CONVENCIONES.md), which is the reference: if they ever disagree, the
Spanish one rules. File names, configuration keys and function names are the real ones, in Spanish; where an English
alias exists (block types, widgets, the API of the code blocks), it is given.*

This document belongs to the SYSTEM (it travels with `sistema.toml`: `nuevo_libro.jl` copies it to every new codex and
`actualizar_sistema.jl` keeps it up to date). It gathers how a codex is written and maintained with it: what was learnt
while making the first ones. What is specific to each codex (its subject, its chapters, its decisions) goes in the
codex's `CLAUDE.md`, which imports this file. If a convention changes, it is changed HERE, in the SYSTEM REPOSITORY (in
both `CONVENCIONES.md` and this translation), and propagated to the codices.

## 1. System and content

- **Content** (of each codex): `libro.toml` (title, author, website, code folders, language models),
  `Temas/<Chapter>/index.html` (+ its `img/`), `Temas/indice.json` (parts and chapters, in order), the code in
  `Julia/` (libraries, exercises and projects, in the folders `libro.toml` says), `Mapa/*.json`, `Cursos/`,
  `Bibliografia/referencias.json`, `img/creditos.json`, and what the codex adds to the panel
  (`herramientas/panel/piezas_libro.json`, `tareas_libro.json`).
- **System** (what `sistema.toml` lists): `md/` (style and scripts of the pages), `Julia/Servidor/` (the server that
  runs the blocks), the engine of `Mapa/`, the panel and `herramientas/`. It lives in its OWN REPOSITORY (which carries
  an example codex to test it) and is propagated to each codex from there with
  `julia --project=Julia/Servidor herramientas/nuevo_libro/actualizar_sistema.jl <book> [--aplicar]` (it respects what
  the codex has changed; if both changed a file, it leaves the new version beside it, `*.sistema-nuevo`). If a fix to
  the system is made while working on a codex, it is taken to the system repository with
  `devolver_al_sistema.jl <book> [--aplicar]`, from there, and propagated to the other books.
- **Never** write in a system file anything specific to a codex (paths such as `Julia/IALib`, the title, the
  author…): it is read from `libro.toml` (`carpeta_codigo`, `dato`; in the browser, `window.LIBRO` of `md/tema.js`,
  which `herramientas/configuracion/aplicar.jl` writes). In `piezas.json`, `{librerias}`, `{practicas}`, `{proyectos}`.
- A codex CUSTOMISES the system without touching its files: a file belongs to the system or to the codex, never to
  both (what goes where: `diseno/DIVISION.md`, in the system repository). If a codex needs to edit a system file to be
  different, a customisation point is missing: it is added to the system.
- The pages' OWN files of a codex (its styles, its scripts, the widgets of another project with their fonts) go in
  `md/libro/`, which the system does not touch (`excluir` of `sistema.toml`), never loose in `md/`.
- **Own scripts**: `libro.toml`, `[web] scripts = ["md/libro/x.js"]` (paths from the root; «Settings» page of the
  panel); after «Apply the codex settings», `tema.js` loads them in every page, after the system's and before
  markdeep.
- **Own look**: the accent colour, in `[estilo] acento` (and `acento_suave`); the rest, with style sheets of its own,
  `[web] estilos = ["md/libro/estilo.css"]`, which `tema.js` loads in every page AFTER the system's (and keeps them
  last even if a component loads its own later). They can redefine the `:root` variables of `md/newsmag2.css`
  (`--acento`, `--color-enlace`, the colours of each type of `!!!` block, the widths) or any rule. That is why the
  system's CSS carries no fixed accent colours: `var(--acento)`, `var(--color-enlace)`.
- If the pages use ANOTHER SERVER (e.g. the application of another project that computes its widgets), the reader does
  not have to start two things: the codex declares it in `libro.toml` as a COMPANION SERVER (`[[servidores]]`: name,
  folder, command, environment, health address and what goes in the package; explained in
  `Julia/Servidor/src/acompanantes.jl`; shown on the «Settings» page). `arrancar.jl` (also from the panel)
  launches it in the background and closes it when stopping, never waiting for it: if it fails, the codex goes on
  without it. `empaquetar.jl` puts it in the package (`paquete = {orden = […]}` if the other project knows how to
  prepare its version for students, or `{copiar = […]}`). `CODICE_SIN_ACOMPANANTES=1` starts the codex without them.
  PORTS: never a fixed one if it can be avoided (on some computers it is taken, or Windows reserves it):
  `puertos = [first, last]` launches it on the first free one, which it receives as `{puerto}` (in `orden`, `entorno`
  and `salud`), with `reconocer` (a text of its health answer) so as not to mistake it for another program; its pages
  have to look for it in that range, as `md/servidor.js` looks for the codex server between 8100 and 8119.
- **Citing the codex**: `CITATION.cff` (for GitHub and Zenodo) is written by «Apply the codex settings» from
  `libro.toml` (`[cita]`: surnames, ORCID and the Zenodo DOI that holds for every version; the keywords, those of
  `[portal]`); it is not edited by hand. The pages offer it to the reader with «❝ How to cite», at the foot
  (`md/citar.js`).
- **The codex as PDF and EPUB**: `[web] edicion = ["pdf", "epub"]` in `libro.toml` (or one, or none) and the task
  «Prepare the PDF and EPUB of the codex» (`herramientas/edicion/edicion.jl`, with Node and Chrome) leave them in
  `descargas/` (outside git), made from the chapters as the browser draws them with their PRINT style: what a page does
  not want on paper, it hides with `@media print`. The front page offers them in «Resources» (`md/descargas.js`) and
  publishing rebuilds them if they are out of date. A single chapter, with «🖨 Print», at the foot.
- `llm.toml` (server and KEY of the language model) belongs to each person: never into git, never shown or copied.

## 2. The pages: markdeep 2 + markdeep-plus

- A chapter = a folder of `Temas/` with its `index.html`. First line (with the folder of the codex's libraries, the
  one in `[codigo] librerias` of `libro.toml`, where the `include`s of its runnable blocks are looked for):

      <meta charset="utf-8" lang="en"><script>libroLive = {folder: 'Julia/Libreria'};</script><script src="../../md/tema.js" markdeep="2"></script><plaintext>

  Then `# Title` and the sections from `##` on. Options of a single page, before `tema.js`
  (e.g. `(window.markdeepOptions ||=[]).push({main_nav: {align: 'none'}})` or `markdeepPlusOptions`).
- **`!!!` blocks** (each type with its colour): `definition`, `theorem` (and, with its look, `lemma`, `proposition`,
  `corollary` and `principle`), `remark` (a formal statement, not in italics), `algorithm`, `example`, `exercise`,
  `proof`, `note`, `warn`, `att`, `code`, `advanced`, `side` (a margin note); in Spanish, `def`, `teorema`, `lema`,
  `proposicion`, `corolario`, `principio`, `observacion`, `alg`, `ejemplo`, `ejercicio`, `demo` and `avanzado`. With
  `#` they are NUMBERED by themselves, each type with its own counter: `!!!definition:# Title`,
  `!!!exercise:#label Title`, `!!!code:# Julia` («Code N»). Without `#`, they are not numbered. Numbers are NEVER
  written by hand: cite by label, `[[#label]]` («Definition 4») or `[[##label]]` («4»). Markdeep's native captions
  (`[Listing [x]: …]`, `Figure`, `Table`) are cited the same way.
- **A codex in another language** (`[libro] idioma` of `libro.toml`, e.g. `"en"`; and `lang="en"` in the first line
  of its pages): what the system puts in them comes out in that language (the names of the blocks, «Figure»…;
  catalogues in `md/idiomas/`; the plan, `diseno/PLAN_IDIOMAS.md`, in the system repository). In English, the block
  types also with their English names (above), markdeep's native captions in English (`Figure`, `Table`, `Listing`),
  `{advanced}` for `{avanzado}`, `:::tabs synced` for `:::tabs sincronizadas` and `~~~~ Julia live interactive` for
  `~~~~ Julia live interactivo`.
- **Margin notes**: inline, `text ^[the note, with $formulas$ and [links](url)]`; or `!!!side:#` (and the call
  `$^#$`, or `!!!side:#label` + `$^{#label}$`). They place themselves at the height of their call. The inline note can
  span several lines of the paragraph and carry `code` (its brackets do not count). Both also work in the title of a
  block: `!!!exercise:# Logarithms ^[the note]`. The inline note, also in the title of a section
  (`## Title ^[the note]`): neither its anchor nor the indexes carry the number of the call.
- **Tabs**: `:::tabs` and `:::tab:Title`, with the content indented. They can go inside a `!!!` block (with its
  indentation) and carry runnable blocks. Each group is independent, except the `:::tabs synced` ones: in them,
  choosing a tab chooses the one with the same title in the other synced groups of the page, and the browser remembers
  it in the other pages (e.g. `:::tab:Python` and `:::tab:Julia` to show the same fragment in two languages: the reader
  chooses theirs once). Tabs with generic titles («Example 1»…) are not synced.
- **Presentations**: one more page, next to its chapter (`Temas/<Chapter>/presentacion.html`, or
  `presentacion-<something>.html` if it has several: with that name, the manifest points to it and the chapter and its
  card on the front page and in the courses link to it), written like the chapter, with `presentacion = true` in the
  first line (before `tema.js`). The title slide is the `#` and what follows it; each `##`, a slide; `---` (with a
  blank line before), another one without a title; `!!!notas`, for the speaker view. Blocks, citations, formulas and
  runnable blocks all work (their outputs are saved like a chapter's). STEP BY STEP: a line with only `. . .` is a
  pause (what follows appears when advancing); `## Title {pasos}`, each item of its lists and each block, one at a
  time. A DRAFT is proposed by a model, section by section (task «Propose the slides of a chapter»,
  `presentaciones/proponer_diapositivas.jl`): it is reviewed in the tray and, when accepted, goes to the chapter's
  presentation. What does not fit shrinks by itself: nothing is measured; if it still does not fit, it is split with a
  rule. The viewer: `md/presentacion.js`.
- **Bring, don't copy**: a line with only `[[> #label]]` (or `[[> Other_Chapter#label]]`) puts there the `!!!` block,
  figure, table or listing with that label from the page's chapter (or another one), with its number from there; it is
  read when the page opens (markdeep-plus, pass T), so it follows the chapter. Above all in presentations, but it works
  in any page. What is brought arrives without `live` (its saved results would be out of place).
- **Embedded pages** (a simulator, an application the reader uses without leaving the chapter):
  `<div class="incrustado" data-src="path.html" data-boton="…" data-sobre-imagen></div>`, on ONE line. They are not
  loaded until the button is pressed; with `data-sobre-imagen` they take the place of the image that follows them,
  which acts as a poster (and stays without JavaScript or when printing). If the page announces its height
  (`parent.postMessage({alto: px}, '*')`), the iframe adapts to it. Options and details: `md/incrustados.js`.
- **Interactive widgets** (a figure with sliders, without programming): a line on its own,
  `:::widget function f="a*sin(b*x)" a=0..2 x=-2pi..2pi` (in Spanish, `:::pieza funcion`). Each formula, in quotes and
  as in mathematics (`2x`, `x^2`, `pi`, `sin`…); each range `min..max` (or `min..max@start`), a slider, except that of
  the widget's variable (the stretch drawn) and that of `y` (the height); a number, a constant. A slider named after a
  Greek letter (`theta`, `omega0`) is shown with the letter (θ, ω₀). Today, `function`, `sequence`
  (`a="(1 + 1/n)^n" n=1..40 limit=e`), `tangent` (`f="x^3 - 3x" a=-2..2 h=0.01..2`: the tangent at `a` and the
  secant), `parametric` (`x="cos(3t)" y="sin(2t)" t=0..2pi`, or `:::widget polar r="1 + cos(t)"`), `slopes`
  (`f="x - y" h=0.1..1`: the slope field of y′ = f(x, y), the solution through a point and Euler), `geometry`
  (`A=(0,0) B=(4,0) C=(1,3) O="circuncentro(A,B,C)" poligonos="ABC" medidas="angulo(ABC)"`: points that are dragged),
  `table` (`:::widget table`, on the line before a table: it is sorted and searched; or `datos="x.csv"`), `graph`
  (`nodos="A B C" aristas="A-B B>C:3"`: a graph editor; «Copy the line» gives the widget of the graph drawn with the
  mouse; with `algoritmo=anchura|profundidad|dijkstra|prim|kruskal desde=S [hasta=T]`, the algorithm STEP BY STEP),
  `sort` (`datos="5 2 8 1" algoritmo=burbuja|insercion|seleccion|mezcla|rapida`, step by step) and `scene`
  (`t=0..2pi animate=t O="point(0, 0)" P="point(cos(t), sin(t), trace)" r="segment(O, P)"`: points, segments, circles,
  curves and texts whose coordinates are formulas; with `animate=t`, ▶ moves `t` by itself, in any widget). The exact
  parameters of each one, in the header of its file, `md/piezas/<widget>.js`. They work in a chapter, inside a block
  or a tab, and in a slide, without a server. A codex's OWN widget: `libroPiezas.crear(name, {parametros, formulas,
  dibujar, leyenda, tabla})` (the table, optional, beside the plot; in the legend and the table, TeX formulas between
  `$…$`; or, with the full API, `libroPiezas.registrar`) in a script of its own (`md/libro/piezas/`, in
  `[web] scripts`); how, in `md/piezas/GUIA.en.md` (the English version of `GUIA.md`; and `md/piezas/plantilla.js`, to copy it). The library:
  `md/piezas.js`. A widget can be PROPOSED by a model (task «Propose an interactive widget», `piezas/proponer_pieza.jl`:
  you say what the reader has to see and from what); it is checked by itself in Chrome and reviewed, live, in the
  tray. After adding or changing widgets, task «Check the interactive widgets».
- **Citations**: `[@id]` → «(Author, year)»; `[@id, ch. 7]`; `[@a; @b]`; `{@id}` → «Author (year)». At the end of the
  chapter, `## References` and `<div class="referencias" data-lecturas="id1,id2"></div>` (recommended readings not
  cited).
- **Known pitfalls of markdeep 2.01**: a fence `~~~~Julia ` with a space at the end is NOT recognised; a block without
  a language that looks like a drawing becomes a diagram (use ` ```none `); diagrams only in ` ```diagram `; do not use
  `<h1>`–`<h6>` inside your own HTML (it takes them as sections and breaks the layout); the anchors of a subsection are
  `#parent_section/subsection` (lower case, `_` for spaces and accents encoded, `%C3%B3`; in English, without a leading
  article: `## A function…` gives `#function…`; check them in the browser);
  markdeep processes `~~~~` fences even inside a block quote, so to SHOW an example runnable block use an outer
  `~~~~none` fence and an inner one with backquotes. Markdeep turns into a SCHEDULE two or more consecutive paragraphs
  whose first line has a year and, further on, «: » («…in 2020 … [@x]: a single model…»); markdeep-plus prevents it
  by changing that space into `&nbsp;` (option `calendarios: true` to use them on purpose), so the text need not be
  rewritten. Markdeep REMOVES a number written by hand at the start of a title (`#### 2. Identify…` comes out
  «Identify…»: it puts its own); to keep it, an invisible character (U+2060, «word joiner») between the full stop and
  the space. Inside a formula (`$…$`, `$$…$$`), `<` and `>` ALWAYS go with a space on each side (`$0 < r < 1$`, not
  `$0<r<1$`): stuck to a letter, markdeep and the browser take them for an HTML tag and break the formula, and
  sometimes the paragraph (the LaTeX importer already writes them that way).
- markdeep 2 calls only ONE `postRenderCallback`: the scripts of `md/` share the dispatcher `window.libroTrasDibujar`;
  never register another one directly.
- What a page SAVES OF THE READER (what they got right, their notes, their progress) goes in the common store,
  `window.libroAlmacen` of `md/almacen.js` (`leer(module, default)`, `guardar(module, value)`, and `fusion` and
  `describir` to merge copies and tell it in «📓 My notebook»), never directly in `localStorage`: so it goes apart for
  each codex (those of the same website share the browser) and has its copies (a file of the reader's, the codex
  server) so it is not lost when the browser is cleared. One more button in the bubble that appears when text is
  selected (the one with «Ask about this» and «📝 To my notes»), with `window.libroAccionesSeleccion`
  (`md/asistente.js`), never another bubble; the selected text with its formulas in TeX, with
  `window.libroTextoConFormulas(range)` (`md/copiar_formulas.js`).

## 3. Runnable blocks

- `~~~~ Julia live` (or with backquotes): buttons Run, Edit and Reset; the blocks of a page share a session, in order,
  WITHOUT CASCADING UPDATES (like Jupyter, not like Pluto): when a block is run again, the following ones already run
  keep their output; the page dims it with a warning and offers «▶ Run them» (those of its language, and all of them
  if the block shares something). A block that depends on another language must not FAIL if what is shared is missing
  (it would cut off the later blocks of its language, which run it first): it should say so. `~~~~ Julia live repl`:
  like the console (expression by expression). `~~~~ Julia live interactive`: Plots figures with plotly (rotate,
  zoom); only for 3D or dense figures: they weigh in the outputs file.
- **The language** is the first word of the fence: `~~~~ Julia live`, `~~~~ Python live`, `~~~~ JS live`. Each language
  has its session (the blocks of one do not see what is in another) and its runner: Julia, the codex server;
  JavaScript, the browser itself (`md/ejecutor_javascript.js`: it also works without a server and on the published
  website; its libraries are loaded with `load("x.js")` (once per session, like an `import`) and ES modules with `import("url").then(…)`; its figures are an
  `OffscreenCanvas` or `figure(svg)`, or a LIVE CANVAS, `canvas(width, height)`, shown at once under the block
  (animations, WebGL with three.js, mouse and keyboard events; a block with animation or events goes BETWEEN BRACES,
  `{ … }`, so that its names are its own: the blocks share the global space, and if another one redefines `g`, the
  animation would draw on its canvas); and top-level `let`/`const`/`class` declarations can be redefined, as in the
  browser console); Python, also the browser, with Pyodide (`md/ejecutor_python.js`: like a Jupyter notebook; the
  packages load by themselves when imported, those of Pyodide —numpy, pandas, scipy, scikit-learn, statsmodels,
  networkx, matplotlib…— and the pure-Python ones of PyPI; the codex's libraries, with `import x`; it needs a
  connection the first time and does NOT support packages with native code without a WebAssembly version: PyTorch,
  TensorFlow, numba, cvxpy…), unless the codex server runs Python: if the computer has uv
  (https://docs.astral.sh/uv/), the server launches a PYTHON KERNEL (`Julia/Servidor/src/python.jl`) with real Python
  and the packages the codex declares in `[codigo.python] paquetes` (uv installs them the first time), and then the
  Python blocks go to it and ANY package works (dowhy, PyTorch…). `guardar_resultados.jl` saves their outputs too, so
  the published website shows them (and there, «Run» recomputes them with Pyodide, if their packages work there; the
  modules that do not, in `[codigo.python] solo_servidor`, by the name they are imported with: on a page that imports
  any of them, «Run» asks for the server instead of trying). A
  block in a language without a runner is shown with its code, its saved result if any and a warning. A codex with
  more than one language declares it in `libro.toml` (`[codigo]` is the main one; `[codigo.python]`, with its
  folders, its `paquetes` and its version, `python`: «Settings» page). The blocks of a page are ALWAYS recognised by `Julia/Servidor/src/bloques.jl`
  (`bloques_de_pagina`), and in the page by `md/markdeep-plus.js` (class `lenguaje-…`): never another regular
  expression of your own.
- **Data between languages**: a block leaves a piece of data for those of another language with
  `share(name, value)` (Julia and Python; in JavaScript, `share("name", value)`), and the others read it in
  `shared.name` (JavaScript) or `shared["name"]` (Python). It travels as data (numbers, strings, lists, dictionaries; a
  matrix, as a list of ROWS; `NaN`s, as `null`; a `struct`, its fields; up to 2 million numbers). What a Julia block
  shares is SAVED with its result in `index.salidas.js`: without a server (the published website), the JavaScript
  blocks draw with the saved data. So Julia computes and JavaScript draws (the chapter «Julia y JavaScript juntos» of
  the example codex, with three.js). And THE OTHER WAY ROUND: a JavaScript block calls the page's Julia session with
  `julia(code, variables)` (a promise with the value as data; the variables arrive with their type: a list of equal
  rows of numbers, a matrix), and puts CONTROLS on its canvas, `slider(name, {min, max, value, step}, onChange)` and
  `button(name, onPress)`: small applications in which JavaScript attends to the reader and Julia computes. From
  Python, `await julia(code, variables)` (the variables, a dictionary; a Julia error, `JuliaError`). Before that, the
  page runs the earlier Julia blocks still missing. IT NEEDS THE SERVER: on the published website, the promise is
  rejected with a warning (the block must look right without it: the initial state, with what is shared and saved).
- **The block API in Spanish** (valid in any codex): `compartir` for `share` (in Julia, `compartir(nombre, valor;
  digitos = 6)`), `compartido` for `shared`, and in JavaScript `lienzo`, `deslizador(nombre, {min, max, valor, paso},
  alCambiar)`, `boton`, `cargar` and `figura` for `canvas`, `slider`, `button`, `load` and `figure`; in Python,
  `ErrorDeJulia` for `JuliaError`. `julia(…)` has the same name.
- They are run by the **codex server** the reader starts (`julia Julia/Servidor/arrancar.jl`, on the first free port
  between 8100 and 8119, which the pages find by themselves with `md/servidor.js`; never a fixed port). Without a
  server, each block shows the result saved in `index.salidas.js`, which is generated by
  `julia --project=. Julia/Servidor/guardar_resultados.jl Temas/<Chapter>/index.html` (the panel warns when the blocks
  or the code of the libraries they use change, and redoes it with «Bring up to date»).
- Criteria: blocks of under ~15 s (limit 60 s), with a SEED if there is randomness, without absolute paths (the server
  runs in a temporary folder: data files, with `joinpath(@__DIR__, …)`). USAGE examples with their output written by
  hand become runnable blocks (without the hand-written output); listings of the libraries' internal code do not.
- **Self-checking exercises**: `~~~~ Julia live exercise` (the starting code) and, RIGHT AFTER IT, its tests,
  `~~~~ Julia tests`, and if a solution is wanted, `~~~~ Julia solution` (in Spanish, `ejercicio`, `pruebas`,
  `solucion`; the same in Python and JavaScript). They are not shown in the page. Each line of the tests is a test that
  has to give `true` (those starting with spaces, `end`, `)`, `]` or `}` continue the previous one; the comment at the
  end is its name); better COMPARISONS (`f(3) == 14`, `≈` for decimals), which on failing say what was given and what
  was expected. Julia's need the server; Python's and JavaScript's do not. `guardar_resultados.jl` checks that the
  solution of each exercise passes its tests (and warns if not): Julia's, with the server; Python's, with its kernel
  (if there is uv); JavaScript's, with Node (without what only exists in the browser: the canvas, `julia(…)`…). The tests
  and the solution are in the page's source: they are no use for an exam. Details: `Julia/Servidor/src/ejercicios.jl`
  and `md/ejercicios.js`. The exercises of a section can be PROPOSED by a model (task «Propose self-checking
  exercises», `ejercicios/proponer_ejercicios.jl`): they are checked by running them in the same way (the solution has
  to pass its tests, after the earlier blocks of the chapter) and reviewed in the tray; when accepted, they go to the
  end of their section.
- Blocks with a language model use `ModeloGrabado("<name>")` (records and replays; any change in the text of a prompt
  requires re-recording with `CODICE_LLM_GRABAR=1`).

## 4. The code: libraries, exercises and projects

- **Library + exercises pattern**: the libraries in the folder `[codigo] librerias` of `libro.toml` (they load each
  other without a path: `include("Other.jl")`); the exercises in `<practicas>/<chapter folder>/` (the SAME name as in
  `Temas/`), and they load them with a relative path (`include("../../Libreria/Busqueda.jl")`, depending on the
  folder).
- **Libraries in subfolders** (e.g. a package brought from another project, `Libreria/Paquete/src/…`): at the top, an
  ENTRY file (`Libreria/Paquete.jl`, with `include(joinpath(@__DIR__, "Paquete", "src", "Paquete.jl"))` and
  `using .Paquete`), which is what pages and exercises load. The pop-up help, the panel's fingerprints and the search
  for clashes follow the `include`s along the whole chain (`include("x.jl")` relative to the file that makes it and
  `include(joinpath(@__DIR__, …))`; function `incluidos` of `Julia/Servidor/src/configuracion.jl`): other forms of
  `include` are not seen. If the library is a COPY from another project, a `copias` piece with pairs of folders in
  `piezas_libro.json` and a task that synchronises it (`herramientas/comprobar/copiar.jl original copy`, task type
  `julia_sistema`).
- **Principles** (those of the system's author; a codex's `CLAUDE.md` can change them): Julia as pure as possible,
  minimal dependencies (ask before adding a package); understanding before efficiency: readable code, expressive names
  in the codex's language, explicit steps that mirror the pseudocode of the text; teaching comments that connect each
  block with the theory; an interface with FUNCTIONS AS ARGUMENTS (neighbours, heuristic, energy…); compatibility with
  Julia 1.10.
- **Docstrings**: the first indented line is the SIGNATURE (`    f(x, y; k) -> Type`). The pages' pop-up help comes
  from them (`md/ayuda_julia.js`, task «Regenerate the tooltip help index»). The missing ones (and the signature of the
  Julia ones that do not start with it) can be PROPOSED by a model (task «Propose the missing docstrings»,
  `ayuda/proponer_docstrings.jl`), in the style of the existing ones: they are checked automatically (the signature,
  with the arguments of the definition; the file, still valid with them) and reviewed in the tray; when accepted, they
  go to their place in the file.
- A library does not assume it is loaded in `Main` (it uses `@__MODULE__`).
- **Name clashes** between libraries (they are loaded together in the same session): no module unless the library is
  large or has a TYPE that would clash with another one and cannot be renamed naturally. Only types with the same name
  (or a type and a function) and methods with the SAME signature clash; faced with a clash, RENAME first. Beware of
  internal names with `_`, which clash too. When creating or extending a library: task «Look for name clashes between libraries».
- **Exercises**: VS Code scripts with `##` cells and explanations in `#= … =#`, with a «HOW TO USE IT IN VS CODE»
  header. Beware: a line that starts with `##` is a new cell (careful with boards or mazes written as text); in a file,
  a string alone right before another line is a DOCSTRING of what follows; `@which` and the like need
  `using InteractiveUtils` outside the console. Task «Run all exercise scripts» after touching a library. The
  exercise script of a chapter can be BUILT from its blocks (task «Propose the exercise script of a chapter»,
  `practicas/proponer_practica.jl`, in Julia, Python or JavaScript, which is a Node script): one cell per block, with
  the paths of the libraries relative to its folder; the exercises, what uses data from another language and, in
  JavaScript, what only exists on the page (the canvas, the figures, the controls) stay in the chapter, and what fails
  on purpose goes in a `try`. A model only
  writes the header and the explanation of each cell (or nobody: the title of its section); it is checked by running it
  and reviewed in the tray.
- When touching a library: check its exercises and the blocks of the chapter (the panel marks which pages depend on
  its code, by the FINGERPRINT of the code without comments: changing a comment does not force redoing anything).
- **Python and JavaScript libraries and exercises** (the folders of `[codigo.python]` and `[codigo.javascript]`; if
  not declared, `Python/Librerias`, `Javascript/Practicas`…): the same tools apply. Blocks load them with
  `import example` (packages too, with their relative imports) and `load("example.js")`, and the panel follows them
  for their fingerprints (without comments or docstrings). The pop-up help READS them without running them: in
  Python, the docstring of each top-level function and class (if its first line is the signature,
  `mean(xs) -> float`, it is shown as such; if not, that of its `def`); in JavaScript, the JSDoc comment (`/** … */`,
  with `@param` and `@returns`) right before each `function`, `class` or `const f = (…) =>`. What starts with `_` is
  left out. Python exercises, with `# %%` cells and the libraries' folder in `sys.path` (relative: VS Code runs them
  from their folder); JavaScript ones, Node scripts (a library meant to serve them ends with
  `if (typeof module !== "undefined") module.exports = {…}`). «Run all exercise scripts» runs them (Python with uv and
  the packages of `[codigo.python]`; JavaScript with Node) and the exercise package carries them.

## 5. Rules for the text

- **Chapters by their name**, with a link, never by number (the numbers are put by the index and change when
  reordering).
- **Forward dependencies**: in a linear reading, a chapter does not take as seen what belongs to a later one. A
  preview goes in the future («we will see it in…»), never «as we already saw» about something later. If a section or
  a block NEEDS a later chapter: at the start, `!!!advanced: ⏭ Requires the chapter on <Name>` (it can be skipped and
  come back to), and in the later chapter, `!!!note: ⏮ Now you can go back to…` with the link to that section.
- **Advanced sections**: `{advanced}` at the end of the title of a section or subsection (`## Title {advanced}`; in the
  panel, «Write», «Advanced» button, which marks or unmarks it) flags it as dispensable on a first reading. It does not
  appear in the text nor change the anchor: it is shown as a label next to the title (and in the index) and reaches
  `Mapa/secciones.json` (`"avanzada": true`), where the courses that want to drop it see it (`sin` of `curso.json`).
  Do not confuse it with the `!!!advanced` block, which warns of a forward dependency.
- **References**: none written from memory without checking (task «Verify all references»: Crossref, arXiv,
  OpenLibrary); prefer DOI/ISBN and open-access versions; an example or a piece of data that does not come from a
  source is not attributed to it.
- **Images**: each one in the register `img/creditos.json` (origin, author, licence); better OWN and REPRODUCIBLE
  figures (an `img/figuras.jl` per chapter) than other people's images; those of others, with a checked licence.

## 6. The index, the concept map and the courses

- **Index**: `Temas/indice.json`; the «Contents» section of the front page is generated from it (those cards are not
  edited by hand). A new chapter is created on the panel's «Contents» page («＋ New chapter»; or, if the folder is
  created by hand, it appears there as «outside the index»); renaming its folder or removing it, also there («⋯»
  menu), never by hand: that way its paths change in the whole codex. The first part can be a full-width band above the
  others (an introduction) and the last, a band below (an epilogue and the appendices). A chapter with
  `"numerado": false` has no number; one with `"letra": "A"` is an APPENDIX: it carries the letter, does not count in
  the numbering and its page says «Appendix A» above the title.
- **Concept map** (`Mapa/conceptos.json`): a concept is an idea with a name that the codex EXPLAINS, defined in ONE
  section; if another one uses it, it is an APPEARANCE. Only DIRECT prerequisites, with their strength (`necesario` or
  `recomendable`) and their why. Full criteria in `herramientas/mapa/README.md` (in Spanish). A model proposes them
  section by section (task «Propose a chapter's concepts») and they are ACCEPTED in the tray; when reviewing, look
  above all at the prerequisites. The name and aliases of each concept are also the terms of the pages' POP-UP
  GLOSSARY (underlined with their definition in a bubble: `md/glosario.js`): an alias that is too generic would be
  marked where it should not, so better concrete aliases. `[web] glosario = "no"` in `libro.toml` removes it.
- **Courses**: each subject that uses the codex is a course = an itinerary over it (`Cursos/<id>/curso.json`), on the
  panel's «Courses» page.

## 7. The panel and maintenance

- `julia herramientas/panel/panel.jl` (or `panel.bat`): `http://127.0.0.1:8200`. **Status**: the codex as a chain of
  pieces (what the author writes, what is derived by itself, what a language model proposes, what is published), with
  the state of each one and «⟳ Bring up to date» (redoes what is out of date, in order; what uses a model, only if
  ticked; without opening the panel, the same with
  `julia --project=Julia/Servidor herramientas/panel/poner_al_dia.jl [--ver] [--llm]`). **Review**: everything waiting
  for the author (nothing a model proposes is published without review; also the observations of the CRITICAL REVIEW
  of a chapter, task «Critical review of a chapter», `revision/revision_critica.jl`: a model points out, section by
  section and with the literal piece of text, what a reader who is starting out would not understand, forward
  dependencies, mistakes, inconsistent notation, what does not match the saved results and what needs a source; it
  changes nothing: it is fixed in the text). **Publish**: a checklist, save to the
  repository (commit + push, with a warning about secrets) and prepare `publicar/`.
- **The assistant in «Write»** («Assistant» button): on the selected text (or the paragraph at the cursor), the
  author's model clarifies it, proposes an example, revises the wording or the notation, or does what it is asked
  (`editor/asistente_escribir.jl`, in the panel's process and in the background). It is a SUGGESTION: editable,
  checked without a model (the editor's new warnings; the citations, references and labels of the selection that
  would be lost; the markdeep pitfalls; that its code is valid) and it only goes into the text when the author puts it
  there. Without a model through the API, the request is copied for any chat and the pasted answer is checked the
  same way.
- **Search the codex** (the panel's «Search» page, `buscar/buscar.jl`): without a model, the concepts of the map (where
  they are explained, what they need, what requires them), the functions of the libraries (and who uses them) and the
  sections with all the words («in quotes», an exact phrase). A FREE QUESTION goes to the author's model with the
  fragments that search finds, numbered: it answers citing them with [n], which lead to their section (without a
  model, for any chat).
- What to redo after each change (the panel says it; this is the rule): text of a chapter → sections and anchors (task
  «Update the map»), and what depends on them; runnable blocks or libraries → their outputs; libraries → the help and
  the exercises; registers (references, credits, courses, index) → their update task.
- A new maintenance tool is declared in `herramientas/panel/tareas.json` (or `tareas_libro.json`, if it belongs to
  the codex) and, if it generates something, its piece in `piezas.json` (or `piezas_libro.json`). Tasks are a closed
  list of validated data: the panel does not run free commands. A tool SPECIFIC to a codex (that only makes sense for
  it) goes in `herramientas/libro/`, which `sistema.toml` excludes: it is not propagated to other codices.
- The commands of each tool: `herramientas/README.en.md` (the English version of `herramientas/README.md`).
- **The system's tools are written in JULIA** (Python is not needed): each one is a `.jl` in
  `herramientas/<folder>/`, a MODULE that uses the common base `herramientas/comun/Comun.jl` (codex configuration,
  ordered JSON, text with its line ending, wildcards…), and is run in the SYSTEM's environment, not the codex's:
  `julia --project=Julia/Servidor herramientas/<folder>/<tool>.jl`; in the panel, tasks of type `julia_sistema`, or the
  panel loads it and calls it in its process (the pages that edit registers). A new tool, the same. Only a few Node
  scripts remain outside Julia, optional ones (the map anchors with Chrome, two browser tests and the codex cover,
  `imagenes/portada/`).
- **Saving a register** (JSON, `.js`…): it is written to `x.tmp` and put in its place with
  `reemplazar_fichero(tmp, x)` (`herramientas/comun/reemplazar.jl`, exported by `Comun`; only Base, so the scripts that
  do not load `Comun` can include it too). NEVER `mv(tmp, x; force = true)`: on Windows, if another program has the
  file open (Nextcloud while uploading it, an editor), `mv` DELETES it to retry and the register disappears (it
  happened when reviewing images, 26-11-2026). `reemplazar_fichero` retries without deleting and, if it cannot, warns
  with the original intact.
- **The texts the system puts in the pages** (when touching `md/`): each visible text goes through `t("…")` (or
  `tn(n, "one", "several")`) of `md/idioma.js`, with the Spanish text as the key and always LITERAL; its translation,
  in the catalogues `md/idiomas/<code>.js`. In the codex server, the same with the `t("…"; slot = value)` of
  `Julia/Servidor/src/idioma.jl`; in an HTML page with fixed text, the attribute `data-t` (and `data-t-title`…). A tool
  that WRITES a page of the codex (a new chapter, a new course) puts its sample texts with the same `t()`
  (`using Main.Comun.Idioma: t` and `Idioma.cargar!(raiz)`) and the codex's `lang`; in the skeleton of a new codex,
  `{{t:text}}`. The instructions of the reader's assistant to its model, per language:
  `md/idiomas/asistente_<code>.js` (translation of `md/asistente_instrucciones.js`, with the same keys).
  `julia --project=Julia/Servidor herramientas/idiomas/traducciones.jl` (and, in the panel, the «Translations» piece)
  says what is left to translate.
- **The texts for the AUTHOR** (the panel, the tools, the Scriptorium) come out in the AUTHOR'S LANGUAGE, which is a
  personal preference (the 🌐 selector of the Scriptorium, `~/.libros-vivos/preferencias.toml`;
  `CODICE_IDIOMA_AUTOR=en` imposes it for testing), independent of the codex's language. In the panel's pages, the
  same `t()` of `md/idioma.js` (the panel sets it to the author's language, with its catalogue
  `herramientas/idiomas/<code>.js`); in Julia, `ta("…"; slot = value)` and `tna(n, "one", "several")` (exported by
  `Comun`), never `t`, which is the codex's. A text of some DATA (the names and descriptions of `tareas.json` and
  `piezas.json`, the «Settings» schema) is translated when sent to the page with `ta_dato`; in a Julia table it
  is marked with `ta_luego("…")` so that the check finds it. The Scriptorium, with its catalogue `biblioteca/idiomas/`.
  The instructions to the models that propose something FOR THE CODEX (summaries, concepts, glue, questions, uses), in
  the codex's language: `instrucciones_modelo("name", raw"""…""")` (the Spanish version in the code; the others, in
  `herramientas/idiomas/modelos_<code>.toml`); also the warnings sent back to the model in the retries (those of
  `LLM.pedir_json`, entries `llm.…`) and the notes a tool writes in a file of the codex. A text a tool WRITES in the
  codex (credits, citations, descriptions), with `t()` and `Idioma.cargar!(raiz)`. The missing translations can be
  proposed by a model (task «Propose the missing translations», `idiomas/proponer_traducciones.jl`): they wait in the tray and only
  go into the catalogue when accepted. The check looks at the three sets (reader, author, Scriptorium), each with its
  catalogue; `--fusionar [autor|scriptorium] en [--sin-huerfanas] f.json` adds translations.

## 8. When working with Claude Code in a codex

- **The system's skills** (in `.claude/skills/codice-*`, which travel with the system and are kept up to date with
  it): `codice-presentaciones` (prepare or review the presentation of a chapter) and `codice-figuras-y-piezas` (choose
  and write an interactive widget, a JavaScript canvas, a Julia figure or an embedded page). They are used by
  themselves when the task is theirs; in a codex in English, their English version is followed, the `SKILL.en.md` in
  their folder (their `SKILL.md` says so). A codex's OWN skill, with another name (without `codice-`).
- Commit and push only when the author asks.
- Before deleting or overwriting something, look at it; what is retired goes to an `_antiguos/` folder.
- Long processes against a language model (summaries, questions, concepts…) are proof against interruptions: if they
  are cut, they are relaunched and carry on.
- When a change to the text or the code is finished: check it (the page in the browser, the exercise by running it,
  the state of the panel) before taking it as done.
